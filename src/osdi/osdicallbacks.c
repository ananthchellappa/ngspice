/* ngspice.h first: it has the configuration (OSDI, USE_OMP), which the
 * headers of the devices and of the circuit are read with. */
#include "ngspice/ngspice.h"
#include "ngspice/devdefs.h"
#include "ngspice/stringutil.h"
#include "osdidefs.h"

#include <errno.h>
#include <string.h>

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
 * line for each task that ran (of $monitor, in a library that hands it
 * over through osdi_monitor(), only where a value of its list has
 * changed: "The lines of $monitor" below):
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
 * set-up there). Of the two calls with which a circuit is set up, the
 * second is the one that prints: "What a set-up says once" below.
 *
 * The file tasks go the same way. A text of $fstrobe, $fdisplay, $fwrite
 * or $fmonitor is held in the list of its instance with the descriptor
 * that it is for, between the texts of the display tasks where the module
 * made it, and so is a $fclose; at the accept each goes to the table of
 * the files, "The files of a run" below. A text of $fdebug is written
 * when it comes.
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

/* "The files of a run" below: what the accept of one instance does with
 * the entries of its list that are not texts of display tasks. */
static void file_accept_begin(const OsdiHeld *held, uint32_t num);
static void file_accept(const char *inst, const OsdiExtraInstData *who,
                        const OsdiHeld *held);
static void file_accept_end(void);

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

/* One more entry behind those that an instance holds: a text with the
 * descriptor that it is for, 0 for the text of a display task, or a
 * $fclose or $fopen of the evaluation, which has no text. The thread that
 * evaluates the instance calls, and no other writes to its list. */
static void display_hold(OsdiExtraInstData *extra, uint32_t what, uint32_t fd,
                         char *text) {
  if (extra->num_held == extra->cap_held) {
    extra->cap_held = extra->cap_held ? 2 * extra->cap_held : 8;
    extra->held = TREALLOC(OsdiHeld, extra->held, extra->cap_held);
  }
  extra->held[extra->num_held++] =
      (OsdiHeld){.text = text, .fd = fd, .what = what};
}

/* The lines of $monitor.
 *
 * $monitor and $fmonitor show their text for an accepted point only "if
 * the variable or an expression in the argument list changes value
 * compared with the last accepted step" (Verilog-AMS LRM 2023, 9.4.1 and
 * 9.5.2). Which point is accepted and what a task showed last is known
 * here and not in the module. So a library in which such a task can run
 * in an evaluation has the entry osdi_monitor beside osdi_log, which
 * load_object_file() fills, and calls it in the place of osdi_log() or
 * osdi_fwrite(): osdi_monitor() below, behind the file tasks. A library
 * without the entry, of a compiler that has none, makes those two calls,
 * and its text is shown at every accepted point as that of $strobe.
 *
 * A call brings the text, the number of the task in the module, `site`,
 * and a key: bytes that are the same in two calls of a task exactly when
 * no value of its list has changed, $abstime itself left out, and for
 * $fmonitor the descriptor among them. The loader compares the length
 * and the bytes and never reads them (osdi.h).
 *
 * The call takes the way of the call that it stands for, in every state
 * of the handle: that of a text of $strobe for $monitor and that of a
 * text of $fstrobe for $fmonitor. In an evaluation that is the list of
 * the instance, and the entry is marked as one of $monitor, with the
 * number of the task and a copy of the key, which is the module's for
 * the length of the call only. All that "When a display task prints"
 * above and "The files of a run" below say of a held text holds for it:
 * when it is dropped, and at which accept its turn comes.
 *
 * At the accept, osdi_display_accept(), the entry is shown or dropped.
 * It is held against what the same call showed last, and the calls are
 * told apart by the instance, the number of the task, and how many calls
 * of that task stand before it in the list, which is the calls of one
 * evaluation: a task in a loop is called once in each turn. If nothing
 * is remembered for the call, or a key of another length or with another
 * byte, the text goes where a held text goes and the key is remembered
 * in the place of the old one. Otherwise the entry is dropped: nothing
 * is printed or written, and the files are left as they are, none is
 * opened again for it. So a task shows its text at the first accepted
 * point of an analysis that reaches it and then where a value has
 * changed, and a task without a value shows one line. A task that a
 * point does not reach keeps what is remembered for it. An accept while
 * an operating point is sought drops the entry as it drops every text
 * and remembers nothing, and neither does osdi_display_drop(). Where an
 * event has the instance evaluated once more at a timepoint
 * (osdievent.c), each of those evaluations is accepted by itself, and
 * compares and remembers by itself.
 *
 * What is remembered belongs to the instance, mon_sites. It is forgotten
 * where an analysis starts, OSDIanalysisStart(), for every instance of
 * every module, and that is not where a transient that was stopped goes
 * on: a resume shows nothing again. It stays from one point of a DC
 * sweep to the next, over a timepoint that is rejected, and where the
 * module is set up again, for a temperature of a sweep or of a schedule
 * and behind 'alter'. It is freed where the list of the instance is,
 * osdi_display_free().
 *
 * A $monitor that the compiler has moved to the set-up comes through
 * osdi_log() with the handle of that set-up and is printed where the
 * set-up prints, see "What a set-up says once" below: once more
 * wherever the set-up says something new.
 *
 * Threads. osdi_monitor() is called by the thread that evaluates the
 * instance and writes to the list of that instance alone, as osdi_log()
 * does. What is remembered is read and written at the accept, by the
 * one thread that accepts. */

