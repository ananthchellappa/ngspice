#include "ngspice/devdefs.h"
#include "osdidefs.h"

/* When a display task prints.
 *
 * "All the display tasks, except $debug, shall not display output unless
 * an iteration has been accepted" (Verilog-AMS LRM 2023, 9.4.6). A module
 * hands a text over in the evaluation that made it, and the loader
 * evaluates every instance in every iteration: of an operating point, of
 * the stepping of gmin and of the sources, of a timepoint that is
 * rejected afterwards, of the transient that only looks for an operating
 * point. So a text of the level of the display tasks, LOG_LVL_DISPLAY,
 * which $strobe, $display, $write and $monitor have, is not printed when
 * it comes. The instance holds it, osdi_log() below, and it holds the
 * texts of one evaluation only: osdi_eval() drops what is held before it
 * calls the module. When a point is accepted, what the instances hold is
 * what the last evaluation of that point said, and it is printed, one
 * line for each task that ran:
 *
 *   a timepoint of a transient   OSDIaccept(), for the instances of each
 *                                module; time 0, the operating point of
 *                                the transient, is the first
 *   a point of a DC sweep        OSDIsweepAccept()
 *   any other operating point    OSDIopEnd(), where CKTop() has found it,
 *                                or OSDIevtopEnd(), where EVTop() has, in
 *                                a circuit with event-driven instances
 *
 * An event that occurs at an accepted timepoint has its instance
 * evaluated once more on the solution of that timepoint, and a named
 * event that its statement triggers once more again (osdievent.c). Each
 * of these is an evaluation of a point that stands: the first drops what
 * the iteration held, as every evaluation does, and each prints what it
 * held when it is done, occur() there.
 *
 * Nothing else prints a held text. What an evaluation held that no accept
 * follows stays with the instance until the next evaluation drops it: the
 * iterations of a search that fails or of a timepoint that is rejected,
 * the load that linearizes an operating point for a small-signal
 * analysis, the loads of a sensitivity analysis. An instance that goes
 * frees what it holds.
 *
 * The transient that looks for an operating point (optran.c) accepts its
 * timepoints as every transient does, and they are no points of the
 * analysis. It runs inside a search: `searching` is set from OSDIopBegin()
 * to OSDIopEnd(), which is all of CKTop(), and from an OSDIopEvents() that
 * has found an event to the one that finds none, which is the search for
 * a point that CKTopEvents() has solved again, also where a DC sweep or
 * the alternation with event-driven instances calls that without CKTop().
 * An accept while it is set drops what is held. It is one flag for the
 * process, as one analysis runs at a time, and it is cleared as well where
 * EVTop() returns (OSDIevtopEnd()) and where an analysis starts
 * (OSDIanalysisStart()), should a search have been left without its end.
 *
 * A circuit with XSPICE event-driven instances has its operating point
 * found by EVTop() (src/xspice/evt/evtop.c): an event-driven pass and an
 * analog pass in turn, until no output of the event-driven part changes.
 * The first analog pass is a CKTop(), a later one an iteration from the
 * solution of the pass before, or a CKTop() where that does not converge,
 * and only the pass that EVTop() ends with is the operating point. EVTop()
 * says where it begins and where it returns, OSDIevtopBegin() and
 * OSDIevtopEnd(), and `alternating` is set between the two. While it is
 * set OSDIopEnd() leaves what the instances hold where it is: the
 * evaluations of the next pass drop it, and behind the last pass
 * OSDIevtopEnd() does with it what OSDIopEnd() does at the end of a search
 * that stands alone. Cleared as `searching` is where an analysis starts.
 *
 * Every other text is printed when it comes: of $debug, which is the task
 * for a line in every iteration, of $info, $warning, $error and $fatal,
 * one that could not be formatted, and one of the level of the display
 * tasks that comes through the handle of a set-up, where there is no
 * iteration (the compiler moves a task whose arguments are known at the
 * set-up there).
 *
 * Threads. OSDIload() has the instances of a module evaluated by a team,
 * each instance by one thread. osdi_log() writes to the instance that the
 * handle of its evaluation names and to nothing else, so no two threads
 * write to one list and no lock is taken. The array of an instance grows
 * where an evaluation holds more texts than any one before it, through
 * trealloc(), which any thread may call. The lists are printed by the
 * thread that accepts the point, in the order of the models and of their
 * instances, which is not the order in which the threads came by. */
static bool searching;
static bool alternating;

void osdi_display_search(bool on) { searching = on; }

void osdi_display_alternate(bool on) { alternating = on; }

bool osdi_display_alternating(void) { return alternating; }

/* A message without LOG_FMT_ERR was allocated by the module with malloc(),
 * for the simulator, and nobody else frees it. A string without arguments
 * is one too: it comes as a copy. With LOG_FMT_ERR msg is the format
 * string of the module itself and must stay: such a one does not come
 * here.
 *
 * It is the free() of the C library and not tfree(): the block is not
 * from tmalloc(), and in a build with a garbage collector (HAVE_LIBGC)
 * tfree() does nothing. Several threads may be in this function at once,
 * which free() allows.
 *
 * Not on Windows and Cygwin. A module built for Windows is linked against
 * the UCRT. An ngspice that is linked against another C runtime, or a
 * static one, has another heap and cannot free what the module allocated,
 * so there the message is left alone as before. */
static void free_text(char *msg) {
#if !defined(_WIN32) && !defined(__CYGWIN__)
  free(msg);
#else
  NG_IGNORE(msg);
#endif
}

