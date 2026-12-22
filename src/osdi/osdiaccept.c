/*
 * This file is part of the OSDI component of NGSPICE.
 * Copyright© 2022 SemiMod GmbH.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

/*
 * OSDIaccept — called by CKTaccept() after each accepted transient timepoint.
 *
 * Four things hang on it.
 *
 * Events. @(cross()), @(above()), @(timer()) and named events occur at an
 * accepted timepoint, and their statements run here, before anything else
 * (osdievent.c).
 *
 * Display tasks. What $strobe, $display, $write and $monitor said in the
 * evaluation that solved the timepoint is printed here, and not before:
 * "When a display task prints" in osdicallbacks.c. An instance that an
 * event has evaluated once more has printed what that evaluation said.
 *
 * Hidden state. A module compiled with hidden state reads the state of the
 * last accepted timepoint in eval() and writes the state of the timepoint
 * being solved beside it. Its accept() makes the second the first. Nothing
 * has to be undone for a rejected step, because eval() never writes the
 * accepted state. For every transition() call site the module's accept()
 * also leaves word whether a change was posted, and the waveform of its
 * output is kept here (osditransition.c).
 *
 * absdelay. For absdelay slots we commit the converged V(y_synth) value into
 * the waveform history at the current CKTtimeIndex.  CKTtimePoints[ti] has
 * already been set to the accepted time by optran.c before CKTaccept() is
 * called, so the pairing (CKTtimePoints[ti], delay_hist[k][ti]) is correct.
 * The history starts with the point at time 0, the operating point: until
 * td has passed, the output of absdelay is the input of that point
 * (Verilog-AMS LRM, 4.5.7). With uic it is the input of the first timepoint.
 * The transient that looks for an operating point (optran.c) has no history:
 * no time passes in it, and absdelay returns its input.
 *
 * OSDIsweepStart and OSDIsweepAccept — called by DCtrCurv().
 *
 * CKTaccept() is for timepoints. A point of a DC sweep is not one, and yet
 * a module has to get from one point to the next the way it gets from one
 * timepoint to the next: with the variables it has assigned, and with
 * @(initial_step) behind it (Verilog-AMS LRM, table of initial_step and
 * final_step: in a sweep it is for the first point). A module that keeps
 * the largest input it has seen, or that samples at an @(above()) event,
 * says nothing in a sweep otherwise. So every solved point of a sweep is
 * accepted here: the hidden state is rotated as at an operating point,
 * where no time has passed, and the events are told that the next point
 * starts (osdievent.c).
 *
 * A sweep inside a sweep starts the inner one over for every value of the
 * outer one. Each of those starts is a first point, as that of an analysis
 * is: the variables of the modules are put back to what the setup made
 * them, @(initial_step) is set again, and an @(above()) event occurs if its
 * expression is positive.
 */

#include "ngspice/iferrmsg.h"
#include "ngspice/memory.h"
#include "ngspice/ngspice.h"
#include "ngspice/typedefs.h"

#include "osdi.h"
#include "osdidefs.h"

#include <stdint.h>
#include <string.h>

/* The double at `offset` of the instance data. */
static double *inst_real(void *inst, uint32_t offset) {
  return (double *)(((char *)inst) + offset);
}

/* Ask for a timepoint at `time` if it is still ahead. CKTsetBreak takes a
 * time in the past for an internal error and ignores the current one. */
static int break_at(CKTcircuit *ckt, double time) {
  if (time > ckt->CKTtime) {
    return CKTsetBreak(ckt, time);
  }
  return (OK);
}

/* What accept() is told of the point that has been accepted: a timepoint of
 * a transient, or a point of a DC sweep. `vals_str` is the caller's, for
 * the strings of $simparam$str: see get_simparams(). */
