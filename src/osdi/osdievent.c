/*
 * This file is part of the OSDI component of NGSPICE.
 *
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/.
 */

/*
 * Events of an OSDI 0.5 module: the monitored events @(cross()), @(above())
 * and @(timer()), and named events.
 *
 * The compiled module says what an event watches and what it does. Every
 * eval() leaves the arguments of the event function in the instance data,
 * and runs the statement under the event control only while the trigger of
 * the event, an integer the simulator owns, is nonzero. When an event
 * occurs is decided here.
 *
 * An event occurs at an accepted timepoint, and its statement runs once.
 * OSDIaccept sets the triggers of the events that occur at the timepoint
 * that has just been accepted, evaluates the instance once more on the
 * solution of that timepoint, and clears them. A module with hidden state
 * then has what the statement assigned in the state its accept() makes
 * current, and a transition() of that state starts at the event. A
 * timepoint that is solved and discarded never sees a trigger, so there is
 * nothing to take back. What the statement assigned is in the solution from
 * the next timepoint on; if it changed what the instance contributes, that
 * timepoint is asked for one tolerance later.
 *
 * cross(). The Verilog-AMS LRM (5.10.3.1) wants the timepoint of the event
 * after the crossing and no more than time_tol after it, with the
 * expression no more than expr_tol from zero if that is given. The crossing
 * is looked for where a timepoint can still be turned down: in OSDItrunc,
 * which is called on every converged step but the first. A step in which
 * the expression went through zero and that ends too far behind the
 * crossing is retried with a length that ends just behind where the
 * crossing is estimated. The estimate is a line through two solved points,
 * and it is good only once those are close to the crossing, so this
 * repeats: a retried step that ends behind the crossing is the next
 * candidate, one that ends before it is an ordinary timepoint and the next
 * step starts from there. A candidate is let pass when it is known to be
 * inside the tolerances, see place_crossing(), and the tolerances are the
 * ones the module gave. A transient has a shortest step, though, and a
 * candidate at the end of a step near that length is let pass as well; if
 * that puts the event outside a tolerance, a warning names the instance
 * and the tolerance. No event is outside its tolerances in silence.
 *
 * A crossing is a change of sign, and zero is not a sign: see crossing().
 *
 * above(). In a transient it is cross() for a rising crossing. Unlike
 * cross() it also occurs where no time passes (LRM 5.10.3.2): in an
 * operating point if the expression is positive there, and at a point of a
 * DC sweep if it has crossed zero from below in the sweep. What its
 * statement assigns has to be part of the solution of that
 * point, so the point is solved twice. OSDIopEvents() is called when an
 * operating point or a point of a sweep has been solved; it sets the
 * triggers of the above() events that occur there, and the caller solves the
 * point again, with the statements running in every evaluation. That may
 * make another above() expression positive, whose event then occurs at the
 * same point, in one more round; an event occurs once at a point, so the
 * rounds end. The triggers stay set for every later evaluation of the point
 * (the linearization for a small-signal analysis is one) and are cleared
 * when the next point is begun: by OSDIopBegin(), by OSDIevtopPass() for
 * the next analog pass of a circuit with XSPICE event-driven instances,
 * by the accept of a point of a sweep (osdiaccept.c), or by the accept of
 * the first point of a transient.
 *
 * timer(). The times are known in advance. Each accepted timepoint asks for
 * a breakpoint at the next time the timer is due, and the event occurs at
 * the first accepted timepoint that is not before it. Where that is not
 * the time itself and the module gave a time_tol that it is outside of, a
 * warning says so.
 *
 * Named events (LRM 5.10.4): "event a;" declares one, "-> a;" in the
 * statement of an event triggers it, and "@(a)" waits for it. The module
 * has one entry in its table for each named event that a statement waits
 * for. Every eval() leaves there whether a statement that ran in it
 * triggered the event ("raised"), and the statements that wait run while
 * the trigger of the entry is nonzero, as for a monitored event. A named
 * event occurs at a point at which a statement that ran there raised it,
 * and once: a ring of events, or an event whose statement triggers it, ends
 * after as many evaluations as it has events.
 *
 * At an accepted timepoint a named event occurs behind the statement that
 * raised it, in an evaluation of its own. When the statements of the
 * monitored events have run, the named events they raised have exactly
 * their triggers set for one more evaluation, and so on for the ones that
 * evaluation raises. Each of these evaluations starts from what the one
 * before assigned: a module with hidden state is accepted between them
 * (osdi_accept_instance() in osdiaccept.c), which keeps the count that the
 * statement of a crossing incremented for the statement of the event it
 * triggered to read. That accept is a whole one, with the step that led to
 * the timepoint: it is the one that says which transition() has a new
 * input, and it says so once. The evaluation behind it starts from the
 * state of the timepoint itself, so it is told that the step is as good as
 * none, or slew() would move by the step a second time, see occur(). A
 * module without hidden state has nothing to keep, and its evaluations
 * simply follow each other. In either, a statement that waits for a named
 * event or for the monitored event whose statement raises it runs in both
 * evaluations.
 *
 * In an operating point and at a point of a DC sweep a named event is like
 * above(): OSDIopEvents() sets the triggers of the named events that the
 * last solve raised, in addition to those that are set, and the point is
 * solved again. Nothing is accepted between the rounds, so every statement
 * runs once in the solution that stands. @(initial_step) is what raises a
 * named event there, or the statement of an above(). A compact model
 * (MODULEFLAG_COMPACT) runs the statements under @(initial_step) in every
 * evaluation, so an event they trigger is raised after every one of them:
 * it occurs at every such point, once.
 *
 * absdelta() is not scheduled: osdi_events_unscheduled() names it, and the
 * registry does not load a module that uses it.
 *
 * $finish and $stop in the statement of an event are for the analysis: the
 * point of the event is its last one, or the one it is suspended at. See
 * take_requests().
 */

#include "ngspice/iferrmsg.h"
#include "ngspice/memory.h"
#include "ngspice/ngspice.h"
#include "ngspice/sperror.h"

#include "osdi.h"
#include "osdidefs.h"

#include <float.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

/* Positions of the arguments eval() stores, per kind. */
#define CROSS_EXPR 0
#define CROSS_DIR 1
#define CROSS_TIME_TOL 2
#define CROSS_EXPR_TOL 3
#define CROSS_ENABLE 4
#define CROSS_NUM_ARGS 5

#define ABOVE_EXPR 0
#define ABOVE_TIME_TOL 1
#define ABOVE_EXPR_TOL 2
#define ABOVE_ENABLE 3
#define ABOVE_NUM_ARGS 4

