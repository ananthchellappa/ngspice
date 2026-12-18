# Issue: With `option interp` a Stopped Transient Is Not Resumed

## Status

Fixed 2026-12-12 on branch `ver_55` for a run into a plot, with the
limits listed under "Still not as written"; filed the same day. The rule
was decided by the owner: with the option a stopped transient goes on with
`resume` and ends with exactly the rows of the run that was not stopped.
See Resolution.

Met on 2026-12-11 by the checkers of the changes to the output writer
(`9ae719fe3` to `cf1a31a47`, `0bbd91d77`) and run again by hand on
2026-12-12 with the binary built from `0bbd91d77`. All of it is older than
those changes: the code of `option interp` is upstream's (`e84c21087`,
2021-09-01, for the part in `breakp.c`).

## Summary

With `option interp` the rows of a transient lie on the grid of the print
step. The `stop` command and `resume` were not made for that: a `stop` on
a time is met at the first row, a `stop` on a number of rows is met again
at every `resume`, and where a run does go on behind a stop, its first
rows are interpolated from zeros.

The circuit of `tests/regression/pipe/interp-unset.cir`, a low pass
behind a ramp, `.tran 1n 20n`, on the standard input of `ngspice -p -n`:

| commands | without the option | with `set interp` |
| --- | --- | --- |
| `run` | 62 rows | 21 rows, 0 to 20 ns |
| `stop when time = 10n`, `run` | stops with 34 rows, the last at 10 ns | `condition met` at once: 1 row, time 0 |
| then `resume` | 62 rows, the last at 20 ns | `condition met` again, still 1 row; the same at every further `resume` |
| `stop after 10`, `run` | (not run) | stops with 10 rows, the last at 9 ns |
| then `resume` | (not run) | `condition met: stop after 10` again, still 10 rows |

So with the option neither run can be brought to its end.

Where a resumed run does go on, its rows right behind the stop are wrong.
Seen by the checker of `cf1a31a47` on 2026-12-11, with the binary before
that change and with the one after it alike: a run with short steps,
`stop after 30`, `resume`, has the row at 30 ns with 0.864 V where 1.2 V
is due; `tests/regression/pipe/interp-longstep.cir` with `stop after 30`,
`run`, `resume` gives 101 rows of which rows 32 to 36 are wrong by up to
0.30 V.

## Impact

- A wrong value in a plot or a rawfile without any message, for a user
  who stops and resumes a transient with the option set.
- `stop when time = ...` and `stop after N` cannot be used with the
  option at all: the run does not get past the stop. ngspice prints
  "Note: Stop condition has to fit the interpolated time data!" for a
  stop with the option set, which does not say this.
- Each `resume` of such a run loses two arrays of one number per saved
  vector (by reading).
- Not affected: a run without the option, and a run with the option that
  is not stopped.

## Root Cause

Three places.

1. `satisfied()` in `src/frontend/breakp.c` (`:571-632`). For a condition
   on a number, as in `time = 10n`, the right-hand side is replaced by 0
   when the option is on and the left-hand side equals the time of the
   last stop: `else if (interpolated && AlmostEqualUlps(d1,
   laststoptime, 3)) d2 = 0.;` (`:606-607`). It is meant to keep a
   condition that has been met from being met again at the next computed
   point, which has no row of its own, so that the last value of `time`
   is still the one of the stop. `laststoptime` is a static that begins
   with 0 (`:577`), and the first row of a run has the time 0: 0 is
   compared with 0, the condition holds, and `laststoptime` stays 0.
2. The writers of the option, `InterpFileAdd()` and `InterpPlotAdd()` in
   `src/frontend/outitf.c`. A computed point between two points of the
   grid has no row: the count of rows is taken back (`run->pointCount--`,
   `:2035`, `:2231`) and `ft_bpcheck()` is called all the same with that
   count (`:2150`, `:2326`). `stop after N` compares the count with N
   (`DB_STOPAFTER` in `ft_bpcheck()`), so it holds for row N and for every
   computed point behind it that has no row, the first one of a resumed
   run among them.
3. `beginPlot()` in `src/frontend/outitf.c` (`:553-558`) allocates
   `valueold` and `valuenew`, the values of the computed point before the
   row, with `valueold` set to zeros. The block stands behind the branch
   that tells a new run from a resumed one, so a resumed run gets new
   arrays of zeros, and the first rows behind the stop are interpolated
   between 0 and the next computed point. The arrays of the first part
   of the run are not freed.

## Acceptance Criteria