static OsdiSimInfo accept_info(const CKTcircuit *ckt,
                               const OsdiRegistryEntry *entry,
                               char **vals_str) {
  bool is_tran = (ckt->CKTmode & MODETRAN) != 0;

  /* The first accept of a transient is its operating point, where no time
   * has passed: dctran.c, optran.c and dcpss.c all leave MODEINITTRAN set
   * until the first step is solved. At every later one CKTdelta already
   * holds the proposal for the next step, and the step that was taken is
   * CKTdeltaOld[0]. No time passes in a DC sweep either, and CKTtime holds
   * the value of the swept source there. */
  bool at_op = !is_tran || (ckt->CKTmode & MODEINITTRAN) != 0;

  OsdiSimInfo info = {
      .paras = get_simparams(ckt, entry, true, vals_str),
      .abstime = is_tran ? ckt->CKTtime : 0.0,
      .prev_solve = ckt->CKTrhsOld,
      .prev_state = ckt->CKTstates[0],
      .next_state = ckt->CKTstates[0],
      .flags = 0,
      .dt = at_op ? 0.0 : ckt->CKTdeltaOld[0],
  };
  return info;
}

/* Rotate the hidden state of one instance and move its transition()
 * waveforms on to the accepted point. */
static int accept_instance(CKTcircuit *ckt, const OsdiRegistryEntry *entry,
                           const OsdiDescriptor *descr, GENinstance *gen_inst,
                           void *model, OsdiSimInfo *info) {
  uint32_t num_trans = osdi_num_transitions(entry);
  void *inst = osdi_instance_data(entry, gen_inst);
  OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);

  osdi_simparams_inst(&info->paras, gen_inst);
  descr->accept(inst, model, info);

  if (!extra->trans) {
    return (OK);
  }

  for (uint32_t k = 0; k < num_trans; k++) {
    const OsdiTransition *site = &descr->transitions[k];
    OsdiTransState *st = &extra->trans[k];
    double input = *inst_real(inst, site->input_accepted_offset);

    /* At an operating point the output is the input. */
    if (info->dt == 0.0) {
      osdi_trans_reset(st, info->abstime, input);
      continue;
    }

    /* accept() leaves the start time of a change it posted, and -1 if
     * the input did not move. time_tol is not used: a corner is put on
     * a timepoint by a breakpoint, not approached within a tolerance. */
    double start = *inst_real(inst, site->tbegin_offset);
    if (start >= 0.0) {
      int error = osdi_trans_post(st, start,
                                  *inst_real(inst, site->tr_offset),
                                  *inst_real(inst, site->tf_offset), input);
      if (error) {
        return error;
      }
    }

    osdi_trans_advance(st, info->abstime);

    /* A timepoint on every corner that is known now. */
    double corner[3];
    uint32_t num_corners = osdi_trans_corners(st, corner);
    for (uint32_t c = 0; c < num_corners; c++) {
      int error = break_at(ckt, corner[c]);
      if (error) {
        return error;
      }
    }
  }

  return (OK);
}

/* Rotate the hidden state of every instance and move its transition()
 * waveforms on to the accepted point: a timepoint of a transient, or a
 * point of a DC sweep. */
static int accept_hidden_state(CKTcircuit *ckt, GENmodel *inModel,
                               const OsdiRegistryEntry *entry,
                               const OsdiDescriptor *descr) {
  char *sim_str[OSDI_NUM_STR];
  OsdiSimInfo info = accept_info(ckt, entry, sim_str);

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    void *model = osdi_model_data(gen_model);

    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      int error = accept_instance(ckt, entry, descr, gen_inst, model, &info);
      if (error) {
        return error;
      }
    }
  }

  return (OK);
}

/* For osdievent.c: the accept of one instance of a module with hidden
 * state, in the middle of the accept of a timepoint. A named event occurs
 * in an evaluation of its own, behind the one whose statement triggered
 * it, and that evaluation has to start from what the one before assigned.
 * So the instance is accepted between the two, the way OSDIaccept() accepts
 * every instance once the events of the timepoint are done: with what its
 * transition() call sites posted taken in, or a change that the statement
 * of the first evaluation posted would be gone by then. */
int osdi_accept_instance(CKTcircuit *ckt, const OsdiRegistryEntry *entry,
                         GENinstance *gen_inst, void *model) {
  char *sim_str[OSDI_NUM_STR];
  OsdiSimInfo info = accept_info(ckt, entry, sim_str);
  return accept_instance(ckt, entry, entry->descriptor, gen_inst, model,
                         &info);
}

