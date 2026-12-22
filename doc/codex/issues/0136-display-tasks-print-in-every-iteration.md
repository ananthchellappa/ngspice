# Issue: $strobe, $display, $write and $monitor of a Verilog-A Module Print in Every Iteration, Also of Rejected Steps

## Status

Resolved on 2026-12-21 on branch `ver_55`, on top of commit
`91b914044`: the loader in `src/osdi` (`osdicallbacks.c`, `osdiload.c`,
`osdiaccept.c`, `osdievent.c`, `osdisetup.c`, `osdidefs.h`), its
interface `src/include/ngspice/osdiitf.h`, one call at the end of
`CKTop()` in `src/spicelib/analysis/cktop.c`, and two calls around the
alternation of `EVTop()` in `src/xspice/evt/evtop.c`, all three under
`#ifdef OSDI`. `src/osdi/osdi.h` and `dctran.c` are as they were.

**The defect was on file already**, as issue 0094
(`0094-a-display-task-prints-in-every-iteration.md`), reported on
2026-12-12 and open since. This file was begun as if the defect were
new, and is the record of the change: the measurements, the mechanism
and the tests. 0094 keeps the first report, is resolved by this change,
and goes through its own six acceptance criteria against it.

**What a display task prints is not what upstream prints any more.**
Upstream ngspice 45.2 prints every text of a module when the module
hands it over, in every iteration: run here on 2026-12-21 on the
transient of the Summary, it has 71 lines of each task for the 22 rows
of its plot. From this change on

- `$strobe`, `$display`, `$write` and `$monitor` print once for each
  point that an analysis accepts;
- `$debug` prints in every iteration, as before: it is the task for a
  line in every iteration;
- `$info`, `$warning`, `$error` and `$fatal`, a text that could not be
  formatted, and a text that comes from the set-up of a model or of an
  instance print when they come, as before;
- each of these, and `$debug`, is written in one call, the name of the
  instance with the text, where the name and the text were two calls
  and two threads wrote their lines into each other.

The form of a line, `OSDI <instance>: <text>`, is the same. Nothing was
sent upstream.

## Summary

`disptask.va` of `tests/osdi` has a module `dispdio`: 100 Ohm in series
with a branch like a diode with a capacitance
(`I(x,c) <+ is*(limexp(V(x,c)/$vt)-1) + ddt(cj*V(x,c))`), and in its
analog block one task of each kind with `$abstime` in 16 digits: TS
(`$strobe`), DS (`$display`), WS (`$write`), MS (`$monitor`) and DG
(`$debug`, which has what `analysis()` returns as well, as the sum of
`analysis-values.cmd`). `display-accept.cir` puts one instance behind a
sine of 5 V at 50 MHz. `tran 1n 7n 0 1n` on the staged build of
`91b914044` (sha256 `c505d28f...`):

- the plot has 22 rows, the run rejected 2 timepoints and made 71
  iterations, 68 of the transient and 3 of its operating point;
- each of the five tasks printed 71 lines: 2 or 3 for an accepted
  timepoint (2 at 15 of the 22 rows and 3 at 7 of them, time 0 among
  these);
- the lines have 24 different times for 22 rows: 16 lines of each task
  have the time 7.572105780311311e-10 and 4 the time
  1.322988492838438e-09, which are the two timepoints that the
  transient solved and then rejected, and no row of the plot.

The deck with two instances (`display-accept-two.cir`) has 23 rows and
72 lines of each task of each instance, with KLU and with Sparse.

The other analyses, lines of each of the four tasks before and after
the change (`display-accept-points.cir`, the module behind 50 Ohm;
`$debug` printed the first number before and prints it now):

    analysis                                   before  after
    op                                              9      1
    dc vin 0 1 0.1, 11 rows                        36     11
    the same under ngbehavior=hs                   46     11
    ac                                              9      1
    noise                                           9      1
    pz                                              9      1
    tf                                              8      1
    sens, DC                                       18      1
    sens, AC                                       30      1
    tran ... uic, 25 rows                          67     26
    op, by gmin stepping                           31      1
    op, by source stepping                         47      1
    op, by a transient (optran)                   216      1
    tran with its operating point by optran       283     22
    op that fails (display-accept-fail.cir)        80      0

