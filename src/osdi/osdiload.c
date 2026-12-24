/*
 * This file is part of the OSDI component of NGSPICE.
 * Copyright© 2022 SemiMod GmbH.
 * 
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. 
 *
 * Author: Pascal Kuthe <pascal.kuthe@semimod.de>
 */

#include "ngspice/iferrmsg.h"
#include "ngspice/memory.h"
#include "ngspice/ngspice.h"
#include "ngspice/sperror.h"
#include "ngspice/typedefs.h"

#include "osdi.h"
#include "osdidefs.h"

#include <ctype.h>
#include <errno.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>

#ifdef USE_OMP
#include <omp.h>
#endif

/* -----------------------------------------------------------------------
 * absdelay transient stamping helpers
 * -----------------------------------------------------------------------
 *
 * History layout: delay_hist[k][i] = V(y_synth) at CKTtimePoints[i].
 * During Newton iterations CKTtimeIndex = ti is fixed; we keep updating
 * hist[k][ti] with the latest CKTrhsOld value so that at convergence
 * hist[k][ti] holds the true accepted value for the next step.
 */

/* Grow delay_hist rows to hold at least new_cap entries. */
static void absdelay_grow_hist(OsdiExtraInstData *extra, uint32_t n_delays,
                               uint32_t new_cap) {
  for (uint32_t k = 0; k < n_delays; k++) {
    extra->delay_hist[k] =
        TREALLOC(double, extra->delay_hist[k], new_cap);
  }
  extra->delay_hist_cap = new_cap;
}

/* Ensure CKTtimePoints is allocated (if no LTRA device is in the circuit
 * optran.c leaves it NULL).  We allocate it ourselves when the point at
 * time 0 is accepted (osdiaccept.c), so that the input of that point is the
 * first entry of the history, and let optran.c's nextTime: grow it
 * thereafter.                                                             */
void osdi_absdelay_ensure_timepoints(CKTcircuit *ckt) {
  if (ckt->CKTtimePoints == NULL) {
    uint32_t cap = (ckt->CKTtimeListSize > 0) ? (uint32_t)ckt->CKTtimeListSize : 256;
    ckt->CKTtimePoints = TMALLOC(double, cap);
    ckt->CKTtimeListSize = (int)cap;
    ckt->CKTtimeIndex = 0;
    ckt->CKTtimePoints[0] = 0.0;
  } else if (ckt->CKTtimeIndex < 0) {
    ckt->CKTtimeIndex = 0;
    ckt->CKTtimePoints[0] = 0.0;
  }
}

/*
 * Lookup the delayed value for slot k, and return the Jacobian alpha
 * (sensitivity of delayed_value w.r.t. V_y_current) via *alpha_out.
 *
 * Uses linear interpolation over accepted timepoints.
 * When t_lookup falls between the last accepted time and CKTtime, the
 * interpolation crosses into the current Newton iteration, giving alpha > 0.
 */
static double absdelay_lookup(const OsdiExtraInstData *extra, uint32_t k,
                              double td, const CKTcircuit *ckt,
                              double V_y_old, double *alpha_out) {
  *alpha_out = 0.0;

  int ti = ckt->CKTtimeIndex;
  if (ti < 0 || ckt->CKTtimePoints == NULL) {
    /* No history yet — pass through */
    return V_y_old;
  }

  double t_lookup = ckt->CKTtime - td;

  /* Clamp to the beginning of history: the point at time 0 of this
   * transient, see OsdiExtraInstData. */
  int first = extra->delay_first;
  if (t_lookup <= ckt->CKTtimePoints[first]) {
    return extra->delay_hist[k][first];
  }

  double t_last_accepted = ckt->CKTtimePoints[ti];

  if (t_lookup >= ckt->CKTtime && ti >= 0) {
    /* delay <= 0: return current value with full Jacobian sensitivity */
    *alpha_out = 1.0;
    return V_y_old;
  }

  if (t_lookup >= t_last_accepted) {
    /* delay is smaller than current timestep: interpolate between last
     * accepted point and CKTtime (current candidate).               */
    double dt_step = ckt->CKTtime - t_last_accepted;
    double alpha = (dt_step > 0.0)
                       ? (t_lookup - t_last_accepted) / dt_step
                       : 1.0;
    *alpha_out = alpha;
    double hist_last = extra->delay_hist[k][ti];
    return hist_last + alpha * (V_y_old - hist_last);
  }

  /* General case: binary search through accepted timepoints [first .. ti] */
  int lo = first, hi = ti;
  while (lo + 1 < hi) {
    int mid = (lo + hi) / 2;
    if (ckt->CKTtimePoints[mid] <= t_lookup)
      lo = mid;
    else
      hi = mid;
  }
  double t0 = ckt->CKTtimePoints[lo];
  double t1 = ckt->CKTtimePoints[hi];
  double v0 = extra->delay_hist[k][lo];
  double v1 = extra->delay_hist[k][hi];
  double dt = t1 - t0;
  if (dt <= 0.0)
    return v0;
  double frac = (t_lookup - t0) / dt;
  return v0 + frac * (v1 - v0);
}

/*
 * DC / TRAN-OP pass-through stamp for absdelay slots.
 * In steady-state absdelay reduces to an ideal wire: V(z) = V(y_synth).
 * Without this the z-row has no matrix entries and the solver reports a
 * singular matrix.
 */
static void absdelay_stamp_dc(void *inst, OsdiExtraInstData *extra,
                               const OsdiRegistryEntry *entry,
                               const OsdiDescriptor *descr) {
  NG_IGNORE(entry);

  uint32_t n = descr->absdelay_count;
  uint32_t *node_mapping =
      (uint32_t *)(((char *)inst) + descr->node_mapping_offset);

  for (uint32_t k = 0; k < n; k++) {
    /* V(z) - V(y_synth) = 0  →  jac[z,y]+=1, jac[z,z]+=-1, rhs[z]+=0 */
    *(extra->delay_jac_y[k]) += 1.0;
    *(extra->delay_jac_z[k]) += -1.0;
    NG_IGNORE(node_mapping);
  }
}

/*
 * Stamp residual and Jacobian for all absdelay slots of one instance.
 * Called after the standard OSDI load() for each transient step.
 */