/* A call of absdelay() without maxdelay uses "the value of td when the
 * absdelay() is first evaluated", and "any future changes to td shall be
 * ignored" (Verilog-AMS LRM, 4.5.7). The module does not do that: its td is
 * the one of the evaluation it is asked in. So the td of the first point of
 * the analysis is kept here, for OSDIload() to delay by: of the operating
 * point of a transient, or with uic of its first timepoint, which is the
 * point the history starts with. An analysis that is resumed has no such
 * point again and keeps what it had; a new one keeps anew.
 *
 * A td that is ignored is named in a warning, once per instance and
 * analysis. This is the place to tell: `td` is the one of an accepted
 * point, where the td of an iteration says nothing yet, and the instances
 * are gone through one by one here. A td that follows the solution is known
 * as well as that is, so it has changed if it is further from the one that
 * is kept than the relative tolerance of the analysis.                     */
static void accept_first_td(const CKTcircuit *ckt, const GENinstance *gen_inst,
                            OsdiExtraInstData *extra, uint32_t k, double td,
                            bool first_point) {
  if (first_point) {
    extra->delay_td[k] = td;
    extra->delay_td_told = false;
    return;
  }

  double kept = extra->delay_td[k];
  if (extra->delay_td_told ||
      fabs(td - kept) <= ckt->CKTreltol * MAX(fabs(td), fabs(kept))) {
    return;
  }

  extra->delay_td_told = true;
  fprintf(stderr,
          "Warning: %s: absdelay() is given a delay of %g s at %g s. It has "
          "no maxdelay, so the delay of its first evaluation, %g s, is "
          "kept.\n",
          gen_inst->GENname, td, ckt->CKTtime, kept);
}

/* Commit the converged V(y_synth) of every absdelay slot into its history. */
static void accept_absdelay(CKTcircuit *ckt, GENmodel *inModel,
                            const OsdiRegistryEntry *entry,
                            const OsdiDescriptor *descr) {
  bool is_tran = (bool)(ckt->CKTmode & MODETRAN);
  if (!is_tran)
    return;

  /* The first accept of a transient is the point at time 0, see
   * accept_hidden_state(): the operating point, whose input the output of
   * absdelay remains at until td has passed. It is the first entry of the
   * history, so CKTtimePoints has to be there for it; the transient keeps
   * that list itself only for an LTRA line.                                */
  bool at_time0 = (ckt->CKTmode & MODEINITTRAN) != 0;
  if (at_time0)
    osdi_absdelay_ensure_timepoints(ckt);

  /* A later timepoint at which no time has passed is one of the transient
   * that looks for an operating point (optran.c): its sources stay at
   * their value of time 0 and CKTtime does not move. absdelay returns its
   * input in it, as in every operating point (OSDIload()), so it leaves
   * nothing to keep and no delay to report. The analysis that asked for
   * the operating point starts its history at its own point at time 0.     */
  if (!at_time0 && ckt->CKTtime <= 0.0)
    return;

  if (ckt->CKTtimePoints == NULL || ckt->CKTtimeIndex < 0)
    return;

  uint32_t n = descr->absdelay_count;
  int ti = ckt->CKTtimeIndex;

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);

      if (!extra->delay_hist)
        continue;

      /* Grow history arrays if needed (optran.c may have grown CKTtimePoints) */
      uint32_t needed = (uint32_t)(ckt->CKTtimeListSize) + 64;
      if (extra->delay_hist_cap < needed) {
        for (uint32_t k = 0; k < n; k++) {
          extra->delay_hist[k] =
              TREALLOC(double, extra->delay_hist[k], needed);
        }
        extra->delay_hist_cap = needed;
      }

      if ((uint32_t)ti >= extra->delay_hist_cap)
        continue;

      /* The history starts with the point at time 0. That is not the first
       * entry of CKTtimePoints if a transient has looked for the operating
       * point: the list goes on from the timepoints of that one.           */
      if (at_time0)
        extra->delay_first = ti;
      int first = extra->delay_first;

      /* With uic there is no operating point: what was stored at time 0 are
       * the initial conditions, and nothing was solved there. The history
       * starts with the input of the first timepoint instead.              */
      bool uic_first_point = (ckt->CKTmode & MODEUIC) && ti == first + 1;

      /* The point the history starts with is also the one at which a call
       * without maxdelay is first evaluated: its td is kept.               */
      bool first_point = at_time0 || uic_first_point;

      uint32_t *node_mapping =
          (uint32_t *)(((char *)inst) + descr->node_mapping_offset);

      for (uint32_t k = 0; k < n; k++) {
        uint32_t y_mapped = node_mapping[descr->absdelays[k].y_node];
        /* Store the CONVERGED V(y_synth) at the just-accepted timepoint. */
        extra->delay_hist[k][ti] = ckt->CKTrhsOld[y_mapped];
        if (uic_first_point)
          extra->delay_hist[k][first] = ckt->CKTrhsOld[y_mapped];
        if (descr->absdelays[k].maxdelay_offset == UINT32_MAX)
          accept_first_td(ckt, gen_inst, extra, k,
                          *inst_real(inst, descr->absdelays[k].td_offset),
                          first_point);
      }
    }
  }
}

