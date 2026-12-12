# Issue: `$fatal` of a Verilog-A Module Is Reported as "impossible error - can't occur"

## Status

Fixed 2026-12-12 on branch `ver_55`, filed the same day. Seen on
2026-12-12 by the session that works on the Verilog-A compiler, in its
probe of local parameters, and measured here the same day on the build of
`a7f92c7fa`. Old: the two returns are those of the first OSDI loader
(2022). See Resolution, and "Also Met, Not Changed" for what a `$fatal`
does in other places.

## Summary

A Verilog-A module that calls `$fatal` in the code that sets an instance
up prints its own line, and ngspice adds one that is wrong:

```
OSDI(fatal) nf: the parameter setup is 1
Error in instance (or model for instance) nf
doAnalyses: impossible error - can't occur detected in routine "OSDI setup_instance"

op simulation(s) aborted
```

The analysis does not run, as it should not. Nothing impossible has
happened: the module asked for the end.

Measured with a conductance that calls `$fatal` or `$finish` in a
statement that depends on a parameter alone, and `$fatal` where a voltage
is above a threshold and in the statement of a `timer()`;
`tests/osdi/fatalat.va` is that module. For the other rows and for "Also
Met, Not Changed" it also had `$fatal` after a time, `$fatal` under
`analysis("ac")` and `$finish` where the voltage is above the threshold.
It was
compiled with OpenVAF-Reloaded `8ea6a5ae`, which puts a statement that
depends on parameters alone into `setup_instance`:

| task and place | line of ngspice | batch status |
| --- | --- | --- |
| `$fatal`, set-up of an instance | `doAnalyses: impossible error - can't occur detected in routine "OSDI setup_instance"` | 1 |
| `$finish`, set-up of an instance | the same line; the module prints nothing | 1 |
| `$fatal` in an evaluation, `op`, `optran 1 0 0 0 0 0` | `doAnalyses: impossible error - can't occur` | 1 |
| `$fatal` in the statement of a `timer()`, transient, nothing set | `doAnalyses: impossible error - can't occur` | 1 |
| `$fatal` in an evaluation, `op`, default methods | `doAnalyses: OP:  Timestep too small; cause unrecorded.`, behind 42 lines of the module | 1 |
| `$fatal` in an evaluation, later point of a transient | `doAnalyses: TRAN:  Timestep too small; time = 1e-06, timestep = 5e-20: cause unrecorded.`, behind 25 lines of the module | 1 |
| a parameter out of its range | `doAnalyses: 1 errors occurred during initialization detected in routine "OSDI setup_model"` | 1 |

The last row is the message of an error that the module reports in its
set-up, and the pattern of a line that says what happened.

No statement of the module reached `setup_model` with this compiler: a
`$fatal` that depends on model parameters alone runs in `setup_instance`
("Error in instance (or model for instance)"), and `setup_model` reported
only the parameter out of its range.

In a session the commands behind the analysis run. After a `$fatal` or a
`$finish` in the set-up, `op` again prints the same lines again;
`altermod` to a value without the task and `op` solve the circuit; a
transient runs. After a `$fatal` in an evaluation, `alter` of the source
to a voltage below the threshold and `op` solve the circuit. After a
`$fatal` in the statement of an event the transient keeps its rows before
the event, and `op` solves the circuit.

## Impact

- A user who reads "impossible error - can't occur" looks for a defect of
  ngspice where a module has refused its parameters.
- A compiler that checks a local parameter against its range reports it
  with `$fatal` in the set-up code: every such module gets the line.

## Root Cause

`handle_init_info()` (`src/osdi/osdisetup.c`) returned `E_PANIC` when the
flags that `setup_model` or `setup_instance` hand back have
`EVAL_RET_FLAG_FATAL` or `EVAL_RET_FLAG_FINISH`. `OSDIload()`
(`src/osdi/osdiload.c`) returned `E_PANIC` when an evaluation had set
`EVAL_RET_FLAG_FATAL`, and so did `occur()` (`src/osdi/osdievent.c`) for
the evaluation that runs the statement of an event. `SPerror()`
(`src/spicelib/parser/sperror.c`) has
"impossible error - can't occur" for that code, and `INPerror()` puts
the name in `errRtn` behind it, which the callers of
`handle_init_info()` set.