static void absdelay_stamp_tran(CKTcircuit *ckt, GENinstance *gen_inst,
                                void *inst, OsdiExtraInstData *extra,
                                const OsdiRegistryEntry *entry,
                                const OsdiDescriptor *descr,
                                bool is_init_tran) {
  NG_IGNORE(gen_inst);
  NG_IGNORE(entry);

  uint32_t n = descr->absdelay_count;
  if (n == 0)
    return;
  
  uint32_t *node_mapping =
      (uint32_t *)(((char *)inst) + descr->node_mapping_offset);

  /* On the first transient call: allocate CKTtimePoints if needed and
   * the history arrays.                                                   */
  if (is_init_tran) {
    osdi_absdelay_ensure_timepoints(ckt);
    uint32_t cap = (uint32_t)(ckt->CKTtimeListSize > 0
                                  ? (uint32_t)ckt->CKTtimeListSize
                                  : 256) + 64;
    if (extra->delay_hist_cap < cap) {
      absdelay_grow_hist(extra, n, cap);
    }
    /* hist[k][0] is V_y at t=0, the input of the operating point, which the
     * output remains at until td has passed. OSDIaccept() stored it when
     * the point at time 0 was accepted, and it is not touched here: this
     * branch runs again when the first step is repeated.
     * CKTtimePoints[0] was set to 0.0 by osdi_absdelay_ensure_timepoints.
     * OSDIaccept() will update hist[k][ti] for ti >= 1 as timepoints are
     * accepted.  This iteration looks the delayed value up like every other
     * one. Forcing the output to track the input in it (pass-through) left
     * that in the first point of the output, wherever the iteration after
     * it was within the convergence tolerance of it: the solution that is
     * written is the last iterate but one.                                */
  }

  /* Ensure history capacity matches CKTtimeListSize growth */
  uint32_t needed = (uint32_t)(ckt->CKTtimeListSize) + 64;
  if (extra->delay_hist_cap < needed) {
    absdelay_grow_hist(extra, n, needed);
  }

  int ti = ckt->CKTtimeIndex;
  if (ti < 0 || ckt->CKTtimePoints == NULL)
    return;

  /* With uic there is no operating point and nothing is solved at time 0:
   * the history starts with the input of the first timepoint. While that
   * one is solved the output is the input, and OSDIaccept() puts what it
   * converged to into the first entry of the history as well.             */
  bool uic_first_step = (ckt->CKTmode & MODEUIC) && ti == extra->delay_first;

  /* A transient in which no time passes is the one that looks for an
   * operating point (optran.c): its sources stay at their value of time 0
   * and CKTtime does not move. There absdelay returns its input, as in
   * every operating point.                                                */
  bool op_search = ckt->CKTtime <= 0.0;

  for (uint32_t k = 0; k < n; k++) {
    uint32_t y_mapped = node_mapping[descr->absdelays[k].y_node];
    uint32_t z_mapped = node_mapping[descr->absdelays[k].z_node];

    /* Read td from OSDI instance data */
    double td = *((double *)(((char *)inst) + descr->absdelays[k].td_offset));
    uint32_t maxdelay_offset = descr->absdelays[k].maxdelay_offset;
    if (maxdelay_offset!=UINT32_MAX) {
      double tdmax = *((double *)(((char *)inst) + maxdelay_offset));
      if (td>tdmax) {
        td = tdmax;
      }
    } else {
      /* No maxdelay: the td of the first point of the analysis, which
       * OSDIaccept() kept, and not the one of this evaluation.           */
      td = extra->delay_td[k];
    }
    if (td < 0.0)
      td = 0.0;

    double V_y_old = ckt->CKTrhsOld[y_mapped];
    double V_z_old = ckt->CKTrhsOld[z_mapped];

    /* Treat sub-femtosecond delays as zero: stamp as DC pass-through to avoid
     * forcing the timestep below the delay value (which would cause timestep-
     * too-small failures).  Real photonic delays are >> 1 fs. */
    if (td < 1e-15 || uic_first_step || op_search) {
      *(extra->delay_jac_y[k]) += 1.0;
      *(extra->delay_jac_z[k]) += -1.0;
      /* RHS: zero — for V(y_synth) - V(z) = 0 the constant term is 0 */
      NG_IGNORE(V_z_old);
      continue;
    }

    double alpha = 0.0;
    double delayed_val = absdelay_lookup(extra, k, td, ckt, V_y_old, &alpha);

    /* Stamp into pre-allocated matrix entries and RHS.
     * z-row equation: delayed_val - V_z = 0
     *   d/dV_y: alpha   (nonzero only when delay < current timestep)
     *   d/dV_z: -1.0
     * RHS contribution: alpha * V_y_old - delayed_val               */
    *(extra->delay_jac_y[k]) += alpha;
    *(extra->delay_jac_z[k]) += -1.0;
    ckt->CKTrhs[z_mapped] += alpha * V_y_old - delayed_val;

    NG_IGNORE(V_z_old);
  }
}

#define NUM_SIM_PARAMS 10
char *sim_params[NUM_SIM_PARAMS + 1] = {
    "iniLim", "gmin", "gdev", "tnom", 
    "simulatorVersion", "sourceScaleFactor", 
    "epsmin", "reltol", "vntol", "abstol", 
    NULL};
/* the names of $simparam$str, see osdidefs.h */
char *sim_params_str[OSDI_NUM_STR + 1] = {
    [OSDI_STR_ANALYSIS_NAME] = "analysis_name",
    [OSDI_STR_ANALYSIS_TYPE] = "analysis_type",
    [OSDI_STR_CWD] = "cwd",
    [OSDI_STR_MODULE] = "module",
    [OSDI_STR_INSTANCE] = "instance",
    [OSDI_STR_PATH] = "path",
    [OSDI_NUM_STR] = NULL};

double sim_param_vals[NUM_SIM_PARAMS] = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0};

/* The texts that $simparam$str has handed out and that belong to nobody
 * who keeps them long enough: the names of jobs, the types of analyses
 * and working directories. A module may keep the pointer it is handed
 * (osdidefs.h), so a text is kept here once, in a block of its own that
 * is never written again and never freed. There are as many as there are
 * different texts: a handful of names and types, and one for each
 * directory in which a circuit was set up. Nothing is added by an
 * evaluation or an analysis that hands out a text which is here. */
