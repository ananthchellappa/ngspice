# Issue: `$strobe` of a Verilog-A Module Prints in Every Iteration, Accepted or Not

## Status

Open. Reported on 2026-12-12 by the session that works on the Verilog-A
compiler, which saw it in its own decks. Measured here the same day on the
build of `b438ff513`. Older than the fork's work on events: the loader has
printed a display task's text at once since it was written. Nothing is
changed.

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

None yet.
