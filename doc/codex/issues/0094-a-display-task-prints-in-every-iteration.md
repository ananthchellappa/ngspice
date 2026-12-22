# Issue: `$strobe` of a Verilog-A Module Prints in Every Iteration, Accepted or Not

## Status

Resolved on 2026-12-21 on branch `ver_55`, on top of commit `91b914044`,
by the change that issue 0136 describes
(`0136-display-tasks-print-in-every-iteration.md`). That file was begun
as if the defect were new and is the record of the change: the
measurements, the mechanism, the tests, and what is not changed. This
file keeps the first report; its Resolution goes through the six
acceptance criteria below, and all six are met.

Reported on 2026-12-12 by the session that works on the Verilog-A
compiler, which saw it in its own decks. Measured here the same day on the
build of `b438ff513`. Older than the fork's work on events: the loader has
printed a display task's text at once since it was written.

## Summary

A `$strobe` (and `$display`, `$write`, `$monitor`) in the analog block of a
Verilog-A module prints its line in every evaluation of the module: in
every iteration of an operating point, in every iteration of every
timepoint of a transient, and in the load that linearizes an operating
point. The Verilog-AMS standard (2023, 9.4.6) says: "All the display
tasks, except $debug, shall not display output unless an iteration has
been accepted."

Measured with a module that prints one line per evaluation, in a circuit
of one voltage source, the module and one resistor:

- `op`: 5 lines per instance where the standard has 1. The first line has
  V(in) = 0, which is not the solution (0.5 V): it is the first iteration.
  Three more are iterations of the solve, the last is the linearization
  load.
- `tran 100n 300n`: 171 lines per instance for 59 saved rows, at 59
  different times, so about three lines per timepoint.

## Impact

- A model that reports something with `$strobe` floods the output, and
  the first lines of an operating point show values that are not a
  solution of the circuit.
- A line count says how often the module was evaluated, not how many
  points were solved.
- Tests in `tests/osdi` match lines that a module prints: twenty of them
  have a pattern for a line that begins with `OSDI `, and seven test
  models have a display task (counted with grep on 2026-12-12, before
  `analysis-values.cmd` was added). At least `initstep-list.cmd` and
  `analysis-values.cmd` tell the loads of an analysis apart by such
  lines. Which of the others would change was not looked at. A fix has
  to give such a test another way to see an evaluation, and the standard
  has one: `$debug` prints in every iteration. Tried by the checker of
  `analysis-values.cmd`: its model with `$debug` in place of `$strobe`
  compiles with OpenVAF-Reloaded `8ea6a5ae` and prints as many lines,
  with the prefix `OSDI(debug) n1:` in place of `OSDI n1:`.

## Root Cause

By reading; not looked at in a debugger.

- The compiled module hands the finished text to the callback `osdi_log`
  in the evaluation that reaches the statement.
- `osdi_log()` (`src/osdi/osdicallbacks.c`) prints it at once, with the
  prefix `OSDI <instance>: ` for a display task and `OSDI(debug) ` for
  `$debug`. Nothing holds a text back until the iteration it came from is
  accepted, and nothing tells `osdi_log()` which iteration that is.

## Acceptance Criteria

1. The lines of `$strobe`, `$display`, `$write` and `$monitor` are counted
   first, per analysis (op, DC sweep, transient with a rejected timepoint,
   AC, noise), against the number of accepted points.
2. A display task prints once per accepted point: the text of the
   iteration that was accepted, and nothing from an iteration or a
   timepoint that was not.
3. `$debug` prints in every iteration, as now.
4. A message of the module at another level (information, warning, error,
   fatal) is not held back.
5. The tests of `tests/osdi` that see an evaluation by a `$strobe` line
   are found first and moved to `$debug` or to a count of accepted
   points, without one of them losing what it holds.
6. If holding the text back needs a change outside `src/osdi`, that is
   said before anything is changed.

## Resolution

The loader holds the text of a display task with the instance and prints
it when the point of its evaluation is accepted; issue 0136 has the
mechanism (`src/osdi`, `OSDIopEnd()` at the end of `CKTop()`, and two
calls around the alternation of `EVTop()`). The criteria above, one by
one:

1. Counted first, on the staged build of `91b914044`, with the module
   `dispdio` of `tests/osdi/disptask.va`, lines of each of `$strobe`,
   `$display`, `$write` and `$monitor`: op 9 for its 1 point; `dc vin 0
   1 0.1` 36 for 11 points; a transient that rejects 2 timepoints 71
   for 22 rows, 20 of them at the two rejected times; ac 9 and noise 9
   for the 1 operating point of each. The table of 0136 has the other
   analyses.