static char **kept_texts;
static int num_kept_texts;

static char *keep_text(const char *text) {
  for (int i = 0; i < num_kept_texts; i++) {
    /* case-lint: neither - whether a text is kept already, byte for byte */
    if (strcmp(kept_texts[i], text) == 0) {
      return kept_texts[i];
    }
  }
  kept_texts = TREALLOC(char *, kept_texts, num_kept_texts + 1);
  kept_texts[num_kept_texts] = copy(text);
  return kept_texts[num_kept_texts++];
}

/* cwd of $simparam$str: the working directory when OSDIsetup() last asked
 * for it, "" before that and where it cannot be had. */
static char *sim_cwd = "";

/* For OSDIsetup(): the working directory is read, once in a setup of a
 * circuit. No evaluation asks the system for it. */
void osdi_simparams_cwd(void) {
#ifdef HAVE_GETCWD
  size_t size = 256;
  char *buf = TMALLOC(char, size);

  while (!getcwd(buf, size)) {
    if (errno != ERANGE) {
      buf[0] = '\0';
      break;
    }
    size *= 2;
    buf = TREALLOC(char, buf, size);
  }
  sim_cwd = keep_text(buf);
  tfree(buf);
#endif
}

/* analysis_name and analysis_type of $simparam$str for the job that runs.
 * Every load asks, and the job is the one of the load before in all but
 * the first load of an analysis: the texts of the last job that asked are
 * remembered, and what is done for a job that has them is one comparison
 * of its name and one of its number. */
static void job_texts(const JOB *job, char **name, char **type) {
  static char *last_name;
  static char *last_type;
  static int last_jobtype;
  const char *job_name = job->JOBname ? job->JOBname : "";

  /* case-lint: neither - the name of a job against the text kept of one */
  if (!last_name || strcmp(last_name, job_name) != 0) {
    last_name = keep_text(job_name);
  }
  if (!last_type || job->JOBtype != last_jobtype) {
    const char *upper = spice_analysis_get_name(job->JOBtype);
    char lower[32];
    size_t i;

    for (i = 0; upper[i] && i < sizeof(lower) - 1; i++) {
      lower[i] = (char)tolower((unsigned char)upper[i]);
    }
    lower[i] = '\0';
    last_type = keep_text(lower);
    last_jobtype = job->JOBtype;
  }
  *name = last_name;
  *type = last_type;
}

/* values returned by $simparam and by $simparam$str, see osdidefs.h, which
 * also says what a setup (`in_job` false) is given */
OsdiSimParas get_simparams(const CKTcircuit *ckt,
                           const OsdiRegistryEntry *entry, bool in_job,
                           char **vals_str) {
  double simulatorVersion = strtod(PACKAGE_VERSION, NULL);
  double gdev = ckt->CKTgmin;
  double sourceScaleFactor = ckt->CKTsrcFact;
  double gmin = ((ckt->CKTgmin) > (ckt->CKTdiagGmin)) ? (ckt->CKTgmin)
                                                      : (ckt->CKTdiagGmin);
  /* iniLim is of an iteration: 1 in an evaluation of the mode
   * MODEINITJCT, which starts the iterations of a point from nothing,
   * and 0 in every other one. No iteration runs in a setup, and the mode
   * that the circuit has there is not the setup's own: it is what the
   * analysis before has left, which is MODEINITJCT behind a DC sweep, or
   * where a sweep stands. A setup is given 0. */
  double initializeLimiting =
      (in_job && (ckt->CKTmode & MODEINITJCT)) ? 1 : 0;

  double sim_param_vals_[NUM_SIM_PARAMS] = {
      // Verilog-A tnom is in degrees Celsius
      initializeLimiting, gmin, gdev, ckt->CKTnomTemp-CONSTCtoK, simulatorVersion, sourceScaleFactor, 
      ckt->CKTepsmin, ckt->CKTreltol, ckt->CKTvoltTol, ckt->CKTabstol };
  memcpy(&sim_param_vals, &sim_param_vals_, sizeof(double) * NUM_SIM_PARAMS);

  vals_str[OSDI_STR_ANALYSIS_NAME] = "";
  vals_str[OSDI_STR_ANALYSIS_TYPE] = "";
  if (in_job && ckt->CKTcurJob) {
    job_texts(ckt->CKTcurJob, &vals_str[OSDI_STR_ANALYSIS_NAME],
              &vals_str[OSDI_STR_ANALYSIS_TYPE]);
  }
  vals_str[OSDI_STR_CWD] = sim_cwd;
  vals_str[OSDI_STR_MODULE] = ((const OsdiDescriptor *)entry->descriptor)->name;
  vals_str[OSDI_STR_INSTANCE] = "";
  vals_str[OSDI_STR_PATH] = "";

  OsdiSimParas sim_params_ = {.names = sim_params,
                              .vals = (double *)&sim_param_vals,
                              .names_str = sim_params_str,
                              .vals_str = vals_str};
  return sim_params_;
}

/* One evaluation of one instance. OSDIload calls it in every iteration;
 * osdievent.c calls it once more on an accepted timepoint at which an event
 * occurs. The name of the instance is written into the list of strings of
 * `sim_info`, which therefore is the caller's own: no other thread has
 * that list.
 *
 * What the display tasks of the module say in this evaluation is held by
 * the instance, and what it holds of the evaluation before, which was of
 * no accepted point, is dropped first: see "When a display task prints"
 * in osdicallbacks.c. An instance that holds nothing has one test here. */
void osdi_eval(const OsdiDescriptor *descr, const GENinstance *gen_inst,
               void *inst, OsdiExtraInstData *extra_inst_data, void *model,
               OsdiSimInfo *sim_info, uint32_t num_trans) {

  OsdiNgspiceHandle handle = (OsdiNgspiceHandle){
      .kind = 3, .name = gen_inst->GENname, .holder = extra_inst_data};

  if (extra_inst_data->num_held) {
    osdi_display_drop(extra_inst_data);
  }

  osdi_simparams_inst(&sim_info->paras, gen_inst);

  /* The output of a transition() call site comes from the simulator: what
   * the waveform is at the time being solved. The model reads it only in a
   * step with a length; at an operating point it returns its input. */
  if (num_trans > 0 && sim_info->dt > 0.0 && extra_inst_data->trans) {
    for (uint32_t k = 0; k < num_trans; k++) {
      double *output =
          (double *)(((char *)inst) + descr->transitions[k].output_offset);
      *output =
          osdi_trans_value(&extra_inst_data->trans[k], sim_info->abstime);
    }
  }
  /* TODO initial conditions? */
  extra_inst_data->eval_flags = descr->eval(&handle, inst, model, sim_info);
}

