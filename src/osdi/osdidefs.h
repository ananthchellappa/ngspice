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

#pragma once

#include "ngspice/cktdefs.h"
#include "ngspice/complex.h"
#include "ngspice/fteext.h"
#include "ngspice/gendefs.h"
#include "ngspice/ifsim.h"
#include "ngspice/ngspice.h"
#include "ngspice/noisedef.h"
#include "ngspice/typedefs.h"

#include "osdi.h"
#include "osdiext.h"

#include <stddef.h>
#include <stdint.h>
#ifndef _MSC_VER
#include <stdalign.h>
#endif

#ifdef _MSC_VER
typedef struct {
    long long __max_align_ll ;
    long double __max_align_ld;
    /* _Float128 is defined as a basic type, so max_align_t must be
       sufficiently aligned for it.  This code must work in C++, so we
       use __float128 here; that is only available on some
       architectures, but only on i386 is extra alignment needed for
       __float128.  */
#ifdef __i386__
    __float128 __max_align_f128 __attribute__((__aligned__(__alignof(__float128))));
#endif
} max_align_t;
#endif

#ifdef _MSC_VER
#define MAX_ALIGN 8
#define alignof sizeof
#else
#define MAX_ALIGN alignof(max_align_t)
#endif


#ifndef _MSC_VER
#define ALIGN(pow) __attribute__((aligned(pow)))
#else
#define ALIGN(pow) __declspec(align(pow))
#endif

/* Per-absdelay slot descriptor read from the .osdi binary at load time. */
typedef struct OsdiAbsDelayInfo {
    uint32_t y_node;      /* OSDI node index for the synthetic input y_synth  */
    uint32_t z_node;      /* OSDI node index for the output node z             */
    uint32_t td_offset;   /* byte offset into OSDI instance data for td value  */
} OsdiAbsDelayInfo;

/* True if the descriptor of this entry is long enough to hold `field`.
 * A model built by an earlier OSDI 0.5 compiler stops before the fields
 * that were added later; what is read past its end belongs to the next
 * descriptor of the file, or to nothing. */
#define OSDI_DESCR_HAS(entry, field)                                           \
  ((entry)->experimental &&                                                    \
   (entry)->descriptor_size >=                                                 \
       offsetof(OsdiDescriptor, field) +                                       \
           sizeof(((const OsdiDescriptor *)0)->field))

/* One change of a transition() input that has been posted and has not
 * started yet. */
typedef struct OsdiTransEvent {
  double start;  /* time at which the output starts to move */
  double tr, tf; /* rise and fall time asked for when it was posted */
  double target; /* value the output moves to */
} OsdiTransEvent;

/* The output of one transition() call site: the ramp that is running or
 * was run last, and the changes waiting behind it, earliest first. */
typedef struct OsdiTransState {
  double t0, t1; /* the ramp runs from t0 to t1 ... */
  double v0, v1; /* ... from v0 to v1, and the output stays at v1 after */
  double origin; /* level the slope of the running ramp was taken from */
  OsdiTransEvent *queue;
  uint32_t num, cap;
} OsdiTransState;

extern void osdi_trans_reset(OsdiTransState *st, double t, double value);
extern double osdi_trans_value(const OsdiTransState *st, double t);
extern int osdi_trans_post(OsdiTransState *st, double start, double tr,
                           double tf, double target);
extern void osdi_trans_advance(OsdiTransState *st, double t);
extern uint32_t osdi_trans_corners(const OsdiTransState *st, double corner[3]);
extern void osdi_trans_free(OsdiTransState *st);

/* What is kept for one event of one instance, a monitored or a named one,
 * see osdievent.c. */
typedef struct OsdiEventState OsdiEventState;

/* A branch of 0 V between two nodes of the circuit that carries out a tie
 * of the instance, as a voltage source of 0 V is one: see make_ties() in
 * osdisetup.c. It is the loader's, with an unknown and entries of its own,
 * or the module's, which has both among its nodes and is in this list so
 * that no second branch is made between the two nodes, and so that a load
 * can see whether the module's equation is that of such a branch:
 * ties_hold() in osdiload.c.
 *
 * A third kind is a branch of the loader for a pair that a sweep of the
 * temperature switches (`sw`): the module joins the two nodes at some
 * points of the sweep and not at others. Both nodes are nodes of the
 * circuit throughout, and the branch is a branch of 0 V while the module
 * joins them and carries no current while it does not, see
 * make_switches() and close_switches() in osdisetup.c. */