/* What the instance remembers of the task `site`: an entry with no call
 * in it if no accepted point of the analysis has reached the task. The
 * tasks of an evaluation come in the order in which they came before,
 * a task in a loop several times in a row, so the search begins at the
 * entry that was looked up last. */
static OsdiMonSite *monitor_site(OsdiExtraInstData *extra, uint32_t site) {
  uint32_t num = extra->num_mon_sites;
  OsdiMonSite *mon;

  for (uint32_t i = 0; i < num; i++) {
    uint32_t at = extra->mon_at + i;

    if (at >= num) {
      at -= num;
    }
    if (extra->mon_sites[at].site == site) {
      extra->mon_at = at;
      return &extra->mon_sites[at];
    }
  }
  if (num == extra->cap_mon_sites) {
    extra->cap_mon_sites = num ? 2 * num : 4;
    extra->mon_sites =
        TREALLOC(OsdiMonSite, extra->mon_sites, extra->cap_mon_sites);
  }
  mon = &extra->mon_sites[num];
  memset(mon, 0, sizeof(*mon));
  mon->site = site;
  extra->mon_at = num;
  extra->num_mon_sites = num + 1;
  return mon;
}

/* The entry `held` of a call of $monitor or $fmonitor, at the accept of
 * its point: is its text to be shown? It is if nothing is remembered for
 * this call of its task, or a key of another length or with another
 * byte, and the key of the entry is then what is remembered. The key is
 * the loader's copy: it is kept here or freed, and the entry has none
 * afterwards. */
static bool monitor_shows(OsdiExtraInstData *extra, OsdiHeld *held) {
  OsdiMonSite *mon = monitor_site(extra, held->site);
  /* the calls of the task that stand before this one in the list */
  uint32_t call = mon->seen++;
  OsdiMonKey *kept;

  if (call == mon->num_keys) {
    if (mon->num_keys == mon->cap_keys) {
      mon->cap_keys = mon->cap_keys ? 2 * mon->cap_keys : 1;
      mon->keys = TREALLOC(OsdiMonKey, mon->keys, mon->cap_keys);
    }
    mon->keys[mon->num_keys++] =
        (OsdiMonKey){.bytes = held->key, .len = held->key_len};
    held->key = NULL;
    return true;
  }
  kept = &mon->keys[call];
  if (kept->len == held->key_len &&
      (!kept->len || memcmp(kept->bytes, held->key, kept->len) == 0)) {
    tfree(held->key);
    held->key = NULL;
    return false;
  }
  tfree(kept->bytes);
  kept->bytes = held->key;
  kept->len = held->key_len;
  held->key = NULL;
  return true;
}

/* What the instance remembers of what its tasks $monitor and $fmonitor
 * showed is forgotten: an analysis starts, or the instance goes. */
void osdi_monitor_forget(OsdiExtraInstData *extra) {
  for (uint32_t i = 0; i < extra->num_mon_sites; i++) {
    OsdiMonSite *mon = &extra->mon_sites[i];

    for (uint32_t k = 0; k < mon->num_keys; k++) {
      tfree(mon->keys[k].bytes);
    }
    tfree(mon->keys);
  }
  tfree(extra->mon_sites);
  extra->num_mon_sites = 0;
  extra->cap_mon_sites = 0;
  extra->mon_at = 0;
}

/* The same for every instance of one module, in the order of its models
 * and of their instances. */
void osdi_monitor_model(GENmodel *inModel) {
  OsdiRegistryEntry *entry = osdi_reg_entry_model(inModel);

  for (GENmodel *gen_model = inModel; gen_model;
       gen_model = gen_model->GENnextModel) {
    for (GENinstance *gen_inst = gen_model->GENinstances; gen_inst;
         gen_inst = gen_inst->GENnextInstance) {
      osdi_monitor_forget(osdi_extra_instance_data(entry, gen_inst));
    }
  }
}

/* The texts that an instance holds are those of an evaluation which is
 * behind it and was of no accepted point, or the instance goes. A close
 * that it holds does not happen, and the key of a call of $monitor is
 * remembered nowhere. */
void osdi_display_drop(OsdiExtraInstData *extra) {
  for (uint32_t i = 0; i < extra->num_held; i++) {
    free_text(extra->held[i].text);
    tfree(extra->held[i].key);
  }
  extra->num_held = 0;
}

void osdi_display_free(OsdiExtraInstData *extra) {
  osdi_display_drop(extra);
  tfree(extra->held);
  extra->cap_held = 0;
  osdi_monitor_forget(extra);
}

/* The point that the instance was last evaluated for is accepted: what its
 * display tasks said there is printed, in the form in which osdi_log()
 * prints such a text, what its file tasks said is written to their files
 * and what it closed is closed ("The files of a run" below), all in the
 * order in which the module made them, and the list is empty again. A
 * text of $monitor or $fmonitor that came through osdi_monitor() is among
 * them only if a value of its list has changed, "The lines of $monitor"
 * above. Not for a timepoint of the transient that looks for an operating
 * point. */