/* `ref_off` is what osdi_react_ref() gives for the module: the references
 * of its stored quantities, or NULL. */
static void load(CKTcircuit *ckt, const GENinstance *gen_inst, void *model,
                 void *inst, OsdiExtraInstData *extra_inst_data, bool is_tran,
                 bool is_init_tran, const OsdiDescriptor *descr,
                 const uint32_t *ref_off) {

  NG_IGNORE(extra_inst_data);

  double dump;
  if (is_tran) {
    /* load dc matrix and capacitances (charge derivative multiplied with
     * CKTag[0]) */
    descr->load_jacobian_tran(inst, model, ckt->CKTag[0]);

    /* load static rhs and dynamic linearized rhs (SUM Vb * dIa/dVb)*/
    descr->load_spice_rhs_tran(inst, model, ckt->CKTrhs, ckt->CKTrhsOld,
                               ckt->CKTag[0]);

    uint32_t *node_mapping =
        (uint32_t *)(((char *)inst) + descr->node_mapping_offset);

    /* use numeric integration to obtain the remainer of the RHS*/
    int state = gen_inst->GENstate + (int)descr->num_states;
    for (uint32_t i = 0; i < descr->num_nodes; i++) {
      if (descr->nodes[i].react_residual_off != UINT32_MAX) {

        double residual_react =
            *((double *)(((char *)inst) + descr->nodes[i].react_residual_off));

        /* store charges in state vector*/
        ckt->CKTstate0[state] = residual_react;
        if (is_init_tran) {
          ckt->CKTstate1[state] = residual_react;
        }

        /* A node with a reference r: s = q - r is stored where q is. r is
         * the one that the eval() which gave this q wrote, so it is read
         * here, in every iteration (osdi.h, "When r changes"). */
        if (osdi_node_has_ref(ref_off, i)) {
          double ref = *((double *)(((char *)inst) + ref_off[i]));

          ckt->CKTstate0[state + OSDI_STATE_REF] = residual_react - ref;
          if (is_init_tran) {
            ckt->CKTstate1[state + OSDI_STATE_REF] = residual_react - ref;
          }
        }

        /* we only care about the numeric integration itself not ceq/geq
        because those are already calculated by load_jacobian_tran and
        load_spice_rhs_tran*/
        NIintegrate(ckt, &dump, &dump, 0, state);

        /* add the numeric derivative to the rhs */
        ckt->CKTrhs[node_mapping[i]] -= ckt->CKTstate0[state + 1];

        if (is_init_tran) {
          ckt->CKTstate1[state + 1] = ckt->CKTstate0[state + 1];
        }

        state += osdi_react_states(ref_off, i);
      }
    }
  } else {
    /* copy internal derivatives into global matrix */
    descr->load_jacobian_resist(inst, model);

    /* calculate spice RHS from internal currents and store into global RHS
     */
    descr->load_spice_rhs_dc(inst, model, ckt->CKTrhs, ckt->CKTrhsOld);
  }
}

/* The branches of 0 V that the loader made for one instance, see
 * make_ties() in osdisetup.c: 1 and -1 in the rows of the two nodes and in
 * the row of the branch, as a voltage source loads them, and nothing on
 * the right-hand side. The same in every matrix, the real part of a
 * complex one. A branch of the module has no entry here.
 *
 * A branch that a sweep of the temperature switches, see make_switches()
 * there, is loaded so while it is closed. While it is open it has 1 in
 * the row and the column of its current and nothing else: the current is
 * 0, and the two nodes have nothing of the branch in their equations. */
void osdi_load_ties(const OsdiExtraInstData *extra) {
  for (uint32_t k = 0; k < extra->num_ties; k++) {
    const OsdiTie *tie = &extra->ties[k];

    if (tie->sw && !tie->closed) {
      if (tie->ptr[4]) {
        *tie->ptr[4] += 1.0;
      }
      continue;
    }
    for (int e = 0; e < 4; e++) {
      if (tie->ptr[e]) {
        *tie->ptr[e] += (e & 1) ? -1.0 : 1.0;
      }
    }
  }
}

/* Whether the branches of 0 V of one instance that are the module's own
 * are such branches, asked behind the load of the instance. make_ties() in
 * osdisetup.c takes a node of the module for the current of a tie by what
 * the descriptor has, and the descriptor has the same for the current of
 * a source beside the tie. What the module loads tells the two apart. The
 * equation of a branch of 0 V, V(pos) - V(neg) = 0, does not have its
 * current in it: in the row and the column of that current the module
 * loads exactly 0. The equation of a source, current - f(V) = 0, has 1
 * there. That row and that column are the instance's alone, so the entry
 * holds what the instance wrote: one load where CKTload() has cleared the
 * matrix, and two where the sensitivity analysis loads the instance twice
 * into a matrix of its own, which are 0 and 0 for a tie. It is read
 * through the pointer that the module loads it through, which leads into
 * the matrix that is loaded, under KLU as well (OSDIbindCSC()). A current
 * without such an entry is not looked at, and no branch while the module
 * has taken its tie back, whose equation is rightly another one then:
 * setup_again() in osdisetup.c.
 *
 * False where an entry is not 0: the module's equation is no branch of
 * 0 V, the two nodes that the tie makes one have no wire between them,
 * and the caller ends the analysis. The error is printed once for a setup
 * of the circuit, for the instance that a load comes to first: an
 * operating point analysis goes on to its other methods behind a load
 * that failed, each of which loads the circuit again. */
