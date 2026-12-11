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

#include "ngspice/cktdefs.h"
#include "osdidefs.h"

/* The floor under the tolerance of the truncation error of a stored
 * quantity q that has a reference r: KAPPA |q|. osdidefs.h has the
 * constant, what it means and why it is 1e-12.
 *
 * The tolerance of such a q is taken from s = q - r, which can be 0 while
 * q is large. The error that is held against it is still made of q: the
 * divided differences of q carry the rounding of q, of the order of
 * 1e-16 |q|, times factors that grow with the ratios of the steps. A
 * tolerance below that rejects timepoints at which nothing moves, so the
 * tolerance of q must not fall below a small multiple of the rounding of
 * q.
 *
 * Without the floor a transient ends in "Timestep too small" where a
 * result leaves 0, and a result that sits at 0 beside a large q gets
 * timepoints that nothing asks for: tests/osdi/idtref-lte-late.cmd and
 * idtref-lte-floor.cmd fail. */

/* CKTterr() of cktterr.c for a stored quantity that has a reference. qcap
 * is the state of q, with dq/dt and s = q - r behind it (osdidefs.h). It is
 * that function statement for statement but for chargetol. CKTterr() takes
 * it from the size of q,
 *   chargetol = reltol * MAX(|q0|, |q1|, chgtol) / delta
 * and here it is taken from the size of s and kept above the floor:
 *   chargetol = MAX(reltol * MAX(|s0|, |s1|, chgtol),
 *                   KAPPA * MAX(|q0|, |q1|)) / delta
 * The error is that of q, as there: q is what is integrated. This is a
 * copy, as MIFterr() of miftrunc.c is one, because CKTterr() is the
 * function of every other device, and of a node without a reference. */
static void osdi_terr_ref(int qcap, CKTcircuit *ckt, double *timeStep) {
  int ccap = qcap + 1;
  int scap = qcap + OSDI_STATE_REF;
  double volttol;
  double chargetol;
  double qfloor;
  double tol;
  double del;
  double diff[8];
  double deltmp[8];
  double factor = 0;
  int i;
  int j;
  static const double gearCoeff[] = {
      .5, .2222222222, .1363636364, .096, .07299270073, .05830903790};
  static const double trapCoeff[] = {.5, .08333333333};

  volttol = ckt->CKTabstol +
            ckt->CKTreltol * MAX(fabs(ckt->CKTstate0[ccap]),
                                 fabs(ckt->CKTstate1[ccap]));

  chargetol = MAX(fabs(ckt->CKTstate0[scap]), fabs(ckt->CKTstate1[scap]));
  chargetol = ckt->CKTreltol * MAX(chargetol, ckt->CKTchgtol);
  qfloor = KAPPA * MAX(fabs(ckt->CKTstate0[qcap]), fabs(ckt->CKTstate1[qcap]));
  chargetol = MAX(chargetol, qfloor) / ckt->CKTdelta;
  tol = MAX(volttol, chargetol);
  /* now divided differences */
  for (i = ckt->CKTorder + 1; i >= 0; i--) {
    diff[i] = ckt->CKTstates[i][qcap];
  }
  for (i = 0; i <= ckt->CKTorder; i++) {
    deltmp[i] = ckt->CKTdeltaOld[i];
  }
  j = ckt->CKTorder;
  for (;;) {
    for (i = 0; i <= j; i++) {
      diff[i] = (diff[i] - diff[i + 1]) / deltmp[i];
    }
    if (--j < 0)
      break;
    for (i = 0; i <= j; i++) {
      deltmp[i] = deltmp[i + 1] + ckt->CKTdeltaOld[i];
    }
  }
  switch (ckt->CKTintegrateMethod) {
  case GEAR:
    factor = gearCoeff[ckt->CKTorder - 1];
    break;

  case TRAPEZOIDAL:
    factor = trapCoeff[ckt->CKTorder - 1];
    break;
  }
  del = ckt->CKTtrtol * tol / MAX(ckt->CKTabstol, factor * fabs(diff[0]));
  if (ckt->CKTorder == 2) {
    del = sqrt(del);
  } else if (ckt->CKTorder == 3) {
    del = cbrt(del);
  } else if (ckt->CKTorder > 3) {
    del = exp(log(del) / ckt->CKTorder);
  }
  *timeStep = MIN(*timeStep, del);
  return;
}

int OSDItrunc(GENmodel *in_model, CKTcircuit *ckt, double *timestep) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(in_model);
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t offset = descr->bound_step_offset;
  bool has_boundstep = offset != UINT32_MAX;
  const uint32_t *ref_off = osdi_react_ref(entry);
  offset += entry->inst_offset;

  for (GENmodel *model = in_model; model; model = model->GENnextModel) {
    for (GENinstance *inst = model->GENinstances; inst;
         inst = inst->GENnextInstance) {

      if (has_boundstep) {
        double *del = (double *)(((char *)inst) + offset);
        if (*del < *timestep) {
          *timestep = *del;
        }
      }

      int state = inst->GENstate + (int)descr->num_states;
      for (uint32_t i = 0; i < descr->num_nodes; i++) {
        if (descr->nodes[i].react_residual_off != UINT32_MAX) {
          if (osdi_node_has_ref(ref_off, i)) {
            osdi_terr_ref(state, ckt, timestep);
          } else {
            CKTterr(state, ckt, timestep);
          }
          state += osdi_react_states(ref_off, i);
        }
      }
    }
  }

  /* a step that runs past the crossing of a cross() event is cut back */
  osdi_events_trunc(ckt, in_model, timestep);
  return 0;
}