#define OSDI_TIE_ENTRIES 5
typedef struct OsdiTie {
  int pos, neg; /* the nodes of the circuit, 0 for the reference node; the
                 * current of the branch flows from pos to neg */
  int branch;   /* the unknown that the current is, 0 for a branch of the
                 * module */
  /* The entries (pos, branch), (neg, branch), (branch, pos) and
   * (branch, neg), which are loaded with 1, -1, 1 and -1: NULL where pos or
   * neg is the reference node, and all four for a branch of the module.
   * The fifth is (branch, branch), of a branch that a sweep switches
   * alone: it is loaded with 1 while the branch is open, which is the
   * equation "the current is 0", and the other four are not loaded then.
   * ptr is what the loads write through; csc and cx are for KLU, as
   * delay_jac_y_csc and delay_jac_y_cx below. */
  double *ptr[OSDI_TIE_ENTRIES];
  double *csc[OSDI_TIE_ENTRIES];
  double *cx[OSDI_TIE_ENTRIES];
  /* A branch of the module: the entry of the module's Jacobian in the row
   * and the column of its current, by its index in the descriptor, the
   * pair of the descriptor that has that current at the reference node
   * while the tie is on, and the two terminals that are its ends, end[1]
   * UINT32_MAX for the reference node. self is UINT32_MAX for a branch of
   * the loader and for a current that has no such entry. on says that the
   * module has the tie on: it has when the circuit is set up, and can take
   * the tie back and have it again in that setup, see setup_again() in
   * osdisetup.c. A branch that the module has only behind the setup, at
   * another temperature, is listed from there on: take_own_branches()
   * there. told says that the error for an entry which is not 0 has been
   * printed. */
  uint32_t self;
  uint32_t pair;
  uint32_t end[2];
  bool on;
  bool told;
  /* A branch that a sweep of the temperature switches: pair is its pair
   * of the descriptor, on says that the module joins the two nodes at
   * this temperature, and closed that the branch is the one of 0 V that
   * joins them. A branch that is on stays open where the two nodes are
   * joined without it, since two branches of 0 V between two nodes are a
   * loop: close_switches() in osdisetup.c. */
  bool sw;
  bool closed;
  /* Another instance joins two nodes of the circuit through this branch
   * and has no branch of its own: its tie was found made when it was set
   * up, and this branch stands on the way between its two nodes. The
   * current of the branch is then not that of the tie of this instance
   * alone, and the two nodes stay joined where this instance takes its
   * tie away. lean_on() in osdisetup.c sets it, behind the last instance
   * of a module in its setup, and the sensitivity analysis reads it, of
   * a branch of the loader and of one of the module: note_apart() and
   * apart_nodes() there. */
  bool leant;
} OsdiTie;

/* One thing that an instance holds of its last evaluation until the point
 * of that evaluation is accepted, see "When a display task prints" and
 * "The files of a run" in osdicallbacks.c: the text of a display task,
 * the text of a file task with the descriptor that it is for, or what the
 * evaluation did with a file, which the texts behind it are held
 * against. */
enum {
  OSDI_HELD_DISPLAY, /* a text of $strobe, $display, $write, $monitor */
  OSDI_HELD_WRITE,   /* a text of $fstrobe, $fdisplay, $fwrite, $fmonitor */
  OSDI_HELD_CLOSE,   /* $fclose */
  OSDI_HELD_OPEN,    /* $fopen that gave a descriptor */
  OSDI_HELD_REOPEN   /* the same, of a file that a module had closed */
};

typedef struct OsdiHeld {
  char *text;    /* the module's, see free_text() there; NULL where the
                  * evaluation closed or opened */
  uint32_t fd;   /* the descriptor; 0 with the text of a display task */
  uint32_t what; /* OSDI_HELD_... */
  /* The text is that of a call of $monitor or $fmonitor which came
   * through osdi_monitor(), see "The lines of $monitor" in
   * osdicallbacks.c: the number of the task in the module, and the
   * loader's own copy of the bytes that the module handed over for the
   * values of its list, key_len of them and NULL for none. Whether the
   * text is shown is decided where the point is accepted. */
  bool monitor;
  uint32_t site;
  uint32_t key_len;
  void *key;
} OsdiHeld;

/* The bytes that one call of a task of $monitor or $fmonitor handed over
 * when its text was shown last. */
typedef struct OsdiMonKey {
  void *bytes;  /* len of them, the loader's; NULL where len is 0 */
  uint32_t len;
} OsdiMonKey;

/* What one task of $monitor or $fmonitor of an instance showed last, see
 * "The lines of $monitor" in osdicallbacks.c. A task that one evaluation
 * calls more than once, in a loop, has an entry of keys for each of its
 * calls, in their order. */
typedef struct OsdiMonSite {
  uint32_t site;    /* the number of the task in the module */
  OsdiMonKey *keys; /* by the number of the call in its evaluation */
  uint32_t num_keys;
  uint32_t cap_keys;
  /* while the list of an instance is gone through at an accept: the calls
   * of this task that the list has had so far */
  uint32_t seen;
} OsdiMonSite;