static bool ties_hold(const OsdiDescriptor *descr, const GENinstance *gen_inst,
                      void *inst, OsdiExtraInstData *extra) {
  double **jacobian_ptr_resist =
      (double **)(((char *)inst) + descr->jacobian_ptr_resist_offset);

  for (uint32_t k = 0; k < extra->num_ties; k++) {
    OsdiTie *tie = &extra->ties[k];

    if (tie->self == UINT32_MAX || !tie->on ||
        *jacobian_ptr_resist[tie->self] == 0.0) {
      continue;
    }
    if (!tie->told) {
      uint32_t flow = descr->jacobian_entries[tie->self].nodes.node_1;

      fprintf(stderr,
              "Error: %s: module %s: the equation of the current %s is not "
              "that of a branch of 0 V.\n"
              "    The library says of this current what it says of the "
              "current of a tie, and\n"
              "    the simulator took it for the current of the tie between "
              "%s and %s.\n"
              "    That tie cannot be made from this library, and the "
              "analysis ends. Compile\n"
              "    the model with a compiler that does not put the current "
              "of a source at the\n"
              "    reference node.\n",
              gen_inst->GENname, descr->name, descr->nodes[flow].name,
              descr->nodes[tie->end[0]].name,
              tie->end[1] == UINT32_MAX ? "the reference node"
                                        : descr->nodes[tie->end[1]].name);
      tie->told = true;
    }
    return false;
  }
  return true;
}

/* The analysis that the job which runs is, as the flag eval() has for it:
 * ANALYSIS_DC for an operating point analysis and for a DC sweep,
 * ANALYSIS_AC, ANALYSIS_NOISE and ANALYSIS_TRAN for the analyses of these
 * names. 0 for a job that has no flag of the four, a pole-zero, a transfer
 * function or a sensitivity analysis for one, and where no job runs. */
static uint32_t job_analysis(const CKTcircuit *ckt) {
  if (!ckt->CKTcurJob) {
    return 0;
  }

  const char *name = spice_analysis_get_name(ckt->CKTcurJob->JOBtype);
  if (strcmp(name, "OP") == 0 || strcmp(name, "DC") == 0) {
    return ANALYSIS_DC;
  }
  if (strcmp(name, "AC") == 0) {
    return ANALYSIS_AC;
  }
  if (strcmp(name, "NOISE") == 0) {
    return ANALYSIS_NOISE;
  }
  if (strcmp(name, "TRAN") == 0) {
    return ANALYSIS_TRAN;
  }
  return 0;
}

/* What eval() is told about a solve: the time, the step, the solution of
 * the last iteration and the flags. All of it follows from the mode of the
 * solve, but for one thing: which analysis a module that waits for
 * INITIAL_STEP is told beside that flag, see below. `mode` is CKTmode for
 * the solve that is running. `vals_str` is the caller's, for the strings
 * of $simparam$str: see get_simparams(). */
OsdiSimInfo osdi_sim_info(const CKTcircuit *ckt, const OsdiRegistryEntry *entry,
                          long mode, char **vals_str) {
  bool is_init_smsig = mode & MODEINITSMSIG;
  bool is_dc = mode & (MODEDCOP | MODEDCTRANCURVE);
  bool is_ac = mode & (MODEAC | MODEINITSMSIG);
  bool is_tran = mode & (MODETRAN);
  bool is_tran_op = mode & (MODETRANOP);
  bool is_init_tran = mode & MODEINITTRAN;
  bool is_init_junc = mode & MODEINITJCT;

  OsdiSimInfo sim_info = {
      .paras = get_simparams(ckt, entry, true, vals_str),
      .abstime = is_tran ? ckt->CKTtime : 0.0,
      .prev_solve = ckt->CKTrhsOld,
      .prev_state = ckt->CKTstates[0],
      .next_state = ckt->CKTstates[0],
      /* every module that is loaded has its events scheduled, see
       * osdi_events_unscheduled() */
      .flags = CALC_RESIST_JACOBIAN | SCHEDULES_EVENTS,
      /* The step from the last accepted timepoint to the one being solved.
       * Zero says "no time passes here": an operating point, a DC sweep,
       * the linearization for a small-signal analysis. */
      .dt = is_tran ? ckt->CKTdelta : 0.0,
  };

  sim_info.flags |= CALC_OP;

  if (is_dc) {
    sim_info.flags |= ANALYSIS_DC | ANALYSIS_STATIC;
  }

  if (!is_init_smsig) {
    sim_info.flags |= CALC_RESIST_RESIDUAL | ENABLE_LIM | CALC_RESIST_LIM_RHS;
  }

  if (is_tran) {
    sim_info.flags |= CALC_REACT_JACOBIAN | CALC_REACT_RESIDUAL |
                      CALC_REACT_LIM_RHS | ANALYSIS_TRAN;
  }

  if (is_tran_op) {
    sim_info.flags |= ANALYSIS_TRAN;
  }

  if (is_ac) {
    sim_info.flags |= CALC_REACT_JACOBIAN | ANALYSIS_AC;
  }

  if (is_init_tran) {
    sim_info.flags |= ANALYSIS_IC | ANALYSIS_STATIC;
  }

  if (is_init_junc) {
    sim_info.flags |= INIT_LIM;
  }

  if (mode & MODEACNOISE) {
    sim_info.flags |= ANALYSIS_NOISE;
  }
  sim_info.flags |= CALC_NOISE;

  /* @(initial_step) of a module that is not a compact model runs only when
   * it is told to, whether the module has hidden state or not (see
   * osdi_waits_initial_step()), which is while the first point of an
   * analysis is solved. Here that is every solve that is not a transient
   * step: the operating point of a transient, of an AC or a noise analysis,
   * and a point of a DC sweep. OSDIload() takes the flag away again for an
   * instance that has a point of the sweep behind it.
   *
   * A statement with a list of analyses, @(initial_step("ac")), runs if
   * the evaluation is told INITIAL_STEP and an analysis of the list. The
   * list names analyses as the user runs them (Verilog-AMS LRM, table of
   * initial_step and final_step): "ac" is an AC analysis, from its
   * operating point on, and it is not the operating point analysis, which
   * ends with a load in the mode of the small-signal linearization. The
   * mode of a load does not tell the two apart, and it has the operating
   * point of an AC or a noise analysis for a DC one. So with INITIAL_STEP
   * such a module is told the analysis of the job that runs, in place of
   * the one of the mode, if the job has a flag (job_analysis()).
   * analysis() of the module reads the same flags and goes with them: in
   * such a module "dc" is 0 and "ac" is 1 through the whole operating
   * point of an AC analysis. ANALYSIS_STATIC and ANALYSIS_IC stay with
   * the mode, and so does all that a compact model is told. */
  if (!is_tran && osdi_waits_initial_step(entry)) {
    uint32_t of_job = job_analysis(ckt);

    sim_info.flags |= INITIAL_STEP;
    if (of_job) {
      sim_info.flags &= ~(uint32_t)(ANALYSIS_DC | ANALYSIS_AC |
                                     ANALYSIS_NOISE | ANALYSIS_TRAN);
      sim_info.flags |= of_job;
    }
  }

  return sim_info;
}