1. With the option, `stop when time = T` stops at the row of T when T is
   a point of the grid, and `resume` then runs to the end: the plot has
   the rows of the run that was not stopped, to the last digit.
2. The same for `stop after N` and `resume`, for a circuit with steps
   shorter than the print step and for one with longer steps.
3. Two stops in one run, each resumed.
4. The same into a rawfile (`run <file>`), as far as a resumed run into a
   file continues its file without the option; if it does not, that is
   said here and not changed.
5. A run without the option stops and resumes as before: committed tests
   or a comparison of the plots before and after.
6. valgrind has no lost block for a run that is stopped and resumed
   twice.
7. Committed tests in `tests/regression/pipe` hold 1 to 3.

## Resolution

Five causes were met, the three above and two more.

- **The stop at the first row** (cause 1). The replacement of the
  right-hand side by 0 and `laststoptime` are gone from `satisfied()`,
  which is upstream's code from before `e84c21087` again. What they were
  for is done by the next point.
- **The stop that is met again** (cause 2). The writers ask
  `ft_bpcheck()` for a row and not for a computed point that has none
  (`!nodata`), in `InterpPlotAdd()` and in `InterpFileAdd()`. So `stop
  after N` and `step N` count rows, and a condition is asked once for each
  row.
- **The rows behind a stop** (cause 3). What the writers keep from one
  computed point to the next belongs to the run, in `runDesc`: the values
  of the computed point before and of the one that is being written
  (`interpValueOld`, `interpValueNew`, where the file had the statics
  `valueold` and `valuenew`), the times of the two and the next point of
  the grid (`interpTimeOld`, `interpTimeNew`, `interpTimeStep`, where
  each writer had three statics). `beginPlot()` makes the two arrays for
  a transient with the option that has none, so for a run that begins and
  not for one that is resumed, and `freeRun()` frees them with the run.
  The first computed point of a run sets each of the times before it
  reads it, so a run that is not stopped has the rows it had. Two things
  rest on the storage being the run's:
  - A deck with an operating point in front of the transient. `resume`
    goes through the analyses of the deck again (`CKTdoJob()`), the
    operating point is computed anew, and the end of its plot, which
    freed the values of the stopped transient, does not touch them.
  - Two circuits, each with a transient that is stopped. The run of the
    second has storage of its own, and the end of the first run, when its
    circuit is removed, frees its own and no other. The second run is
    then resumed with the rows of its run that was not stopped (part 1 of
    `interp-stop-twockt.cmd`). With one pair of statics for all runs the
    end of one run takes the storage of another.
- **The row of the stop is the last one** (new, cause 4). A computed step
  that is longer than the print step has several rows. All of them were
  written before the simulator stopped, which it does behind the computed
  point: 31 or 32 rows for `stop after 30`. In the plot writer a row that
  is made after a stop has been met is kept back (`interpHeld`,
  `interpHeldSet`, `interpHeldRows` in `runDesc`, filled through
  `InterpPlotValue()`), by the code that makes it in a run that is not
  stopped and while the values of the computed point are at hand.
  `InterpPlotRelease()` adds the rows that wait when the run goes on,
  before the rows of the next computed point, counts them and asks the
  stops for each; a stop that is met among them keeps the rest back, and
  the rows of the new point behind them. `OUTendPlot()` adds what still
  waits if the simulator itself ends the run behind the computed point
  that made the rows: a stop in the rows of the last computed point.
  Three things can come between a stop and the rows that wait:
  - The run is ended from outside while it is stopped. `remcirc`, `reset`
    and `quit` do that behind a `step`: each removes the circuit with
    `com_remcirc()`, the one caller of `DCtran_step_quit()`, and in the
    shared library `quit` and the reset of the library (`totalreset()`)
    destroy all plots first. Commands have been run since the stop was
    met, on later command lines or behind a semicolon on the line of the
    `step` that took the run on (`step 3 ; destroy all ; remcirc`), so
    the plot and its vectors may be gone, and `OUTendPlot()` of a run
    into a plot wrote into no vector before this change. The rows that
    wait are given up there, and a plot that is still there keeps the
    rows it was stopped with. The front end says that it ends the run:
    `com_remcirc()` calls `OUTendFromOutside()` in front of
    `DCtran_step_quit()` and behind it, and `OUTendPlot()` adds no row in
    between. A run that begins or goes on clears that mark as well
    (`beginPlot()`): a signal's jump out of `com_remcirc()` between the
    two calls would leave it set, and a later run that the simulator ends
    with rows kept back would give them up (by reading; no test, the
    jump has to arrive within that one call). `ft_setflag` does not tell an end from outside: `dosim()`
    clears it when the simulator returns, but `com_resume()` sets it and
    leaves it set, and `cp_periodic()` clears it at the end of a command
    line, not behind each command of it (`docommand()`).
  - The run is resumed and fails before its next computed point, where
    the simulator ends it ("Timestep too small", `dctran.c`). The rows
    that wait are from before the stop then, and the plot may have been
    destroyed during it. `interpHeldFresh` in `runDesc` says that the
    simulator has handed over a computed point since it began or resumed
    the run; a run that ends without one gives its rows up (by reading).
  - The variable is unset while the run is stopped, and another analysis
    begins before the transient goes on, which reads it: the operating
    point that `resume` computes anew for a deck with `.op` in front of
    `.tran`. The transient then goes on with one row for each computed
    timepoint (`OUTpD_memory()`), and `OUTpData()` adds the rows that wait
    in front of the first of them, without asking the stops for them.
    The resumed plot is then the one that the binary before this change
    made for the same commands (50 rows on `interp-stop-op-longstep.cir`
    with `stop after 33`, every vector the same to 17 digits); at the stop
    it has 33 rows where it had 37.