#define TIMER_START 0
#define TIMER_PERIOD 1
#define TIMER_TIME_TOL 2
#define TIMER_ENABLE 3
#define TIMER_NUM_ARGS 4

#define NAMED_RAISED 0
#define NAMED_NUM_ARGS 1

/* time_tol where the module names none: this fraction of the print step, or
 * of the step ceiling if that is smaller. The LRM leaves it to the
 * simulator. */
#define OSDI_EVENT_DEFAULT_TOL 1e-3

/* A step that is turned down when it is as short as the smallest step the
 * transient allows (CKTdelmin) ends the analysis with "timestep too small".
 * So a step no longer than this many times CKTdelmin is never turned down
 * for an event, and none shorter than a quarter of that is asked for. The
 * tolerance the simulator sets where the module names none is not smaller
 * either. A tolerance the module names may be: where a timepoint ends does
 * not hang on how long the step to it is. */
#define OSDI_EVENT_MIN_STEPS 16.0

/* A retried step is aimed this fraction of the tolerance behind the
 * estimated crossing: far enough to end behind the crossing if the
 * estimate is somewhat late, near enough to be inside the tolerance if it
 * is somewhat early. */
#define OSDI_EVENT_AIM 0.4

/* A candidate is inside the time tolerance if it is known to be no more
 * than this fraction of it behind the crossing. */
#define OSDI_EVENT_INSIDE 0.8

/* dctran.c discards a step if the length this file asks for is no more
 * than 0.9 of the one that was solved. Ask for less than that, or it
 * would be accepted with the crossing behind it. */
#define OSDI_EVENT_RETRY 0.85

/* After this many candidates for one crossing each retry also halves the
 * step, so that a crossing whose estimates do not close in is still found,
 * in a number of steps that is known. */
#define OSDI_EVENT_SECANT_TRIES 6

/* What is kept for one event of one instance from one timepoint to the
 * next. */
struct OsdiEventState {
  /* cross() and above() */
  int sign;        /* the sign the expression had when it was last not zero
                    * at an accepted point of this analysis: 1, -1, or 0
                    * for none yet */
  double before;   /* the expression at the last accepted timepoint ... */
  double t_before; /* ... and the time of that timepoint */
  double sure;     /* the candidate timepoint that was not turned down, or
                    * -1 ... */
  bool inside;     /* ... and whether it was found to lie inside the
                    * tolerances, or is only as near as a step can be */
  double near_t;   /* a solved timepoint behind the crossing that was turned
                    * down, the earliest of them, or -1 ... */
  double near_f;   /* ... and the expression there */
  uint32_t tries;  /* candidates turned down for the crossing in hand */
  bool told;       /* an event outside its tolerances has been reported
                    * in this analysis */

  /* above() and named events */
  bool occurred;   /* the event has occurred at the operating point, or the
                    * point of a DC sweep, that is being solved: its trigger
                    * is set. For a named event also: it has occurred at the
                    * timepoint that is being accepted */

  /* timer() */
  double due;      /* the next time the timer is due, HUGE_VAL if never */
};

static double *event_args(void *inst, const OsdiEvent *ev) {
  return (double *)(((char *)inst) + ev->args_offset);
}

static int32_t *event_trigger(void *inst, const OsdiEvent *ev) {
  return (int32_t *)(((char *)inst) + ev->trigger_offset);
}

static bool arg_given(const OsdiEvent *ev, uint32_t i) {
  return (ev->args_given & (1u << i)) != 0;
}

static void forget_crossing(OsdiEventState *st) {
  st->near_t = -1.0;
  st->near_f = 0.0;
  st->tries = 0;
}

/* The name of an event kind this file does not schedule, as the module
 * writes it, or NULL. */
static const char *unscheduled_kind(const OsdiEvent *ev) {
  switch (ev->kind) {
  case EVENT_CROSS:
    return ev->num_args >= CROSS_NUM_ARGS ? NULL : "cross() with arguments missing";
  case EVENT_TIMER:
    return ev->num_args >= TIMER_NUM_ARGS ? NULL : "timer() with arguments missing";
  case EVENT_ABOVE:
    return ev->num_args >= ABOVE_NUM_ARGS ? NULL : "above() with arguments missing";
  case EVENT_ABSDELTA:
    return "absdelta()";
  case EVENT_NAMED:
    return (ev->num_args >= NAMED_NUM_ARGS && arg_given(ev, NAMED_RAISED))
               ? NULL
               : "a named event that does not say when it is triggered";
  default:
    return "an event function of a kind that is not known here";
  }
}

/* The first event of the module that would never occur here, by the name
 * of its function, or NULL if all of them are scheduled. */
const char *osdi_events_unscheduled(const OsdiRegistryEntry *entry) {
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t num_events = osdi_num_events(entry);

  for (uint32_t k = 0; k < num_events; k++) {
    const char *kind = unscheduled_kind(&descr->events[k]);
    if (kind) {
      return kind;
    }
  }
  return NULL;
}

/* Start the events of one instance over: no trigger is set and nothing is
 * known. Called by OSDIsetup, which is before the first eval() of an
 * analysis. */
int osdi_events_setup(const OsdiRegistryEntry *entry, GENinstance *gen_inst) {
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t num_events = osdi_num_events(entry);
  if (num_events == 0) {
    return (OK);
  }

  void *inst = osdi_instance_data(entry, gen_inst);
  OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);

  tfree(extra->events);
  extra->event_eval = false;
  extra->events = TMALLOC(OsdiEventState, num_events);
  if (!extra->events) {
    return (E_NOMEM);
  }

  for (uint32_t k = 0; k < num_events; k++) {
    OsdiEventState *st = &extra->events[k];
    st->sign = 0;
    st->before = 0.0;
    st->t_before = 0.0;
    st->sure = -1.0;
    st->inside = false;
    st->told = false;
    st->occurred = false;
    st->due = HUGE_VAL;
    forget_crossing(st);
    *event_trigger(inst, &descr->events[k]) = 0;
  }
  return (OK);
}

void osdi_events_free(OsdiExtraInstData *extra) { tfree(extra->events); }

/* The time tolerance of an event: what the module gave, as it gave it, or
 * the simulator's own. */
static double time_tolerance(const CKTcircuit *ckt, bool given, double value) {
  if (given && value > 0.0) {
    return value;
  }

  double tol = OSDI_EVENT_DEFAULT_TOL * MIN(ckt->CKTstep, ckt->CKTmaxStep);
  tol = MAX(tol, OSDI_EVENT_MIN_STEPS * ckt->CKTdelmin);

  /* An analysis that names no step at all: no step can be asked to be
   * shorter than nothing, so any timepoint behind the crossing will do. */
  return tol > 0.0 ? tol : HUGE_VAL;
}