/* What the last eval() of an instance returned, as far as it is for the
 * iteration that is being loaded. $stop in the statement of an event that
 * runs while a point is solved is not: the point is solved to its end, and
 * the analysis is suspended when it has written it (osdievent.c). */
static uint32_t load_flags(const OsdiExtraInstData *extra) {
  uint32_t flags = extra->eval_flags;
  if (extra->event_eval) {
    flags &= ~(uint32_t)EVAL_RET_FLAG_STOP;
  }
  return flags;
}

#ifdef USE_OMP
/* The instance behind `gen_inst` in the lists as they are now: the next
 * one of its model, or the first one of the next model that has any.
 * NULL behind the last instance. */
static GENinstance *next_in_lists(const GENinstance *gen_inst) {
  if (gen_inst->GENnextInstance) {
    return gen_inst->GENnextInstance;
  }
  for (GENmodel *gen_model = gen_inst->GENmodPtr->GENnextModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    if (gen_model->GENinstances) {
      return gen_model->GENinstances;
    }
  }
  return NULL;
}

/* The instance data that keeps the array of the instances of the lists,
 * which OSDIsetup() made, see OsdiExtraInstData. NULL if the first
 * instance keeps none: the lists have one instance, or fewer than the
 * variable osdi_threads_from asks for, or none at all.
 *
 * NULL also if the array is not that of the lists as they are now, and
 * the instances are then evaluated in a walk of the lists, which is right
 * for any lists. The sensitivity analysis cuts the lists down to one
 * instance, has that one set up and loaded, and joins them again
 * (cktsens.c, cktsgen.c). An instance that was set up alone keeps an
 * array of itself, where the variable says that one instance is enough
 * for the threads, and the first instance of the module still keeps it
 * when all are loaded again: a loop over that array would leave every
 * other instance with the values of an earlier evaluation. The array is
 * taken for that of the lists if its first two entries follow each other
 * in them and nothing follows its last one: that turns away an array of
 * fewer instances than the lists have, and one of more. */
static OsdiExtraInstData *load_insts(const OsdiRegistryEntry *entry,
                                     GENmodel *inModel) {
  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    if (gen_model->GENinstances) {
      OsdiExtraInstData *extra =
          osdi_extra_instance_data(entry, gen_model->GENinstances);
      GENinstance **insts = extra->load_insts;
      int num_insts = extra->num_load_insts;

      if (!insts) {
        return NULL;
      }
      if (next_in_lists(insts[num_insts - 1]) ||
          (num_insts > 1 && next_in_lists(insts[0]) != insts[1])) {
        return NULL;
      }
      return extra;
    }
  }
  return NULL;
}

/* The evaluation of one instance in OSDIload(). `sim_info` is what an
 * instance is told and `sim_info_swept` what one is told that has a point
 * of the DC sweep behind it, if `is_sweep`. */
static void load_eval(const OsdiRegistryEntry *entry, GENinstance *gen_inst,
                      OsdiSimInfo *sim_info, OsdiSimInfo *sim_info_swept,
                      bool is_sweep, uint32_t num_trans) {
  void *inst = osdi_instance_data(entry, gen_inst);
  OsdiExtraInstData *extra_inst_data =
      osdi_extra_instance_data(entry, gen_inst);
  OsdiSimInfo *info =
      (is_sweep && extra_inst_data->swept) ? sim_info_swept : sim_info;

  osdi_eval(entry->descriptor, gen_inst, inst, extra_inst_data,
            osdi_model_data_from_inst(gen_inst), info, num_trans);
}
#endif

