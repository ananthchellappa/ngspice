# Issue: With `option interp` a Stopped Transient Is Not Resumed

## Status

Open. Filed 2026-12-12 on branch `ver_55`. Met on 2026-12-11 by the
checkers of the changes to the output writer (`9ae719fe3` to `cf1a31a47`,
`0bbd91d77`) and run again by hand on 2026-12-12 with the binary built
from `0bbd91d77`. All of it is older than those changes: the code of
`option interp` is upstream's. Nothing is changed yet.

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

None yet.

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