typedef struct OsdiExtraInstData {
  double dt;
  double temp;
  bool temp_given;
  bool dt_given;
  uint32_t eval_flags;

  /* OSDIsetup() has made the nodes of this instance, and OSDIunsetup() has
   * not deleted them since. A setup that finds it set is not the first one
   * of the instance: the circuit is set up and gets another matrix. */
  bool is_setup;

  /* Waveform history for absdelay — one row per slot, indexed by timepoint. */
  double **delay_hist;        /* [absdelay_count][capacity]  */
  uint32_t delay_hist_cap;    /* allocated timepoints in each row  */
  /* The index in CKTtimePoints of the point the history starts with, the
   * point at time 0 of the transient. It is 0 unless a transient of its
   * own has looked for the operating point first (optran.c): the
   * timepoints of that one come before it in the list. See osdiaccept.c. */
  int delay_first;

  /* absdelay() without maxdelay: the td of the point the history starts
   * with, one per slot. That is the delay of the slot for the rest of the
   * analysis, whatever td the module asks for later (Verilog-AMS LRM,
   * 4.5.7). A td that is ignored is reported once per instance and
   * analysis; delay_td_told says that it has been. See osdiaccept.c.     */
  double *delay_td;           /* [absdelay_count]  */
  bool delay_td_told;

  /* Pre-allocated KLU/sparse matrix pointers for the delay equation rows.
   * delay_jac_y[k] points to the (z_row, y_synth_col) entry,
   * delay_jac_z[k] points to the (z_row, z_col) entry.
   * These are the ACTIVE pointers used by the stamping code; under KLU they
   * are re-pointed between the real (CSC) and complex (CSC_Complex) arrays as
   * the analysis switches between DC/tran and AC.                */
  double **delay_jac_y;
  double **delay_jac_z;

  /* KLU only: saved real and complex CSC pointers for the delay rows, so the
   * active pointers above can be switched on each DC<->AC transition (mirrors
   * the regular Jacobian's inst_matrix_ptrs handling).  NULL under SPARSE,
   * where delay_jac_y/z already address an interleaved [real,imag] entry. */
  double **delay_jac_y_csc;
  double **delay_jac_z_csc;
  double **delay_jac_y_cx;
  double **delay_jac_z_cx;

  /* The branches of 0 V that carry out ties of this instance, from
   * OSDIsetup() to OSDIunsetup(). NULL if it has none. */
  OsdiTie *ties;
  uint32_t num_ties;

  /* What the module said of its pairs when the circuit was set up, one
   * flag for each pair of the descriptor, and the temperature that it was
   * told then: the nodes and the branches of the instance are made of
   * these, and setup_again() in osdisetup.c holds against them what the
   * module says when it is told again. They last as the ties do, and the
   * flags are NULL for a module without pairs.
   *
   * off_setup says that the module, as it was told last, joins a pair
   * otherwise than in the setup and that the circuit does not follow it:
   * off_pair is the first such pair, off_joins whether the module joins
   * its two nodes now, and off_temp the temperature that it was told. No
   * analysis goes on in such a circuit, see osdi_off_setup() in
   * osdisetup.c. off_told says that the error has been printed for the
   * module in this setup. */
  bool *setup_collapsed;
  double setup_temp;
  bool off_setup;
  uint32_t off_pair;
  bool off_joins;
  double off_temp;
  bool off_told;

  /* A parameter of the instance or of its model, or its temperature, has
   * been set and the module has not been told: OSDIparam() and
   * OSDImParam() set it, and each setup_instance that is no look ahead
   * clears it. OSDIresume() in osdisetup.c tells the module ahead of an
   * analysis that goes on. */
  bool par_set;

  /* The pairs that a sweep of the temperature switches for this instance,
   * one flag for each pair of the descriptor, or NULL: OSDItempSweep() in
   * osdisetup.c has found that the module joins the two nodes at some
   * temperatures of the sweep and not at others. sw_pending says that the
   * setup which makes their branches is still to come: that setup keeps
   * the flags, and the unsetup behind it frees them, so that they last
   * for one setup of the circuit, the one of the sweep. A schedule of the
   * temperature on a transient analysis is such a sweep: OSDItempAhead()
   * finds the pairs that it switches, and all of the above holds. */
  bool *sw_pairs;
  bool sw_pending;

  /* For the sensitivity analysis, which moves a parameter of the instance
   * and has the module told (setup_again() in osdisetup.c). sens_moved
   * says that the module, with the new value, does not join a pair that
   * it joined in the setup, and that a load of the instance does not
   * tell what that does: note_apart() there. The analysis then takes
   * the effect of the parameter from OSDIsensLoad() and not from a load
   * of the instance. sens_apart says which of these pairs do something, two
   * flags for each pair of the descriptor, NULL until there is one: the
   * first for a pair whose effect is worked out, and behind those of
   * all the pairs the second, for a pair whose effect is not. With one
   * of the second kind that has something between its two nets, the
   * parameter has 0 and the analysis says so. Both hold from the update
   * with the new value to the next update, which the analysis makes
   * with the value of the deck. */
  bool *sens_apart;
  bool sens_moved;

  /* For the noise analysis: the noise sources whose negative power has
   * been named in a warning, one flag for each noise source of the
   * descriptor, NULL until there is one. The first instance of a model
   * keeps the flags for all the instances of that model, so that a source
   * of a model is named once. They are those of one analysis: the next
   * one frees them when it starts. See negative_power() in osdinoise.c. */
  bool *noise_neg_told;

  /* transition(): one state per call site of the module, in the order of
   * descr->transitions. NULL if the module has none. */
  OsdiTransState *trans;

  /* Monitored events (@(cross()), @(above()), @(timer())) and named
   * events: one state per event of the module, in the order of
   * descr->events. NULL if the module has none. */
  OsdiEventState *events;

  /* A trigger of this instance is set while a point is solved: the
   * statement of an event runs in every eval(), and what it asks for with
   * $finish or $stop is for osdievent.c, not for the iteration. */
  bool event_eval;

  /* A point of the DC sweep that is running has been accepted for this
   * instance (osdiaccept.c): the point being solved is not the first one. */
  bool swept;

  /* The instances of the lists that OSDIsetup() was handed, those of all
   * the models in the order of the lists: what OSDIload() divides among
   * its threads. OSDIsetup() makes the array where the lists have two
   * instances or more, or as many as the variable osdi_threads_from says
   * where that is set to a number, and their first instance keeps it for
   * all of them. The pointer is NULL in an instance that keeps none.
   *
   * In the setup of the circuit the lists are those of the module, whole.
   * The sensitivity analysis has one instance at a time set up again, in
   * lists that it has cut down to that instance (cktsens.c, cktsgen.c):
   * the instance gives up an array that it kept and, where the variable
   * says that one instance is enough for the threads, keeps one of
   * itself. So an array is that of the lists of the setup that made it,
   * more than one instance of a module can keep one, and OSDIload() looks
   * whether the array it finds is that of the lists it is to load. */
  GENinstance **load_insts;
  int num_load_insts;

  /* In the instance that keeps an array: whether OSDIload() divides the
   * array among the threads, and what that rests on. Where the variable
   * said so, or the clock cannot measure, the setup that made the array
   * has set load_threads. Otherwise OSDIload() times the evaluations of
   * the array in its first OSDI_TIMED_LOADS loads behind that setup,
   * which it runs on the thread that called: load_timed counts them,
   * load_cost is the smallest time that one evaluation took in any of
   * them, in seconds, and the last of them sets load_threads, see
   * OSDI_THREADS_COST. The setup that makes an array starts the three
   * over. */
  int load_timed;
  double load_cost;
  bool load_threads;

  /* What the display tasks ($strobe, $display, $write, $monitor) said in
   * the last evaluation of this instance, in the order in which the
   * module handed the texts over. osdi_log() holds them here: they are
   * printed when the point that the evaluation was made for is accepted,
   * and dropped where the instance is evaluated again first, see "When a
   * display task prints" in osdicallbacks.c. What the file tasks said in
   * that evaluation is in the same list, between the texts of the
   * display tasks where the module made it, and so is each $fclose and
   * each $fopen of the evaluation, see "The files of a run" there. The
   * array is the loader's and stays, with room for cap_held entries, for
   * the evaluations that follow; a text is the module's, see free_text()
   * there. NULL and 0 in an instance whose module has handed over nothing
   * of the kind. */
  OsdiHeld *held;
  uint32_t num_held;
  uint32_t cap_held;

  /* What the tasks $monitor and $fmonitor of this instance showed last,
   * one entry for each task that an accepted point of the analysis has
   * reached, in the order in which they were reached first: what a call
   * of such a task is held against where its point is accepted, see "The
   * lines of $monitor" in osdicallbacks.c. mon_at is the entry that was
   * looked up last, where the next search begins. Forgotten where an
   * analysis starts and freed with what the instance holds; NULL and 0
   * in an instance without such a task. */
  OsdiMonSite *mon_sites;
  uint32_t num_mon_sites;
  uint32_t cap_mon_sites;
  uint32_t mon_at;

} ALIGN(MAX_ALIGN) OsdiExtraInstData;