extern int OSDIload(GENmodel *inModel, CKTcircuit *ckt) {
  GENmodel *gen_model;
  GENinstance *gen_inst;
  /* first instance that asked for limiting, for the non-convergence report */
  GENinstance *trouble_inst = NULL;

  bool is_init_smsig = ckt->CKTmode & MODEINITSMSIG;
  bool is_tran = ckt->CKTmode & (MODETRAN);
  bool is_init_tran = ckt->CKTmode & MODEINITTRAN;

  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;
  char *sim_str[OSDI_NUM_STR];
  OsdiSimInfo sim_info = osdi_sim_info(ckt, entry, ckt->CKTmode, sim_str);
  uint32_t eval_flags = 0;
  /* no instance has had a tie that cannot be made, see ties_hold() */
  bool ties_ok = true;
  /* an instance is off its setup, see osdi_off_setup() in osdisetup.c */
  bool off_setup = false;
  uint32_t num_trans = osdi_num_transitions(entry);
  const uint32_t *ref_off = osdi_react_ref(entry);

  /* In a DC sweep @(initial_step) is for the first point (Verilog-AMS LRM,
   * table of initial_step and final_step). An instance that has had a point
   * of the sweep accepted, see OSDIsweepAccept(), is past it. */
  bool is_sweep = (ckt->CKTmode & MODEDCTRANCURVE) != 0;
  OsdiSimInfo sim_info_swept = sim_info;
  sim_info_swept.flags &= ~(uint32_t)INITIAL_STEP;

  /* A $fclose that the point before has accepted is carried out ahead of
   * the first evaluation behind that point (osdicallbacks.c). */
  osdi_file_closes();

#ifdef USE_OMP
  int ret = OK;
  OsdiExtraInstData *array = load_insts(entry, inModel);

  /* Every instance is evaluated into its own storage, and the matrix is
   * loaded behind that, by this thread and in the order of the lists.
   *
   * A module whose array of instances is given to the threads is divided
   * among them, one block of the array for each. Any other module is
   * evaluated by this thread alone, in a walk of the lists, and no team
   * is started for it: one that has no array, and one whose array is not
   * given to the threads, or not yet. The array is given to them by the
   * setup, where the variable osdi_threads_from said so. Where it is not
   * set, the walk is timed in the first OSDI_TIMED_LOADS loads behind the
   * setup, with two readings of the clock in each, and the last of these
   * loads gives the array to the threads if the smallest time that one
   * evaluation took in any of them is OSDI_THREADS_COST or more
   * (osdidefs.h has why). After that no clock is read.
   *
   * The loader allocates nothing in a load, but for the text of a job
   * whose name or type $simparam$str has not handed out before
   * (keep_text()) and for the list of an instance whose display tasks say
   * more in an evaluation than in any before it (osdi_log()), takes no
   * lock and keeps what it measured in the instance that keeps the
   * array. The OpenMP runtime does allocate: it
   * makes and frees its team in every parallel region, about 1576 bytes
   * per load as valgrind saw it with one thread.
   *
   * osdi_eval() writes the name of the instance into the list of strings
   * of what it is handed. So each thread hands on copies of its own, of
   * the list and of the two that point to it: with one list for all, a
   * thread would write a name while the module of another reads one. */
  if (array && array->load_threads) {
    GENinstance **insts = array->load_insts;
    int num_insts = array->num_load_insts;

#pragma omp parallel
    {
      char *own_str[OSDI_NUM_STR];
      OsdiSimInfo own_info = sim_info;
      OsdiSimInfo own_info_swept = sim_info_swept;
      int i;

      memcpy(own_str, sim_str, sizeof(own_str));
      own_info.paras.vals_str = own_str;
      own_info_swept.paras.vals_str = own_str;

#pragma omp for schedule(static)
      for (i = 0; i < num_insts; i++) {
        load_eval(entry, insts[i], &own_info, &own_info_swept, is_sweep,
                  num_trans);
      }
    }
  } else {
    bool timed = array && array->load_timed < OSDI_TIMED_LOADS;
    double start = timed ? omp_get_wtime() : 0.0;

    for (gen_model = inModel; gen_model; gen_model = gen_model->GENnextModel) {
      for (gen_inst = gen_model->GENinstances; gen_inst;
           gen_inst = gen_inst->GENnextInstance) {
        load_eval(entry, gen_inst, &sim_info, &sim_info_swept, is_sweep,
                  num_trans);
      }
    }
    if (timed) {
      double cost = (omp_get_wtime() - start) / array->num_load_insts;

      if (!array->load_timed || cost < array->load_cost) {
        array->load_cost = cost;
      }
      if (++array->load_timed == OSDI_TIMED_LOADS) {
        array->load_threads = array->load_cost >= OSDI_THREADS_COST;
      }
    }
  }

  /* init small signal analysis does not require loading values into
   * matrix/rhs*/
  if (is_init_smsig) {
    return ret;
  }

  for (gen_model = inModel; gen_model; gen_model = gen_model->GENnextModel) {
    void *model = osdi_model_data(gen_model);

    for (gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      OsdiExtraInstData *extra_inst_data =
          osdi_extra_instance_data(entry, gen_inst);
      load(ckt, gen_inst, model, inst, extra_inst_data, is_tran, is_init_tran,
           descr, ref_off);
      ties_ok = ties_ok && ties_hold(descr, gen_inst, inst, extra_inst_data);
      off_setup = off_setup || extra_inst_data->off_setup;
      osdi_load_ties(extra_inst_data);
      if (is_tran) {
        if (entry->experimental)
          absdelay_stamp_tran(ckt, gen_inst, inst, extra_inst_data, entry,
                            descr, is_init_tran);
      } else if (entry->experimental && descr->absdelay_count > 0) {
        absdelay_stamp_dc(inst, extra_inst_data, entry, descr);
      }
      if (!trouble_inst &&
          (extra_inst_data->eval_flags & EVAL_RET_FLAG_LIM)) {
        trouble_inst = gen_inst;
      }
      eval_flags |= load_flags(extra_inst_data);
    }
  }
#else
  for (gen_model = inModel; gen_model; gen_model = gen_model->GENnextModel) {
    void *model = osdi_model_data(gen_model);

    for (gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);

      OsdiExtraInstData *extra_inst_data =
          osdi_extra_instance_data(entry, gen_inst);
      OsdiSimInfo *info = (is_sweep && extra_inst_data->swept)
                              ? &sim_info_swept
                              : &sim_info;
      osdi_eval(descr, gen_inst, inst, extra_inst_data, model, info,
                num_trans);

      /* init small signal analysis does not require loading values into
       * matrix/rhs*/
      if (!is_init_smsig) {
        load(ckt, gen_inst, model, inst, extra_inst_data, is_tran, is_init_tran,
             descr, ref_off);
        ties_ok = ties_ok && ties_hold(descr, gen_inst, inst, extra_inst_data);
        off_setup = off_setup || extra_inst_data->off_setup;
        osdi_load_ties(extra_inst_data);
        if (is_tran) {
          if (entry->experimental)
            absdelay_stamp_tran(ckt, gen_inst, inst, extra_inst_data, entry,
                                descr, is_init_tran);
        } else if (entry->experimental && descr->absdelay_count > 0) {
          absdelay_stamp_dc(inst, extra_inst_data, entry, descr);
        }
        if (!trouble_inst &&
            (extra_inst_data->eval_flags & EVAL_RET_FLAG_LIM)) {
          trouble_inst = gen_inst;
        }
        eval_flags |= load_flags(extra_inst_data);
      }
    }
  }