void osdi_display_accept(const GENinstance *gen_inst,
                         OsdiExtraInstData *extra) {
  /* the list has something for the files */
  bool for_files = false;

  if (searching) {
    osdi_display_drop(extra);
    return;
  }
  for (uint32_t i = 0; i < extra->num_held && !for_files; i++) {
    for_files = extra->held[i].what != OSDI_HELD_DISPLAY;
  }
  if (for_files) {
    file_accept_begin(extra->held, extra->num_held);
  }
  /* no call of a task of $monitor has been seen in this list */
  for (uint32_t i = 0; i < extra->num_mon_sites; i++) {
    extra->mon_sites[i].seen = 0;
  }
  for (uint32_t i = 0; i < extra->num_held; i++) {
    OsdiHeld *held = &extra->held[i];
    /* a call of $monitor whose list has not changed is dropped, and is
     * nothing for the files */
    bool shows = !held->monitor || monitor_shows(extra, held);

    if (shows && held->what == OSDI_HELD_DISPLAY) {
      printf("OSDI %s: %s", gen_inst->GENname, held->text);
    } else if (shows) {
      file_accept(gen_inst->GENname, extra, held);
    }
    free_text(held->text);
  }
  if (for_files) {
    file_accept_end();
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

/* What a set-up says once.
 *
 * The compiler puts a task whose arguments are known at the set-up into
 * setup_instance, and what the value of a model parameter calls into
 * setup_model. Where a circuit is set up the simulator calls both twice:
 * in OSDIsetup(), and in the temperature update that every caller of
 * CKTsetup() makes behind it (OSDItemp(), which is setup_again() in
 * osdisetup.c), whose result is what the analysis works with. Printed in
 * both, every message of the set-up came twice where an analysis began:
 * each warning of a parameter check of a compact model.
 *
 * So what a module says in the calls of OSDIsetup() is kept back. The
 * handle of each has `keeps`, the list of that set-up, and osdi_log()
 * puts the text there with its level and the name of the handle,
 * whatever the level is, and prints nothing. A set-up that is in order
 * drops the list where it returns: the temperature update says it all
 * again and prints as it comes. A set-up that is given up has no update
 * behind it, and what was said in it is what tells why. Where a call of
 * the module ends it ($fatal, $finish, a parameter out of its bounds),
 * handle_init_info() in osdisetup.c prints the list ahead of what the
 * loader says of the error; where the loader gives it up for a reason of
 * its own, OSDIsetup() prints the list where it returns. Either way that
 * is all the calls of this set-up, those that were in order too, in the
 * order in which the texts came and each as osdi_log() prints one of its
 * level. A text is freed once, but for one that could not be formatted,
 * which is the format string of the module.
 *
 * A module with hidden state has that code called a third time where an
 * analysis starts, and again where a DC sweep starts or starts over: the
 * call that puts its variables back (osdi_reset_hidden_state()). The
 * temperature update ahead of it had the same parameters and the same
 * temperature and has printed what the module says of them, so what it
 * says there is kept back in the same way, and dropped where the call is
 * in order.
 *
 * Nothing but the text is kept back: what a call hands back, and what it
 * leaves in the model or the instance, is acted on as it was.
 *
 * Every other call of that code prints as it comes. A temperature update
 * at a point of a sweep, of a schedule or behind 'altermod', and the call
 * that tells a run which goes on what 'alter' has given an instance, tell
 * the module something new. The calls of the sensitivity analysis are
 * left as they were, also where it comes to OSDIsetup() for another
 * matrix with an instance that is set up: the handle of the model keeps
 * nothing there. The calls that look ahead are quiet as before.
 *
 * What is not printed (doc/codex/issues/0138, "Changed with it"): what a
 * module said in a set-up that was in order, where the set-up of the
 * circuit is then given up for another module or device, or in the
 * temperature update of a device ahead of this module.
 *
 * The list is a variable of the function that makes the calls, on the one
 * thread that sets a circuit up: no handle of another function has it,
 * and the threads of a load, whose handles keep nothing, have one test
 * for it. Nothing of it outlives that function. */

/* One more text behind those that a set-up has kept back. */
static void said_keep(OsdiSaidList *list, char *name, char *msg,
                      uint32_t lvl) {
  if (list->num == list->cap) {
    list->cap = list->cap ? 2 * list->cap : 8;
    list->said = TREALLOC(OsdiSaid, list->said, list->cap);
  }
  list->said[list->num++] = (OsdiSaid){.text = msg, .name = name, .lvl = lvl};
}

void osdi_setup_said(OsdiSaidList *list, bool print) {
  for (uint32_t i = 0; i < list->num; i++) {
    const OsdiSaid *said = &list->said[i];

    if (print) {
      /* a handle that keeps nothing, with the name that the text came by */
      OsdiNgspiceHandle handle = {.name = said->name};

      osdi_log(&handle, said->text, said->lvl);
    } else if (!(said->lvl & LOG_FMT_ERR)) {
      free_text(said->text);
    }
  }
  tfree(list->said);
  list->num = 0;
  list->cap = 0;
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
  /* A call whose text a temperature update prints: the text is kept back
   * until the set-up is over, see "What a set-up says once" above. */
  if (handle->keeps) {
    said_keep(handle->keeps, handle->name, msg, lvl);
    return;
  }
  /* A display task in an evaluation: the instance holds the text, in the
   * order of the tasks, until the point is accepted or the instance is
   * evaluated again. See "When a display task prints" above. */
  if (handle->holder &&
      (lvl & (LOG_LVL_MASK | LOG_FMT_ERR)) == LOG_LVL_DISPLAY) {
    display_hold(handle->holder, OSDI_HELD_DISPLAY, 0, msg);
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

/* The files of a run.
 *
 * The simulator's half of $fopen, $fclose and the file tasks $fdisplay,
 * $fwrite, $fstrobe, $fmonitor and $fdebug of a Verilog-A module.
 *
 * A library in which one of these can run has three entries beside
 * osdi_log, which load_object_file() fills by name: osdi_fopen(),
 * osdi_fclose() and osdi_fwrite() below. The module calls one for each
 * execution of its statement, from eval() and with the handle of that
 * eval(). It does not look into a descriptor, remembers nothing and leaves
 * out no call: a compact model, whose statement under @(initial_step) runs
 * in every evaluation, calls osdi_fopen() in every evaluation, and one
 * that opens, writes and closes there does all three as often as its
 * point takes evaluations. So what a call does is decided here.
 * doc/claude/specs/osdi-file-tasks.md has the rules with their reasons.
 *
 * Descriptors. $fopen with a name alone asks for a multichannel
 * descriptor: one of the bits 1 to 30, the lowest that no name of the run
 * has, so that there are 30 such files in a run; bit 0 is the standard
 * output and bit 31 is clear. Several can be or-ed into one descriptor,
 * and a text for that goes to each of its files. $fopen with a type asks
 * for a file descriptor, which has bit 31 set: 32'h8000_0000, _0001 and
 * _0002 are the standard input, output and error and are always open,
 * and the files have 32'h8000_0003 and those behind it, in the order in
 * which their names came. A type is one of the Verilog-AMS LRM (2023,
 * 9.5.1): r, w or a, alone, with b, with + or with both. 0 says that
 * the file was not opened.
 *
 * The table is by name and for a run. A name has one descriptor in a run,
 * for every instance and in every iteration: an open of a name that is
 * open gives its descriptor and does nothing else. An open takes effect
 * when it is made, also in an iteration that is not accepted and in an
 * analysis that then fails, so the file is there from then on. The first
 * open of a name in a run is fopen() with its type, "w" for a
 * multichannel file: a relative name is relative to the working directory
 * of the process, and "w" makes the file anew. A name is one kind of file
 * for the run: asked for as the other kind it gives 0, and the first kind
 * stands. A name that gives no descriptor is named in a warning once in
 * the run for each reason, with the instance that asked first: that the
 * file cannot be opened or that no descriptor is left, after which the
 * name gives 0 for the rest of the run, that it is asked for as the other
 * kind, and that its type is none. The table has room for
 * OSDI_FILE_NAMES names; a run that asks for more gets 0 for them and is
 * told so once.
 *
 * A run is one call of CKTdoJob() that starts anew: the 'run' command
 * with all the analysis cards of the deck, or one analysis command.
 * OSDIrunBegin() forgets every name where one starts, so that a second
 * analysis card of a run appends to the files of the first and a new run
 * makes its files anew. Where a run ends or stops, OSDIrunEnd(): what the
 * instances hold of an evaluation that no point accepted is dropped, each
 * close that was accepted is carried out, and every file is written out
 * and closed, so that it is whole for whoever reads it then. The names
 * and their descriptors stay. A run that goes on ('resume') has the
 * table that it stopped with, the modules have the descriptors that they
 * had, and a file is opened again where the first text for it comes or
 * the module opens its name: for appending, whatever its type was. Only a
 * file that was opened for reading alone ("r", "rb") is opened for
 * reading again.
 *
 * Writes. A text of the level of the display tasks ($fstrobe, $fdisplay,
 * $fwrite, $fmonitor) waits for the point as the text of a display task
 * does: the instance holds it with its descriptor, in the list that "When
 * a display task prints" above describes, and it is written where the
 * point is accepted, in the order in which the module made the entries of
 * the list. A text of $fdebug is written when it comes. A file gets the
 * text as the module made it. The standard output, as bit 0 or as its
 * file descriptor, gets what osdi_log() prints for such a text, with the
 * name of the instance, and the standard error gets the same line. A text
 * for the standard input, for the descriptor 0, or for a descriptor that
 * no file of the run has or whose file is closed goes nowhere. Every text
 * is freed.
 *
 * Closes. $fclose belongs to the iteration as a text does. The instance
 * holds it, and where the point is accepted the file is marked: it is
 * closed ahead of the first evaluation behind that point, which is the
 * top of the next OSDIload(), or where the run ends. Until then it takes
 * the texts of the instances that are accepted behind this one, so that
 * two instances which each open, write and close one name in every
 * evaluation both have their line in the file at every point. A close of
 * an iteration that is not accepted does not happen. An open of the name
 * behind the close gives the descriptor again and appends.
 *
 * Inside one instance the order of the module holds. What it writes
 * behind its own close in one evaluation is not written, unless it has
 * opened the name again in between; and what it writes ahead of an open
 * that found the file closed by a module is not written either, as the
 * file was closed where the module wrote. The list of the instance has
 * an entry for each open for that, and a file has the mark `shut` while
 * the list of one instance is gone through.
 *
 * The order holds as well where an event has the instance evaluated once
 * more at the timepoint whose accept closed its file (occur() in
 * osdievent.c, for a named event that the statement with the close has
 * triggered): that evaluation is behind the close, and the close is not
 * carried out yet. A file that is marked knows the instance that marked
 * it, `closer`, and takes no text of that one, of $fdebug either, until
 * the instance opens the name again; the texts of the instances that are
 * accepted behind it the file takes as before.
 *
 * Threads. OSDIload() has the instances of a module evaluated by a team,
 * and the three functions are called from there. The table is written
 * and read, and a text of $fdebug written to its files, inside one
 * critical section, `osdi_files`. What an instance holds is its own, as
 * in osdi_log(). The lists are gone through by the thread that accepts
 * the point, when no team is at work, without the section.
 *
 * One table for the process, with the circuit whose run it is of. The
 * front end gives up the stopped run of a circuit where an analysis of
 * another circuit begins (sim_lose_others() in runcoms.c), so no two runs
 * are stopped at a time; a run that goes on in another circuit than the
 * one of the table begins with an empty table all the same.
 *
 * What is kept between two runs is the names with their descriptors and
 * nothing else: no stream is open and no text is held. That goes where
 * the next run begins, where the circuit of the run is deleted
 * (osdi_file_gone()), and where the device table is taken down
 * (osdi_file_forget()). */

/* Bit 31 tells a file descriptor from a multichannel descriptor. */
#define FD_BIT 0x80000000u
#define FD_STDIN 0x80000000u
#define FD_STDOUT 0x80000001u
#define FD_STDERR 0x80000002u
#define FD_FIRST 0x80000003u
/* Bit 0 of a multichannel descriptor is the standard output, and each of
 * the bits 1 to 30 one file. */
#define MCD_STDOUT 1u
#define MCD_FILES 30

/* The names that a run can know, of files of both kinds and of files that
 * were not opened. A file of either kind keeps a stream of the C library
 * open while the run is on, and a name stays known with its descriptor
 * when the module has closed it: the number keeps a module that makes a
 * new name in every evaluation from taking every stream of the process.
 * With no other name in the table the file descriptors of a run go up to
 * 32'h8000_0082. */
#define OSDI_FILE_NAMES 128

/* Why a name was named in a warning: one bit of `told` for each. */
#define TOLD_OPEN 1
#define TOLD_KIND 2
#define TOLD_TYPE 4

typedef struct OsdiFile {
  char *name;  /* as the module gave it */
  uint32_t fd; /* its descriptor in this run; 0 while it has none */
  FILE *fp;    /* NULL while the file is not open */
  /* opened for reading alone, and with a b in its type: what the stream
   * is opened with when it is opened again */
  bool reads;
  bool binary;
  /* A module has closed the file and has not opened its name since: a
   * text for it goes nowhere. A file that the end or a stop of the run
   * has closed is not marked so. */
  bool closed;
  /* A close of the file was accepted and is still to be carried out. */
  bool pending;
  /* While it is: the instance whose accept marked the file last. No
   * other is evaluated between that accept and an evaluation of this one
   * for an event of the same timepoint. Compared, never followed. */
  const OsdiExtraInstData *closer;
  /* While the list of one instance is gone through at an accept: the
   * file is closed where the entry at hand stands in that list. */
  bool shut;
  /* The file could not be opened, or no descriptor was left for it: the
   * name gives 0 for the rest of the run. */
  bool failed;
  uint8_t told;
} OsdiFile;

static OsdiFile *files;
static uint32_t num_files, cap_files;
/* the files of each kind that have a descriptor */
static uint32_t num_multi, num_single;
/* the circuit whose run the table is of, and the instance of it that
 * asked for the first name */
static const CKTcircuit *files_ckt;
static const OsdiExtraInstData *files_first;
/* a file is marked `pending` */
static bool closes_pending;
/* the run has been told that the table is full */
static bool told_full;

static void close_stream(OsdiFile *file) {
  if (file->fp) {
    fclose(file->fp);
    file->fp = NULL;
  }
}

/* The close of a file that a point has accepted is carried out. */
static void carry_out(OsdiFile *file) {
  close_stream(file);
  file->closed = true;
  file->pending = false;
}

/* The stream of a file that has a descriptor and is not open is opened
 * again. The lines of the run that are in the file stay, whatever its
 * type was. */
static bool open_again(OsdiFile *file) {
  const char *type = file->reads ? (file->binary ? "rb" : "r")
                                 : (file->binary ? "ab" : "a");

  file->fp = fopen(file->name, type);
  return file->fp != NULL;
}

/* The table is empty again: no name of a run is known. A stream that is
 * still open is one of a run that was left without its end. */
static void forget_files(void) {
  for (uint32_t i = 0; i < num_files; i++) {
    close_stream(&files[i]);
    tfree(files[i].name);
  }
  tfree(files);
  num_files = 0;
  cap_files = 0;
  num_multi = 0;
  num_single = 0;
  closes_pending = false;
  told_full = false;
  files_first = NULL;
}

void osdi_file_forget(void) {
  forget_files();
  files_ckt = NULL;
}

/* For OSDIdelete(): an instance goes, and its circuit with it. If it is
 * the one that asked for the first name of the table, that circuit is the
 * one whose run the table is of, and no run goes on in it. */
void osdi_file_gone(const OsdiExtraInstData *extra) {
  if (extra == files_first) {
    osdi_file_forget();
  }
}

/* The entry of a name, a new one if the run has not had the name: NULL
 * where the table is full, of which the run is told once. */
static OsdiFile *known_file(const char *inst, const char *name) {
  for (uint32_t i = 0; i < num_files; i++) {
    /* case-lint: neither - the name of a file, byte for byte as fopen() takes it */
    if (strcmp(files[i].name, name) == 0) {
      return &files[i];
    }
  }
  if (num_files == OSDI_FILE_NAMES) {
    if (!told_full) {
      told_full = true;
      fprintf(stderr,
              "Warning: %s: $fopen gives 0 for the file \"%s\": the modules "
              "have asked for %d names of files in this run, and no more "
              "are kept. No file behind this one is named.\n",
              inst, name, OSDI_FILE_NAMES);
    }
    return NULL;
  }
  if (num_files == cap_files) {
    cap_files = cap_files ? 2 * cap_files : 8;
    files = TREALLOC(OsdiFile, files, cap_files);
  }
  OsdiFile *file = &files[num_files++];
  memset(file, 0, sizeof(*file));
  file->name = copy(name);
  return file;
}

/* Has the name been named for this reason in this run? It is noted. */
static bool told(OsdiFile *file, uint8_t why) {
  if (file->told & why) {
    return true;
  }
  file->told |= why;
  return false;
}

/* Is `type` a type of a file (Verilog-AMS LRM 2023, 9.5.1): r, w or a,
 * alone, with b, with + or with both in either order? */
static bool is_type(const char *type) {
  if (type[0] != 'r' && type[0] != 'w' && type[0] != 'a') {
    return false;
  }
  type++;
  return !strcmp(type, "") || !strcmp(type, "b") || !strcmp(type, "+") ||
         !strcmp(type, "b+") || !strcmp(type, "+b");
}

/* Is `file` a file of the descriptor `fd`? A file descriptor is that of
 * one file, a multichannel descriptor has a bit for each of its files. */
static bool is_file_of(uint32_t fd, const OsdiFile *file) {
  if (!file->fd) {
    return false;
  }
  if (fd & FD_BIT) {
    return file->fd == fd;
  }
  return !(file->fd & FD_BIT) && (file->fd & fd) != 0;
}

/* $fopen of the instance `inst`, inside the critical section: the
 * descriptor of `name`, or 0. `type` is NULL for a multichannel
 * descriptor. *again says that a module had closed the file. */
static uint32_t open_file(const char *inst, const char *name,
                          const char *type, bool *again) {
  bool multi = type == NULL;
  OsdiFile *file = known_file(inst, name);

  if (!file) {
    return 0;
  }
  if (type && !is_type(type)) {
    if (!told(file, TOLD_TYPE)) {
      fprintf(stderr,
              "Warning: %s: $fopen gives 0 for the file \"%s\": \"%s\" is no "
              "type of a file, which is r, w or a, with b and + or without.\n",
              inst, name, type);
    }
    return 0;
  }

  if (file->fd) {
    /* The name has its descriptor. As the other kind it gets none. */
    if (multi != !(file->fd & FD_BIT)) {
      if (!told(file, TOLD_KIND)) {
        fprintf(stderr,
                "Warning: %s: $fopen %s a type gives 0 for the file \"%s\", "
                "which the run has opened %s one: a name is a multichannel "
                "file or a file with a file descriptor, not both.\n",
                inst, multi ? "without" : "with", name,
                multi ? "with" : "without");
      }
      return 0;
    }
    /* An open behind a close that was accepted and has not been carried
     * out comes from an evaluation of the point that accepted it, for an
     * event: the file is closed, and opened again here. */
    if (file->pending) {
      carry_out(file);
    }
    *again = file->closed;
    if (!file->fp && !open_again(file)) {
      if (!told(file, TOLD_OPEN)) {
        fprintf(stderr,
                "Warning: %s: $fopen cannot open the file \"%s\" again: %s\n",
                inst, name, strerror(errno));
      }
      return 0;
    }
    file->closed = false;
    return file->fd;
  }

  if (file->failed) {
    return 0;
  }

  /* The first open of the name in this run. */
  if (multi && num_multi == MCD_FILES) {
    file->failed = true;
    if (!told(file, TOLD_OPEN)) {
      fprintf(stderr,
              "Warning: %s: $fopen gives 0 for the file \"%s\": the run has "
              "its %d multichannel files, one for each of the bits 1 to %d "
              "of a descriptor.\n",
              inst, name, MCD_FILES, MCD_FILES);
    }
    return 0;
  }
  file->fp = fopen(name, multi ? "w" : type);
  if (!file->fp) {
    file->failed = true;
    if (!told(file, TOLD_OPEN)) {
      fprintf(stderr, "Warning: %s: $fopen cannot open the file \"%s\": %s\n",
              inst, name, strerror(errno));
    }
    return 0;
  }
  if (multi) {
    file->fd = 1u << ++num_multi;
  } else {
    file->fd = FD_FIRST + num_single++;
    file->reads = type[0] == 'r' && !strchr(type, '+');
    file->binary = strchr(type, 'b') != NULL;
  }
  return file->fd;
}

/* The text of the instance `inst` goes to what the descriptor `fd` names:
 * as it is to a file, and with `level` and the name of the instance in
 * front of it, as osdi_log() prints a text, to a standard stream. `who`
 * is what the instance holds, NULL through a handle without an instance:
 * a file whose close this instance had accepted takes nothing of it. The
 * caller frees the text. */
static void write_text(const char *inst, const OsdiExtraInstData *who,
                       const char *level, uint32_t fd, const char *text) {
  if (fd == FD_STDIN) {
    return;
  }
  if (fd == FD_STDOUT || (!(fd & FD_BIT) && (fd & MCD_STDOUT))) {
    printf("%s%s: %s", level, inst, text);
  } else if (fd == FD_STDERR) {
    fprintf(stderr, "%s%s: %s", level, inst, text);
  }

  for (uint32_t i = 0; i < num_files; i++) {
    OsdiFile *file = &files[i];

    if (!is_file_of(fd, file) || file->closed || file->shut) {
      continue;
    }
    /* behind the accept of its own close, in an evaluation for an event */
    if (file->pending && file->closer == who) {
      continue;
    }
    /* a file that the stop of the run has closed, in the run that goes on */
    if (!file->fp && !open_again(file)) {
      if (!told(file, TOLD_OPEN)) {
        fprintf(stderr,
                "Warning: %s: the file \"%s\" cannot be opened again for "
                "what is written to it: %s\n",
                inst, file->name, strerror(errno));
      }
      continue;
    }
    fputs(text, file->fp);
  }
}

/* The value of $fopen(name) or $fopen(name, type) in an evaluation:
 * `type` is NULL for the first, and both strings are the module's and
 * good for this call. The open is made here and now. The list of the
 * instance gets an entry for it, for what the instance writes around it
 * in this evaluation, see "Inside one instance" above. */
uint32_t osdi_fopen(void *handle_, const char *name, const char *type) {
  OsdiNgspiceHandle *handle = handle_;
  uint32_t fd = 0;
  bool again = false;

  /* a call that looks ahead opens nothing, see osdi_log() */
  if (handle->quiet || !name) {
    return 0;
  }

#ifdef USE_OMP
#pragma omp critical(osdi_files)
#endif
  {
    fd = open_file(handle->name, name, type, &again);
    if (!files_first) {
      files_first = handle->holder;
    }
  }

  if (fd && handle->holder) {
    display_hold(handle->holder, again ? OSDI_HELD_REOPEN : OSDI_HELD_OPEN, fd,
                 NULL);
  }
  return fd;
}

/* $fclose in an evaluation: the instance holds it until its point is
 * accepted. Through a handle without an instance, which no compiler
 * uses for it, the files are closed here. */
void osdi_fclose(void *handle_, uint32_t descriptor) {
  OsdiNgspiceHandle *handle = handle_;

  if (handle->quiet) {
    return;
  }
  if (handle->holder) {
    display_hold(handle->holder, OSDI_HELD_CLOSE, descriptor, NULL);
    return;
  }

#ifdef USE_OMP
#pragma omp critical(osdi_files)
#endif
  {
    for (uint32_t i = 0; i < num_files; i++) {
      if (is_file_of(descriptor, &files[i])) {
        carry_out(&files[i]);
      }
    }
  }
}

/* A text of a file task in an evaluation. `msg` is the module's, allocated
 * with malloc() for the simulator as the text of osdi_log() is, and `lvl`
 * is LOG_LVL_DISPLAY for $fstrobe, $fdisplay, $fwrite and $fmonitor and
 * LOG_LVL_DEBUG for $fdebug.
 *
 * A text for the standard output alone, as bit 0 or as its file
 * descriptor, is one of a display task or of $debug: osdi_log() has it,
 * and holds it in the same list. So has a text that could not be
 * formatted, which is the format string of the module and is not freed;
 * no compiler hands one over here. */
void osdi_fwrite(void *handle_, uint32_t descriptor, char *msg, uint32_t lvl) {
  OsdiNgspiceHandle *handle = handle_;
  bool display = (lvl & LOG_LVL_MASK) == LOG_LVL_DISPLAY;

  if (descriptor == MCD_STDOUT || descriptor == FD_STDOUT ||
      (lvl & LOG_FMT_ERR)) {
    osdi_log(handle_, msg, lvl);
    return;
  }
  if (handle->quiet) {
    free_text(msg);
    return;
  }
  if (handle->holder && display) {
    display_hold(handle->holder, OSDI_HELD_WRITE, descriptor, msg);
    return;
  }

#ifdef USE_OMP
#pragma omp critical(osdi_files)
#endif
  {
    write_text(handle->name, handle->holder,
               display ? "OSDI " : "OSDI(debug) ", descriptor, msg);
  }
  free_text(msg);
}

/* A call of $monitor, `file` 0, or of $fmonitor, with its descriptor, in
 * an evaluation: "The lines of $monitor" above. `msg` is the text that
 * $strobe makes of the list, the module's as that of osdi_log() is,
 * `site` the number of the task in the module, and `key` the bytes that
 * the loader compares, `key_len` of them and good for this call.
 *
 * The call is that of the text of $strobe or $fstrobe, whatever the
 * handle is: a call that looks ahead says nothing, a set-up keeps the
 * text back or prints it, and an evaluation holds it in the list of its
 * instance, a text for the standard output alone as that of a display
 * task. The text is freed on each of these ways. Where the instance now
 * holds it, the entry is the last of its list, which no other thread
 * writes to, and gets what makes it one of $monitor. */
void osdi_monitor(void *handle_, uint32_t file, uint32_t descriptor, char *msg,
                  uint32_t site, const void *key, uint32_t key_len) {
  OsdiNgspiceHandle *handle = handle_;
  OsdiExtraInstData *extra = handle->holder;
  uint32_t before = extra ? extra->num_held : 0;
  OsdiHeld *held;

  if (file) {
    osdi_fwrite(handle_, descriptor, msg, LOG_LVL_DISPLAY);
  } else {
    osdi_log(handle_, msg, LOG_LVL_DISPLAY);
  }
  if (!extra || extra->num_held == before) {
    return;
  }
  held = &extra->held[extra->num_held - 1];
  held->monitor = true;
  held->site = site;
  if (key && key_len) {
    held->key = TMALLOC(char, key_len);
    memcpy(held->key, key, key_len);
    held->key_len = key_len;
  }
}

/* For the accept of one instance, ahead of the entries of its list: a
 * file that an open of this evaluation found closed by a module was
 * closed where the instance wrote ahead of that open. */
static void file_accept_begin(const OsdiHeld *held, uint32_t num) {
  for (uint32_t k = 0; k < num; k++) {
    if (held[k].what != OSDI_HELD_REOPEN) {
      continue;
    }
    for (uint32_t i = 0; i < num_files; i++) {
      if (is_file_of(held[k].fd, &files[i])) {
        files[i].shut = true;
      }
    }
  }
}

/* One entry of the list of the instance `inst` that is not the text of a
 * display task, at the accept of its point: a text is written, a close
 * marks its files, and an open takes the marks away. `who` is what the
 * instance holds. The caller frees the text. */
static void file_accept(const char *inst, const OsdiExtraInstData *who,
                        const OsdiHeld *held) {
  if (held->what == OSDI_HELD_WRITE) {
    write_text(inst, who, "OSDI ", held->fd, held->text);
    return;
  }

  for (uint32_t i = 0; i < num_files; i++) {
    OsdiFile *file = &files[i];

    if (!is_file_of(held->fd, file)) {
      continue;
    }
    if (held->what == OSDI_HELD_CLOSE) {
      /* What this instance writes behind it is not written. The file
       * stays open for the instances that are accepted behind this one:
       * see "Closes" above. One that the stop of the run has closed has
       * no stream to keep. */
      file->shut = true;
      if (file->fp) {
        file->pending = true;
        file->closer = who;
        closes_pending = true;
      } else {
        file->closed = true;
      }
    } else {
      /* the module has opened the name, behind a close of its own or not */
      file->shut = false;
      file->pending = false;
    }
  }
}

/* Behind the entries of the list of one instance. */
static void file_accept_end(void) {
  for (uint32_t i = 0; i < num_files; i++) {
    files[i].shut = false;
  }
}

/* For OSDIload(), on the thread that called it and ahead of its
 * evaluations: the closes that the point before has accepted are carried
 * out. Every instance of that point has been accepted by now. */
void osdi_file_closes(void) {
  if (!closes_pending) {
    return;
  }
  for (uint32_t i = 0; i < num_files; i++) {
    if (files[i].pending) {
      carry_out(&files[i]);
    }
  }
  closes_pending = false;
}

/* For CKTdoJob(): a run begins, with `reset` not 0, or one that was
 * stopped goes on. One that begins knows no name. One that goes on has
 * the names and the descriptors that it stopped with, unless the table
 * is that of another circuit. */
void OSDIrunBegin(CKTcircuit *ckt, int reset) {
  if (reset || ckt != files_ckt) {
    forget_files();
  }
  files_ckt = ckt;
}

/* For CKTdoJob(): the run ends or stops, whichever way. What the
 * instances hold is of an evaluation that no point has accepted: it is
 * dropped. A close that was accepted is carried out, and every file is
 * written out and closed. The names and the descriptors stay for a run
 * that goes on. */
void OSDIrunEnd(CKTcircuit *ckt) {
  for (int type = 0; type < DEVmaxnum; type++) {
    GENmodel *head = ckt->CKThead[type];

    if (head && ft_sim->devices[type]->registry_entry) {
      osdi_display_model(head, false);
    }
  }
  osdi_file_closes();
  for (uint32_t i = 0; i < num_files; i++) {
    close_stream(&files[i]);
  }
}