/* -----------------------------------------------------------------------
 * cross() and above()
 * ----------------------------------------------------------------------- */

/* What a cross() or an above() event watches, as the last eval() left it. */
typedef struct Watched {
  bool above;      /* above(), not cross() */
  double expr;     /* the expression */
  double dir;      /* cross(): the direction asked for, 0 for either */
  bool enabled;
  bool tol_given;  /* time_tol was given ... */
  double time_tol; /* ... and is this */
  double expr_tol; /* 0 if none was given */
} Watched;

static Watched watched(const OsdiEvent *ev, const double *args) {
  bool above = ev->kind == EVENT_ABOVE;
  uint32_t time_tol = above ? ABOVE_TIME_TOL : CROSS_TIME_TOL;
  uint32_t expr_tol = above ? ABOVE_EXPR_TOL : CROSS_EXPR_TOL;
  uint32_t enable = above ? ABOVE_ENABLE : CROSS_ENABLE;

  Watched w = {
      .above = above,
      .expr = args[above ? ABOVE_EXPR : CROSS_EXPR],
      .dir = (!above && arg_given(ev, CROSS_DIR)) ? args[CROSS_DIR] : 0.0,
      .enabled = !arg_given(ev, enable) || args[enable] != 0.0,
      .tol_given = arg_given(ev, time_tol),
      .time_tol = args[time_tol],
      .expr_tol = (arg_given(ev, expr_tol) && args[expr_tol] > 0.0)
                      ? args[expr_tol]
                      : 0.0,
  };
  return w;
}

static const char *watched_name(const Watched *w) {
  return w->above ? "above()" : "cross()";
}

static int sign_of(double x) { return x > 0.0 ? 1 : (x < 0.0 ? -1 : 0); }

/* Has the expression crossed zero at this point, in a direction the event
 * asks for? +1 for a rising crossing, -1 for a falling one, 0 for none.
 *
 * A crossing is a change of sign, and zero is not a sign. The expression
 * has crossed when it has the other sign than it had when it was last not
 * zero. Where it is exactly zero it has not crossed, whatever follows: an
 * expression that rises to zero and turns back has had no crossing, and one
 * that rises to zero and goes on has its crossing where it leaves. That
 * makes rising and falling crossings come in turn, which a module that
 * sets a state at one and resets it at the other relies on.
 *
 * An expression that has been zero since the analysis began has no sign
 * yet. The first one it takes counts as a crossing in that direction: a
 * level that starts on its threshold was neither above nor below it, and
 * whichever state its module began in, one of the two ways it can leave
 * has to change that state.
 *
 * above() is cross() for a rising crossing here. They differ where no time
 * passes, see OSDIopEvents(). */
static int crossing(const Watched *w, const OsdiEventState *st) {
  int sign = sign_of(w->expr);

  if (!w->enabled || sign == 0 || sign == st->sign) {
    return 0;
  }
  if (sign > 0) {
    return (w->above || w->dir >= 0.0) ? 1 : 0;
  }
  return (!w->above && w->dir <= 0.0) ? -1 : 0;
}

/* Look at a step that has converged and has not been accepted. If the
 * expression crossed zero in it and the end of the step is not known to be
 * inside the tolerances behind the crossing, lower *timestep so that the
 * step is solved again, shorter.
 *
 * Known, not estimated. One line from the timepoint before the crossing to
 * the one behind it has the mean slope of the whole step, and where the
 * expression bends that is not the slope at the crossing: a timepoint just
 * behind a crossing near the top of a sine looks a quarter of a tolerance
 * late by that line and is three tolerances late. Two things are taken as
 * knowledge. A step that is no longer than the tolerance: the crossing is
 * in it. And two solved points behind the crossing: the line through them
 * and the line from the timepoint before the crossing to the nearer of
 * them have the crossing between them, as long as the expression bends one
 * way only between the three points, so the later of the two answers is a
 * bound. */
static void place_crossing(const CKTcircuit *ckt, const Watched *w,
                           OsdiEventState *st, double *timestep) {
  int way = crossing(w, st);
  if (way == 0) {
    return;
  }

  double now = ckt->CKTtime;
  double h = ckt->CKTdelta;
  double floor_step = OSDI_EVENT_MIN_STEPS * ckt->CKTdelmin;
  double tol = time_tolerance(ckt, w->tol_given, w->time_tol);
  double expr_tol = w->expr_tol;

  /* How far the expression is from zero on either side: a at the last
   * accepted timepoint, c > 0 at the end of this step. a is 0 for an
   * expression that was on zero there, and then the crossing is taken to
   * be where the step starts: that is where it leaves zero if it leaves at
   * a timepoint, and what the next step is aimed behind if it does not. */
  double a = fabs(st->before);
  double c = fabs(w->expr);

  /* How far the end of this step is behind the crossing. A line from the
   * last accepted timepoint to the end of the step always gives one answer;
   * d is the best one there is, and what the next step is aimed by. bound
   * is the most it can be, or -1 where the points at hand give no bound. */
  double line = h * c / (a + c);
  double d = line;
  double bound = -1.0;

  if (st->near_t >= 0.0) {
    double r = way * st->near_f;
    double left = now - h;

    if (r < 0.0 || st->near_t <= left) {
      /* not a point behind the crossing of this step */
      forget_crossing(st);
    } else if (st->near_t < now) {
      /* A point closer to the crossing than the end of this step was solved
       * before: the crossing is between the last timepoint and that one. */
      d = now - (left + (st->near_t - left) * a / (a + r));
      if (c > r) {
        /* and the line through that point and this one */
        double secant = (now - st->near_t) * c / (c - r);
        if (secant <= h) {
          bound = MAX(d, secant);
        }
      }
    } else if (st->near_t > now && r > c) {
      /* Two points behind the crossing, this one the closer: the line
       * through them is the better one, as long as it points into this
       * step. */
      double secant = c * (st->near_t - now) / (r - c);
      if (secant >= 0.0 && secant < h) {
        d = secant;
        bound = MAX(secant, line);
      }
    }
  }

  bool in_time =
      h <= tol || (bound >= 0.0 && bound <= OSDI_EVENT_INSIDE * tol);
  bool in_expr = expr_tol == 0.0 || c <= expr_tol;

  if (in_time && in_expr) {
    st->sure = now;
    st->inside = true;
    return;
  }
  if (h <= floor_step) {
    /* As near as a step can be. The event occurs here, and
     * report_outside() says so if that is outside a tolerance. */
    st->sure = now;
    st->inside = false;
    return;
  }

  /* Aim behind the estimated crossing, by a part of whichever tolerance is
   * the narrower one there. */
  double ahead = OSDI_EVENT_AIM * tol;
  if (expr_tol > 0.0 && d > 0.0 && c > 0.0) {
    ahead = MIN(ahead, OSDI_EVENT_AIM * expr_tol * d / c);
  }

  double step = h - d + ahead;
  double longest =
      st->tries >= OSDI_EVENT_SECANT_TRIES ? 0.5 * h : OSDI_EVENT_RETRY * h;
  step = MIN(step, longest);
  step = MAX(step, 0.25 * floor_step);

  if (st->near_t < 0.0 || now < st->near_t) {
    st->near_t = now;
    st->near_f = w->expr;
  }
  st->tries++;

  if (step < *timestep) {
    *timestep = step;
  }
}