#endif

  /* call to $fatal in Verilog-A abort simulation!*/
  if (eval_flags & EVAL_RET_FLAG_FATAL) {
    return E_VAFATAL;
  }

  /* a tie that cannot be made from the library, which ties_hold() named */
  if (!ties_ok) {
    return E_UNSUPP;
  }

  /* A module that joins two of its nodes otherwise than the circuit was
   * set up for, which no analysis has announced: the values of this load
   * are those of another circuit. A sweep of the temperature has asked
   * ahead and does not come here, see OSDItempSweep(), and neither does a
   * transient with a schedule of the temperature, see OSDItempAhead(). An
   * analysis that is resumed is stopped ahead of its first load, see
   * OSDIresume(), and a transient behind each change of its temperature,
   * see OSDIoffSetup(). */
  if (off_setup && osdi_off_setup(inModel)) {
    return E_UNSUPP;
  }

  if (eval_flags & EVAL_RET_FLAG_LIM) {
    ckt->CKTnoncon++;
    /* gen_inst is NULL here, both loops have run to the end */
    ckt->CKTtroubleElt = trouble_inst;
  }

  if (eval_flags & EVAL_RET_FLAG_STOP) {
    return E_PAUSE;
  }

  return OK;
}

/* Does node `node` of the module have an unknown of its own in the circuit,
 * the one that OSDIsetup() made for it? Not if it was collapsed: into
 * ground, where nothing is solved, or into a node before it (the smaller
 * index stands for both), which can be a terminal. */
static bool has_own_unknown(const uint32_t *node_mapping, uint32_t node) {
  if (node_mapping[node] == 0) {
    return false;
  }
  for (uint32_t i = 0; i < node; i++) {
    if (node_mapping[i] == node_mapping[node]) {
      return false;
    }
  }
  return true;
}

/* The convergence test of the unknowns that have a reference (osdi.h,
 * "Reference of a stored quantity").
 *
 * NIconvTest() accepts an unknown x that has moved by no more than
 * reltol * MAX(|old|, |new|) plus its absolute tolerance. For the unknown
 * of an idt() with a reset, or of an idtmod(), only x - r is meaningful as
 * a size: where x has grown to thousands of times the result of the call,
 * that tolerance is larger than the result, and an iteration is accepted
 * that has not solved its equation. Such a node is tested once more here,
 * with |old - r| and |new - r| in the place of |old| and |new| and the
 * absolute tolerance of NIconvTest() for a node of its kind, which
 * OSDIsetup() made a voltage or a current by is_flow.
 *
 * This only adds to the node test: NIconvTest() calls it, through
 * CKTconvTest(), when every node has passed, and all it can say is "not
 * converged", the way the other devices do.
 *
 * Which nodes. Those with a reactive residual and an entry that are not
 * terminals: the unknown of a terminal is shared with other devices, and
 * its entry is for the stored quantity only. That holds for an unknown
 * that was collapsed into a terminal as well. A module without
 * MODULEFLAG_REACT_REF is not looked at.
 *
 * Which iterations. Those of a transient step, MODETRAN, and no other.
 * eval() writes r when it is asked for the reactive residual, which is
 * what osdi_sim_info() asks of it in exactly that mode. In an operating
 * point or a DC sweep the double holds what the last transient step, or
 * the setup, left in it. In a transient step OSDIload() has evaluated the
 * instance at CKTrhsOld before the matrix was solved for CKTrhs, so r is
 * that of the iterate `old`, of this iteration: |old - r| is the result of
 * the call as eval() has just returned it.
 *
 * The floor. new - old is the difference of two numbers of the size of x,
 * whatever |x - r| is. Where reltol * |x - r| plus the absolute tolerance
 * is below the distance between two doubles at x, an iterate would have to
 * repeat bit for bit, and it need not: the solution of a linear equation
 * can come out a few doubles beside the iterate it was computed from, time
 * after time. NIiter() then runs out of iterations, the timepoint is
 * rejected, and at the smaller steps that follow the increments of x are
 * below its rounding, so that the integral stands still:
 * tests/osdi/idtref-conv-floor.cmd. The relative part of the tolerance is
 * therefore not let below KAPPA_CONV * MAX(|old|, |new|). The truncation
 * error has a floor under its tolerance for the same reason, KAPPA, and
 * that constant is 100 times this one. It is too large here: where the
 * floor is above reltol * |x - r| this test asks less than reltol does,
 * and with KAPPA an equation that is not linear is left unsolved where the
 * unknown is 1e10 times its result (run 3 of that test; osdidefs.h has
 * both constants and what they were measured with). Where KAPPA_CONV |x|
 * is below the absolute tolerance, |x| up to 1e8 with the default vntol,
 * the floor adds less than that tolerance to it.
 *
 * An r that is the stored quantity itself (the entry is the offset of the
 * reactive residual: idt(expr, 0, 1), whose result is always 0) is the
 * unknown as eval() read it, `old`. The relative part is then
 * reltol * |new - old|, or the floor: the unknown has to stand still to
 * the absolute tolerance, as a result that is 0 has to, or to its rounding
 * where that is more. */
extern int OSDIconvTest(GENmodel *inModel, CKTcircuit *ckt) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;
  const uint32_t *ref_off = osdi_react_ref(entry);

  if (!ref_off || !(ckt->CKTmode & MODETRAN)) {
    return OK;
  }

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      uint32_t *node_mapping =
          (uint32_t *)(((char *)inst) + descr->node_mapping_offset);

      for (uint32_t i = descr->num_terminals; i < descr->num_nodes; i++) {
        if (descr->nodes[i].react_residual_off == UINT32_MAX ||
            !osdi_node_has_ref(ref_off, i) ||
            !has_own_unknown(node_mapping, i)) {
          continue;
        }

        double ref = *((double *)(((char *)inst) + ref_off[i]));
        double old = ckt->CKTrhsOld[node_mapping[i]];
        double new = ckt->CKTrhs[node_mapping[i]];
        double rel = ckt->CKTreltol * MAX(fabs(old - ref), fabs(new - ref));
        double xfloor = KAPPA_CONV * MAX(fabs(old), fabs(new));
        /* The floor is the first operand: MAX() gives its second one
         * unless the first is greater, so a relative part that is not a
         * number stays one, and the test says nothing then, as it did
         * without the floor. */
        double tol = MAX(xfloor, rel) +
                     (descr->nodes[i].is_flow ? ckt->CKTabstol
                                              : ckt->CKTvoltTol);

        if (fabs(new - old) > tol) {
          ckt->CKTnoncon++;
          ckt->CKTtroubleElt = gen_inst;
          return OK; /* no reason to continue - we've failed... */
        }
      }
    }
  }

  return OK;
}