With two instances on two threads (`num_threads=2`,
`osdi_threads_from=1`) the old loader also wrote the lines of two
instances into each other, `OSDI n1: OSDI n2: DS 5.600000000000000e-12`
and the rest on the next line: the name and the text are two calls, and
each thread printed for itself. With the display tasks held back that
was left for the lines of `$debug` and of the other levels: of the 72
lines that each instance has in a transient of
`display-accept-threads.cmd`, 3 to 9 were
`OSDI(debug) n1: OSDI(debug) n2: DG ...`, with a line `DG ...` without
a name behind each.

A circuit with XSPICE event-driven instances finds its operating point
by analog and event-driven passes in turn. `display-accept-mixed.cir`
has `dispdio` between the nodes a and c behind 50 Ohm and 0.7 V; an
`adc_bridge` reads a, an inverter follows it, and a `dac_bridge` holds
c at 0 V or at 0.2 V. The first analog pass has c at 0.2 V and
0.4998775 V across the module; the second, with which the passes end,
has c at 0 V and 0.6779722 V, which is what the plot of the operating
point has. Lines of `$strobe` of an `op`, an `ac`, a noise and a DC
sensitivity analysis of it:

    printed when they come      every iteration of both passes: 17
    (the build of 91b914044)    lines, 26 in the sensitivity analysis
    printed where the first     1, "v=4.998775e-01": the first pass,
    CKTop() returns             and nothing of the operating point
    now                         1, "v=6.779722e-01"

With the bridge switching between 0.68 V and 0.69 V
(`display-accept-mixed-fail.cir`) every pass converges and the passes
never end; the analysis fails with "Too many analog/event-driven
solution alternations". The build of `91b914044` printed 21 lines of
each task for it. Printed where the first `CKTop()` returns, it had the
one line of its first pass. Now it has none.

## Impact

A module that reports what it does at a timepoint, which is what
`$strobe` is for, reported the iterations instead: several lines for a
point, with the values of iterations that did not solve it, and lines
for timepoints that the step control threw away, so that the times of
the lines do not go up and some of them are in no plot. An operating
point by gmin stepping, source stepping or optran printed tens to
hundreds of lines for its one point. A log of such a run cannot be
compared with one of another simulator, and a count of lines says
nothing. The Verilog-AMS LRM 2023, 9.4.6: "All the display tasks,
except $debug, shall not display output unless an iteration has been
accepted."

No result of a simulation was wrong.

## Root Cause

`osdi_log()` in `src/osdi/osdicallbacks.c` is the callback that a
module calls with the text of a task and its level. It printed every
text at once, whatever the level. The module calls it from `eval()`,
and `OSDIload()` calls `eval()` for every instance in every iteration
that an analysis makes: of an operating point, of gmin and source
stepping, of a timepoint that is rejected afterwards, of every
timepoint of the transient that only looks for an operating point
(`optran.c`), of the load that linearizes an operating point
(`MODEINITSMSIG`), and `osdisetup.c` calls it for every parameter of a
sensitivity analysis. Nothing in the loader knew of a text once it was
printed, and nothing told the callback whether the iteration it was
called in would be accepted: that is known only afterwards. The handle
that the callback gets, `OsdiNgspiceHandle`, named the instance and no
place to keep anything.

## Acceptance Criteria

- In a transient with rejected timepoints each of `$strobe`, `$display`,
  `$write` and `$monitor` in the analog block prints exactly one line
  for each row of the plot, in the order of the module, with the time
  of that row, time 0 included, and no line with another time.
- `$debug` prints one line in every iteration.
- An operating point prints one line of each, however it is found: by
  iteration, gmin stepping, source stepping or optran. An operating
  point analysis that fails prints none.
- A DC sweep prints one line for each point, also where `CKTop()` finds
  every point.
- An ac, noise, pz, tf or sensitivity analysis prints the one line of
  its operating point.