- **A time of the grid that is not met** (new, cause 5). The time of a
  row is a sum of print steps and differs from the number typed by the
  rounding of the additions. `satisfied()` allows three units in the last
  place. On the grid of `interp-longstep.cir`, 1 ns from 0 to 100 ns, 33
  of the 101 rows are further off (46 to 62 ns and 84 to 99 ns, the row of
  96 ns by 8 units), and `stop when time = 96n` was never met. With the
  option, an equality of the scale of the plot with a number holds within
  one unit in the last place for each print step up to that time, the
  tolerance of `InterpBeforeStop()`, and a quarter of a print step at
  most (`interp_row_time_is()` in `breakp.c`).

What the acceptance criteria got:

1. `stop when time = T`, T on the grid: the run stops with the row of T
   as its last one and `resume` takes it to its end.
   `tests/regression/pipe/interp-stop-time.cmd`, at 10 ns with short
   steps, at 30 ns and at 96 ns with long steps. A stop on a time makes
   that time a breakpoint of the simulator (`dctran.c:209-218`), with the
   option and without it, so a run with such a stop computes other
   timepoints than a run without it, and its rows differ from that run's:
   by 7e-4 in v(in), v(out) and the current together on
   `interp-longstep.cir`, whether the stop is met or not. "To the last
   digit" is therefore measured against a run with the same breakpoint
   and no stop: the same condition with a second one that is never met,
   `stop when time = 30n when v(out) > 100`. At 10 ns on
   `interp-unset.cir` the source has a corner, a breakpoint anyway, and
   the run without any stop is the measure.
2. `stop after N`: `tests/regression/pipe/interp-stop-after.cmd`, short
   and long steps, with the rows right behind each stop compared on their
   own, with saved values of devices (`@r1[i]`, `@c1[i]`), with an
   operating point in front of the transient (`interp-stop-op.cir`), and
   with a stop in the rows of the last computed step, behind which the
   simulator ends the run.
3. Two and three stops in one run, each resumed: both tests, among them
   three stops in the rows of one computed step.
4. Into a rawfile: `stop after 10` and `resume` with short steps, part 5
   of `interp-stop-after.cmd`. The rest is under "Still not as written".
5. Without the option: the output of a command file with `stop when
   time = 10n`, `stop after 10`, `stop when v(out) > 0.5`, `step` and
   `trace`, each resumed, on `interp-unset.cir`, 581 lines with every
   vector printed to 17 digits, is the same before and after but for the
   six lines with the date; so are the rawfiles of four decks
   (`ngspice -b -r`).
6. valgrind: no lost block and no error for a run that is stopped and
   resumed twice, for one that is resumed three times with rows kept
   back, and for a deck with an operating point in front; none either for
   `tests/regression/pipe/interp-stop-kept.cmd`, in which a run with rows
   kept back is ended by `remcirc`, another by `quit` after `destroy
   all`, and a third goes on without the option; none for the one command
   line `step 3 ; destroy all ; remcirc` behind a `step 30`; and none for
   two circuits that are both stopped, the older one removed and the
   newer one resumed. `interp-stop-twockt.cmd` as a whole has no invalid
   read or write, and it loses the two runs that its part 2 leaves
   without an end ("The run of a stopped transient is not ended" below).
7. The two tests named above, `interp-stop-kept.cmd` for the rows that
   are kept back in a run that does not go on the way it was stopped
   (`interp-stop-op-longstep.cir`), `interp-stop-oneline.cmd` for a run
   that is ended on the command line of the `step` that took it on, and
   `interp-stop-twockt.cmd` for two circuits.

