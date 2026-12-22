# Issue: An `above()` Event of an Earlier Analog Pass Stays Occurred at the Operating Point of a Circuit With Event-Driven Instances

## Status

Resolved on 2026-12-21 on branch `ver_55`, on top of commit
`b42a10f98`: one call in `EVTop_alternate()` of
`src/xspice/evt/evtop.c`, under `#ifdef OSDI`, and the loader behind
it in `src/osdi` (`osdievent.c`, `osdiaccept.c`). `cktop.c`,
`dctrcurv.c` and `dctran.c` are as they were. Test:
`tests/osdi/above-mixed.cmd`.

Two things that showed beside it are older, are not cured here and
have no issue yet ("Not Changed"): what the transient method leaves in
a module that keeps state, in a circuit without event-driven instances
too, and an ac, a noise and an S-parameter analysis that go on behind
a search of the operating point that failed.

Found on 2026-12-21 by the review of the change of issue 0136
(`0136-display-tasks-print-in-every-iteration.md`), where it shows as a
line of a display task, and measured that day on the build with that
change and on the staged build of `91b914044`: the two print the same
bytes for the first deck below and its variants. By the history
of `src/xspice/evt/evtop.c` it is in the fork since `0bf5e3ca7`
(2026-12-09), which made `above()` occur in an operating point; that
build was not run.

## Summary

A circuit with XSPICE event-driven instances has its operating point
found by `EVTop()`: an event-driven pass, an analog pass, and so on
until no output of the event-driven part changes. Only the analog pass
that this ends with is the operating point. An `above()` event of a
Verilog-A module whose expression is positive in an earlier analog pass
has occurred from then on: its statement runs in every evaluation of
the later passes too, and what it assigns is in the operating point,
also where the expression is not positive there.

`abovemode` and `abovehold` of `tests/osdi/above.va` (library
`above_hs.osdi`): a conductance that an event switches from `goff` to
`gon`, and the sample and hold of the Verilog-AMS LRM (5.10.3.2) with a
count of its events. Both watch the node k, a fifth of the output c of
a `dac_bridge`:

    * above() beside event-driven instances
    va a 0 dc 1 ac 1
    r1 a m 1k
    .model md abovemode goff=1m gon=3m
    nm m 0 k md
    vin in 0 dc 0.7
    .model sh abovehold vth=0.5
    nh in k oh ch sh
    rk1 c k 4k
    rk2 k 0 1k
    vs s 0 dc 0.7
    aadc [s] [da] adc1
    .model adc1 adc_bridge(in_low=0.2 in_high=0.35)
    ainv da db inv1
    .model inv1 d_inverter(rise_delay=1n fall_delay=1n)
    adac [db] [c] dac1
    .model dac1 dac_bridge(out_low=0 out_high=5)
    .end

The first analog pass has c at 5 V and k at 1 V, above both thresholds
(0.5 V): the event-driven part has seen no solution yet. The second
pass, with which the passes end, has c and k at 0 V. Beside it, the
analog part alone with a source of 0 V at c
(`vc c 0 dc 0` in the place of `vs` and the three code models), which
is the circuit that the operating point is a solution of:

                                      with the bridge   c a source
    op          v(k)                  0                 0
                v(m)                  0.25              0.5
                v(oh), v(ch)          0.7, 1            0, 0
    ac lin 1 1k 1k        vm(m)       0.25              0.5
    noise v(m) va lin 1 1k 1k
                onoise_spectrum       1.017843e-09      2.035686e-09
    tran 1n 3n  v(m), first and
                last row              0.25, 0.25        0.5, 0.5
                v(oh), v(ch), row 0   0.7, 1            0, 0
    dc va 1 2 0.5         v(m)        0.25 0.375 0.5    0.5 0.75 1

So the conductance is `gon` and the sample and hold has its input on
its output and one event counted, at a point where the node that both
watch is at 0 V.

The other orders of the passes are right, with the same deck and
another `dac_bridge`:

- `out_low=5 out_high=0`, the expression positive in the last pass
  only (k at 0 V in the first, where `option noopalter` shows
  v(m) = 0.5, v(oh) = 0 and v(ch) = 0): v(k) = 1, v(m) = 0.25,
  v(oh) = 0.7, v(ch) = 1;
- `out_low=4 out_high=5`, positive in both passes (k at 1 V and then
  at 0.8 V): the same three values, the event counted once;
- `option noopalter` on the deck above, where the first pass is the
  only one: v(k) = 1 and the same three values.