/* Whether OSDIload() divides the evaluations of a module among the OpenMP
 * threads, where the variable osdi_threads_from is not set: it goes by
 * what an evaluation costs, which a descriptor does not say and the
 * loader therefore measures. In the first OSDI_TIMED_LOADS loads behind a
 * setup it evaluates the module on the thread that called, reads the
 * clock before and after, and keeps the smallest time per instance of
 * those loads. From the next load on the module is divided among the
 * threads if that time is OSDI_THREADS_COST seconds or more, and stays on
 * the thread that called, with no team started for it, if it is less.
 * That holds until the next setup, and no clock is read in between. A
 * module with one instance in the circuit is not timed: one instance
 * gains nothing from a team. Nor is any module where num_threads is 1:
 * there is no team to give it to.
 *
 * The clock is that of the OpenMP runtime, omp_get_wtime(). Where its
 * tick, omp_get_wtick(), is longer than OSDI_THREADS_COST it cannot tell
 * a cheap evaluation from an expensive one (the runtime of GCC for MinGW
 * counts in milliseconds). Nothing is timed there, and every module with
 * two instances or more is divided among the threads from its first load
 * on. The time that a reading of the clock takes is part of what is
 * measured, divided by the number of instances: a clock whose reading
 * took half a microsecond would have two cheap instances taken for
 * expensive ones.
 *
 * The smallest time is kept because a load that was interrupted, or ran
 * on cold caches, took longer and never shorter: a module with an
 * expensive evaluation is not taken for a cheap one, and a cheap one is
 * taken for an expensive one only if every timed load was disturbed. A
 * module whose cost is near OSDI_THREADS_COST can go one way in one run
 * and the other way in the next. Only the time of the run differs then:
 * its values are the same either way (tests/osdi/threads-results.cmd).
 *
 * Where the variable is set to a number, nothing is timed: a module with
 * that many instances or more in the circuit is divided among the threads
 * from its first load on, and no other module is. 1 gives every module to
 * the threads and a number below 1 none. OSDIsetup() reads the variable,
 * in every setup of the circuit, which is where num_threads is read.
 *
 * Where the two numbers come from: one machine, 2 threads, times of the
 * evaluation as the loader measures them; doc/codex/issues/0100 has the
 * tables.
 *
 * OSDI_THREADS_COST. The module of tests/osdi/costly.va, whose cost is a
 * parameter, was run at 10 to 600 instances on one thread and divided
 * among two. 10 instances ask for the most: at 0.17 us per evaluation two
 * threads took 1.2 times as long as one, at 0.22 to 0.30 us the same
 * within the spread of the runs, at 0.38 us 0.88 times. 0.25 us is the
 * first of these at which two threads were no slower, rounded. crossdet
 * of tests/osdi/cross.va, which is slower with threads up to 1200
 * instances, is measured at 0.02 to 0.04 us, 6 to 12 times below; EKV 2.6
 * at 0.57 to 0.60 us and PSP 103 at 1.4 to 1.5 us, 2.3 and 6 times above,
 * and both gain from 10 instances on. What decides is not the cost of an
 * evaluation alone: the module of 0.07 us gains from 150 instances on,
 * and with fewer than 10 instances one of 0.3 us loses.
 *
 * OSDI_TIMED_LOADS. The first two loads behind a setup run on code and
 * data that the processor has not seen: two instances of crossdet took
 * 0.11 to 0.15 and 0.06 to 0.10 us per evaluation in them and 0.03 us in
 * most of the loads behind them. The smallest time of the first 4 loads
 * was at most 1.4 times that of the first 24 in each of 27 runs, that of
 * the first 8 within 5 % of it in 23 of them and at most a third above
 * it in the others. 8 is twice 4, so that some loads may be disturbed.
 * A larger number keeps a module with an expensive evaluation on one
 * thread for longer, and an analysis with this many loads or fewer never
 * gives it to the threads. */
#define OSDI_TIMED_LOADS 8
#define OSDI_THREADS_COST 0.25e-6

typedef struct OsdiModelData {
  GENmodel gen;
  max_align_t data;
} OsdiModelData;

