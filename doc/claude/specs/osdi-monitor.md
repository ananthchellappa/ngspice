# `$monitor` and `$fmonitor` of a Verilog-A module: a line where a value has changed

Status: the simulator's half is built and is described here as it is,
2026-12-22. `$monitor` and `$fmonitor` show their text for an accepted
point only "if the variable or an expression in the argument list
changes value compared with the last accepted step", `$abstime` and
`$realtime` left out (Verilog-AMS LRM 2023, 9.4.1 and 9.5.2). Which
point is accepted and what a task showed last is the simulator's
knowledge. A library whose compiler hands such a task over for that
has one more entry, `osdi_monitor`; the simulator fills it, compares
and remembers. The contract of the entry is the comment "$monitor and
$fmonitor" in `src/osdi/osdi.h`; what the simulator does is in
`src/osdi/osdicallbacks.c` ("The lines of $monitor").

| | |
| --- | --- |
| built | the entry `osdi_monitor` of a library is filled by name, as `osdi_log` is; a library without it is loaded and prints as before (section 1) |
| built | a call takes the way of the text of `$strobe` or `$fstrobe` and is held by its instance until the point is accepted (section A) |
| built | at the accept the text is shown if nothing is remembered for the call or the bytes of its values differ, and dropped otherwise; a dropped `$fmonitor` does nothing to a file (section B) |
| built | a call is known by its instance, the number of its task and its place among the calls of that task in one evaluation: a task in a loop, two tasks with one list, a task that a point does not reach (section B) |
| built | what was shown is forgotten where an analysis begins, and kept from point to point of a DC sweep, over a rejected timepoint, behind a stop and where the module is set up again (section C) |
| built | the evaluations for an event print and remember each by itself; the timepoints of the transient that looks for an operating point remember nothing (section D) |
| built | two threads that evaluate instances do not write into each other's list; nothing is left behind by `reset`, `remcirc`, a run that is left stopped, `quit` (sections E and F) |
| not built | a `$monitor` that the compiler has moved to the set-up of the instance: it comes through `osdi_log()`, is printed where the set-up prints, once for a run, and once more wherever the set-up says something new (section 2) |
| not built | anything for a library without the entry: its `$monitor` prints at every accepted point, as `$strobe` does (section 1) |
| not run | the shared library (`libngspice`): its part is read in the code, see section F |

## 1. What a library asks of the simulator

A library in which a `$monitor` or `$fmonitor` can run in an
evaluation has one more global pointer beside `osdi_log`, which is
NULL in the file. The simulator fills it by name when it loads the
library (`INIT_CALLBACK` in `load_object_file()`,
`src/osdi/osdiregistry.c`); a library without it is loaded as before.

```
void (*osdi_monitor)(void *handle, uint32_t file, uint32_t descriptor,
                     char *msg, uint32_t site, const void *key,
                     uint32_t key_len);
```

The module calls it once for each execution of the task in an
evaluation, in the place of the call that `$strobe` or `$fstrobe`
makes:

- `file` is 0 for `$monitor` and 1 for `$fmonitor`; `descriptor` is the
  first argument of `$fmonitor` as the module has it.
- `msg` is the text that `$strobe` makes of the list, with its end of
  line, allocated with malloc() for the simulator, which frees it in
  every case.
- `site` is the number of the task in the module, fixed when the module
  is compiled. A task in a loop that runs when the module runs is one
  number that is called several times in one evaluation.
- `key` and `key_len` are what the simulator compares: bytes that are
  the same in two calls of a task exactly when no value of the list has
  changed, an argument that is `$abstime` itself left out, and for
  `$fmonitor` with the descriptor in front. They are good for the call
  only. The simulator compares the length and the bytes and never reads
  them.

Where the pointer is NULL the module makes the call that it made
before there was such an entry, `osdi_log()` or `osdi_fwrite()` with
the level of the display tasks, and so does a library of a compiler
that has no such entry: the text is then shown at every accepted point,
as that of `$strobe`. The committed libraries `disptask_compact.osdi`
and `filetask_compact.osdi` are such ones.