In the runs above the error of `OSDIload()` reached that line only where
the iteration that returned it was the last thing the analysis tried. An
iteration that returns an error is one that did not converge: the
operating point goes on with gmin stepping, source stepping and its
transient, a transient cuts the step, and the error of the analysis is
the one of the last method, "Timestep too small". With
`optran 1 0 0 0 0 0` the first iteration is all there is. Nothing tries
again behind the statement of an event, so the error of `occur()` reached
the line with nothing set: that is the place a user meets.

## Acceptance Criteria

1. Behind a `$fatal` in the set-up of an instance, in an evaluation and
   in the statement of an event, the line of ngspice names the task.
   "impossible error" is not printed for it.
2. `$finish` in the set-up has a wording of its own.
3. The analysis ends where it ended, with the same status in batch mode,
   the same lines of the module and the same session behind it.
4. `E_PANIC` stays where something internal went wrong.

## Resolution

Two error codes of the simulator, beside the ones for an operating point
that was given up (`src/include/ngspice/sperror.h`), with their text in
`SPerror()`:

```
E_VAFATAL    a Verilog-A module ended the analysis with $fatal
E_VAFINISH   a Verilog-A module ended the analysis with $finish
```

`handle_init_info()` returns the first for `EVAL_RET_FLAG_FATAL` and the
second for `EVAL_RET_FLAG_FINISH`; `OSDIload()` and `occur()` return the
first. The lines are

```
doAnalyses: a Verilog-A module ended the analysis with $fatal detected in routine "OSDI setup_instance"
doAnalyses: a Verilog-A module ended the analysis with $finish detected in routine "OSDI setup_instance"
doAnalyses: a Verilog-A module ended the analysis with $fatal
```

A code and not a text in `errMsg`, as the parameter out of its range has
it: `errMsg` is taken and freed by `INPerror()`, which runs when the
error is the one of the analysis. The error of a load often is not. A
text set there would stay behind an iteration that was tried again with
success, and be printed for the next error that has no text of its own;
`DCtran()` and `OPtran()` overwrite `errMsg` without freeing it when they
give up. No code in `src` compares an error with `E_PANIC` (grep): on
its way to the front end the code is compared with zero, with `E_PAUSE`
and with the codes of the search for an operating point. That search
also compares two results with each other: it prints "Transient op
failed, cause unrecorded" when its transient returns an error that is
neither the one of the method before it nor one it knows. The three
places return one code, as they did before, so two results that were
equal still are.

Tests, in `tests/osdi`, with `fatalat_compact.osdi`:

- `fatal-setup.cmd`: `$fatal` and `$finish` in the set-up. Each line
  above is there once, with the line of the module and the line of the
  loader; "doAnalyses: impossible error" is not there; the analysis
  leaves no plot; after `altermod` the circuit is solved.
- `fatal-load.cmd`: `$fatal` in an evaluation of an `op` behind
  `optran 1 0 0 0 0 0`. The line is there once, with one line of the
  module; the analysis has no values; with the source below the
  threshold the circuit is solved.

- `fatal-event.cmd`: `$fatal` in the statement of a timer that is due at
  1 us of a transient to 2 us. The line is there once, with one line of
  the module; the transient has rows before the event and none behind it
  (33 rows, the last at 9.656e-07 s, when it was written); an `op` behind
  it is solved.

The first two failed on the build of `a7f92c7fa`, with the module as it
was before it had the timer, and the third on a build that had the first
two places changed and not the third, each with "something printed
matches: ^doAnalyses: impossible error".

Not changed: when an analysis ends, the status of a batch run (1 in the
rows of the table that had 1), the lines of the module, the lines
"Timestep too small" of the default methods, and what `$finish` does in
the statement of an event.

## Also Met, Not Changed

- **`$fatal` in the load that linearizes an operating point** (the model
  asks `analysis("ac")`): the line of the module is printed and the ac
  analysis runs to its end, with the status 0. `OSDIload()` returns from
  that load before it looks at the flag, in a build with OpenMP.
- **`$finish` in an evaluation that is not the statement of an event** is
  not acted on: an `op` and a transient run to their end, without a line.
- **`errRtn` is never cleared.** After an error in the set-up of a
  Verilog-A instance every later error line of the process ends with
  `detected in routine "OSDI setup_instance"`, also the one of a load in
  another circuit.
- **A temperature update** (`setup_again()` in `src/osdi/osdisetup.c`)
  goes on with the next instance after an error and returns the result of
  the last one. Read, not run.
- `altermod` to a value with the task, behind a transient, ends ngspice:
  "Error during changing a device model parameter!" and the status 1. The
  same for a parameter out of its range.