extern size_t osdi_instance_data_off(const OsdiRegistryEntry *entry);
extern void *osdi_instance_data(const OsdiRegistryEntry *entry,
                                GENinstance *inst);
extern double *osdi_noise_data(const OsdiRegistryEntry *entry,
                                GENinstance *inst);
#ifdef KLU
extern size_t osdi_instance_matrix_ptr_off(const OsdiRegistryEntry *entry);
extern double **osdi_instance_matrix_ptr(const OsdiRegistryEntry *entry,
                                         GENinstance *inst);
#endif
extern OsdiExtraInstData *
osdi_extra_instance_data(const OsdiRegistryEntry *entry, GENinstance *inst);
extern size_t osdi_model_data_off(void);
extern void *osdi_model_data(GENmodel *model);
extern void *osdi_model_data_from_inst(GENinstance *inst);
extern OsdiRegistryEntry *osdi_reg_entry_model(const GENmodel *model);
extern OsdiRegistryEntry *osdi_reg_entry_inst(const GENinstance *inst);

/* Does the module keep state from one accepted timepoint to the next, in a
 * descriptor that says how to rotate it? accept, transition_count,
 * transitions and discontinuity_offset were added to the descriptor
 * together, so the last of them stands for all four. A module compiled
 * without hidden state has an accept() too, and nothing for it to do. */
static inline bool osdi_has_hidden_state(const OsdiRegistryEntry *entry) {
  const OsdiDescriptor *descr = (const OsdiDescriptor *)entry->descriptor;
  return OSDI_DESCR_HAS(entry, discontinuity_offset) && descr->accept &&
         (descr->module_flags & MODULEFLAG_HIDDEN_STATE);
}

/* Number of transition() call sites the simulator has to drive. */
static inline uint32_t osdi_num_transitions(const OsdiRegistryEntry *entry) {
  const OsdiDescriptor *descr = (const OsdiDescriptor *)entry->descriptor;
  return osdi_has_hidden_state(entry) ? descr->transition_count : 0;
}

/* Number of events the simulator has to schedule, monitored and named
 * ones. A module from a compiler that did not have the table yet stops
 * before it. */
static inline uint32_t osdi_num_events(const OsdiRegistryEntry *entry) {
  const OsdiDescriptor *descr = (const OsdiDescriptor *)entry->descriptor;
  return OSDI_DESCR_HAS(entry, events) ? descr->event_count : 0;
}

/* Does the statement under a global event of the module, @(initial_step)
 * or @(final_step), wait until the simulator says INITIAL_STEP or
 * FINAL_STEP? `statement` is MODULEFLAG_INITIAL_STEP or
 * MODULEFLAG_FINAL_STEP, with which a module that has such a statement
 * says so. It waits unless it was compiled as a compact model
 * (MODULEFLAG_COMPACT), which runs the statement in every evaluation.
 * Hidden state has no part in this: a module compiled with -s waits also
 * if none of its variables keeps its value, and a compact model with
 * hidden state (the offset of an idt() with a reset) does not wait. The
 * three flags came with one version of the compiler: a module from an
 * earlier one has none of them and is never said to wait. */
static inline bool osdi_waits_global_event(const OsdiRegistryEntry *entry,
                                           uint32_t statement) {
  const OsdiDescriptor *descr = (const OsdiDescriptor *)entry->descriptor;
  return OSDI_DESCR_HAS(entry, module_flags) &&
         (descr->module_flags & statement) &&
         !(descr->module_flags & MODULEFLAG_COMPACT);
}

/* @(initial_step): the loader tells such a module INITIAL_STEP while the
 * first point of an analysis is solved, and with it the analysis of the
 * job that runs (osdi_sim_info()). */
static inline bool osdi_waits_initial_step(const OsdiRegistryEntry *entry) {
  return osdi_waits_global_event(entry, MODULEFLAG_INITIAL_STEP);
}

/* @(final_step): ngspice tells no evaluation FINAL_STEP, so the statement
 * of such a module never runs. */
static inline bool osdi_waits_final_step(const OsdiRegistryEntry *entry) {
  return osdi_waits_global_event(entry, MODULEFLAG_FINAL_STEP);
}

/* The references of the stored quantities of a module (osdi.h, "Reference
 * of a stored quantity"): one entry per node, the offset in the instance
 * data of a double r or UINT32_MAX. NULL if the module has none. The member is
 * the newest end of the descriptor, and it is read only if the module says
 * that it has it, MODULEFLAG_REACT_REF, in a descriptor that is long enough
 * to hold it. */
static inline const uint32_t *osdi_react_ref(const OsdiRegistryEntry *entry) {
  const OsdiDescriptor *descr = (const OsdiDescriptor *)entry->descriptor;
  if (!OSDI_DESCR_HAS(entry, react_ref_off) ||
      !(descr->module_flags & MODULEFLAG_REACT_REF)) {
    return NULL;
  }
  return descr->react_ref_off;
}

/* Does node `node` have a reference? `ref_off` is what osdi_react_ref()
 * gave. It is asked of a node with a reactive residual only: the entry of
 * a node that stores nothing is ignored. */
static inline bool osdi_node_has_ref(const uint32_t *ref_off, uint32_t node) {
  return ref_off && ref_off[node] != UINT32_MAX;
}

/* The states of an instance in CKTstates, from GENstate on: the num_states
 * states of the module itself, then those of every node with a reactive
 * residual, in the order of the nodes. Such a node has q, the residual, and
 * dq/dt, side by side as NIintegrate() and CKTterr() want them, and a node
 * with a reference has s = q - r behind the two, which the tolerance of its
 * truncation error is taken from (osditrunc.c). OSDIsetup() counts the
 * states with this, load() in osdiload.c and OSDItrunc() walk them with it.
 * A module without a reference has the states it had before there were
 * references, at the same places. */