/* An event occurs at a timepoint that was not found to be inside its
 * tolerances. There are two ways to one. `placed` is false for a timepoint
 * this file had no say in: the first step of a transient is accepted
 * without a call of OSDItrunc, and so is every step under 'option newtrunc'
 * (in a build that has it). It is true for a step that was too short to be
 * turned down. If the timepoint is outside a tolerance, say so and say
 * which, once per event and analysis: an event is inside what its module
 * asked for or the user is told.
 *
 * The step that ends here is one line long, and for a step of the second
 * kind short enough for the line to be right. */
static void report_outside(const CKTcircuit *ckt, const Watched *w,
                           OsdiEventState *st, const char *name, bool placed) {
  if (st->told) {
    return;
  }

  double h = ckt->CKTtime - st->t_before;
  double a = fabs(st->before);
  double c = fabs(w->expr);
  double late = h * c / (a + c);
  double tol = time_tolerance(ckt, w->tol_given, w->time_tol);
  bool time_missed = h > tol && late > tol;
  bool expr_missed = w->expr_tol > 0.0 && c > w->expr_tol;
  if (!time_missed && !expr_missed) {
    return;
  }

  st->told = true;
  fprintf(stderr, "Warning: %s: the %s event at %g s ", name, watched_name(w),
          ckt->CKTtime);
  if (time_missed) {
    fprintf(stderr, "is about %g s behind its crossing, time_tol is %g s",
            late, tol);
  }
  if (time_missed && expr_missed) {
    fprintf(stderr, ", and ");
  }
  if (expr_missed) {
    fprintf(stderr, "has its expression %g from zero, expr_tol is %g", c,
            w->expr_tol);
  }
  fprintf(stderr, ".\n");

  if (placed) {
    fprintf(stderr,
            "    The step that ends there is %g s long, and one of %g s or "
            "less is not\n"
            "    shortened for an event: that is %g times the smallest step "
            "of this\n"
            "    transient. A smaller maximum step ('tran tstep tstop tstart "
            "tmax') lowers it.\n",
            h, OSDI_EVENT_MIN_STEPS * ckt->CKTdelmin, OSDI_EVENT_MIN_STEPS);
  } else {
    fprintf(stderr,
            "    No step is shortened for an event in the first step of a "
            "transient, nor under 'option newtrunc'.\n");
  }
}

/* Does the crossing of a cross() or an above() event fall on the timepoint
 * that has just been accepted? Either way that timepoint is where the next
 * step starts. */
static bool crossing_accept(const CKTcircuit *ckt, const Watched *w,
                            OsdiEventState *st, bool at_start,
                            const char *name) {
  double now = ckt->CKTtime;
  bool occurs = false;

  if (at_start) {
    /* the operating point: nothing has crossed anything yet, and the
     * expression has the sign it has there, or none */
    forget_crossing(st);
    st->told = false;
    st->sign = 0;
  } else if (crossing(w, st) != 0) {
    occurs = true;
    if (st->sure != now || !st->inside) {
      report_outside(ckt, w, st, name, st->sure == now);
    }
    forget_crossing(st);
  } else if (st->near_t >= 0.0 && now >= st->near_t) {
    /* the crossing that was looked for is not there any more */
    forget_crossing(st);
  }

  /* The sign follows the expression whether or not the event occurs: a
   * crossing in a direction the event does not ask for, or one while
   * enable is 0, is behind the expression all the same and is not an event
   * later. */
  if (w->expr != 0.0) {
    st->sign = sign_of(w->expr);
  }
  st->sure = -1.0;
  st->before = w->expr;
  st->t_before = now;
  return occurs;
}

/* -----------------------------------------------------------------------
 * timer()
 * ----------------------------------------------------------------------- */

/* The first time later than `after` at which a timer is due: start, or
 * start plus a whole number of periods. HUGE_VAL if there is none. */
static double timer_due(double start, double period, double after) {
  if (start > after) {
    return start;
  }
  if (!(period > 0.0)) {
    return HUGE_VAL;
  }

  /* The quotient may be one off either way where it is close to a whole
   * number. A period that does not move the time at all is no period. */
  double k = floor((after - start) / period);
  double due = start + k * period;
  for (int i = 0; i < 3 && due <= after; i++) {
    due += period;
  }
  return due > after ? due : HUGE_VAL;
}

/* A timer event occurs at a timepoint that is not the time the timer is
 * due. The loader asks for a timepoint at that time and does not always
 * get one: CKTsetBreak() makes one breakpoint of two that would be closer
 * together than CKTminBreak, the earlier one, and leaves the last
 * timepoint of the analysis where it is. The event then occurs at the
 * neighbour. If the module gave a time_tol and the timepoint is further
 * from the time than that, say so, once per event and analysis: the LRM
 * (5.10.3.3) has the simulator place "a time point within time_tol of an
 * event". Without a time_tol from the module the tolerance is the
 * simulator's own, and nothing is said. */
static void report_off_time(const CKTcircuit *ckt, const OsdiEvent *ev,
                            const double *args, OsdiEventState *st,
                            const char *name) {
  if (st->told || !arg_given(ev, TIMER_TIME_TOL) ||
      !(args[TIMER_TIME_TOL] > 0.0)) {
    return;
  }

  double now = ckt->CKTtime;
  double off = now - st->due;
  /* a timepoint that was asked for at a time may be a rounding off it */
  if (fabs(off) <= args[TIMER_TIME_TOL] + 8.0 * DBL_EPSILON * fabs(now)) {
    return;
  }

  st->told = true;
  fprintf(stderr,
          "Warning: %s: the timer() event at %g s is %g s %s the time it is "
          "due, time_tol is %g s.\n"
          "    No timepoint is nearer to that time: two that would be less "
          "than %g s apart\n"
          "    are made one. A smaller maximum step ('tran tstep tstop tstart "
          "tmax') lowers that.\n",
          name, now, fabs(off), off < 0.0 ? "before" : "after",
          args[TIMER_TIME_TOL], ckt->CKTminBreak);
}