- In a circuit with XSPICE event-driven instances an op, ac, noise or
  sensitivity analysis prints the one line of each task with the values
  of the operating point, which is the last of its analog passes, and
  nothing of an earlier pass; a transient and a DC sweep print as in any
  other circuit; an analysis whose passes do not end, or whose first
  pass has no solution, prints none. A task in the statement of an
  event prints there if the statement ran in the last evaluation of
  that pass; that it ran for an `above()` event of an earlier pass was
  not a matter of the display tasks (Not Changed), and issue 0137 has
  cured it.
- Two instances print instance after instance at each point, in the
  order of the simulator's lists of models and instances, in which the
  last of a deck comes first (n2 ahead of n1), also where two threads
  evaluate them.
- A line of `$debug`, and of every other level, is whole with two
  threads: one for each instance in every iteration, none with the
  names of two instances and no text without a name. With one thread
  every message has the bytes that it had.
- The counts are the same in a second analysis of a session and behind
  `reset`, with KLU and with Sparse.
- At a point where an event occurs, each task prints once. A run that
  stops at a breakpoint or ends by `$finish` has printed the lines of
  its last point before it says so, and a `resume` prints the others.
- The tests of `tests/osdi` that use display tasks pass, each for what
  it is to hold.
- valgrind reports no error and no block of the held texts as lost.

## Resolution

**The instance holds the texts of its last evaluation.**
`OsdiExtraInstData` has a list `held` (array, `num_held`, `cap_held`),
and the handle of an evaluation has `holder`, the way to it.
`osdi_log()` puts a text of level `LOG_LVL_DISPLAY` without
`LOG_FMT_ERR` that comes through such a handle into that list and
prints nothing. `osdi_eval()` drops what the instance holds before it
calls `eval()`, so that only the texts of the latest evaluation are
ever held. A handle of a set-up (`setup_model`, `setup_instance`) has no
`holder`, and its texts are printed at once as before, as is every text
of another level, one with `LOG_FMT_ERR`, and nothing for a quiet
handle.

**An accepted point prints them**, in the order of the models and of
their instances, and empties the lists. Three places, and each point
comes to one of them:

- `OSDIaccept()`, which `CKTaccept()` calls for every accepted timepoint
  of a transient, time 0 included (`dctran.c`, `dcpss.c`);
- `OSDIsweepAccept()`, behind every solved point of a DC sweep, now
  for every module and not only for one that keeps something from point
  to point;
- `OSDIopEnd()`, new, which `CKTop()` calls where it returns, for every
  other operating point. It prints if the search has found the point
  and its mode is neither `MODETRANOP` nor `MODEDCTRANCURVE`: the
  operating point of a transient is accepted by `CKTaccept()` at time 0
  and a point of a sweep by `OSDIsweepAccept()`, and each would be
  printed twice. If the search has failed, it drops what is held.

**A circuit with event-driven instances** has its operating point found
by `EVTop()` (`src/xspice/evt/evtop.c`) in the place of `CKTop()`: an
event-driven pass (`EVTiter()`), an analog pass, and so on until no
output of the event-driven part changes. The first analog pass is
`CKTop()`; a later one is `NIiter()` from the solution of the pass
before, with `CKTopEvents()` behind it, or `CKTop()` again where that
does not converge. Only the pass that this ends with is the operating
point, and `OSDIopEnd()` at the end of the first `CKTop()` cannot know
whether another follows. So `EVTop()` says so: it calls
`OSDIevtopBegin()`, then the alternation, which is its body as it was
and now a function of its own in that file (`EVTop_alternate()`), then
`OSDIevtopEnd()` with the mode it was given and what the alternation
returned. The alternation returns from seven places, among them the
failure of an event-driven pass or of the first `CKTop()` and the end
that `noopalter` makes behind the first analog pass; the second call
is behind all of them. Between the two calls a
flag `alternating` is set (`osdicallbacks.c`, beside `searching`), and
while it is set `OSDIopEnd()` leaves what the instances hold where it
is: the evaluations of the next pass drop it. `OSDIevtopEnd()` clears
the flag and does what `OSDIopEnd()` does for a search that stands
alone (`op_display()` in `osdiaccept.c` is the part that the two
share): it prints what the instances hold, the lines of the last
evaluation of the last pass, for the analyses that have the operating
point for themselves, leaves it to `CKTaccept()` and
`OSDIsweepAccept()` for a transient and a sweep, and drops it where
`EVTop()` has failed. `OSDIanalysisStart()` clears the flag as it
clears `searching`. Without `OSDI` the file compiles to the machine
code that it compiled to before (the two disassemblies of the one
file, built with `-O2` as the tree is, are the same).