#define OSDI_STATE_REF 2 /* s, counted from q */
static inline int osdi_react_states(const uint32_t *ref_off, uint32_t node) {
  return osdi_node_has_ref(ref_off, node) ? 3 : 2;
}

/* The rounding of a stored quantity q that has a reference r, as a part of
 * |q|: a difference of q below that part of |q| is taken to be rounding.
 * KAPPA is the part in the truncation error, KAPPA_CONV the one in the
 * convergence test.
 *
 * The tolerances of such a q are taken from q - r, which can be 0 while q
 * is large (osdi.h, "Reference of a stored quantity"). What is held
 * against them is still made of q: the differences of q from one timepoint
 * to the next in the truncation error (osdi_terr_ref() in osditrunc.c),
 * and, where q is the unknown itself, the difference of the unknown from
 * one iteration to the next in the convergence test (OSDIconvTest() in
 * osdiload.c). Both carry the rounding of q, of the order of 1e-16 |q|,
 * and a tolerance below that asks of q what a double cannot hold. So
 * each has a floor, KAPPA |q| and KAPPA_CONV |q|.
 *
 * How small KAPPA could be. The truncation error asks for the most, by the
 * arithmetic of CKTterr(): let every stored q be off by d |q| with
 * alternating sign, let the steps double from one timepoint to the next,
 * which is as fast as they grow, and ask for a step of at least twice the
 * one taken. That needs a floor of 4 d / trtol at order 1 and of
 * 10.16 d / trtol at order 2 of Gear's method. With trtol 1 and
 * d = 4 * 2.2e-16, which is assumed and not measured, that is 3.5e-15 and
 * 8.9e-15. 1e-12 is more than 100 times that. With 1e-13 in place of
 * 1e-12 a result that sits at 0 beside a q of 1e4 has the same timepoints,
 * and the periods in which it also leaves 0 have 6.5 % more at reltol
 * 1e-6.
 *
 * Why KAPPA_CONV is smaller. The convergence test asks for less: what it
 * holds against the tolerance is the rounding of one solve, with no ratio
 * of steps on it. Run 2 of tests/osdi/idtref-conv-floor.cmd, whose q is up
 * to 2.2e12, fails with 2.3e-16 in the place of KAPPA_CONV, which is about
 * the distance between two doubles at q, and passes with 1e-15. And it
 * loses more to a floor that is too large: where the floor is above
 * reltol |q - r| that test asks less of an iteration than reltol does, and
 * an equation that is not linear is left unsolved. With 1e-12 in the place
 * of KAPPA_CONV a follower with a cubic equation whose q is 1e10 beside a
 * result of 1 to 2 has 3.7 times the rms error that it has with a small
 * q, and with 1e-14 it has 1.06 times, as without a floor (run 3 of that
 * test). 1e-14 is 45 to 90 times the distance between two doubles at q.
 *
 * What they cost: where |q - r| < KAPPA / reltol |q|, and KAPPA_CONV /
 * reltol |q| in the convergence test, the tolerance is the floor, that is,
 * it is taken from q again. With reltol 1e-6 that is a result below 1e-6
 * of q in the truncation error and below 1e-8 of q in the convergence
 * test. */
#define KAPPA 1e-12
#define KAPPA_CONV 1e-14

/* src/spicelib/analysis/analysis.c: the name of the analysis that a job
 * is, by its JOBtype: "OP", "DC", "TRAN", "AC", "NOISE", "PZ", ... */
extern char *spice_analysis_get_name(int index);

/* osdievent.c */
extern const char *osdi_events_unscheduled(const OsdiRegistryEntry *entry);
extern int osdi_events_setup(const OsdiRegistryEntry *entry,
                             GENinstance *gen_inst);
extern void osdi_events_free(OsdiExtraInstData *extra);
extern void osdi_events_trunc(CKTcircuit *ckt, GENmodel *inModel,
                              double *timestep);
extern int osdi_events_accept(CKTcircuit *ckt, GENmodel *inModel);
extern void osdi_events_begin(GENmodel *inModel, bool first);
extern void osdi_events_sweep_accept(GENmodel *inModel);
extern void osdi_events_requests(CKTcircuit *ckt, long mode);

/* osdiaccept.c: ahead of an analog pass of EVTop() behind the first. The
 * instances of the modules with events have again what they kept where
 * EVTop() began, if a pass before has had timepoints accepted (the
 * transient that looks for an operating point). */
extern void osdi_evtop_state_restore(const CKTcircuit *ckt);

/* osdiaccept.c: the accept of one instance of a module with hidden state
 * between two evaluations of one timepoint */
extern int osdi_accept_instance(CKTcircuit *ckt, const OsdiRegistryEntry *entry,
                                GENinstance *gen_inst, void *model);

/* osdisetup.c */
extern int osdi_reset_hidden_state(GENmodel *inModel, CKTcircuit *ckt);
extern bool osdi_off_setup(GENmodel *inModel);

/* osdiload.c: what eval() is told in a solve of mode `mode`, and one
 * evaluation of one instance. `vals_str` is the caller's, see
 * get_simparams(). */
extern OsdiSimInfo osdi_sim_info(const CKTcircuit *ckt,
                                 const OsdiRegistryEntry *entry, long mode,
                                 char **vals_str);
extern void osdi_eval(const OsdiDescriptor *descr, const GENinstance *gen_inst,
                      void *inst, OsdiExtraInstData *extra_inst_data,
                      void *model, OsdiSimInfo *sim_info, uint32_t num_trans);
/* osdiload.c: the list of timepoints the absdelay history is indexed by */
extern void osdi_absdelay_ensure_timepoints(CKTcircuit *ckt);
extern void osdi_load_ties(const OsdiExtraInstData *extra);