/* Does the timer() event occur at the timepoint that has just been
 * accepted? Ask for a timepoint at the next time it is due. */
static int timer_accept(CKTcircuit *ckt, const OsdiEvent *ev,
                        const double *args, OsdiEventState *st, bool at_start,
                        const char *name, bool *occurs) {
  double now = ckt->CKTtime;
  double start = args[TIMER_START];
  double period = arg_given(ev, TIMER_PERIOD) ? args[TIMER_PERIOD] : 0.0;
  bool enabled = !arg_given(ev, TIMER_ENABLE) || args[TIMER_ENABLE] != 0.0;

  /* A timepoint this close before the time counts as being there. Two
   * breakpoints closer together than CKTminBreak are made one, and
   * time_tol, if it is given, says how far off the timepoint may be. */
  double slack = MAX(ckt->CKTminBreak, 8.0 * DBL_EPSILON * now);
  if (arg_given(ev, TIMER_TIME_TOL) && args[TIMER_TIME_TOL] > slack) {
    slack = args[TIMER_TIME_TOL];
  }

  if (at_start) {
    /* the first time that is not before the start of the transient */
    st->due = timer_due(start, period, now - slack);
    st->told = false;
  }

  *occurs = enabled && now >= st->due - slack;
  if (*occurs) {
    report_off_time(ckt, ev, args, st, name);
  }

  st->due = timer_due(start, period, now + slack);
  if (enabled && st->due <= ckt->CKTfinalTime) {
    return CKTsetBreak(ckt, st->due);
  }
  return (OK);
}

/* -----------------------------------------------------------------------
 * $finish and $stop
 * ----------------------------------------------------------------------- */

/* The statement of an event has run at a point that stands, and the eval()
 * it ran in says that it called $finish or $stop. The Verilog-AMS LRM has
 * the simulator exit "after the current solution is complete" (9.7.1) and
 * be "suspended at a converged timepoint" (9.7.2). Both are for the
 * analysis here: the point is its last one, or the one it is suspended at,
 * and the commands that follow the analysis are the user's.
 *
 * An analysis cannot be left from in here, where the point has not been
 * written yet. So what was asked for is kept in the circuit, with a line
 * that names the instance, and the analysis acts on it when it has written
 * the point: DCtran() and DCtrCurv(). The flags of one eval() are taken
 * once.
 *
 * `where` names a point at which no time passes; without it the point is
 * the timepoint that has just been accepted. */
static void take_requests(CKTcircuit *ckt, const GENinstance *gen_inst,
                          OsdiExtraInstData *extra, const char *where) {
  static const struct {
    uint32_t flag;
    int request;
    const char *task;
  } tasks[] = {
      {EVAL_RET_FLAG_FINISH, CKT_EVENT_FINISH, "$finish"},
      {EVAL_RET_FLAG_STOP, CKT_EVENT_STOP, "$stop"},
  };

  for (size_t i = 0; i < sizeof(tasks) / sizeof(tasks[0]); i++) {
    if (!(extra->eval_flags & tasks[i].flag)) {
      continue;
    }
    extra->eval_flags &= ~tasks[i].flag;
    ckt->CKTeventRequest |= tasks[i].request;

    fprintf(stdout, "Note: %s: %s in the statement of an event at ",
            gen_inst->GENname, tasks[i].task);
    if (where) {
      fprintf(stdout, "%s\n", where);
    } else {
      fprintf(stdout, "%.7g s\n", ckt->CKTtime);
    }
  }
}

/* -----------------------------------------------------------------------
 * the steps of a transient
 * ----------------------------------------------------------------------- */

/* For OSDItrunc: a step has converged. Shorten it if an event has to be
 * placed inside it. */
void osdi_events_trunc(CKTcircuit *ckt, GENmodel *inModel, double *timestep) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t num_events = osdi_num_events(entry);

  if (num_events == 0 || !(ckt->CKTmode & MODETRAN)) {
    return;
  }

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);
      if (!extra->events) {
        continue;
      }

      for (uint32_t k = 0; k < num_events; k++) {
        const OsdiEvent *ev = &descr->events[k];
        if (ev->kind == EVENT_CROSS || ev->kind == EVENT_ABOVE) {
          Watched w = watched(ev, event_args(inst, ev));
          place_crossing(ckt, &w, &extra->events[k], timestep);
        }
      }
    }
  }
}

/* What one instance puts into the equations of the circuit at the solution
 * it was last evaluated on: the resistive and the reactive residual of each
 * of its nodes. `dst` has room for two values per node. */
static void read_residuals(const OsdiDescriptor *descr, void *inst,
                           double *dst) {
  for (uint32_t i = 0; i < descr->num_nodes; i++) {
    uint32_t resist = descr->nodes[i].resist_residual_off;
    uint32_t react = descr->nodes[i].react_residual_off;
    dst[2 * i] =
        resist != UINT32_MAX ? *(double *)(((char *)inst) + resist) : 0.0;
    dst[2 * i + 1] =
        react != UINT32_MAX ? *(double *)(((char *)inst) + react) : 0.0;
  }
}

/* Run the statements of the events whose triggers are set, on the solution
 * of the timepoint that has just been accepted. `again` says that this is
 * not the first such evaluation of the timepoint: an earlier one raised
 * the named events which occur in this one. `accepted` says that the
 * instance has been accepted behind that earlier evaluation, which a
 * module with hidden state is: it starts from the state of the timepoint
 * itself. `scratch` has room for four values per node of the module. */