2. Met. The same analyses print 1, 11, 22, 1 and 1 lines of each task.
   `display-accept-tran.cmd` holds that the k-th line of each task has
   the time of row k of the plot and that there is no line more;
   `display-accept-points.cmd` the operating points, the sweep with the
   voltage of each row, ac, noise, pz, tf, the sensitivity analyses, the
   searches by gmin stepping, source stepping and optran, and an
   operating point that fails, which prints none;
   `display-accept-again.cmd` and `display-accept-threads.cmd` two
   instances, a second run and a run behind `reset`, with KLU and with
   Sparse; `display-accept-events.cmd` the points at which an event has
   the instance evaluated once more; `display-accept-mixed.cmd` the
   operating point of a circuit with XSPICE event-driven instances,
   which is the last of several analog passes.
3. Met. `display-accept-tran.cmd`: `$debug` has printed as many lines as
   the run has iterations, 71. `display-accept-points.cmd` and
   `display-accept-again.cmd` hold that it has printed more lines than
   the analysis has points.
4. Met. `osdi_log()` holds a text only if its level is that of the
   display tasks, and every other level is printed when it comes, now
   in one call with the name of its instance (0136, "Every other
   message is one write"). `log-messages.cmd` passes unchanged; its
   tasks stand in the statement of an event, which runs once. For
   `$debug` the lines are counted per iteration, also with two threads
   (`display-accept-threads.cmd`), and `initstep-list.cmd` and
   `analysis-values.cmd` read them in every evaluation. No test counts
   the lines of `$info` or `$warning` of an analog block per iteration.
5. Met. The tests that saw an evaluation by a `$strobe` line are
   `initstep-list.cmd` and `analysis-values.cmd` (the other sources of
   `tests/osdi` have their display tasks in the statement of an event,
   under `@(initial_step)` or under a condition, and their tests pass
   unchanged). Both were moved to both: their lines of `$strobe` are
   held as one line for an accepted point, and their sources,
   `isteplist.va` and `anavals.va`, got a `$debug` with the same text
   beside each `$strobe`, so that every evaluation has a line as
   before. The two libraries were built again (0136 and
   `tests/osdi/README` say with what, and that the later compiler
   changes nothing that the tests print but those lines), and each of
   the six files of expectations has every line that it had before the
   change in the form of `$debug`. What the tests held of evaluations
   that are no accepted point, and hold again:
   - the load that linearizes an operating point: by the output
     variables that the tests read (`@n1[gac]`, `@n2[asum]`), and by
     its lines of `$debug` (`analysis-values.once`: the sums 19 and 23
     of `anaplain`, one line in each of the three analyses that have
     such a load);
   - the first load of the first timepoint of a transient, which is
     told "static" and "ic" beside "tran" (sum 24): one line of
     `$debug` of each module (`analysis-values.once`), also for the
     module that waits for `INITIAL_STEP`; `display-accept-tran.once`
     holds the same for `dispdio`;
   - the iterations of a solve ahead of the accepted one, the first of
     them at an input of 0 V: a statement under
     `@(initial_step("ac"))`, `("tran")` or `("noise")` runs in the
     first iteration of the operating point of its own analysis and of
     no other (`initstep-list.once`), a module that waits is told the
     analysis of the job from the first iteration on
     (`analysis-values.once`), and no iteration has the line of an
     analysis that is not its own (`.absent` of both).
6. Said first: the calls outside `src/osdi` are `OSDIopEnd()` at the
   end of `CKTop()` in `src/spicelib/analysis/cktop.c`, and
   `OSDIevtopBegin()` and `OSDIevtopEnd()` around the alternation of
   `EVTop()` in `src/xspice/evt/evtop.c`, each under `#ifdef OSDI`,
   with their declarations in `src/include/ngspice/osdiitf.h`. They
   were named in the briefs of the work before the code was written.
   An operating point has no other place at which the loader is told
   that the point stands, and in a circuit with XSPICE event-driven
   instances, whose operating point is found by analog and
   event-driven passes in turn, only `EVTop()` knows which analog pass
   is the last: an op, ac, noise or sensitivity analysis of such a
   circuit prints the lines of that pass (0136, "A circuit with
   event-driven instances").