/* One text that a set-up keeps back, see `keeps` of OsdiNgspiceHandle. */
typedef struct OsdiSaid {
  char *text;   /* as osdi_log() was handed it */
  char *name;   /* of the model or the instance that said it: the name of
                 * the handle that it came through */
  uint32_t lvl; /* its level, with LOG_FMT_ERR where the text is the format
                 * string of the module and no block to free */
} OsdiSaid;

/* What the models and the instances of one module have said in the calls
 * of one set-up, in the order in which it came. */
typedef struct OsdiSaidList {
  OsdiSaid *said;
  uint32_t num;
  uint32_t cap;
} OsdiSaidList;

typedef struct OsdiNgspiceHandle {
  uint32_t kind;
  char *name;
  /* What the module prints through this handle is dropped: the call is
   * one that the user did not ask for, see OSDItempSweep() in
   * osdisetup.c. */
  bool quiet;
  /* The instance that is evaluated, in the handle of an evaluation: it
   * holds what its display tasks say until the point is accepted, see
   * osdi_log(). NULL in the handle of a set-up (setup_model,
   * setup_instance), where there is no iteration and every text is
   * printed when it comes, or kept: `keeps` below. */
  OsdiExtraInstData *holder;
  /* The handle of a call whose text a temperature update prints: one
   * with which OSDIsetup() sets a model or an instance up, which the
   * update behind that set-up calls again, and one that puts the hidden
   * state of an instance back, which the update ahead of it has told the
   * same. What the module says through this handle is kept back in this
   * list, behind what the calls before it have put there, and
   * osdi_setup_said() prints the list if the set-up ends with an error,
   * since no update follows then, and drops it if it does not: see "What
   * a set-up says once" in osdicallbacks.c. NULL in every other handle,
   * which keeps nothing back. The list is a variable of the function
   * that makes the calls, on the one thread that sets the circuit up. */
  OsdiSaidList *keeps;
} OsdiNgspiceHandle;

/* The strings that a module can ask for with $simparam$str, in the order
 * of the list it is handed (names_str and vals_str of OsdiSimParas). They
 * are the six that the Verilog-AMS LRM says shall be supported (2023,
 * 9.15, the table of the string parameters):
 *
 *   analysis_name  the name ngspice gave the job that runs: "Operating
 *                  Point", "AC Analysis", "Transient Analysis", ...
 *   analysis_type  the name ngspice has for the analysis that the job is,
 *                  in lower case: "op", "dc", "ac", "tran", "noise", "tf",
 *                  "sens", "pz", "disto", "pss", "sp", "stb", ... An
 *                  operating point analysis is "op" and a sweep is "dc".
 *   cwd            the working directory of the process, as it was when
 *                  a circuit was last set up
 *   module         the name of the module, from its descriptor
 *   instance       the name ngspice has for the instance, the one that
 *                  'show' prints
 *   path           the same: ngspice has no other name for an instance
 *
 * Both analysis strings go by the job and not by the mode of a load: the
 * operating point of a transient is of "tran". They are "" in setup_model
 * and setup_instance, where the defaults of parameters are computed,
 * whoever asked for the setup. No job runs in the setup that serves the
 * analyses of a run. One runs in a setup that an analysis makes for
 * itself, and in a temperature update behind 'altermod' CKTcurJob can be
 * the job of an analysis that is over, or one that is freed; a default
 * must not hang on which of these came last. instance and path are "" in
 * setup_model, which has no instance.
 *
 * Whose the strings are. A library that OpenVAF-Reloaded built before
 * its commit 5805e487 does not copy a string: its module keeps the
 * pointer it read from the list, in a variable or a parameter, and reads
 * through it in a later evaluation. A library of a later compiler copies
 * the text and needs it only during the call (osdi.h, at OsdiSimParas),
 * and the interface does not say which of the two a library is. So for
 * every library what stands behind a pointer that was handed out never
 * changes, and stays for as long as the circuit does. The name of the
 * module is the descriptor's, in an object file
 * that stays mapped. The name of the instance is the circuit's
 * (GENname), which goes when the circuit does. The other three are kept
 * once for each text in osdiload.c and never freed: the name of a job
 * goes with the job, when the next analysis is asked for.
 *
 * Whose the list is. A module does not keep the list. It is an array of
 * the caller of get_simparams(), who hands it to one model or instance
 * after the other and writes the name of each into it first
 * (osdi_simparams_inst()). No two threads may do that to one array:
 * OSDIload() gives each of its threads a copy. */
enum {
  OSDI_STR_ANALYSIS_NAME,
  OSDI_STR_ANALYSIS_TYPE,
  OSDI_STR_CWD,
  OSDI_STR_MODULE,
  OSDI_STR_INSTANCE,
  OSDI_STR_PATH,
  OSDI_NUM_STR
};

/* osdiload.c: the values returned by $simparam and by $simparam$str for a
 * module. `vals_str` has room for OSDI_NUM_STR pointers and becomes the
 * list of the strings, with "" for instance and path. `in_job` says that
 * an analysis runs and evaluates the module; it is false in a setup, which
 * is every call of setup_model and setup_instance (setup_module() and
 * setup_again() in osdisetup.c): where a circuit is set up, where the
 * module is told a temperature or a parameter behind that, and where a
 * module with hidden state is set up again at the start of an analysis
 * or of a DC sweep.
 *
 * What a setup is given. The two analysis strings are "", see above, and
 * iniLim is 0. iniLim is of an iteration: an evaluation is given 1 in the
 * mode MODEINITJCT, which starts the iterations of a point from nothing,
 * and 0 in every other mode. No iteration runs in a setup, and the mode
 * that the circuit has there is not the setup's own. The setup of an
 * analysis comes before the analysis sets its mode, so the mode is what
 * the analysis before has left: MODEINITJCT behind a DC sweep, another
 * one behind an operating point or a transient. A setup again inside a
 * sweep finds the mode of the point at which the sweep stands. A module
 * keeps what it reads in a setup, in the first value of a variable or in
 * an analog initial block, for the whole analysis, and that must not hang
 * on which analysis came last. The other numbers are read from the
 * circuit as it stands, in a setup as in an evaluation. */