As a line of a display task: `dispev` of `tests/osdi/disptask.va` with
`vth=0.75` on a node a that the same three code models hold at
0.863636 V in the first pass and at 0.636364 V in the second (0.7 V
through 50 Ohm, 1 kOhm to c). An `op` prints

    OSDI n1: EU 0.000000000000000e+00 in=0.636364
    OSDI n1: EA 0.000000000000000e+00 in=0.636364

and the second line is the task in the statement of
`@(above(V(in) - vth))`, with a voltage below the threshold. The staged
build of `91b914044`, which prints in every iteration, has that line in
each of the three evaluations of the second pass.

## Impact

- The operating point of such a circuit is that of a module whose event
  has occurred, where it has not: 0.25 V for 0.5 V in the circuit
  above. What is linearized there (ac, noise), the transient that
  starts from it, and a DC sweep, which begins with such a point, have
  it too. In the circuit above nothing sets the conductance back, so
  the transient ends as it began and every row of the sweep is off.
- A display task in the statement of the event prints a line at an
  operating point at which the event does not occur.
- It takes both: event-driven instances, and a Verilog-A module with
  `above()` whose expression is positive in an analog pass ahead of the
  last and not in the last. A circuit without event-driven instances
  has one pass, and is right.

## Root Cause

By the code and by the lines above; not looked at in a debugger.

The first analog pass of `EVTop()` (`src/xspice/evt/evtop.c`) is
`CKTop()`. `OSDIopBegin()` clears `occurred` and the trigger of every
event (`osdi_events_begin()` in `src/osdi/osdievent.c`), the point is
solved, and `CKTopEvents()` asks `OSDIopEvents()`: `events_solved()`
sets `occurred` and the trigger of each `above()` event whose
expression is positive in that solution, and the point is solved again
with the statements running. "The triggers stay set for every later
evaluation of the point", for the load that linearizes it.

A later analog pass is `NIiter()` from the solution of the pass before,
with `CKTopEvents()` behind it. Nothing ahead of it clears the events:
`OSDIopBegin()` is called by `CKTop()` alone. So the trigger of the
first pass is still 1 and the statement runs in every evaluation of
the later pass, and `events_solved()` passes over an event that has
`occurred` set, so its expression is not looked at in the new
solution. For the loader the later pass is one more evaluation of the
point of the first pass; it is another solution, with other outputs of
the event-driven part.

Where a later pass does not converge by `NIiter()`, `EVTop()` calls
`CKTop()` again, which does clear the events (read, not run). A named
event is kept in the same two members and is passed over in the same
way (read, not run).

## Acceptance Criteria

1. In the circuit above an `op` has v(m) = 0.5 V, v(oh) = 0 V and
   v(ch) = 0, and an ac, a noise, a transient and a DC sweep analysis
   have what the circuit with the source at c has.
2. An event whose expression is positive in the last pass only, and one
   whose expression is positive in every pass, occur once, as now
   (v(ch) = 1), and `option noopalter` is as now.
3. A display task in the statement of an event prints no line at an
   operating point at which the event does not occur (`dispev` as
   above: the line EU alone).
4. A circuit without event-driven instances is solved as now: the
   tests `above-*.cmd` and `display-accept-events.cmd` of `tests/osdi`
   pass.
5. A test of `tests/osdi` holds 1 to 3 and is shown to fail on the
   build as it is. It needs `digital.cm`, which
   `display-accept-mixed.cmd` shows how to load, and no new library.

## Resolution

### What is changed

- `src/xspice/evt/evtop.c`, `EVTop_alternate()`: ahead of the
  `NIiter()` of an analog pass behind the first, under `#ifdef OSDI`,
  the call `OSDIevtopPass(ckt)` (declared in
  `src/include/ngspice/osdiitf.h` beside `OSDIevtopBegin()`). Without
  OSDI the file compiles to what it did.
- `src/osdi/osdievent.c`, `OSDIevtopPass()`: for every module with
  events what `OSDIopBegin()` does for the events
  (`osdi_events_begin(head, false)`, now through the static
  `begin_point()` that both call): `occurred`, the trigger and
  `event_eval` of each event are cleared, the sign that an expression
  had at the last accepted point of a sweep is kept. So the pass is
  solved with no statement of an event running, and `CKTopEvents()`
  behind it, which was there, finds the events that occur in its own
  solution: `events_solved()` no longer passes over one for a pass
  before.
- The same file and `osdiaccept.c`: what the statement of an event
  asks for, `$finish` or `$stop`, is taken where `EVTop()` returns and
  not behind each pass. `OSDIopEvents()` took it, and named it in a
  line, where no event was new; that part is now
  `osdi_events_requests()`, which `OSDIopEvents()` calls unless
  `EVTop()` alternates and `OSDIevtopEnd()` calls for the pass that
  `EVTop()` has ended with, where it returns 0. Without this the cure
  above would have left a request of the earlier pass standing.