static int occur(CKTcircuit *ckt, const OsdiRegistryEntry *entry,
                 GENinstance *gen_inst, void *model, bool at_start,
                 bool again, bool accepted, double lag, double *scratch) {
  const OsdiDescriptor *descr = entry->descriptor;
  void *inst = osdi_instance_data(entry, gen_inst);
  OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);
  double *was = scratch;
  double *is = scratch + 2 * descr->num_nodes;

  /* What the last iteration of this timepoint was told. At the start of a
   * transient that was the operating point; the mode has moved on since. */
  long mode = at_start
                  ? ((ckt->CKTmode & MODEUIC) | MODETRANOP | MODEINITFLOAT)
                  : ckt->CKTmode;
  char *sim_str[OSDI_NUM_STR];
  OsdiSimInfo info = osdi_sim_info(ckt, entry, mode, sim_str);
  info.abstime = ckt->CKTtime;
  /* CKTdelta already holds the proposal for the next step */
  info.dt = at_start ? 0.0 : ckt->CKTdeltaOld[0];
  if (again) {
    /* At the start of a transient the first evaluation is one of the
     * operating point, and @(initial_step) runs in it as it did while that
     * was solved. In a further one the statement under @(initial_step) is
     * behind the instance, whether the module has hidden state or not: it
     * has run at this point. Where the instance has been accepted since,
     * run again it would put back what the statements of the events have
     * assigned. */
    info.flags &= ~(uint32_t)INITIAL_STEP;
  }
  if (accepted) {
    /* No time lies between the state that this evaluation starts from and
     * the timepoint. A step of 0 would say so, but 0 is the step of a
     * point without time, at which slew() and transition() return their
     * input. And told the step that led to the timepoint, slew() would
     * move by it a second time. So the step is the smallest there is:
     * slew() stays where the accept left it, transition() is read from its
     * waveform, and last_crossing() finds nothing new. */
    if (info.dt > 0.0) {
      info.dt = DBL_MIN;
    }
  }

  read_residuals(descr, inst, was);
  osdi_eval(descr, gen_inst, inst, extra, model, &info,
            osdi_num_transitions(entry));
  read_residuals(descr, inst, is);

  /* This evaluation is one of a timepoint that stands. What its display
   * tasks said is printed now, ahead of what is said below of the
   * requests of its statements: the evaluation dropped what the iteration
   * that solved the timepoint held, and the next one for this timepoint,
   * of a named event, starts with nothing held. */
  osdi_display_accept(gen_inst, extra);

  /* $fatal in the statement of an event: the doing of the module, no
   * internal error, and named as in OSDIload(). */
  if (extra->eval_flags & EVAL_RET_FLAG_FATAL) {
    return (E_VAFATAL);
  }
  take_requests(ckt, gen_inst, extra, NULL);

  /* The solution of this timepoint was found without the statements. If
   * they changed what the instance contributes at that solution, a value
   * was set that the circuit sees from the next timepoint on, and between
   * the two it would move to its new level over a step of whatever length.
   * Ask for the next timepoint one tolerance from here. A change that only
   * a transition() passes on needs no such thing: its ramp starts here. */
  if (memcmp(was, is, 2 * descr->num_nodes * sizeof(double)) != 0) {
    double next = ckt->CKTtime + MAX(lag, 2.0 * ckt->CKTminBreak);
    if (next < ckt->CKTfinalTime) {
      return CKTsetBreak(ckt, next);
    }
  }
  return (OK);
}

/* -----------------------------------------------------------------------
 * where no time passes: operating points and DC sweeps
 * ----------------------------------------------------------------------- */

/* A point is begun on which nothing has been decided: no event has occurred
 * there and no statement of an event runs while it is solved. `first` says
 * that it is the first point of a DC sweep: no expression has had a sign in
 * that sweep yet. */
void osdi_events_begin(GENmodel *inModel, bool first) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t num_events = osdi_num_events(entry);

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);
      if (!extra->events) {
        continue;
      }

      extra->event_eval = false;
      for (uint32_t k = 0; k < num_events; k++) {
        extra->events[k].occurred = false;
        if (first) {
          extra->events[k].sign = 0;
        }
        *event_trigger(inst, &descr->events[k]) = 0;
      }
    }
  }
}

/* An operating point, or a point of a DC sweep, has been solved. Set the
 * triggers of the above() events and of the named events that occur there
 * and have not occurred there yet. Returns how many those are. */
static int events_solved(const CKTcircuit *ckt, GENmodel *inModel) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t num_events = osdi_num_events(entry);
  bool is_sweep = (ckt->CKTmode & MODEDCTRANCURVE) != 0;
  int num_new = 0;

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);
      if (!extra->events) {
        continue;
      }

      /* At a first point there is the LRM's "if the expression is positive
       * at the conclusion of the initial condition analysis". At a later
       * point of a sweep the expression has to have crossed zero from below
       * in the sweep, see crossing(): it is positive, and was negative
       * when it was last not zero, or has been zero so far. */
      bool later = is_sweep && extra->swept;

      for (uint32_t k = 0; k < num_events; k++) {
        const OsdiEvent *ev = &descr->events[k];
        OsdiEventState *st = &extra->events[k];
        if (st->occurred) {
          continue;
        }

        bool occurs = false;
        if (ev->kind == EVENT_ABOVE) {
          Watched w = watched(ev, event_args(inst, ev));
          occurs = w.enabled && w.expr > 0.0 && !(later && st->sign > 0);
        } else if (ev->kind == EVENT_NAMED) {
          /* a statement that ran in the last evaluation of the solve has
           * triggered it: one under @(initial_step), or that of an event
           * that has occurred at this point */
          occurs = event_args(inst, ev)[NAMED_RAISED] != 0.0;
        }
        if (occurs) {
          st->occurred = true;
          *event_trigger(inst, ev) = 1;
          extra->event_eval = true;
          num_new++;
        }
      }
    }
  }
  return num_new;
}

/* A point of a DC sweep has been solved, with its events: the next point
 * starts from here. No statement of an event runs while that one is solved,
 * until an event occurs there. */
void osdi_events_sweep_accept(GENmodel *inModel) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t num_events = osdi_num_events(entry);

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);
      if (!extra->events) {
        continue;
      }

      for (uint32_t k = 0; k < num_events; k++) {
        const OsdiEvent *ev = &descr->events[k];
        OsdiEventState *st = &extra->events[k];
        if (ev->kind == EVENT_ABOVE) {
          Watched w = watched(ev, event_args(inst, ev));
          if (w.expr != 0.0) {
            st->sign = sign_of(w.expr);
          }
          st->before = w.expr;
        }
        st->occurred = false;
        *event_trigger(inst, ev) = 0;
      }
      extra->event_eval = false;
    }
  }
}

/* An operating point, or a point of a DC sweep, stands as it was solved
 * last. The statements of the events that occur there ran in that solve:
 * take what they asked for. `where` names the point. */
static void requests_solved(CKTcircuit *ckt, GENmodel *inModel,
                            const char *where) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);
      if (extra->events && extra->event_eval) {
        take_requests(ckt, gen_inst, extra, where);
      }
    }
  }
}

/* The models of device type `type` in the circuit, if that is an OSDI
 * module with events; NULL otherwise. */
