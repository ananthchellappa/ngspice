# Issue: Quit Behind a Refused Analysis Line Reads a Job That Is Gone

## Status

One defect, found by the review of the schedule of the temperature
(`doc/claude/specs/tran-temperature.md`). It is older than that work:
the build of `7f964eb40` has it. It came with commit `aab3371f3` of
2026-03-21, which lets `quit` end the plot of a transient that `step`
has left open. An ngspice-45.2 of upstream is older than that commit and
does not show it.

| | defect | state on branch `ver_55`, 2026-12-15 |
| --- | --- | --- |
| 1 | Behind an analysis line that is refused, `quit` reads the job of the analysis line before it, which was freed with its task | fixed |

## Summary

```
source rc.cir
tran 10u 1m
tran 10u 1m bogus
quit
```

The second line is refused (`unknown parameter on .tran`). `quit` then
reads freed memory. valgrind 3.26 on the build of `7f964eb40`:

```
Invalid read of size 4
 Address ... is 0 bytes inside a block of size 72 free'd
```

The block is the job of the first `tran` line.

## Impact

A read of freed memory, once, at `quit` or where a circuit is removed.
In the runs made nothing followed from it. What is read is the type of
the job: if the freed memory still says "transient", and `step` was
used, the plot pointer of the freed job is read next and handed to the
output writer, which can end ngspice in a crash where it should end
quietly.

The schedule of the temperature adds reasons for which a `tran` line is
refused, and a `resume` reads the same pointer since then
(`if_run()`, `CKTdoJob()`), so the defect became easier to reach.

## Root Cause

The circuit keeps the job of its last analysis in `CKTcurJob`.
`CKTdoJob()` sets it when a job is run, and nothing takes it back.

An analysis that a command line starts has a task of its own.
`if_run()` deletes the task of the line before, with its jobs, as soon
as the next line is read, before that line is parsed. A line that is
refused returns there: no job of it is run, and `CKTcurJob` still names
the job that went with the old task.

`quit` removes the circuit (`com_remcirc()`), and `DCtran_step_quit()`
asks `CKTcurJob` whether a transient was left open by `step`.

## Acceptance Criteria

1. The four lines above run under valgrind without an invalid read.
2. The whole suite is as before.

No test of the suite can see a read of freed memory, so criterion 1 is
checked by hand and no test was written first.

## Resolution

`if_run()` in `src/frontend/spiceif.c`: before the task of the line
before is deleted, the circuit forgets its job if that job belongs to
the task.

The place is `if_run()` and not `CKTdelTask()`: where a circuit is
removed, the tasks are deleted behind the circuit itself
(`com_remcirc()`: `if_cktfree()`, then `deleteTask()`), so
`CKTdelTask()` must not read the circuit. A first form of the fix did,
and valgrind showed a read of the freed circuit at `quit`.

Measured with valgrind 3.26, the four lines above:

| build | result |
| --- | --- |
| `7f964eb40` (staged) | invalid read of size 4, in a freed block of 72 bytes |
| the schedule of the temperature without this fix | the same, in a freed block of 120 bytes (the job has grown) |
| with this fix | no error |
| ngspice-45.2 of upstream | no error |

The whole suite on the fixed build: 767 PASS and the one known FAIL
(`tests/regression/pipe/resource-keyword-case.cmd`).

## Not Changed

`if_sens_run()` in `src/frontend/shyu.c` deletes the task of the line
before in the same way. It serves `sens2`, which ngspice does not use
(`src/frontend/runcoms.c`), and was left as it is.