## A. A call

`osdi_monitor()` takes the way of the call that it stands for, in
every state of the handle: `osdi_log(handle, msg, LOG_LVL_DISPLAY)`
for `$monitor` and `osdi_fwrite(handle, descriptor, msg,
LOG_LVL_DISPLAY)` for `$fmonitor`. It makes that call. So

- through the handle of a call that looks ahead the text is freed and
  nothing is said;
- through the handle of a set-up the text is kept back or printed, as
  every text of a set-up is (doc/codex/issues/0138), with no
  comparison; no compiler calls the entry from there;
- in an evaluation the instance holds the text in its list, as a text
  of a display task for `$monitor` and for a `$fmonitor` whose
  descriptor is the standard output alone (1 or 32'h8000_0001), and
  with its descriptor as a text of a file task otherwise
  (doc/claude/specs/osdi-file-tasks.md, section C).

Where the instance now holds the text, the entry of its list is marked
as one of `$monitor` and gets the number of the task and the
simulator's own copy of the key. Everything that holds for a held text
holds for it: the next evaluation of the instance drops it, a point
that is given up drops it, and its turn comes where the point of its
evaluation is accepted, in the order in which the module made the
entries.

## B. The accept

Where the point is accepted (`osdi_display_accept()`), an entry of
`$monitor` is shown or dropped. It is held against what the same call
showed last. A call is known by three things:

- the instance;
- the number of the task;
- how many calls of that task stand before it in the list of the
  instance, which is the calls of one evaluation.

If nothing is remembered for the call, or a key of another length or
with another byte, the text goes where a held text goes: it is printed
as `OSDI <instance>: <text>`, or written to what its descriptor names.
The key is then what is remembered for the call. Otherwise the entry
is dropped: nothing is printed or written, the text is freed, and
nothing is done to a file for it (a file that the stop of a run has
closed is not opened again for a line that is not written).

What follows from that:

- A task shows its text at the first accepted point of an analysis
  that reaches it, and then at each accepted point at which a value of
  its list is not the one that the task showed last. A value that
  changes and comes back shows two lines.
- A task whose list has no value, a text alone or `$abstime` alone,
  shows one line in an analysis. An expression that contains
  `$abstime` is a value like any other.
- Two tasks with the same list are two tasks: each shows its lines.
- A task in a loop is remembered turn by turn. A turn that an
  evaluation does not come to keeps what it showed.
- A task that an accepted point does not reach, as one under a
  condition, keeps what it showed: where it is reached again with the
  same values it shows nothing.
- `$fmonitor` whose descriptor names another file than at the point
  before writes its line there, although no value has changed, and
  writes one more where it comes back to the first file.
- Reals that differ in one bit differ; what counts as the same is the
  library's matter.

## C. Where what was shown is forgotten

What is remembered belongs to the instance (`mon_sites` of
`OsdiExtraInstData`). It is forgotten for every instance of every
Verilog-A module where an analysis begins (`OSDIanalysisStart()`,
which `CKTdoJob()` calls for each analysis of a run that begins). So

- each analysis of a `run` with several cards, and each analysis
  command, begins with a line of every task that it reaches: an
  operating point and a transient behind it both show the task;
- the operating point inside an ac, noise, pz, tf or sensitivity
  analysis is the one accepted point of that analysis: one line.

It is kept

- from one point of a DC sweep to the next, and from one value of an
  outer sweep to the next;
- over a timepoint that is solved and then rejected, an iteration and
  a search that fails: their calls are dropped where the next
  evaluation comes, and they are held against nothing and remembered
  nowhere;
- where a transient that was stopped goes on (`resume`):
  `OSDIanalysisStart()` is not called there, and nothing is shown
  again;
- where the module is set up again in the course of an analysis: for
  a parameter that `alter` has given an instance of a stopped run, for
  a point of a sweep of the temperature and for a schedule of the
  temperature. A task that shows the parameter shows the new value at
  the next accepted point.

It is freed with the list of the instance (`osdi_display_free()`):
where the circuit is deleted and where its set-up is undone
(`OSDIunsetup()`), which every run does where it begins, ahead of
`OSDIanalysisStart()`.

## D. Events, and the search for an operating point

An event that occurs at an accepted timepoint has its instance
evaluated once more there, and a named event that its statement
triggers once more again (`occur()` in `src/osdi/osdievent.c`). Each
of these evaluations is accepted by itself and prints what it held,
and each compares and remembers by itself. So a variable that the
statement of an event changes has a line in the evaluation behind
that statement, at the same timepoint.

The transient that looks for an operating point (optran) accepts its
timepoints, and they are no points of the analysis: what the instances
hold there is dropped, as every display text is, and nothing is
remembered. The operating point that it finds shows its one line of
each task. A circuit with XSPICE event-driven instances, whose
operating point is found by analog and event-driven passes in turn,
prints the lists of the pass that this ends with; the comparison is
made there and nowhere before.

## E. Threads

`OSDIload()` has the instances of a module evaluated by a team of
threads, and `osdi_monitor()` is called from there. It writes to the
list of the instance that its handle names and to nothing else, as
`osdi_log()` does, and copies the key with the allocator that the list
grows by. What is remembered is read and written at the accept, by
the one thread that accepts, instance after instance.

## F. Memory and state

The copy of a key is the simulator's. It is freed where its entry is
dropped, where the entry is found unchanged at the accept, and where a
newer key takes its place; otherwise it is what the instance
remembers. What an instance remembers is freed where an analysis
begins and with the instance (section C). There is no state outside
the instances: a second circuit has its own, `reset` and `remcirc`
take what the circuit had with them, and nothing of one run is in the
next.

Looked for under valgrind on 2026-12-22 (`tests/osdi/README`, "A
message that is not freed"), with two command files and against the
same files on the build before the change: no block is left that has
a frame of the library in its stack, which a copy of a key has, and
the build with the change frees as many blocks more as it allocates
more.

The shared library is read, not run: `ngSpice_Reset()` removes every
circuit (`OSDIdelete()` of each instance), and no variable of the
process holds anything of this.

## 2. What is not built

- A `$monitor` whose arguments are known at the set-up, a constant or
  a parameter outside a condition on a potential, is moved to the
  set-up of the instance by the compiler, as a `$strobe` is. It comes
  through `osdi_log()` with the handle of that set-up and is printed
  where the set-up prints: once where the circuit is set up for a run
  (doc/codex/issues/0138) and once more for each later call that tells
  the module something new. A `run` of a deck with several analysis
  cards sets the circuit up once, so such a task has one line for all
  of them, where a task that comes through the entry has one for each
  analysis. Measured by hand on 2026-12-22 with a module of two such
  tasks, `$monitor("MK k=%d", k)` and one of `$temperature`: one line
  of each for an `op`, for a transient of 59 rows and for the `run` of
  a deck with an `.op` card and two `.tran` cards, and five for
  `dc temp 20 40 10`, which has three points (where the analysis
  begins, at each point, and where the sweep puts the temperature
  back), also for the one whose value never changes. Such a library
  has no entry `osdi_monitor`.
- A library without the entry, of an older compiler, prints its
  `$monitor` and writes its `$fmonitor` at every accepted point.
- The points are those at which a display task prints
  (doc/codex/issues/0136): with `uic` and ahead of a `tstart` a
  timepoint that is no row of the plot is an accepted point, and a
  line of `$monitor` can be that of such a timepoint.
- Nothing is said of a library that hands over a key which changes
  where no value has: the bytes are the library's matter.

## 3. Where the code is

| | |
| --- | --- |
| `src/osdi/osdicallbacks.c`, "The lines of $monitor" | `osdi_monitor()`; `monitor_site()` and `monitor_shows()`, what an instance remembers and the comparison; `osdi_monitor_forget()`, `osdi_monitor_model()`; the accept of an entry in `osdi_display_accept()`; `osdi_display_drop()` and `osdi_display_free()` free the keys |
| `src/osdi/osdidefs.h` | `OsdiHeld` with the mark, the number of the task and the key; `OsdiMonKey`, `OsdiMonSite`; `mon_sites` of `OsdiExtraInstData`; `osdi_monitor_ptr` |
| `src/osdi/osdiregistry.c` | the entry is filled |
| `src/osdi/osdisetup.c` | `OSDIanalysisStart()` forgets for every instance of every module |
| `src/osdi/osdi.h` | the contract, in the words of the compiler's header |

## 4. Tests

`tests/osdi`, with the libraries `monitor_compact.osdi` (of
`monitor.va`: three modules without hidden state) and `monkeep_hs.osdi`
(of `monkeep.va`, compiled with hidden state: a module with a timer
and a named event, and one that opens a file once and keeps the
descriptor); `tests/osdi/README` says how they are built. In both
sources a `$strobe` with the same list stands in front of every
`$monitor` (under a parameter in the module that opens its file
once), so the lines that `$monitor` has to show are known from those
of `$strobe`: the first of a task in an analysis, and then each whose
value is not that of the last line shown. Each test holds that line
by line, in what the run has printed or written to its files, and
beside it the numbers that its circuit gives. Each fails on a ngspice
that does not fill the entry, where every `$monitor` has a line at
every accepted point.

| | |
| --- | --- |
| `monitor-points.cmd` | two instances; `op`, a DC sweep, the operating point of an ac analysis, a transient, an operating point found by a transient, and a transient that rejects timepoints; a value that never changes (one line), one that is another at every point (a line for each), one that changes, stays and changes again, `$abstime` alone and a text alone (one line) |
| `monitor-again.cmd` | three cards of one `run`; a second circuit; the transient again; `stop after 12` and `resume`; the same with `alter` at the stop; `reset`; `remcirc` |
| `monitor-sites.cmd` | a task in a loop of a fixed and of a changing number of turns, two tasks with one list, a task under a condition that is reached in two parts of the run |
| `monitor-file.cmd` | `$fmonitor` to a file, to the file that the input selects, and to the descriptor of the standard output; the two files are read back |
| `monitor-threads.cmd` | two instances with KLU and with Sparse, on one thread and on two |
| `monitor-keep.cmd` | hidden state: a variable that a timer and a named event change, with a line in each evaluation of such a timepoint; `@(initial_step)`; a second transient, a stop and a resume, a DC sweep, `op` |
| `monitor-resume.cmd` | `$fmonitor` to a file that the module opens once, in a transient that is stopped and resumed, with the file removed at the stop: no file behind the resume where the value is the one shown before the stop (a loader that opens the file again for the dropped line leaves an empty one); beside it a `$fstrobe` to such a file has its lines behind the stop and no line of `$fmonitor` with them, and a `$fmonitor` whose parameter `alter` has changed at the stop writes its one line |

The tests of `disptask_compact.osdi` and `filetask_compact.osdi`,
which have no entry, are unchanged: `display-accept-*.cmd` and
`filetask-*.cmd` hold that a `$monitor` and a `$fmonitor` of such a
library have a line for each accepted point.

Not held by a test, and measured by hand on 2026-12-22, each with the
lines of `$monitor` that its lines of `$strobe` give: `alter` between
two transients (the second begins with the line of the new value);
batch mode (the deck of three cards with `ngspice -b`: the lines of its
`run`); a sweep of the temperature of three points and a transient
with a schedule of the temperature (one line of each task whose value
stays, although the module is set up again); a sweep inside a sweep
(one line of such a task for its 8 points); a circuit with XSPICE
event-driven instances (an instance of `mon_val` beside an adc
bridge, an inverter and a dac bridge: `op`, a transient of 78 rows and
a DC sweep of 7 points). And the task that the compiler moves to the
set-up (section 2).
