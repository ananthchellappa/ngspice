/*
 * This file is part of the OSDI component of NGSPICE.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

/*
 * The output of a transition() call site.
 *
 * A model that is compiled with hidden state leaves the waveform of
 * transition() to the simulator. Its accept() says when a change of the
 * input was posted: the time at which the output is to start moving, the
 * rise and the fall time, and the new value. Before every evaluation of a
 * transient step the simulator writes the value the output has at the time
 * that is being solved. This file holds that waveform for one call site, as
 * a ramp and a queue of changes that have not started yet.
 *
 * Everything here is a function of time alone. The value at a time is
 * worked out from the ramp and the queue as they stood at the last accepted
 * timepoint, so a step that is solved and then rejected leaves nothing to
 * undo, and a step that runs past the start of a queued change, because its
 * breakpoint was merged into a neighbour, still reads the right value.
 *
 * An interrupted transition follows the Verilog-AMS LRM, section 4.5.8: a
 * change that starts while the output is still moving goes on from the
 * value the output has, with the slope of a full transition to the new
 * target from an origin. The origin is that of the interrupted ramp if the
 * new one goes the same way, and its target if the new one turns back.
 */

#include "ngspice/iferrmsg.h"
#include "ngspice/memory.h"
#include "ngspice/ngspice.h"

#include "osdi.h"
#include "osdidefs.h"

#include <stdint.h>
#include <string.h>

/* The ramp time of a change whose rise or fall time is zero. The LRM leaves
 * that time to the simulator; a step in no time at all would be a jump
 * between two timepoints. 1 ps is what the other simulator that drives
 * these models uses (VACASK, tran_dflramp), so a model reads the same in
 * both. */
#define OSDI_TRANS_MIN_RAMP 1e-12

/* The value of the ramp alone, with nothing started from the queue. */
static double ramp_value(const OsdiTransState *st, double t) {
  if (t >= st->t1) {
    return st->v1;
  }
  if (t <= st->t0) {
    return st->v0;
  }
  return st->v0 + (st->v1 - st->v0) * (t - st->t0) / (st->t1 - st->t0);
}

/* Start the change `ev`: from its start on, the ramp of `st` leads to its
 * target. */
static void ramp_start(OsdiTransState *st, const OsdiTransEvent *ev) {
  double now = ramp_value(st, ev->start);
  double origin = now;

  /* Interrupted: the output is between the ends of a ramp. */
  if (ev->start > st->t0 && ev->start < st->t1 && st->v1 != st->v0) {
    bool rising = st->v1 > st->v0;
    bool turns_back = rising ? (ev->target < now) : (ev->target > now);
    origin = turns_back ? st->v1 : st->origin;
  }

  st->t0 = ev->start;
  st->t1 = ev->start;
  st->v0 = now;
  st->v1 = ev->target;
  st->origin = origin;

  if (ev->target == now) {
    return;
  }

  double full = (ev->target > now) ? ev->tr : ev->tf;
  if (full <= 0.0) {
    full = OSDI_TRANS_MIN_RAMP;
  }

  /* `full` is the time from the origin to the target. The origin lies
   * behind `now` as seen from the target, or on it, so the part that is
   * left takes a fraction of it between 0 and 1. */
  double span = ev->target - origin;
  double part = (span != 0.0) ? (ev->target - now) / span : 1.0;
  st->t1 = ev->start + full * part;
}

/* The output rests at `value` and nothing is waiting. */
void osdi_trans_reset(OsdiTransState *st, double t, double value) {
  st->t0 = t;
  st->t1 = t;
  st->v0 = value;
  st->v1 = value;
  st->origin = value;
  st->num = 0;
}

/* The output at time `t`, which is not before the last accepted timepoint.
 * Changes that are due by then are started on a copy. */
double osdi_trans_value(const OsdiTransState *st, double t) {
  OsdiTransState ramp = *st;
  for (uint32_t i = 0; i < st->num && st->queue[i].start <= t; i++) {
    ramp_start(&ramp, &st->queue[i]);
  }
  return ramp_value(&ramp, t);
}

/* Queue a change. It takes the place of every queued change that would
 * start with it or after it, so the queue stays in the order of the start
 * times; with a constant delay nothing is ever dropped. */
int osdi_trans_post(OsdiTransState *st, double start, double tr, double tf,
                    double target) {
  uint32_t n = 0;
  while (n < st->num && st->queue[n].start < start) {
    n++;
  }

  if (n == st->cap) {
    uint32_t cap = st->cap ? 2 * st->cap : 4;
    OsdiTransEvent *queue = TREALLOC(OsdiTransEvent, st->queue, cap);
    if (!queue) {
      return (E_NOMEM);
    }
    st->queue = queue;
    st->cap = cap;
  }

  st->queue[n] =
      (OsdiTransEvent){.start = start, .tr = tr, .tf = tf, .target = target};
  st->num = n + 1;
  return (OK);
}

/* The timepoint `t` was accepted: start every change that is due. */
void osdi_trans_advance(OsdiTransState *st, double t) {
  uint32_t n = 0;
  while (n < st->num && st->queue[n].start <= t) {
    ramp_start(st, &st->queue[n]);
    n++;
  }
  if (n > 0) {
    memmove(st->queue, st->queue + n, (st->num - n) * sizeof(OsdiTransEvent));
    st->num -= n;
  }
}

/* The corners of the waveform that are known now: the end of the ramp that
 * is running, the start of the first change that is waiting, and the end of
 * the ramp that change will start. The last one cannot wait until the
 * change has started: a timepoint may fall an ulp short of the start, and
 * the step after it would be free to run past a short ramp. Returns the
 * number of times written to `corner`. */
uint32_t osdi_trans_corners(const OsdiTransState *st, double corner[3]) {
  uint32_t n = 0;
  corner[n++] = st->t1;
  if (st->num > 0) {
    OsdiTransState ramp = *st;
    ramp_start(&ramp, &st->queue[0]);
    corner[n++] = st->queue[0].start;
    corner[n++] = ramp.t1;
  }
  return n;
}

void osdi_trans_free(OsdiTransState *st) {
  tfree(st->queue);
  st->num = 0;
  st->cap = 0;
}
