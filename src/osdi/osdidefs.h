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

typedef struct OsdiExtraInstData {
  double dt;
  double temp;
  bool temp_given;
  bool dt_given;
  uint32_t eval_flags;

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

} ALIGN(MAX_ALIGN) OsdiExtraInstData;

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

/* osdiaccept.c: the accept of one instance of a module with hidden state
 * between two evaluations of one timepoint */
extern int osdi_accept_instance(CKTcircuit *ckt, const OsdiRegistryEntry *entry,
                                GENinstance *gen_inst, void *model);

/* osdisetup.c */
extern int osdi_reset_hidden_state(GENmodel *inModel, CKTcircuit *ckt);

/* osdiload.c: what eval() is told in a solve of mode `mode`, and one
 * evaluation of one instance. */
extern OsdiSimInfo osdi_sim_info(const CKTcircuit *ckt,
                                 const OsdiRegistryEntry *entry, long mode);
extern void osdi_eval(const OsdiDescriptor *descr, const GENinstance *gen_inst,
                      void *inst, OsdiExtraInstData *extra_inst_data,
                      void *model, OsdiSimInfo *sim_info, uint32_t num_trans);
/* osdiload.c: the list of timepoints the absdelay history is indexed by */
extern void osdi_absdelay_ensure_timepoints(CKTcircuit *ckt);

typedef struct OsdiNgspiceHandle {
  uint32_t kind;
  char *name;
} OsdiNgspiceHandle;

/* values returned by $simparam*/
OsdiSimParas get_simparams(const CKTcircuit *ckt);

typedef void (*osdi_log_ptr)(void *handle, char *msg, uint32_t lvl);
void osdi_log(void *handle_, char *msg, uint32_t lvl);

typedef void (*osdi_log_ptr)(void *handle, char *msg, uint32_t lvl);

double osdi_pnjlim(bool init, bool *icheck, double vnew, double vold, double vt,
                   double vcrit);

double osdi_limvds(bool init, bool *icheck, double vnew, double vold);
double osdi_limitlog(bool init, bool *icheck, double vnew, double vold,
                     double LIM_TOL);
double osdi_fetlim(bool init, bool *icheck, double vnew, double vold,
                   double vto);