- `OSDIevtopEnd()` also says that no search is on
  (`osdi_display_search(false)`), as `OSDIopEnd()` does for `CKTop()`.
- What the statement of the earlier event assigned. The module of the
  issue is compiled with hidden state: `eval()` reads the state of the
  last accepted point and writes what it assigns to a copy beside it,
  and only `accept()` makes that copy the state (`OSDIaccept()` at a
  timepoint, `OSDIsweepAccept()` at a point of a sweep,
  `src/osdi/osdi.h` at `OsdiEvent`). A module without hidden state
  keeps nothing from one evaluation to the next.

  An iteration accepts nothing. So behind passes that are iterations
  every evaluation of a later pass starts from the state of before the
  first pass, and with the trigger clear it writes that state again:
  that needs no code. It is also why the count was 1 and not 3
  although the statement ran in several evaluations.

  A pass that the transient method finds is another matter (`OPtran()`
  in `optran.c`, which `CKTop()` comes to where the iteration, gmin
  stepping and source stepping have failed, or at once behind
  `optran 0 0 0 ...`): the timepoints of that transient are accepted,
  an event that occurs at one of them has its statement run, and
  `accept()` makes what it assigned the state. So
  `src/osdi/osdiaccept.c` copies the data of every instance of a
  module with events and hidden state before the first timepoint
  inside `EVTop()` is accepted (`keep_evtop_state()`, from
  `OSDIaccept()`), which is what the instances kept where `EVTop()`
  began. `OSDIevtopPass()` puts the copy back ahead of a later pass
  (`osdi_evtop_state_restore()`, declared in `osdidefs.h`), and
  `OSDIevtopBegin()` and `OSDIevtopEnd()` drop it. The copy is of the
  whole of the instance data, as the descriptor does not say where in
  them the state is. Where no transient runs inside `EVTop()`, which
  is every circuit that the iteration solves, nothing is copied and
  nothing is put back.

### Measured

The first deck of this issue, on the build with the change:

                                      with the bridge   c a source
    op          v(k)                  0                 0
                v(m)                  0.5               0.5
                v(oh), v(ch)          0, 0              0, 0
    ac lin 1 1k 1k        vm(m)       0.5               0.5
    noise v(m) va lin 1 1k 1k
                onoise_spectrum       2.035686e-09      2.035686e-09
    tran 1n 3n  v(m), first and
                last row              0.5, 0.5          0.5, 0.5
                v(oh), v(ch), row 0   0, 0              0, 0
    dc va 1 2 0.5         v(m)        0.5 0.75 1        0.5 0.75 1

and `dispev` as above prints for an `op` the one line
`OSDI n1: EU 0.000000000000000e+00 in=0.636364`.