A condition on a time that is not a point of the grid is what an equality
is: `stop when time = 10.5n` is not met and the run goes to its end
(part 5 of `interp-stop-time.cmd`); before, it was met at the first row
as every stop on a time was. `stop when time > 10.5n` stops with
the row of 11 ns and, as without the option, with each row behind it.

### Still not as written

- **A rawfile** (`run <file>`, then `resume`). Without the option the
  resumed run appends its rows to the file, and the header is not brought
  up to date: it says `No. Points: 0`, the number of rows is written
  behind the last row, and `load` refuses the file ("strange line in
  rawfile"). That is older than the option and not changed. With the
  option the same holds now: `stop after N` stops, `resume` goes on, and
  the rows of the file are those of the file of a run that was not
  stopped; before, the stop was met again at every `resume`. Part 5 of
  `interp-stop-after.cmd` holds that for short steps, and compares the
  rows as text, since the file cannot be loaded; long steps were compared
  by hand. A file has no plot, so a condition on a
  vector cannot be asked: `stop when time = 10n` prints "Error: time: no
  such node" at every row and is never met, with the option and without
  it.
- **The file writer does not keep rows back.** With steps longer than
  the print step `stop after 30` stops a run into a file behind the
  computed point, with 32 rows.
- **The option is read when `stop` is typed** (`com_stop()`), as it was.
  A stop on a time that is typed before `option interp` is compared
  within three units in the last place and is not met at a row that is
  further off.
- **A stop in the first row.** `stop after 1` stops at time 0, and a
  transient that is resumed at time 0 begins anew, in a new plot
  (`dctran.c`), and stops there again, with the option and without it.
- **A run that is ended where it stopped** (`remcirc`, `reset`, `quit`
  behind a `step`) has the rows it was stopped with, 33 for `step 33`, and
  not the rows of the computed step behind them, which a run that goes on
  would add (Resolution, cause 4). The same on one command line: 30 rows
  behind `step 30` and 33 behind `step 3 ; remcirc`
  (`interp-stop-oneline.cmd`).
- **The option unset during a stop**, in a deck with `.op` in front of
  `.tran`: the stops are not asked for the rows that waited, so `stop
  after N` with N among them is not met.
- **A stop that is met where a Verilog-A `$stop` suspends the run.**
  `stop after N` with row N among the rows of the computed point at which
  an event of a Verilog-A module asks for `$stop`: the run is suspended
  with N rows, and both are reported. The suspension by `$stop` does not
  take the request to stop that the stop has made (`dctran.c`; the end of
  a run does not take it either, see below). The next `resume` computes
  one point, whose rows wait behind that request, adds no row and stops
  again without a message; the `resume` after it goes on. No row is lost.
  By hand, with `tests/osdi/evact_hs.osdi`, `.tran 10n 4u`, a `$stop` at
  rows 51 and 251 and `stop after 51`: 51 rows, 51 after the first
  `resume`, then 251 and 401. The request that stays is older; that the
  pause in between shows no new row is new. Since issue `0130` an
  analysis that is given in place of such a run does not take the
  request; the `resume` is as written here.
- **The storage of a run that is never ended.** A stopped run that is
  neither resumed nor ended is lost with what it holds, as it was ("The
  run of a stopped transient is not ended" below). With the option that
  now includes the two arrays of its values for the interpolation, one
  number for each saved vector; while they were statics of the file, the
  next plot that ended freed them.

## Other Things Met in Stop and Resume, Not Changed

Each of these is older than the option's code or independent of it; met
on 2026-12-12 while this was fixed.

- **A stop that is met at the last point of a run stays requested.**
  `dctran.c` asks for the end of the run before it asks for a pause, so
  the request is not taken, and it stops the next analysis at once: after
  `stop after 62` on a run of 62 points, `delete all` and `run` end with
  "No. of Data Rows : 0", and the run after that one is complete. Run
  without the option, and with it for `stop after 99` on the 101 rows of
  `interp-longstep.cir`, a stop in the rows of the last computed step:
  the same, before the change and after it.
  With `step` in place of the stop the session then ends in a
  segmentation fault: `step 62` on `interp-unset.cir`, which has 62
  computed points, then `run` ("No. of Data Rows : 0") and `quit`, without
  the option; exit status 139 on the binary before the change and on the
  one after it, and 0 on the system's ngspice 45.2, where the `run` is
  not stopped. By reading: the run that is stopped at once ends its plot
  in `dctran.c` (line 271) and leaves the analysis pointing at it, and
  `DCtran_step_quit()` ends it a second time at `quit`. Not changed:
  `dctran.c` is not edited here. Issue `0130` is the cure of the
  request: no analysis but the one it was made for takes it, in the
  front end, and the run behind such a stop or `step` is no longer
  stopped; what `dctran.c` leaves behind an operating point that fails
  is as it was.
- **`resume` runs the other analyses of the deck again.** A deck with
  `.op` and `.tran`: each `resume` computes the operating point anew, in
  a new plot, which is then the current plot, and then goes on with the
  transient.
- **The run of a stopped transient is not ended by `quit`.** Its
  descriptor (`runDesc`) and what it holds are lost; valgrind: 791 bytes
  in 12 blocks for `interp-longstep.cir` with `stop after 33` and four
  rows kept back, the descriptor (176 bytes) and what it holds, the two
  arrays of its values for the interpolation among them (32 bytes each);
  no invalid read or write.
  `DCtran_step_quit()` ends it after `step` only. A stopped run that is
  run anew in place of being resumed is not ended either: the new run
  takes its place in the analysis (`beginPlot()`).
- **One run in progress.** The start of a run takes the state of the
  stopped run of every other circuit away (`dosim()` in `runcoms.c`,
  "Warning: losing old state for circuit ..."), with the option and
  without it. `resume` for such a circuit then starts its run anew, in a
  new plot ("Note: run starting"); the plot of the stopped run stays as
  it was, and that run is never ended. So two circuits cannot be stopped
  and resumed in turn. Part 2 of `interp-stop-twockt.cmd` holds what
  happens in place of it: each circuit is run anew and has the rows of
  its run that was not stopped. valgrind for that test: the two runs
  that are left that way are lost, 352 bytes in 2 blocks, the
  descriptors, and 1,078 bytes in 20 blocks that they hold, the values
  for the interpolation among them (128 bytes in 4 blocks). Such a
  circuit can be removed, which ends its run, and the run of the other
  be resumed (part 1 of that test). What a run keeps for the
  interpolation is its own (Resolution, cause 3), so the writers do not
  stand against two runs that go on in turn; with one run in progress
  no test can show it.
- **A plot that is destroyed while its run is stopped.** `resume` then
  writes the next computed point into vectors that are gone, with the
  option and without it. By reading only; it is the reason why the end
  of a stopped run adds nothing to its plot.

## Other Things Met in the Output Writer, Not Changed

Each of these is older than the changes named under Status. None is a
crash; they are kept here so that they are not found a second time.

- **A loaded rawfile can switch the option on.** `beginPlot()` reads the
  variable with `cp_getvar()`, whose search includes the environment of
  the current plot. A rawfile whose header has the line `Option: interp`
  puts the variable there when it is loaded, and a run that begins while
  that plot is current is interpolated; `unset interp` does not reach it.
  Probed by the checker of `9ae719fe3`. ngspice itself does not write
  that line into a rawfile.
- **The option is one of the session.** The command `option interp`
  sets the variable for every circuit that is run afterwards, until
  `unset interp`.
- **`stop after N` with steps longer than the print step** stops behind
  the computed point that holds row N, with 31 or 32 rows for N = 30.
  Settled on 2026-12-12 for a run into a plot, which stops with N rows
  (Resolution, cause 4); a run into a rawfile is as it was.
- **The end of the run and the last row.** `dctran.c:463` ends a
  transient within 100 ulp of the stop time, and the writers compare the
  time with the stop time for equality. By reading only.
- **Very many print steps.** The tolerance of `InterpBeforeStop()`
  grows with the number of print steps and is larger than one print step
  from about 6.7e7 steps; the last point of the grid before the stop time
  would then be dropped. By reading only; 30001 rows are exact.
- **`uic`.** The analysis does not hand the point at time 0 to the
  writer, so the first row is the one of the first print step.
- **Calls per row.** With steps longer than the print step
  `ft_bpcheck()`, `gr_iplot()` and, in the shared library,
  `sh_ExecutePerLoop()` run once for each row, where they ran once for
  each computed point. Neither the shared library nor the Tcl build was
  built for these changes.
- **No committed test reads the rows of a binary rawfile that the batch
  route writes** (`ngspice -b -r`) with the option; the tests write their
  binary files with `run <file>`, which is the same writer.
- **A print step that is tiny against the stop time** (`.tran 1e-26 2n`)
  has ngspice print a warning about the memory the run would need
  ("5684.3 PB"); the run itself is right since `cf1a31a47`.