/* The texts that an instance holds are those of an evaluation which is
 * behind it and was of no accepted point, or the instance goes. */
void osdi_display_drop(OsdiExtraInstData *extra) {
  for (uint32_t i = 0; i < extra->num_held; i++) {
    free_text(extra->held[i]);
  }
  extra->num_held = 0;
}

void osdi_display_free(OsdiExtraInstData *extra) {
  osdi_display_drop(extra);
  tfree(extra->held);
  extra->cap_held = 0;
}

/* The point that the instance was last evaluated for is accepted: what its
 * display tasks said there is printed, in the form in which osdi_log()
 * prints such a text, and the list is empty again. Not for a timepoint of
 * the transient that looks for an operating point. */
void osdi_display_accept(const GENinstance *gen_inst,
                         OsdiExtraInstData *extra) {
  if (searching) {
    osdi_display_drop(extra);
    return;
  }
  for (uint32_t i = 0; i < extra->num_held; i++) {
    printf("OSDI %s: %s", gen_inst->GENname, extra->held[i]);
    free_text(extra->held[i]);
  }
  extra->num_held = 0;
}

/* For every instance of one module, in the order of its models and of
 * their instances: the point that they were last evaluated for is
 * accepted, or it is given up and what they hold is dropped. */
void osdi_display_model(GENmodel *inModel, bool accepted) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      OsdiExtraInstData *extra = osdi_extra_instance_data(entry, gen_inst);

      if (!extra->num_held) {
        continue;
      }
      if (accepted) {
        osdi_display_accept(gen_inst, extra);
      } else {
        osdi_display_drop(extra);
      }
    }
  }
}

/* A message is written in one call, the name of its instance with its
 * text: the threads of a load write from here, each for its instance, and
 * a call of the C library is whole in its stream, where two calls of one
 * thread have room for those of another between them. */
void osdi_log(void *handle_, char *msg, uint32_t lvl) {
  OsdiNgspiceHandle *handle = handle_;
  FILE *dst = stdout;
  /* what stands in front of the name of the instance, and behind it */
  const char *level;
  const char *colon = ": ";

  /* A call that looks ahead says nothing: the call for which the user
   * asked prints the message. It is freed as every message is. */
  if (handle->quiet) {
    if (!(lvl & LOG_FMT_ERR)) {
      free_text(msg);
    }
    return;
  }
  /* A display task in an evaluation: the instance holds the text, in the
   * order of the tasks, until the point is accepted or the instance is
   * evaluated again. See "When a display task prints" above. */
  if (handle->holder &&
      (lvl & (LOG_LVL_MASK | LOG_FMT_ERR)) == LOG_LVL_DISPLAY) {
    OsdiExtraInstData *extra = handle->holder;

    if (extra->num_held == extra->cap_held) {
      extra->cap_held = extra->cap_held ? 2 * extra->cap_held : 8;
      extra->held = TREALLOC(char *, extra->held, extra->cap_held);
    }
    extra->held[extra->num_held++] = msg;
    return;
  }
  switch (lvl & LOG_LVL_MASK) {
  case LOG_LVL_DEBUG:
    level = "OSDI(debug) ";
    break;
  case LOG_LVL_DISPLAY:
    level = "OSDI ";
    break;
  case LOG_LVL_INFO:
    level = "OSDI(info) ";
    break;
  case LOG_LVL_WARN:
    level = "OSDI(warn) ";
    dst = stderr;
    break;
  case LOG_LVL_ERR:
    level = "OSDI(err) ";
    dst = stderr;
    break;
  case LOG_LVL_FATAL:
    level = "OSDI(fatal) ";
    dst = stderr;
    break;
  default:
    /* No level of the interface, and no compiler writes one: named as
     * such on the standard error, the name and the text with nothing
     * between them. */
    level = "OSDI(unknown) ";
    colon = "";
    dst = stderr;
    break;
  }

  if (lvl & LOG_FMT_ERR) {
    fprintf(dst, "%s%s%sfailed to format\"%s\"\n", level, handle->name, colon,
            msg);
  } else {
    fprintf(dst, "%s%s%s%s", level, handle->name, colon, msg);
    free_text(msg);
  }
}

double osdi_pnjlim(bool init, bool *check, double vnew, double vold, double vt,
                   double vcrit) {
  if (init) {
    *check = true;
    return vcrit;
  }
  int icheck = 0;
  double res = DEVpnjlim(vnew, vold, vt, vcrit, &icheck);
  *check = icheck != 0;
  return res;
}

double osdi_limvds(bool init, bool *check, double vnew, double vold) {
  if (init) {
    *check = true;
    return 0.1;
  }
  double res = DEVlimvds(vnew, vold);
  if (res != vnew) {
    *check = true;
  }
  return res;
}

double osdi_fetlim(bool init, bool *check, double vnew, double vold,
                   double vto) {
  if (init) {
    *check = true;
    return vto + 0.1;
  }
  double res = DEVfetlim(vnew, vold, vto);
  if (res != vnew) {
    *check = true;
  }
  return res;
}

double osdi_limitlog(bool init, bool *check, double vnew, double vold,
                     double LIM_TOL) {
  if (init) {
    *check = true;
    return 0.0;
  }
  int icheck = 0;
  double res = DEVlimitlog(vnew, vold, LIM_TOL, &icheck);
  *check = icheck != 0;
  return res;
}