**Events.** An event that occurs at an accepted point has its instance
evaluated once more (`occur()` in `osdievent.c`). That evaluation drops
what the iteration held, as every evaluation does, and holds the texts
of the analog block again, with those of the statement of the event.
At a timepoint `occur()` prints them when the evaluation is done, ahead
of the note of a `$finish` or `$stop` of that statement, and
`osdi_events_accept()` prints for an instance without an event in its
place in the list; so the lines of a timepoint at which the run stops
or ends are out before the run says so. At an operating point and at a
point of a sweep the events run in `OSDIopEvents()`, inside `CKTop()` or
ahead of `OSDIsweepAccept()`, and the one print behind them has the
lines of the last evaluation.

**What is not accepted is dropped** by the next evaluation, or where
the instance goes: the iterations of gmin and source stepping, a
timepoint that is rejected, the look-ahead calls (their handle is
quiet), the evaluations of a sensitivity analysis, the load that
linearizes an operating point. The timepoints of optran are accepted
by `CKTaccept()` as those of a transient are, with the time at 0 and in
the modes of a transient: a flag `searching` makes an accept during a
search drop. It is set from `OSDIopBegin()` to `OSDIopEnd()`, which is
all of `CKTop()`, and from an `OSDIopEvents()` that has found an event
to the one that finds none: `CKTopEvents()` solves such a point again,
with the whole search if it has to, and a DC sweep and `EVTop()` call
it without `CKTop()`. `OSDIanalysisStart()` clears it too, for a search
that a signal has left. `free_setup_data()` frees the list, so that
`reset`, `remcirc`, a new deck and the end of the program leave
nothing.

**A text is freed once**, by `free_text()`, which is the `free()` of
before with its condition (not on Windows and Cygwin): where it is
printed, at once or at an accept, and where it is dropped.

**Threads.** `OSDIload()` has each instance evaluated by one thread.
`osdi_log()` writes to the list of the instance of its handle and to
nothing that is shared; the array grows through `trealloc()`, which any
thread may call; `searching` is written and read outside the parallel
region. The lists are printed by the thread that accepts, so the lines
of the display tasks are whole and in the order of the lists of the
circuit, in which the last model and the last instance of a deck come
first, with any number of threads. A module without display tasks costs one test
of `num_held` in an evaluation.

**Every other message is one write.** `osdi_log()` printed the name of
the instance with one `printf()` or `fprintf()` and the text with the
next, and between the two calls of one thread another thread wrote its
own. It now picks the words of the level and the stream first and
writes name and text with one `fprintf()`, which the C library keeps
whole in its stream: `$debug`, the display level where it is printed
at once, `$info`, `$warning`, `$error`, `$fatal`, and the form of a
text that could not be formatted (`failed to format"..."`). The bytes
and the stream of each are what they were: `log-messages.cmd`,
`display-accept-tran.cmd` and `fatal-load.cmd` print the same bytes
with the loader of before and with this one (compared without the
lines of the prompt). The one thing that moved is a level that the
interface does not have (6 or 7 in the three bits of the level, which
no compiler writes): its name went to the standard error and its text,
with no colon between, to the standard output; both now go to the
standard error.

**Tests**, `tests/osdi`, each failing on the staged build of
`91b914044` and passing on the changed build; library
`disptask_compact.osdi` of `disptask.va` (see `README` there):