OsdiSimParas get_simparams(const CKTcircuit *ckt,
                           const OsdiRegistryEntry *entry, bool in_job,
                           char **vals_str);

/* osdiload.c, for OSDIsetup(): the working directory is read. */
extern void osdi_simparams_cwd(void);

/* What is handed to a module next is for `gen_inst`, or for no instance
 * if that is NULL: instance and path of $simparam$str are its name. Two
 * stores into the list of the caller, see above. */
static inline void osdi_simparams_inst(OsdiSimParas *paras,
                                       const GENinstance *gen_inst) {
  char *name = gen_inst ? gen_inst->GENname : "";
  paras->vals_str[OSDI_STR_INSTANCE] = name;
  paras->vals_str[OSDI_STR_PATH] = name;
}

typedef void (*osdi_log_ptr)(void *handle, char *msg, uint32_t lvl);
void osdi_log(void *handle_, char *msg, uint32_t lvl);

/* osdicallbacks.c, for the list of what a set-up has kept back, see
 * "What a set-up says once" there: each text is printed as osdi_log()
 * prints one of its level, behind the name that it came with, with
 * `print`, or dropped. The list is empty afterwards. */
extern void osdi_setup_said(OsdiSaidList *list, bool print);

/* osdicallbacks.c: the simulator's half of $fopen, $fclose and the file
 * tasks ($fdisplay, $fwrite, $fstrobe, $fmonitor, $fdebug), see "The
 * files of a run" there. A library in which one of them can run has an
 * entry for each of the three beside osdi_log, and load_object_file()
 * fills it. */
typedef uint32_t (*osdi_fopen_ptr)(void *handle, const char *name,
                                   const char *type);
typedef void (*osdi_fclose_ptr)(void *handle, uint32_t descriptor);
typedef void (*osdi_fwrite_ptr)(void *handle, uint32_t descriptor, char *msg,
                                uint32_t lvl);
uint32_t osdi_fopen(void *handle_, const char *name, const char *type);
void osdi_fclose(void *handle_, uint32_t descriptor);
void osdi_fwrite(void *handle_, uint32_t descriptor, char *msg, uint32_t lvl);

/* osdicallbacks.c: the simulator's half of $monitor and $fmonitor, see
 * "The lines of $monitor" there. A library in which such a task can run
 * in an evaluation has one more entry beside osdi_log, and
 * load_object_file() fills it. osdi_monitor_forget() frees what one
 * instance remembers of what its tasks showed, and osdi_monitor_model()
 * does so for every instance of one module, in the order of its lists:
 * for OSDIanalysisStart(), an analysis starts. */
typedef void (*osdi_monitor_ptr)(void *handle, uint32_t file,
                                 uint32_t descriptor, char *msg, uint32_t site,
                                 const void *key, uint32_t key_len);
void osdi_monitor(void *handle_, uint32_t file, uint32_t descriptor, char *msg,
                  uint32_t site, const void *key, uint32_t key_len);
extern void osdi_monitor_forget(OsdiExtraInstData *extra);
extern void osdi_monitor_model(GENmodel *inModel);

/* osdicallbacks.c, the files of a run. osdi_file_closes() is for
 * OSDIload(): each $fclose that the point before has accepted is carried
 * out, ahead of the first evaluation behind that point.
 * osdi_file_forget() is for the registry: the device table is taken
 * down, and no name of a run is kept. osdi_file_gone() is for
 * OSDIdelete(): an instance goes with its circuit, and the names of a
 * run of that circuit go with it. */
extern void osdi_file_closes(void);
extern void osdi_file_forget(void);
extern void osdi_file_gone(const OsdiExtraInstData *extra);

/* osdicallbacks.c: the texts of the display tasks that an instance holds,
 * see "When a display task prints" there. Dropped ahead of an evaluation
 * and freed with the instance; printed, and the list emptied, when the
 * point that the instance was last evaluated for is accepted.
 * osdi_display_model() is for the instances of one module in the order
 * of its lists: `accepted` says whether their point is accepted or given
 * up. osdi_display_search() says that an operating point is being sought,
 * or that the search is over: an accept during the search is one of a
 * timepoint of optran, and drops. osdi_display_alternate() says that
 * EVTop() has begun to look for the operating point of a circuit with
 * event-driven instances, or has returned, and osdi_display_alternating()
 * whether it is at it: the end of a CKTop() is not the operating point
 * then. */
extern void osdi_display_drop(OsdiExtraInstData *extra);
extern void osdi_display_free(OsdiExtraInstData *extra);
extern void osdi_display_accept(const GENinstance *gen_inst,
                                OsdiExtraInstData *extra);
extern void osdi_display_model(GENmodel *inModel, bool accepted);
extern void osdi_display_search(bool on);
extern void osdi_display_alternate(bool on);
extern bool osdi_display_alternating(void);

typedef void (*osdi_log_ptr)(void *handle, char *msg, uint32_t lvl);

double osdi_pnjlim(bool init, bool *icheck, double vnew, double vold, double vt,
                   double vcrit);

double osdi_limvds(bool init, bool *icheck, double vnew, double vold);
double osdi_limitlog(bool init, bool *icheck, double vnew, double vold,
                     double LIM_TOL);
double osdi_fetlim(bool init, bool *icheck, double vnew, double vold,
                   double vto);