/* What the instances kept where EVTop() began, for its later analog
 * passes.
 *
 * EVTop() finds the operating point of a circuit with XSPICE event-driven
 * instances by event-driven and analog passes in turn, and only the pass
 * that it ends with is the operating point. A pass that CKTop() solves may
 * run the transient that looks for an operating point (optran.c), and the
 * timepoints of that transient are accepted here like any other: an event
 * that occurs at one of them has its statement run, and accept() makes
 * what it assigned the state of the instance. The pass that follows is a
 * point of its own (OSDIevtopPass() in osdievent.c), and it would start
 * from that state: a sample and hold would have on its output what it
 * sampled in a pass that is not the operating point.
 *
 * So the data of the instances are copied before the first timepoint
 * inside EVTop() is accepted. That is what they kept where EVTop() began:
 * no evaluation writes the state that accept() has made, and nothing else
 * accepts in there. A later pass has the copy put back, and EVTop() drops
 * it where it returns. Where no transient runs inside EVTop() nothing is
 * accepted there, and nothing is copied.
 *
 * The copy is of the whole of the instance data, as the descriptor does
 * not say where in them the state is. What else they hold is the same
 * when it is put back: the parameters, the nodes and the pointers into
 * the matrix are those of the setup, which is not made again inside
 * EVTop(), and what an evaluation leaves there the next one writes anew.
 *
 * Only a module with events is copied: it is the statement of an event of
 * an earlier pass that is taken back. A module that keeps state without
 * one has what the transient left, as in a circuit without event-driven
 * instances.
 *
 * The copies lie one behind the other, in the order of the lists of the
 * circuit, which stay as they are inside EVTop(). NULL where none is
 * kept. One copy for the process, as one analysis runs at a time; an
 * EVTop() that was left by a signal leaves its copy for the next one to
 * drop. */
static char *evtop_state;

static bool keeps_evtop_state(const OsdiRegistryEntry *entry) {
  return osdi_has_hidden_state(entry) && osdi_num_events(entry) > 0;
}

/* Go through the data of the instances that are copied, see above. With
 * `buf`, copy them there, or from there back if `back` is set. Returns the
 * number of bytes of all of them. */
static size_t copy_evtop_state(const CKTcircuit *ckt, char *buf, bool back) {
  size_t off = 0;

  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = ckt->CKThead[type];
    if (!head || !ft_sim->devices[type]->registry_entry) {
      continue;
    }
    OsdiRegistryEntry *entry = osdi_reg_entry_model(head);
    if (!keeps_evtop_state(entry)) {
      continue;
    }
    const OsdiDescriptor *descr = entry->descriptor;
    size_t size = descr->instance_size;

    for (GENmodel *gen_model = head; gen_model;
         gen_model = gen_model->GENnextModel) {
      for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
           gen_inst = gen_inst->GENnextInstance) {
        void *inst = osdi_instance_data(entry, gen_inst);
        if (buf && back) {
          memcpy(inst, buf + off, size);
        } else if (buf) {
          memcpy(buf + off, inst, size);
        }
        off += size;
      }
    }
  }
  return off;
}

/* For OSDIaccept(): a timepoint is about to be accepted inside EVTop().
 * Keep what the instances hold, unless that has been done since EVTop()
 * began. */
static int keep_evtop_state(const CKTcircuit *ckt) {
  if (evtop_state) {
    return (OK);
  }

  size_t size = copy_evtop_state(ckt, NULL, false);
  if (size == 0) {
    return (OK);
  }
  evtop_state = TMALLOC(char, size);
  if (!evtop_state) {
    return (E_NOMEM);
  }
  copy_evtop_state(ckt, evtop_state, false);
  return (OK);
}

