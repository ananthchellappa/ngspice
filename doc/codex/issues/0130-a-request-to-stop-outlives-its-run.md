# Issue: A Request to Stop Outlives the Run It Was Made For

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`529780870`: `OUTstopnow()` and the new `stop_request()` and
`OUTstopForget()` in `src/frontend/outitf.c`, `com_step()` and the new
`ft_stepclear()` in `src/frontend/breakp.c`, `dosim()` and the new
`sim_lose_others()` in `src/frontend/runcoms.c`, and the calls of
`ft_stepclear()` in `com_resume()` and `com_remcirc()`
(`src/frontend/runcoms2.c`).

Two things of a run were kept behind it and met the next analysis:

- **the request to stop** that the output writer makes when a stop is
  met. It is as old as the code (`shouldstop`, in the first revision of
  `outitf.c`). Upstream ngspice 45.2 has it: a transient behind a run
  that ended on its stop is stopped behind its first row. The fork made
  it worse on 2026-11-29, in `ver_54` (`47d3a5a9a`, "op: an interrupt
  ends it"): since then the operating point asks the front end whether
  to stop, takes the request, and is given up, which is an error and not
  a pause, for an `op` and for every analysis that begins with one;
- **what is left of the count of a `step`**. Older than the fork:
  upstream 45.2 has it, measured.

Nothing was sent upstream.

## Summary

A stop (`stop after`, `stop when`) is asked for every row that a run
writes. Where it is met the output writer says so and keeps a request to
stop, and the simulator takes the request the next time it asks whether
to pause. `step <n>` is `resume` with a count of rows after which the
same request is made.

**A. A transient that ends on the row of its stop.** Built-in devices
only (`tests/regression/exitstatus/stop-ended-op.cir`): a pulse through
1 kOhm onto 10 pF and a diode with 1 kOhm behind it, 137 rows.

```
stop after 137
tran 1n 100n
op
op
```

On the build of `529780870` (sha256 `a40bbbfb...`), as a batch run:
`1 : condition met: stop  after 137`, 137 rows, `$sim_status` 0; then
for the first `op` `doAnalyses: operating point given up on an
interrupt`, `op simulation(s) aborted`, `DC solution failed -` with a
table of zeros, `$sim_status` 1; the second `op` runs. The same with
`stop when time = 100n`, a condition that the last row is the first to
meet. A `tran` in the place of the first `op` ends with `Error: Finding
the operating point for transient simulation failed`, `tran
simulation(s) aborted`, no row and `$sim_status` 1.

**B. The loop of a program.** A program that runs a long transient in
parts writes `stop after <rows>`, the `tran` line and a loop that, while
the run has the rows of its target, writes them to a file, raises the
target, sets the next stop and gives `resume`; behind the loop `delete
all`, the guard on `$sim_status`, and the next analysis
(`tests/regression/exitstatus/stop-ended-loop.cir`). With targets on
which the run ends, 57, 97 and 137 of 137 rows: three checkpoints, `3 :
condition met: stop  after 137`, `Note: run starting`, the guard passes
with 0, and the `op` behind it is given up with `$sim_status` 1. A
second `op` runs. `delete all` removes the stops and not the request.

**C. The count of a `step`.** `stop after 130`, `tran 1n 100n` (stopped
with 130 rows), `delete all`, `step 50`: the run ends after 7 more rows.
The `tran 1n 100n` behind it: `Note: Stopped after 50 steps.`, `tran
simulation interrupted`, 43 rows. The one behind that has its 137.

Further cases of the same two, each measured on that build:

| case | what the next analysis did |
| --- | --- |
| `stop after 5`, `ac dec 2 1 100` (5 rows), `op` | the `op` is given up, 1 |
| `stop after 1`, `op`, `op` | the second `op` is given up, 1 |
| a deck with `.op` and `.tran`, `stop after 1`, `run` | the stop is met by the row of the operating point, and the transient of the same `run` is given up: `run simulation(s) aborted`, 1 |
| `option interp`, `.tran 1n 100n 0 5n`, `stop after 99` (met in the rows of the last computed step), `op` | given up, 1 |
| `step 37` behind row 100 of the 137: the count is used up on the last row; `tran`; `quit` | the `tran` is aborted in its operating point, and `quit` ends in a segmentation fault (status 139) |
| `step 3` whose part is aborted (`altermod dm n = 0`), the model put back, `tran` | stopped with 3 rows |
| `step 100` behind row 60 that `stop after 70` cuts short, `delete all`, `resume` to the end, `tran` | stopped with 23 rows |
| the same with `step 50`, and `tran` in place of the `resume` | stopped with 40 rows |
| the same, `reset`, `tran` | stopped with 40 rows |
| the same, a second circuit loaded, `tran` for that one (`Warning: losing old state for circuit ...`) | stopped with 40 rows |
| a deck with a `.tran` card, `step 150` with no run in progress (it starts the run, which ends with 137 rows), `tran` | stopped with 13 rows |
| a Verilog-A module whose `$stop` suspends the transient, and `stop after` the row of that event; `delete all`; `op` | given up, 1 |

Upstream 45.2 (`/usr/bin/ngspice`), batch runs, with the 136 rows that
the circuit has there:

| case | upstream 45.2 |
| --- | --- |
| A, `stop after 136` | both `op` run, 0 and 0: its operating point does not ask |
| A with `tran` in place of the first `op` | `tran simulation interrupted`, 1 row, 0: the request is there |
| B, targets 56, 96, 136 | the guard passes, both `op` run |
| C, `stop after 129`, `step 50` | `Stopped after 50 steps.`, `tran simulation interrupted`, 43 rows |
| `step 50` that `stop after 70` cuts short, a second circuit loaded, `tran` for it | `Warning: losing old state for circuit ...`, `Stopped after 50 steps.`, `tran simulation interrupted` |
| `.options keepopinfo`, `stop when v(in) > 1.5` on a source of 2 V, `ac dec 2 1 100` | `ac simulation interrupted` behind the row of the operating point, as the fork before and now |

## Impact

The program of B puts its guard behind every analysis. Whenever a
transient ended on one of its targets, the analysis behind the loop was
given up and the run, which was good, was reported as failed. The guard
behind the loop itself did not see it: the `resume` behind the end of
the run had written 0.

At the command line a stop that happened to be met by the last row, or
a `step` of more points than the run had left, cost the next analysis:
an error for an `op`, `ac`, `tran` or `noise`, and a transient cut off
behind some rows for the count.

Nothing wrong was computed: the rows that a run did write are the same.

## Root Cause

**The request.** `shouldstop` in `src/frontend/outitf.c`, a variable of
the file. `OUTpData()` sets it when `ft_bpcheck()` says that the row
has met a stop or has used up the count of a `step`, and when the write
of a rawfile failed; with `option interp` the writers of that option
(`InterpFileAdd()`, `InterpPlotAdd()`, `InterpPlotRelease()`) do. It was
read and cleared in one place, `OUTstopnow()`, which is what the
simulator calls to ask whether to pause (`SPfrontEnd->IFpauseTest()`).

An analysis does not ask behind its last row:

- `DCtran()` (`src/spicelib/analysis/dctran.c`) tests for the end of the
  run first and returns from there; the question stands behind that
  test;
- `ac`, `noise`, `sp` and `sens` ask at the head of the loop over their
  points, which is not entered again;
- an operating point writes its one row and ends.

So a stop that the last row met left the variable set, and the next
call of `OUTstopnow()` took it, whichever analysis made it. The other
half of what `OUTstopnow()` reads, the interrupt of the user
(`ft_intrpt`), is cleared before every command (`cp_periodic()`,
`src/frontend/cpitf.c`) and before every analysis (`dosim()`).
`shouldstop` is not seen outside `outitf.c`, and nothing cleared it.
`delete` frees the list of the stops (`dbs`).

A dc sweep is the exception: `DCtrCurv()` asks behind every point, the
last one too, and is stopped there with all its rows. That is not
changed, see "What is as it was".

Where `$stop` of a Verilog-A module suspends a transient, `DCtran()`
returns for it before it asks. A stop of the command `stop` that is met
at the same time point leaves its request the same way, with the run
stopped and its plot not ended.

**The count.** `howmanysteps` in `src/frontend/breakp.c`. `com_step()`
sets it and calls `com_resume()`, and `ft_bpcheck()` counts it down for
every row that is written, of whichever run. Nothing tied it to the run
that the command went on with: when that run ended, was aborted or was
given up with a part of the count left, the rows of the next run were
counted.

## Acceptance Criteria

1. An analysis behind a run that ended on the row of a stop runs:
   `$sim_status` 0, not counted by `endreply`. With `stop after`, with
   `stop when`, for a transient, an ac analysis and an operating point,
   with `option interp`, and for the second analysis of one `run`.
2. The deck of B: the guard passes and the analysis behind it runs.
3. What is left of the count of a `step` does not reach another run:
   not when the run of the step ends, is aborted, or is given up for
   another analysis, of its circuit or of another one, or with its
   circuit.
4. A stop that is met on the last row is said as it was (`<n> :
   condition met: stop ...`), and the run ends or pauses as it did.
5. A stop that pauses a run short of its end, and the `resume` behind
   it, are as they were: the same standard output, standard error,
   rawfile and exit status. So where the row that meets the stop is
   not in the plot of the analysis: with `.options keepopinfo` the
   operating point of an ac analysis is a row in a plot of its own,
   and a stop that this row meets pauses the analysis in front of its
   first point.
6. The list of the stops is not touched: the next run meets the same
   stop again.
7. An interrupt of the user is not touched.
8. `step <n>` in a run in progress does its points and stops; with no
   run in progress it starts the run of the deck and stops it there.
9. Each of 1 to 3 is held by a test that fails on the build of
   `529780870`.

## Resolution

**The request is for the analysis that made it.** Every place that
sets `shouldstop` does so through `stop_request()`, which keeps with it
the analysis of the run that the row is of (`stopjob`, the job that the
run was begun with). `OUTstopnow()` gives the request up where the
analysis that asks is another one (`CKTcurJob` of the circuit in use),
and only then looks at it. The analysis of the row takes the request at
its next question, as it did.

That is how the next analysis of the same `run` is rid of it, which is
not a command of its own: with `.op` and `.tran` in one deck and `stop
after 1`, `run` did the operating point, whose row met the stop, and
the transient of the same `run` was given up. Now the transient starts
and meets the stop with its own first row.

**The analysis that a command begins has no request.** `dosim()` calls
`OUTstopForget()` where it clears `ft_intrpt`. The request of a run
that ended on the row of its stop is still standing there, and so is
the one of a transient that `$stop` has suspended at the time point of
a stop that was met, when the user gives another analysis in its place
(the cause of that one is in `DCtran()`, which this change does not
touch). The comparison of the jobs does not do for the next command:
the job of a command line is freed when the next line is given, and the
job of that line may be made in its place. Measured, with
`OUTstopForget()` left out: the `tran` behind a run whose last row used
up the count of a `step` is given up (`serve-stop-ended.srv`, part 13),
while the `op` behind a transient runs. That the one job is made in the
place of the other and the other is not, is concluded from these two
runs and not looked at.

**Not at the end of the plot.** The first form of this cure cleared the
request in `OUTendPlot()`, on the ground that the row which made it was
of that plot. Two things are against it, and it was taken out:

- a plot can end while its analysis goes on. With `.options
  keepopinfo` an ac, noise, sp, disto, pz or loop-gain analysis writes
  its operating point as one row into a plot of its own and ends that
  plot before it asks for the first time. A stop that this row meets,
  or the count of a `step` that it uses up, pauses the analysis in
  front of its first point. With the request cleared at the end of the
  plot it was lost: `stop when v(in) > 1.5` on a source of 2 V, `ac dec
  2 1 100`: 5 rows and no pause, and the `resume` behind it started the
  run anew, where the build of `529780870` and upstream 45.2 say `ac
  simulation interrupted` with no row of the ac analysis yet, and
  `resume` ends it (measured on that first form, sha256 `66befecf...`).
  The same with `step 1` for a deck with an `.ac` card and no run in
  progress;
- not every run ends its plot. `DCtran()` has returns for an error that
  leave the plot open (`CKTaccept()`, `CKTsoaCheck()`, the txl and cpl
  lines, `CKTsenDCtran()`, `CKTtrunc()`; read). No request can be
  standing at one of them except behind a `$stop`, because the
  simulator asks behind every row before it reaches them; the rule did
  not rest on what it claimed.

**The count ends with its run.** `ft_stepclear()` gives up what is left
of it, and is called where the run that it was for is over or given up:

- in `com_step()` behind `com_resume()`, when no run is in progress:
  the run has reached its end, was aborted, or did not begin;
- at the end of `com_resume()`, when the run is over: a `resume` that
  goes on with a run whose `step` was cut short, and takes it to the
  end;
- in `dosim()`, when an analysis begins while a run of the circuit is
  stopped. A `step` that starts a run comes there with no run in
  progress and keeps its count;
- in `sim_lose_others()`, for the stopped run of another circuit that
  is given up when an analysis of the circuit in use begins (`Warning:
  losing old state for circuit ...`). It is the loop that `dosim()`
  had, as a function, because `step` needs it too: where `step` starts
  a run, `com_step()` calls it before it sets its count, so that
  `dosim()` finds no run to give up and the count that is there is the
  one of the run that begins. The warning of such a `step` stands in
  front of `Note: run starting` now, and no longer behind it;
- in `com_remcirc()`, when a circuit is removed with a stopped run
  (`remcirc`, `reset`, `quit`), behind the lines that end the plot of
  such a run, so that they do what they did.

A run that is still in progress keeps what is left: see "Not Changed".

`ft_stepclear()` sets `steps` to 0 with the count. `ft_stepcheck()`,
which `DCtran_step_quit()` asks whether a run was stopped by a `step`,
is true when `steps` is set and the count is used up, so it was false
while a part of the count was left; with `steps` at 0 it still is. A
count that was used up is not touched. Measured: `stop after 130`,
`tran`, `delete all`, `step 50` (43 left), `altermod dm n = 0`, `tran`
(aborted in its operating point), `quit 0`: status 0 before and now,
and 139 with the count cleared and `steps` left as it was
(`tests/regression/exitstatus/step-left-quit.cir`).

One variable was added, `stopjob` in `outitf.c`, beside `shouldstop`
and of its kind: the analysis that the request is for. It is read only
while `shouldstop` is set, and it is compared, never followed. A shared
library that is reset has the three variables as it had the two:
neither was ever part of a circuit. `stopjob` may then name a job that
is gone, as it may behind any command line; the request is cleared when
the next analysis is given, before anything asks (read; the shared
library is not built here).

### Before and now

On the build with the change (sha256 `2205e069...`) against the staged
build of `529780870` (sha256 `a40bbbfb...`):

| run | before | now |
| --- | --- | --- |
| A, batch run, and read by `source` in `ngspice -n -p` | `OP1 status=1`, the two lines of the `op` that is given up | `OP1 status=0`; the line of the stop is as it was |
| A with `.options klu` | the same | the same |
| A with `tran` in place of the first `op` | aborted, no row, 1 | 137 rows, 0 |
| A with `stop when time = 100n` | `op` given up, 1 | 0 |
| B, batch run | `OP1 sim_status=1` | `OP1 sim_status=0`; every other line is as it was |
| C | 43 rows | 137 rows |
| C with `.options klu` | 43 rows | 137 rows |
| each row of the second table of the Summary | as written there | the analysis runs: 0, and the 137 rows where it is a transient. The transient of the deck with `.op` and `.tran` meets `stop after 1` with its own first row and is stopped there, `run simulation interrupted`, 0 |
| the `quit` behind `step 37`, `tran` | status 139 | status 0 |
| `step 50` behind row 60 that `stop after 70` cuts short, a second circuit loaded, `tran` for it | stopped with 40 rows | 137 rows |
| `.options keepopinfo`, `stop when v(in) > 1.5` on a source of 2 V, `ac dec 2 1 100`, `resume`; and a deck with an `.ac` card, `step 1`, `resume` | stopped by the row of the operating point with no row of the ac analysis, `resume` ends it with 5 rows | the same |

### What is as it was

**A stop that pauses a run short of its end.** The staged build and the
build with the change, each deck in a directory of its own:
`tests/regression/exitstatus/resume-loop.cir`, `resume-ended.cir`,
`resume-loop-aborts.cir`, and a deck that is stopped by `stop when time
> 30n`, changes a resistor (`alter r1 = 2k`), deletes the stop and goes
on to the end (55 rows at the stop, 139 at the end). For each of the
four: the same exit status (0, 0, 1, 0), the same standard error
(`cmp`), the same standard output but for the lines of the run log that
begin with `Run:`, of which both have the same number, and, for the
three that write one, the same rawfile but for its `Date:` line, which
has the second of the run (the same checksum of the file without that
line).

**A stop that the row of a kept operating point meets.** With `.options
keepopinfo`, four decks on the two builds: `stop when v(in) > 1.5` and
`ac`, then `resume`; an `.ac` card and `step 1` with no run in
progress, then `resume`; `stop after 1`, `ac`, `resume`, `op`; and
`stop when v(in) > 1.5` with `noise`, `resume`, `op`. For each the same
standard error (`cmp`) and the same standard output but for the `Run:`
lines: the analysis is stopped in front of its first point, and goes on
from there. `serve-stop-ended.srv`, parts 15 and 16, has the first two.

**A stop that is met on the last row** is said as before, and what the
run does there is as before:

| analysis | at a stop that its last row meets |
| --- | --- |
| `tran` | ends, all rows (measured) |
| `ac` | ends (measured) |
| `op` | ends (measured) |
| `noise`, `sp`, `sens` | end: they ask at the head of their loop (read) |
| `dc` | is stopped behind its last row with all rows, `dc simulation interrupted`, counted by `endreply`; `resume` ends it (measured, before and now) |

**An interrupt of the user.** `ft_intrpt` is set by `ft_sigintr()`
(`src/frontend/signal_handler.c`), by the shared library and by tclspice,
and is read and cleared in `OUTstopnow()`; `cp_periodic()` clears it
before every command and `dosim()` before every analysis. None of these
lines is changed. What is new clears `shouldstop` alone, the comparison
in front of them in `OUTstopnow()` and `OUTstopForget()`: an interrupt
is taken by whichever analysis asks. Read, not run: no test of the tree
sends a signal.

**`step`.** `step 5` behind row 30 of a run in progress: 35 rows,
stopped; `resume`: 137. With a `.tran` card in the deck and no run in
progress, `step 5`: `Note: run starting`, 5 rows, stopped; `resume`:
137. The same while the run of another circuit is stopped, which is
given up for it (`serve-stop-ended.srv`, part 18).
`tests/regression/pipeserver/serve-resume.srv` passes unchanged.

**The list of the stops.** Behind a run that ended on `stop after 137`
the next `tran` meets the stop again, ends there again, and the `op`
behind it runs again.

### Tests

| test | what it holds | on the build of `529780870` |
| --- | --- | --- |
| `tests/regression/exitstatus/stop-ended-op.cir` | A in a batch run: an `op` behind a transient that ends on `stop when time = 100n` and on `stop after 137`, the stop met again by the next transient, the whole standard error; and a stop that no row meets as its control | FAIL: no line `WHEN-OP sim_status=0`, `AFTER-OP sim_status=0`, `AGAIN-OP sim_status=0`, and six lines too many on the standard error; the two lines of the control are there |
| `tests/regression/exitstatus/stop-ended-loop.cir` | B, the control section of that program line for line but for the names of its two files: the three targets, the guard, both `op`, the end of the deck, the rows in the file, the whole standard error, status 0 | FAIL: no line `OP1 sim_status=0`, two lines too many on the standard error |
| `tests/regression/pipeserver/serve-stop-ended.srv` | what a program on a pipe gets, the line of `endreply`, `$sim_status` and the rows: a transient, an ac analysis and an operating point that end on a stop, each with an `op` behind it; the count of a `step` whose run ends, is aborted, is resumed to its end, is given up for a new `tran`, is given up by `reset`, is given up for the `tran` of another circuit, and of one that starts a run; the count that is used up on the last row; a deck with an ac and a tran card whose `run` meets the stop on the last row of the ac analysis; and seven controls (a dc sweep that is stopped behind its last row, the rest of a count in the run that goes on, `step` in a run in progress, `step` that starts the run of the deck, also while the run of another circuit is stopped, and with `keepopinfo` an ac analysis that a stop, or the count of a `step`, stops by the row of its operating point) | FAIL: the run ends on a signal and has no line `ngspice done` (status 134 with the file as it is, 139 with its first 14 parts), and these lines differ: `OP`, `OPAGAIN`, `OPBEHINDAC`, `OPBEHINDOP` with `status=fail errors=1` and `sim_status 1`; `BEHINDSTEP` 43 rows, `BEHINDABORTED` 3, `BEHINDRESUME` 23, `GIVENUP` 40, `BEHINDRESET` 40, `BEHINDSTARTED` 13, `OTHERCIRCUIT` 40, each `status=fail errors=1`; `BEHINDLAST` `sim_status 1` and no row; the `run` of the two cards `sim_status 1` and no row of the transient. The lines of the controls are the same, those of parts 15, 16 and 18 in a run of parts 15 to 18 alone: in the whole file a failed line in front of them is counted into their first answer |
| `tests/regression/pipe/interp-stop-after.cmd`, part 6 | with `option interp`, an `op` behind the run that ended with a stop met in the rows of its last computed step | FAIL: `ERROR: 6: the operating point behind the run ... left sim_status 1` |
| `tests/osdi/stop-request.cmd` | an `op` in place of a transient that `$stop` has suspended at the row of a `stop after` | FAIL: `ERROR: stop-request: the operating point in place of the suspended run left sim_status 1` |
| `tests/regression/exitstatus/step-left-quit.cir` | a control: `step 50` seven rows before the end of the run, a transient that is aborted in its operating point, `quit 0`: status 0 and no death by a signal | PASS, which is what it is for |

The first four failures are those of `make check` in the directory of
the test on the build of `529780870`, before any source was changed;
the lines of the two cards in the third test were added later, and
their failure is that of the driver run by hand on the staged build of
that commit. The fifth is that of its driver, run by hand on the staged
build, and of `make check` on a build that cleared the request at the
end of the plot and had not yet `OUTstopForget()` (sha256
`e623f36d...`).

Parts 15 to 18 of the third test came with the review of the first form
of the cure. On the build of that form (sha256 `66befecf...`) `make
check` fails in them for what they are there for: the ac analysis of
parts 15 and 16 is not stopped (`KEEPOPSTOPPED status=ok`, `KEEPOPSTEP`
with 5 rows, `KEEPOPSTARTS status=ok`, and the plots of a second and a
third run), and `OTHERCIRCUIT` of part 17 has `status=fail` and 40
rows; part 18 passes there.

**Each place is held by a test.** With a switch read from the
environment that left out one place at a time (in the build tree for
these runs and taken out again; the build is `2205e069...` again behind
it, and the sources are the kept copies, `cmp`), the six tests of the
table and `serve-resume.srv`, `interp-stop-kept.cmd` and
`stop-tran.cmd`, run by their drivers:

| left out | fails |
| --- | --- |
| the comparison of the jobs in `OUTstopnow()` | `serve-stop-ended.srv`: the `run` of the two cards (`sim_status 1`, no row) |
| `OUTstopForget()` in `dosim()` | `serve-stop-ended.srv`: `BEHINDLAST` (`sim_status 1`, no row), and status 139 at `quit` |
| `ft_stepclear()` in `sim_lose_others()` | `serve-stop-ended.srv`: `OTHERCIRCUIT`, 40 rows |
| `sim_lose_others()` in `com_step()` | `serve-stop-ended.srv`: `STEPSTARTS18` with `status=ok` and 137 rows: the count of the `step` is gone |
| `ft_stepclear()` in `com_step()` | `serve-stop-ended.srv`: `BEHINDSTARTED`, 13 rows |
| `com_resume()` | `serve-stop-ended.srv`: `BEHINDRESUME`, 23 rows |
| `dosim()`, the count of the circuit in use | `serve-stop-ended.srv`: `GIVENUP`, 40 rows |
| `com_remcirc()` | `serve-stop-ended.srv`: `BEHINDRESET`, 40 rows |

and every other test passes each time. The last four rows were measured
on the first form of the cure, whose lines at those places are the
ones of now. The `op` behind a transient that ended on its stop, and
the one in place of a transient that `$stop` has suspended
(`stop-request.cmd`), are held by the two places of the request
together: with either one left out they run, and with neither, which is
what the build of `529780870` does, they are given up. With
`ft_stepclear()` clearing the count and leaving `steps`,
`step-left-quit.cir` fails: `FAILED: signal status files`, status 139.

`tests/regression/pipe/interp-stop-after.cmd` said in its header that
the request stays, and had its part 6 last for that reason;
`interp-stop-kept.cmd` said the same of its part 4. Neither asserted
it. The two comments say now what holds, and part 6 has the check of
the table.

`tests/regression/exitstatus` has 64 tests (61),
`tests/regression/pipeserver` 14 (13), `tests/osdi` 145 (144). Run on
the build `2205e069...`, each directory by `make -k check`: those
three, `tests/regression/pipe` (108 and the known failure of
`resource-keyword-case.cmd`), `opserver` (9), `misc` (58), `infotimes`
(25), `temper` (16), `runlog` (23), `features` (33) and `tests/lint`
(2): no other failure. They are the directories whose tests use `stop`,
`step` or `resume`. The whole suite was not run here.

## Not Changed

- **A `step` that something else cuts short keeps the rest of its
  count** for the `resume` that goes on with the same run: `step 50`
  behind row 60 with a stop after 70 is stopped with 70 rows, and the
  `resume` behind it with 110 (`Note: Stopped after 50 steps.`), before
  and now. `serve-stop-ended.srv`, part 10, has it as a control. Only a
  run that is over or given up loses the count. If the rest of a count
  is to go when the command returns, whatever stopped it, that is one
  line in `com_step()` in place of the calls elsewhere, and that part
  of the test reads 137.
- **`resume` behind a `$stop` at the row of a stop that was met** goes
  on with the run, which is stopped once more one time point later,
  without a message, and goes on at the next `resume`: 71 rows, 72,
  then 303 at the second event, before and now. The run that the
  request was made for takes it there. `DCtran()` returns for `$stop`
  before it asks; `src/spicelib/analysis/dctran.c` is not edited here.
  Issue `0091` has it with `option interp`.
- **A dc sweep is stopped behind its last row** and needs a `resume`
  to end (above).
- **A transient whose operating point fails, behind a `step` that was
  used up, ends ngspice at `quit` with a segmentation fault.** `stop
  after 100`, `tran 1n 100n`, `delete all`, `step 5`, `resume`,
  `altermod dm n = 0`, `tran 1n 100n` (`tran simulation(s) aborted`),
  `quit 0`: status 139, before and now; upstream 45.2 ends with 0.
  `DCtran()` ends the plot where the operating point failed and leaves
  the job pointing at it, and `DCtran_step_quit()`, which came from
  upstream on 2026-03-21 (`aab3371f3`), ends it once more for a run
  that a `step` has stopped. Issue `0091` reached it by a `step` with
  as many points as the run had; that way is closed, because the
  transient behind such a `step` is no longer given up. The other ways
  are open.
- **The plot of a stopped run that is given up stays open.** A run
  that is given up for an analysis of another circuit keeps its job and
  the plot that the job points at, and `quit` ends that plot if a
  `step` has been used up since (`DCtran_step_quit()`): measured, with
  the plot still there, status 0. With the plot destroyed in between
  that was read as the end of a plot that is gone, the hazard of issue
  `0127`, and `serve-stop-ended.srv` destroys no plot from its part 17
  on for that reason. It was run with issue `0127`: status 0 and no
  report of valgrind, before the change of that issue and behind it.
  `OUTendPlot()` does not read the plot of a transient.
- **The loop-gain analysis asks once behind its plots**
  (`src/spicelib/analysis/stban.c`, "a stop asked for while the
  finished sweep was written ... has nothing left to stop"). The call
  is left: it takes an interrupt as well, and the request of a row of
  that analysis, as it did.
- **A `stop when time ...` that is given behind a finished run** prints
  `would set breakpoint in the past, ignored!` and is in force all the
  same, as before.
- `ngspice --features` and the variables of `ft_cpinit()` are as they
  were, 303 lines and `server_version` 2: nothing that `endreply`
  counts has changed its meaning. A program cannot ask an executable
  whether it has this change.