The same deck behind `optran 0 0 0 1n 20n 0`, with which the first
analog pass is found by the transient method ("Note: Transient op
started") and the second by the iteration; `op`, then `tran 1n 3n`,
then `dc va 1 2 0.5` in one session. "Triggers only" is the change
without the copy of the instance data:

                                 b42a10f98   triggers only   now
    op      v(m)                 0.25        0.5             0.5
            v(oh), v(ch)         0.7, 2      0.7, 1          0, 0
    tran    v(m), v(ch), row 0   0.25, 4     0.5, 2          0.5, 0
    dc va   v(ch), every row     6           3               0

The circuit with the source at c, solved by the iteration, has 0.5 V,
0 V and 0. The counts of the two earlier builds grow from one analysis
to the next because of what is said of the transient method under
"Not Changed".

`tests/osdi/above-mixed.cmd` holds criteria 1 to 3 in one circuit with
three chains (the expression positive in the first pass only, in the
last only, in both) against the analog part with sources in the place
of the bridges, which is solved in the same run. On the build of
`b42a10f98` it fails with 60 of its checks. 33 of them are of the
analyses without the transient method, among them

    ERROR: op:v(m) of chain 1 is 0.25 with the bridges and 0.5 with sources in their place
    ERROR: op:v(oh) of chain 1 is 0.7 with the bridges and 0 with sources in their place
    ERROR: op:v(ch) of chain 1 is 1 with the bridges and 0 with sources in their place
    ERROR: noise: onoise_spectrum of v(m1) is 1.01784E-09 with the bridges and 2.03569E-09 with sources in their place
    ERROR: lines, op: ne1 has printed 1 lines of EA, the task in the statement of its above() event, expected 0: the event occurs at the operating point if its expression is positive there

each of them of chain 1, of `ne1`, of the instance with `$finish` in
the first pass, of the ring, or a sum over the chains in which chain 1
is off; none is of chain 2 or chain 3.

The other 27 are of its section behind `optran 0 0 0 1n 20n 0`, which
holds op, ac, tran and `dc va 1 2 0.5` of the mixed circuit against
the reference circuit as the iteration solved it. With the triggers
cleared and the instance data not put back, that section alone fails,
with 20 checks, among them

    ERROR: behind optran, op:v(oh) of chain 1 is 0.7 with the bridges and 0 in the reference circuit: an analog pass behind one that a transient has found starts from what the instances kept before that transient
    ERROR: behind optran, op:v(ch) of chain 1 is 1 with the bridges and 0 in the reference circuit: ...
    ERROR: behind optran, op:v(ch) of chain 3 is 2 with the bridges and 1 in the reference circuit: ...

the event of chain 3, which occurs in both passes, counted twice. The
test passes on the build with the change.

A named event, which the Root Cause above had read and not run. `nevop`
of `tests/osdi/nevent.va`, whose statement of `above()` triggers the
named event `high`, at the watched node of the first deck: on the
build of `b42a10f98` an `op` counts one occurrence of `high` where the
circuit with the source at c counts none, with the library that has
hidden state (`nevent_hs.osdi`) and with the one that has none
(`nevent_compact.osdi`). With the change both count none. The event
`start`, which `@(initial_step)` triggers, occurs once on both builds.
The test holds the module without hidden state in each of its chains.

### What else was looked at

- The later pass that `NIiter()` does not solve. `EVTop_alternate()`
  then calls `CKTop()`, which clears the events itself. Run: with a
  switch, read from the environment, that takes every `NIiter()` of a
  later pass for failed, `above-mixed.cmd` passes and prints what it
  prints without the switch, line for line. The switch was built in
  for that run and taken out again. Where a pass before was found by
  the transient method, the instances are put back ahead of the
  `NIiter()`, so the `CKTop()` behind one that fails starts from the
  same state (read: no run has had such a pass fail).
- `searching`, the flag of the display tasks. `OSDIevtopPass()` does
  not touch it: no transient runs in the iteration, no `OSDIopEnd()`
  follows it, and the flag is clear where the call is made, behind a
  pass that has been solved.
- A transient. An event that has occurred at the operating point does
  not occur once more at the first timepoint, and one of an earlier
  pass does not occur there either: the counts of the three chains
  stand through the transient of the test. With `uic` nothing is
  solved and no event occurs in the passes (`OSDIopEvents()` returns
  0): `tran 1n 3n uic` of `above-mixed.cir` prints the same bytes on
  both builds.
- A DC sweep. The first point is an `EVTop()` and is as an operating
  point. A later point is solved by `NIiter()` and `CKTopEvents()` in
  `dctrcurv.c` and goes through `EVTop()`, whose first pass is
  `CKTop()`, only where the event-driven outputs change. The test
  sweeps the source that the event-driven part reads: the event of
  chain 1 occurs at the point where its bridge goes to 5 V and that of
  chain 3, positive before and behind, does not occur again (counts
  0 0 1 and 1 1 1; the build of `b42a10f98` had 1 1 2 for chain 1).
- An alternation that does not end. `above-mixed-ring.cir`: the
  statement of the event moves the node that an `adc_bridge` reads, so
  that no pass is a solution of the circuit of the next. An `op`, a
  transient and a DC sweep of it fail with "Too many
  analog/event-driven solution alternations", and the operating point
  of `above-mixed.cir` behind it is right. An ac and a noise analysis
  of it do not fail: see "Not Changed".
  The build of `b42a10f98` gave that circuit an operating point with
  v(m) = 0.25 V and v(k) = 0 V, which is none: with k below the
  threshold m is at 0.5 V.
- `option noopalter`: the first pass is the only one and the call is
  not reached. The test holds its values, which are those of before.
- The operating point a second time, behind `reset`, with KLU, and
  with `num_threads=2` and `osdi_threads_from=1`: the same values, in
  the test. Behind `optran 0 0 0 1n 20n 0` the same three by hand,
  with KLU and on two threads: the values of the test. The one static
  that the change adds is the pointer to the copy of the instance
  data in `osdiaccept.c`: it is NULL outside `EVTop()`, which drops
  the copy where it begins and where it returns.
- `$finish` in the statement of an event (`evact` of `evact.va`).
  Of an event of the first pass only: the build of `b42a10f98` printed
  `Note: nf1: $finish in the statement of an event at the operating
  point` twice and ended a transient at 0 s with one row; now no line,
  and the transient runs to its end. Of an event of both passes: the
  line was printed twice and is printed once. Of an event of the last
  pass only, with `$stop`, in a transient and in a sweep: as before.
- valgrind on the decks of the test (op, ac, tran, two sweeps,
  `reset`, the two `$finish` analyses): no invalid read or write and
  nothing lost, but for one block of 192 bytes (with 738 behind it)
  that an operating point analysis loses when its alternation does
  not end. The build of `b42a10f98` loses the same block (192 and
  748 bytes) for `display-accept-mixed-fail.cir`, whose alternation
  does not end there either, and the build with the change loses
  nothing on the same commands without the ring: the block is older
  than this change and shows here because the ring now fails as it
  should. The analyses behind `optran 0 0 0 1n 20n 0` (op, tran, two
  sweeps, the ring, the op behind it, `reset`, op): no invalid read
  or write, and the same one block.

Run with `make -k check`: `tests/osdi` 154 PASS (153 and the new
one), `tests/lint` 2, `tests/xspice/digital` 13, `analog` 4, `case`
21, `casedist` 18, `tests/regression/features` 33, `infotimes` 25,
`runlog` 23, `pipeserver` 24, `exitstatus` 79, `userinit` 1, `pipe`
109 PASS and the known FAIL (`resource-keyword-case.cmd`). The whole
suite was not run by this change.

## Not Changed

- A point of a DC sweep behind the first, where the event-driven
  outputs change. `dctrcurv.c` solves it first by `NIiter()` and
  `CKTopEvents()` with the outputs of the point before, outside
  `EVTop()`, and what an event of that solution asks for is taken and
  named there. `EVTop()` then solves the point anew and its `CKTop()`
  drops the request, so nothing is acted on; the line of the note
  stays. Read, not run.
- The transient method otherwise. What is put back is for a pass
  behind one that the transient method found. The pass that the
  search ends with stands as it was solved, and where the transient
  method found that one, the modules have what its transient left, as
  in a circuit without event-driven instances. Run, with the same
  values on this build and on that of `b42a10f98`:
  `above-mixed-ref.cir`, which has no event-driven instance, behind
  `optran 0 0 0 1n 20n 0` counts 2 events in chains 2 and 3 at an
  `op` where one occurs, and 3 at a second `op`; with `vc2` then
  altered to 0 V, where the event of chain 2 does not occur, a third
  `op` has v(oh2) = 0.7 V and v(ch2) = 3. `above-mixed.cir` under
  `option noopalter`, whose first pass is the only one, behind the
  same `optran` line: the three chains count 2, 0 and 2 at an `op`,
  where one, none and one event occur in that pass, and 3, 0 and 3
  at a second `op`. By the code, read and not run in a
  debugger: the event occurs at the first timepoint of the transient
  and once more where the point is solved for its events; and
  `OPtran()` accepts its timepoint at time 0 before anything is
  evaluated, so with the iteration left out, as that `optran` line
  has it, `accept()` makes a state of what the last evaluation of the
  analysis before wrote. This is the transient method with a module
  that keeps state, older than this change and not of the
  alternation: an issue of its own.
- A module that keeps state and has no event is not copied: in a
  later pass it has what the transient of an earlier pass left. Read,
  not run: no library of `tests/osdi` shows it (`peak` of `peak.va`
  assigns its variable under `@(initial_step)`, which runs in every
  evaluation of an operating point).
- What the loader keeps of an event beside the instance data is not
  put back either: the sign that its expression had last, by which a
  DC sweep tells an event that has occurred before
  (`OsdiEventState`), is what the transient of the earlier pass left
  there, as it is at a point of a sweep that the transient method
  finds in a circuit without event-driven instances. Read, not run.
- An ac and a noise analysis of a circuit whose passes do not end.
  They print "Warning: Too many analog/event-driven solution
  alternations" and go on with the linearization of the pass that
  the search gave up in: one row for `lin 1 1k 1k` and `$sim_status`
  0 (run: `above-mixed-ring.cir` with `ac 1` at va; vm(m) = 0.25).
  `acan.c` and `noisean.c` do not look at what `EVTop()` returns, and
  `span.c` has the same form (read); `op`, `tran` and `dc` do, and
  fail. They go on in the same way behind every `EVTop()` that fails,
  on the build of `b42a10f98` as well (`ac` of
  `display-accept-mixed-fail.cir`: the warning, one row, status 0).
  The cure is in `src/spicelib/analysis`, which this change does not
  touch: an issue of its own.
- The block that an analysis loses when its alternation does not end
  (above).