/* For OSDIevtopPass() in osdievent.c: an analog pass of EVTop() behind the
 * first is about to be solved. If a pass before it has had timepoints
 * accepted, the instances have again what they kept where EVTop() began. */
void osdi_evtop_state_restore(const CKTcircuit *ckt) {
  if (evtop_state) {
    copy_evtop_state(ckt, evtop_state, true);
  }
}

static void drop_evtop_state(void) { tfree(evtop_state); }

int OSDIaccept(CKTcircuit *ckt, GENmodel *inModel) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;

  /* A timepoint that is accepted inside EVTop() is one of the transient
   * that looks for the operating point in one of its analog passes: what
   * the instances kept before the first of them is for the pass behind
   * that one, see keep_evtop_state(). */
  if (osdi_display_alternating() && keeps_evtop_state(entry)) {
    int error = keep_evtop_state(ckt);
    if (error) {
      return error;
    }
  }

  /* The statements of the events that occur at this timepoint run first:
   * what they assign belongs to the state that is rotated next. */
  if (osdi_num_events(entry) > 0) {
    int error = osdi_events_accept(ckt, inModel);
    if (error) {
      return error;
    }
  }

  /* The timepoint stands. What the display tasks of each instance said in
   * the evaluation that solved it is printed, in the order of the
   * instances; one that an event had evaluated once more holds nothing
   * any more. */
  osdi_display_model(inModel, true);

  if (osdi_has_hidden_state(entry)) {
    int error = accept_hidden_state(ckt, inModel, entry, descr);
    if (error) {
      return error;
    }
  }

  if (entry->experimental && descr->absdelay_count > 0) {
    accept_absdelay(ckt, inModel, entry, descr);
  }

  return OK;
}

/* The models of device type `type` in the circuit, if that is an OSDI
 * module; NULL otherwise. */
static GENmodel *osdi_models(const CKTcircuit *ckt, int type) {
  GENmodel *head = ckt->CKThead[type];
  return (head && ft_sim->devices[type]->registry_entry) ? head : NULL;
}

/* Does a point of a DC sweep leave something in the instances of this
 * module for the next one? Its variables, what its events have seen, or
 * no more than that @(initial_step) is behind it. */
static bool osdi_is_swept(const OsdiRegistryEntry *entry) {
  return osdi_has_hidden_state(entry) || osdi_num_events(entry) > 0 ||
         osdi_waits_initial_step(entry);
}

/* A DC sweep starts, or the inner one of two starts over: the point that is
 * solved next is a first point for every instance, and nothing of the
 * points before it is left in one. */
int OSDIsweepStart(CKTcircuit *ckt) {
  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = osdi_models(ckt, type);
    if (!head) {
      continue;
    }
    OsdiRegistryEntry *entry = osdi_reg_entry_model(head);
    if (!osdi_is_swept(entry)) {
      continue;
    }

    for (GENmodel *gen_model = head; gen_model;
         gen_model = gen_model->GENnextModel) {
      for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
           gen_inst = gen_inst->GENnextInstance) {
        osdi_extra_instance_data(entry, gen_inst)->swept = false;
      }
    }
    if (osdi_num_events(entry) > 0) {
      osdi_events_begin(head, true);
    }
    if (osdi_has_hidden_state(entry)) {
      int error = osdi_reset_hidden_state(head, ckt);
      if (error) {
        return error;
      }
    }
  }
  return (OK);
}

/* A point of a DC sweep has been solved, with the events that occur there:
 * the next point starts from it. What the display tasks said in the last
 * evaluation of the point is printed, for every module: also for one that
 * keeps nothing from one point to the next. */
int OSDIsweepAccept(CKTcircuit *ckt) {
  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = osdi_models(ckt, type);
    if (!head) {
      continue;
    }
    OsdiRegistryEntry *entry = osdi_reg_entry_model(head);
    osdi_display_model(head, true);
    if (!osdi_is_swept(entry)) {
      continue;
    }

    /* as in OSDIaccept: the events first, then the state they wrote to */
    if (osdi_num_events(entry) > 0) {
      osdi_events_sweep_accept(head);
    }
    if (osdi_has_hidden_state(entry)) {
      int error = accept_hidden_state(ckt, head, entry, entry->descriptor);
      if (error) {
        return error;
      }
    }

    for (GENmodel *gen_model = head; gen_model;
         gen_model = gen_model->GENnextModel) {
      for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
           gen_inst = gen_inst->GENnextInstance) {
        osdi_extra_instance_data(entry, gen_inst)->swept = true;
      }
    }
  }
  return (OK);
}