static GENmodel *event_models(const CKTcircuit *ckt, int type) {
  GENmodel *head = ckt->CKThead[type];
  if (!head || !ft_sim->devices[type]->registry_entry) {
    return NULL;
  }
  return osdi_num_events(osdi_reg_entry_model(head)) > 0 ? head : NULL;
}

/* A point is begun for every module of the circuit that has events, see
 * osdi_events_begin(): one of an analysis or of a sweep that is under way,
 * so what the expressions were at the point before is kept. */
static void begin_point(const CKTcircuit *ckt) {
  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = event_models(ckt, type);
    if (head) {
      osdi_events_begin(head, false);
    }
  }
}

/* For CKTop(), before an operating point is sought, and for the start of a
 * DC sweep. The search may run a transient of its own (optran.c), whose
 * timepoints are no points of the analysis: the display tasks are told
 * that a search is on until OSDIopEnd() (osdiaccept.c). */
void OSDIopBegin(CKTcircuit *ckt) {
  osdi_display_search(true);
  begin_point(ckt);
}

/* For EVTop(), which finds the operating point of a circuit with XSPICE
 * event-driven instances by event-driven and analog passes in turn: ahead
 * of an analog pass that is an iteration from the solution of the pass
 * before. The outputs of the event-driven part have changed since that
 * solution, so the pass looks for a point of another circuit, and only
 * the pass that EVTop() ends with is the operating point. For the events
 * the pass is what a CKTop() is, which says so itself: none has occurred
 * where it begins, no statement of an event runs while it is solved, and
 * CKTopEvents() behind it lets those occur whose expressions are positive
 * in its solution. An event of the pass before that kept its trigger
 * would have its statement in every evaluation of this pass, and so in
 * the operating point, also where its expression is not positive there,
 * and events_solved() would pass over it.
 *
 * What that statement assigned goes with the trigger. A module with
 * hidden state writes what it assigns to a copy that every eval() makes
 * anew from the state of the last accepted point, and a module without
 * keeps nothing from one evaluation to the next. An iteration accepts
 * nothing, so behind passes that were iterations the state is that of
 * before the first of them. A pass that CKTop() has solved by the
 * transient that looks for an operating point has had the timepoints of
 * that transient accepted, with the events that occurred at them: the
 * instances are put back to what they kept where EVTop() began, see
 * keep_evtop_state() in osdiaccept.c, ahead of the triggers, which are
 * part of what is put back. What the statement asked for, $finish or
 * $stop, has not been taken: see osdi_events_requests().
 *
 * Nothing is said to the display tasks, unlike in OSDIopBegin(): the
 * iteration runs no transient, and no OSDIopEnd() follows it. No search
 * is on where this is called, behind a pass that has been solved, and
 * the search that CKTopEvents() starts for an event says so itself. */
void OSDIevtopPass(CKTcircuit *ckt) {
  osdi_evtop_state_restore(ckt);
  begin_point(ckt);
}

/* An operating point, or a point of a DC sweep, stands: what the
 * statements of the events that occur there asked for, $finish or $stop,
 * is taken and named. `mode` is the mode of the solve, which says whose
 * point it is.
 *
 * OSDIopEvents() comes here where no event is new, unless EVTop() is
 * looking for the operating point of a circuit with event-driven
 * instances. A point that is solved there is one analog pass of several,
 * and what was asked for in a pass that another one follows was asked at
 * no point of the analysis. OSDIevtopEnd() (osdiaccept.c) comes here for
 * the pass that EVTop() has ended with, which no evaluation has followed:
 * the instances have the flags of its last one. */
void osdi_events_requests(CKTcircuit *ckt, long mode) {
  const char *where = (mode & MODEDCTRANCURVE) ? "a point of the DC sweep"
                                                : "the operating point";

  /* nothing was solved with uic, see OSDIopEvents() */
  if ((mode & MODETRANOP) && (mode & MODEUIC)) {
    return;
  }

  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = event_models(ckt, type);
    if (head) {
      requests_solved(ckt, head, where);
    }
  }

  /* A transient acts on what was asked for in its operating point when it
   * has written that point, and a DC sweep does at each of its points. An
   * operating point analysis is over with its point. Any other analysis has
   * its work behind the operating point and goes on to it: it is told so,
   * and nothing is left for the analysis after it. */
  if (ckt->CKTeventRequest && !(mode & (MODETRANOP | MODEDCTRANCURVE))) {
    const char *analysis =
        ckt->CKTcurJob ? spice_analysis_get_name(ckt->CKTcurJob->JOBtype) : NULL;
    if (analysis && strcmp(analysis, "OP") != 0) {
      fprintf(stdout,
              "Note: %s at the operating point of this analysis (%s) is not "
              "acted on: a transient and a DC sweep are what it ends or "
              "suspends.\n",
              (ckt->CKTeventRequest & CKT_EVENT_FINISH) ? "$finish" : "$stop",
              analysis);
    }
    ckt->CKTeventRequest = 0;
  }
}

/* For CKTopEvents(): an operating point, or a point of a DC sweep, has been
 * solved. Returns the number of events that occur there and had not
 * occurred yet. Their triggers are set now, and the point has to be solved
 * again. */
int OSDIopEvents(CKTcircuit *ckt) {
  int num_new = 0;

  /* The "operating point" of a transient with uic is one evaluation of the
   * initial conditions. Nothing was solved and nothing can be solved again;
   * the events occur when the first point is accepted. */
  if ((ckt->CKTmode & MODETRANOP) && (ckt->CKTmode & MODEUIC)) {
    return 0;
  }

  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = event_models(ckt, type);
    if (head) {
      num_new += events_solved(ckt, head);
    }
  }
  if (num_new > 0) {
    /* The point is sought once more, and not always inside CKTop(): a DC
     * sweep and the alternation of a circuit with event-driven instances
     * come here behind an iteration of their own. That search may run the
     * transient too, so it is a search for the display tasks as well. */
    osdi_display_search(true);
    return num_new;
  }

  /* No event is new: the point stands, and no search is on. What its
   * events asked for is taken, unless the point is one analog pass of
   * EVTop(), which another may follow. */
  osdi_display_search(false);
  if (!osdi_display_alternating()) {
    osdi_events_requests(ckt, ckt->CKTmode);
  }
  return 0;
}

/* -----------------------------------------------------------------------
 * the accept of a transient
 * ----------------------------------------------------------------------- */

/* The statements of the events whose triggers were set have run, at the
 * timepoint that has just been accepted. The named events that they raised
 * and that have not occurred at this timepoint occur there now: exactly
 * their triggers are set, for one more evaluation. Returns how many those
 * are; with none, every trigger is clear.
 *
 * An event occurs once at a timepoint. A ring of named events, or one whose
 * statement triggers it, therefore ends, and so does the event of a compact
 * model that is raised in every evaluation because a statement under
 * @(initial_step) triggers it. */