- `display-accept-tran.cmd`: the transient above. Before: "strobe has
  printed 71 lines for 22 rows". After: 22 of each task, each with the
  time of its row, and 71 of `$debug`. The line of `$debug` has the
  sum of `analysis-values.cmd` and `analysis("ic")`:
  `display-accept-tran.once` has the one line `sum=24 ic=1`, the first
  load of the first timepoint, and `display-accept-tran.absent` any
  other sum than that and 8, in whichever iteration (70 lines
  `sum=8 ic=0`).
- `display-accept-points.cmd`: the table above, and the voltage of each
  row of the two sweeps in the line of that row.
- `display-accept-again.cmd`: two instances, blocks of eight lines, in
  two transients of a session and one behind `reset`, with KLU and with
  Sparse: 23 rows and 184 lines in each of the six.
- `display-accept-threads.cmd`: the same on two threads. Before, some
  550 lines for 23 rows, and those of two instances in one another. It
  also holds the lines of `$debug`: as many whole lines of each
  instance as the transient has iterations (`rusage totiter`), 72 and
  72 in 72, none with the names of two instances and no text without a
  name. With the name and the text in two calls: "klu, first transient:
  7 lines of debug have the names of two instances and 7 texts of debug
  have none" (3 and 3 in a second run).
- `display-accept-mixed.cmd`, in a build with XSPICE: the circuit with
  event-driven instances of the Summary. An op, an ac, a noise and a DC
  sensitivity analysis print one line of each task, and the line of
  `$strobe` has the voltage of the operating point as the plot has it
  (`op1`, and `op2` and `op3` with `keepopinfo`); a transient one line
  for each of its 78 rows, with the time and the voltage of the row; a
  sweep one for each of its 7 rows, with the voltage of the row; an op
  under `noopalter` the line of its one pass, 0.4998775 V, which the
  test holds to be more than 0.1 V from the operating point, so that
  the lines above are not those of the first pass; the op whose passes
  do not end and one whose first pass has no solution
  (`display-accept-mixed-nopoint.cir`) none; behind these a circuit
  without event-driven instances one line, and the mixed one one line
  again, behind `reset` and with KLU. Printed where the first `CKTop()`
  returns: "0 op: 1 lines of strobe have another time or voltage than
  the point that they are the lines of; the first of them has 0.499878
  V. The operating point of display-accept-mixed.cir has 0.677972 V
  across n1 and its first analog pass 0.499877 V". The test loads
  `digital.cm` from the build tree, by a path from the build directory
  of `tests/osdi` that is the same in a build inside the source tree,
  and stands in the list of tests under `if XSPICE_WANTED`: the driver
  has no way for a test to be skipped but for the platform.
- `display-accept-events.cmd`: `dispev`, a task in the analog block
  (EU) and one in the statement of `above()` (EA) and of `timer()` (ET);
  an op, a sweep up and down, a transient, one that `stop after 12`
  stops and `resume` continues, one that `$finish` ends, and a sweep
  under `ngbehavior=hs`. Before, the op printed 6 lines of EU and 3 of
  EA for each instance; after, one of each. And a transient with `uic`
  (`display-accept-events-uic.cir`, the input an initial condition):
  nothing is solved at time 0, so the event of `above()` occurs where
  time 0 is accepted and the instance is evaluated once more there. It
  holds which of the two places prints the operating point of a
  transient: 64 rows and 65 lines of EU for each instance, the first
  at time 0. A loader whose `OSDIopEnd()` prints for every mode prints
  that line twice, ahead of the evaluation of the event and behind it.
  Tried with a switch that was put into `OSDIopEnd()` for the check and
  taken out again: "7 tran-uic: the task of the analog block has
  printed 66 lines for n1 and 66 for n2, expected 65 of each". The five
  tests as they were without this run all passed on such a loader:
  where the event of a first point occurs inside `CKTop()`, no
  evaluation follows at the accept, and a line that was printed too
  early is gone there.

Expectations of two older tests recorded lines of iterations that were
not accepted. They were changed with the reason beside each line, and
what they held is held again by lines of `$debug`, see below:

- `initstep-list.once` had the lines `ac t=0 in=0`, `tran t=0 in=0`
  and `noise t=0 in=0` of n1 and n2 once each: the first iteration of
  an operating point, at 0 V. They are now the same statements without
  the value, once in the whole run, and `initstep-list.absent` has the
  line of the first iteration.
- `analysis-values.once` had 13 lines of loads that are no accepted
  point: the load that linearizes (sums 19 and 23 of n2), the first
  load of the first timepoint (sum 24, `ic=1`) and first iterations at
  0 V. Four of them are kept in the form of the accepted point, and
  `analysis-values.absent` has the others. What `analysis()` returns in
  the load that linearizes is held as before by the outputs that the
  test reads (`@n2[asum]`). The sum 24 and `ic=1` of the first load of
  the first timepoint went to `$debug` of `dispdio`:
  `display-accept-tran.once` has that line once, for a module that does
  not wait for `INITIAL_STEP` (in a timepoint a module that waits is
  told the same, `osdi_sim_info()`).

**What the two tests saw of an evaluation that is no accepted point**
they see by `$debug`. A line of `$strobe` is now that of an accepted
point alone, and the two tests had held more by the lines of the other
evaluations: the first iteration of a solve, at an input of 0 V
(`initstep-list.once`: a statement under `@(initial_step("ac"))`,
`("tran")` or `("noise")` runs in the first iteration of one operating
point of the run, that of its own analysis; `analysis-values.once`:
`anawait` is told "ac" in the first iteration of one operating point
and "noise" in that of one, and both modules "tran" alone in that of
one), the iterations between the first and the last (`.expect` and
`.absent` of both), the load that linearizes an operating point and
the first load of the first timepoint (`analysis-values.once`). So
every statement of `isteplist.va` and both modules of `anavals.va` got
a `$debug` with the text of the `$strobe` beside it, the two libraries
`isteplist_hs.osdi` and `anavals_hs.osdi` were built again, and each of
the six files has, behind the lines of `$strobe`, every expectation
that it had before this change in the form of `$debug`
(`^OSDI(debug) n1: ...`): 20, 18 and 6 for `initstep-list` and 16, 22
and 13 for `analysis-values`, the 6 lines that `initstep-list.once`
and the 13 that `analysis-values.once` had lost among them. With the
libraries of before the two tests fail on them ("nothing printed
matches: ^OSDI(debug) n1: any t=0 in=0\.1$", 20 and 16 such lines).

The libraries were built with OpenVAF-Reloaded at `8b4e5e93`, with the
command lines that `tests/osdi/README` has for them (`--target_cpu
generic -s`), twice in two directories with the same bytes each time;
the ones before were builds of `8ea6a5ae`. What the later compiler
changes for the tests was looked at first, with the sources as they
were: the four tests that load one of the two files
(`initstep-list.cmd`, `infotimes-kinds.cmd` and `sens-ac-bias.cmd` the
first, `analysis-values.cmd` the second) pass and print the bytes that
they print with the files of `8ea6a5ae`. With the `$debug` lines in the
sources they pass and print those bytes and the lines of `$debug`, 92,
32, 176 and 278 of them. The module flags of the four modules are as
they were (5 and 7, 5 and 1; `README`).

`tests/osdi` has 153 tests in a build with XSPICE, 147 of before and
the six `display-accept-*.cmd`, and all pass. Under valgrind a run with transients, `reset`, `remcirc`, a
stop and a `resume`, `$finish`, the small-signal and sensitivity
analyses and a failing operating point has the same loss records with
the old and the new loader, 420 bytes in 16 blocks that are ngspice's
own, and no block at its end, lost or reachable, that was allocated
under the library. A run that a signal ends while two instances hold
texts has them in the report, eight texts and two arrays, so they
would have been seen. The same was looked at for the circuit with
event-driven instances: the analyses of `display-accept-mixed.cmd`,
the two that fail among them, with `reset` and `remcirc` behind them.
No invalid read or write, no block with a frame of the library at the
end, lost or reachable, and the loss records of the loader that prints
where the first `CKTop()` returns: 415 bytes in 8 blocks with 1,108
bytes behind them, ngspice's own.

## Not Changed

- `$debug` and the levels of `$info`, `$warning`, `$error` and `$fatal`
  print from the thread that evaluates. Each line is whole now, but
  with two threads the lines of two instances come in the order in
  which the threads write them, which is not always that of the
  circuit, and a line of the standard error (`$warning`, `$error`,
  `$fatal`) stands among those of the standard output where the two
  streams put it.
- Within one evaluation the lines of the display tasks now come behind
  the lines of the other levels of that evaluation, whatever the order
  of the statements: the first are held, the others are printed when
  they come.
- A named event that the statement of an event triggers has the
  instance evaluated again for the same timepoint, and each of these
  evaluations prints what it held: a task in the analog block prints
  once for each of them. `initstep-named.cmd` relies on seeing each
  evaluation.
- A line is printed for each timepoint that the transient accepts, also
  where the plot has no row for it. With `uic` the timepoint 0 is
  accepted and prints: one line more than rows. With a `tstart` the
  timepoints ahead of it are accepted and print: `tran 1n 3n 2n 1n` on
  `display-accept-points.cir` has 2 rows and 19 lines of each task.
- At an operating point and at a point of a sweep the note of a
  `$finish` or `$stop` in the statement of an event comes ahead of the
  lines of that point; at a timepoint it comes behind them.
- In a circuit with XSPICE event-driven instances a pole-zero
  analysis, a transfer function and a distortion analysis do not call
  `EVTop()`: they look for their operating point with `CKTop()` alone
  (`pzan.c`, `tfanal.c`, `distoan.c`), with the event-driven nodes as
  the set-up left them, and print where that returns, as in any other
  circuit. That is the operating point these analyses work with; it is
  not the one of an `op` of such a circuit. Read, not run.
- In a circuit with XSPICE event-driven instances an `above()` event
  that has occurred in an earlier analog pass of `EVTop()` stays
  occurred: a later pass is `NIiter()` and `CKTopEvents()` with no
  `OSDIopBegin()` ahead of it, so the statement of the event runs in
  every evaluation of that pass, and a task in it prints at the
  operating point, also where the expression is not positive there.
  `dispev` with `vth=0.75` on a node that the first pass has at
  0.863636 V and the operating point at 0.636364 V (0.7 V through 50
  Ohm, 1 kOhm to the output of a `dac_bridge` that an `adc_bridge` and
  an inverter drive from that node) prints for an `op`
  `OSDI n1: EU 0.000000000000000e+00 in=0.636364` and
  `OSDI n1: EA 0.000000000000000e+00 in=0.636364`. The second line is
  what the last evaluation held, once and with the voltage of the
  operating point, as this change has it; that the statement ran there
  is the fault. It is older than this change, the build of `91b914044`
  has the line in each of the three evaluations of the last pass, and
  it is not one of the display tasks alone: what such a statement
  assigns is in the operating point too. Issue 0137
  (`0137-an-above-event-of-an-earlier-analog-pass-stays-at-the-operating-point.md`)
  has it with its measurements and has cured it since: a later pass
  begins with no event occurred, the `op` above prints the line EU
  alone, and `tests/osdi/above-mixed.cmd` holds a task in the statement
  of an event in such a circuit. An event whose expression is
  positive in the last pass only prints its line once, which is right
  (the same circuit with `vth=0.5` and an output of 0 V and -5 V: the
  first pass at 0.409091 V, the lines EU and EA with `in=0.636364`).
- `EVTop()` calls `CKTop()` once more where a later analog pass does
  not converge by `NIiter()` alone. The lines are then those of that
  search, once, by the same two calls. Read, not seen: `NIiter()`
  gives every call 100 iterations or more, so a small `itl1` does not
  bring it about. The `sp` and `stb` analyses call `EVTop()` as `ac`
  does and were not run on such a circuit here.
- The comments of `logmsg.va` and `vecparam.va` still say that a task in
  the analog block, or under `@(initial_step)`, prints in every
  iteration. The sources are those of committed libraries and were left
  as they are.