/* An operating point has been sought, by CKTop() or, in a circuit with
 * event-driven instances, by EVTop(). `firstmode` is the mode that the
 * search began in, which says whose point it is, and `converged` what the
 * search returned: 0 where it has found the point.
 *
 * What the display tasks said in the last evaluation of the point is
 * printed here where the analysis has the operating point for itself: an
 * op, an ac, a noise or a pole-zero analysis, a transfer function, a
 * sensitivity analysis. Not for the two that accept the point themselves,
 * where it would be printed twice. The operating point of a transient is
 * its timepoint at time 0: CKTaccept() comes next, and OSDIaccept() prints
 * it, behind an event that occurs there and evaluates the instance once
 * more. A point of a DC sweep that the iteration alone has not found comes
 * through here, and OSDIsweepAccept() prints it as it prints every other
 * point of the sweep.
 *
 * A search that has failed has no point, and what its last iteration said
 * is dropped. */
static void op_display(CKTcircuit *ckt, long firstmode, int converged) {
  bool own = !(firstmode & (MODETRANOP | MODEDCTRANCURVE));

  if (converged == 0 && !own) {
    return;
  }
  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = osdi_models(ckt, type);
    if (head) {
      osdi_display_model(head, converged == 0);
    }
  }
}

/* For CKTop(): the search for an operating point is over, with `firstmode`
 * and `converged` as above.
 *
 * The transient that looks for an operating point (optran.c) runs inside
 * the search, and its timepoints are none of the analysis: OSDIopBegin()
 * has said that a search is on, and it is over here.
 *
 * What the search has found is the operating point of the analysis, and
 * its lines are printed, unless EVTop() has called: then this was one
 * analog pass of several, another one may follow that evaluates the
 * instances again, and OSDIevtopEnd() below sees to the lines of the
 * last. */
void OSDIopEnd(CKTcircuit *ckt, long firstmode, int converged) {
  osdi_display_search(false);

  if (osdi_display_alternating()) {
    return;
  }
  op_display(ckt, firstmode, converged);
}

/* For EVTop(), which finds the operating point of a circuit with XSPICE
 * event-driven instances by event-driven and analog passes in turn: it
 * begins, and it returns, with `firstmode` the mode that it was given and
 * `converged` what it returns.
 *
 * An analog pass is a CKTop() or an iteration from the solution of the
 * pass before, and what the instances hold behind one is what they said in
 * its last evaluation. The first call has OSDIopEnd() leave that alone.
 * The second is the end of the search, for every way that EVTop() returns:
 * the instances hold the lines of the pass that it has ended with, which
 * is the operating point where `converged` is 0, and they are printed,
 * left to the accept of the analysis or dropped as at the end of a CKTop()
 * that stands alone.
 *
 * The same holds for what the statement of an event asked for, $finish or
 * $stop (osdievent.c): between the two calls OSDIopEvents() leaves it with
 * the instances, and the second takes what was asked for in the pass that
 * is the operating point, ahead of the lines of that point as in a CKTop()
 * that stands alone.
 *
 * And no search is on behind EVTop(). A pass that is an iteration has no
 * OSDIopEnd() behind it, and where CKTopEvents() has it sought again for
 * an event and that search fails, EVTop() returns with the search still
 * on for the display tasks: it is over here.
 *
 * What the instances kept where EVTop() began is copied only once a
 * timepoint is accepted between the two calls, see keep_evtop_state()
 * above. Nothing is kept where it begins, and the second call drops what
 * was copied: the pass that EVTop() has ended with stands as it was
 * solved. */
void OSDIevtopBegin(CKTcircuit *ckt) {
  NG_IGNORE(ckt);

  drop_evtop_state();
  osdi_display_alternate(true);
}

void OSDIevtopEnd(CKTcircuit *ckt, long firstmode, int converged) {
  osdi_display_alternate(false);
  osdi_display_search(false);
  drop_evtop_state();

  if (converged == 0) {
    osdi_events_requests(ckt, firstmode);
  }
  op_display(ckt, firstmode, converged);
}