static int raise_named(const OsdiDescriptor *descr, void *inst,
                       OsdiEventState *events, uint32_t num_events) {
  int num_new = 0;

  for (uint32_t k = 0; k < num_events; k++) {
    const OsdiEvent *ev = &descr->events[k];
    OsdiEventState *st = &events[k];
    bool occurs = ev->kind == EVENT_NAMED && !st->occurred &&
                  event_args(inst, ev)[NAMED_RAISED] != 0.0;

    *event_trigger(inst, ev) = occurs ? 1 : 0;
    if (occurs) {
      st->occurred = true;
      num_new++;
    }
  }
  return num_new;
}

/* For OSDIaccept, before the hidden state is rotated: a timepoint has been
 * accepted. Find the events that occur there and run their statements. */
int osdi_events_accept(CKTcircuit *ckt, GENmodel *inModel) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);
  const OsdiDescriptor *descr = entry->descriptor;
  uint32_t num_events = osdi_num_events(entry);

  if (num_events == 0 || !(ckt->CKTmode & MODETRAN)) {
    return (OK);
  }

  /* The first accept of a transient is its operating point, see
   * accept_hidden_state() in osdiaccept.c. */
  bool at_start = (ckt->CKTmode & MODEINITTRAN) != 0;
  double *scratch = NULL;
  int error = OK;

  for (GENmodel *gen_model = inModel; gen_model && !error;
       gen_model = gen_model->GENnextModel) {
    void *model = osdi_model_data(gen_model);

    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst && !error;
         gen_inst = gen_inst->GENnextInstance) {
      void *inst = osdi_instance_data(entry, gen_inst);
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);
      if (!extra->events) {
        continue;
      }

      bool any = false;
      double lag = HUGE_VAL;

      for (uint32_t k = 0; k < num_events && !error; k++) {
        const OsdiEvent *ev = &descr->events[k];
        const double *args = event_args(inst, ev);
        OsdiEventState *st = &extra->events[k];
        /* the event occurs here, and its statement has yet to run */
        bool occurs = false;
        /* its statement has run in the solution of this point already */
        bool has_run = false;
        double tol = HUGE_VAL;

        switch (ev->kind) {
        case EVENT_CROSS:
        case EVENT_ABOVE: {
          Watched w = watched(ev, args);
          tol = time_tolerance(ckt, w.tol_given, w.time_tol);
          if (at_start && w.above) {
            /* The operating point has had its above() events, see
             * OSDIopEvents(). With uic there was none: nothing was solved,
             * and the event of an expression that is positive in the
             * initial conditions occurs now, the way a crossing does at a
             * later timepoint. */
            has_run = st->occurred;
            occurs = !has_run && (ckt->CKTmode & MODEUIC) && w.enabled &&
                     w.expr > 0.0;
            st->occurred = false;
          }
          if (crossing_accept(ckt, &w, st, at_start, gen_inst->GENname)) {
            occurs = true;
          }
          /* An expression that is zero in the operating point may take its
           * first sign with the first step, which is a crossing, and the
           * first step is accepted without OSDItrunc being asked. A
           * timepoint one tolerance from here keeps that event inside its
           * tolerance. */
          if (at_start && w.enabled && w.expr == 0.0 && tol < HUGE_VAL) {
            double soon = ckt->CKTtime + MAX(tol, 2.0 * ckt->CKTminBreak);
            if (soon < ckt->CKTfinalTime) {
              error = CKTsetBreak(ckt, soon);
            }
          }
          break;
        }
        case EVENT_TIMER:
          error = timer_accept(ckt, ev, args, st, at_start,
                               gen_inst->GENname, &occurs);
          tol = time_tolerance(ckt, arg_given(ev, TIMER_TIME_TOL),
                               args[TIMER_TIME_TOL]);
          break;
        case EVENT_NAMED:
          /* A named event occurs behind the statement that raised it, see
           * raise_named(): at a timepoint nothing has raised one yet. At
           * the start it may have occurred in the operating point, like
           * above(). With uic the evaluation of the initial conditions is
           * all there was, and an event that it raised occurs now. It has
           * no tolerance of its own. */
          if (at_start) {
            has_run = st->occurred;
            occurs = !has_run && (ckt->CKTmode & MODEUIC) &&
                     args[NAMED_RAISED] != 0.0;
            st->occurred = has_run || occurs;
            tol = time_tolerance(ckt, false, 0.0);
          }
          break;
        default:
          /* not loaded, see osdi_events_unscheduled() */
          break;
        }

        /* A statement that ran while the operating point was solved runs
         * again if the instance is evaluated once more on that solution,
         * for another event: the state the transient starts from is what
         * that evaluation leaves. It does not ask for the evaluation. */
        *event_trigger(inst, ev) = (occurs || has_run) ? 1 : 0;
        if (occurs) {
          any = true;
          lag = MIN(lag, tol);
        }
      }

      if (any && !error) {
        if (!scratch) {
          scratch = TMALLOC(double, 4 * descr->num_nodes);
        }
        error = occur(ckt, entry, gen_inst, model, at_start, false, false, lag,
                      scratch);

        /* The named events that these statements raised occur here, and
         * those that their statements raise: each in one more evaluation,
         * which starts from what the one before it assigned. A module
         * without hidden state has nothing to accept. */
        bool accepts = osdi_has_hidden_state(entry);
        while (!error &&
               raise_named(descr, inst, extra->events, num_events) > 0) {
          if (accepts) {
            error = osdi_accept_instance(ckt, entry, gen_inst, model);
          }
          if (!error) {
            error = occur(ckt, entry, gen_inst, model, at_start, true, accepts,
                          lag, scratch);
          }
        }
      } else if (!error) {
        /* No event of this instance occurs here: the timepoint stands as
         * the iteration solved it, and what the display tasks said in that
         * evaluation is printed. Here, so that the lines of the instances
         * of a module follow each other in the order of its lists, with an
         * event or without. */
        osdi_display_accept(gen_inst, extra);
      }

      /* The statements have run. No later eval() sees a trigger, and no
       * named event has occurred at the next timepoint. */
      for (uint32_t k = 0; k < num_events; k++) {
        *event_trigger(inst, &descr->events[k]) = 0;
        if (descr->events[k].kind == EVENT_NAMED) {
          extra->events[k].occurred = false;
        }
      }
      extra->event_eval = false;
    }
  }

  tfree(scratch);
  return error;
}
