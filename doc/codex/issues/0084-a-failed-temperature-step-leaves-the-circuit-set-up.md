# Issue: After a Failed Temperature Step the Circuit Counts as Set Up, and Reading a Device Value Segfaults

## Status

Fixed 2026-12-12 on branch `ver_55`; what was left as it is stands under
"Still open". Found on 2026-12-11 by the check of device values that are
read before an analysis. That check saw it on the binary from before its
own change as well. See Resolution.

## Summary

An analysis sets the circuit up and then runs the temperature step of every
device. When the temperature step fails, the analysis is aborted, but the
circuit stays set up. The front end then lets the values of a device be
read, and a device whose temperature step never ran is asked for them.

```spice
* a BSIM4 card whose toxe is negative, three instances
vd d 0 1
vg g 0 1
m1 d g 0 0 nch w=1u l=100n
m2 d g 0 0 nch w=2u l=100n
m3 d g 0 0 nch w=3u l=100n
.model nch nmos level=14 toxe=-1n
.end
```

`op` on this deck ends in the temperature step:

```
Fatal: Toxe = -1e-09 is not positive.
...
Fatal error: detected during BSIM4.8.3 parameter checking for
    model nch of device instance m3

doAnalyses: no such parameter on this device or parameter is missing

op simulation(s) aborted
```

What a command behind that `op` does, one ngspice process for each:

| command | result |
| --- | --- |
| `print @m1[vgs] @m2[vgs] @m3[vgs]` | all three are 0; the gate is at 1 V |
| `print @m3[cgbo]` | `-0.000000e+00`, ngspice goes on |
| `print @m1[cgbo]` | segmentation fault, exit status 139 |
| `print @m2[cgbo]` | segmentation fault, exit status 139 |
| `show m3` | the whole table, with `cgso` and `cgdo` as `-nan` |
| `show m1` | the table as far as `cgdo`, then a segmentation fault, 139 |

Run on 2026-12-11 with the `ngspice` binary built from `2d4b91852`, the
commands on its standard input (`ngspice -p`). With m1 as the only instance
of the card nothing crashes in the same run: `@m1[cgbo]` is `-0.000000e+00`
and `show m1` prints its whole table. The temperature step stops at an
instance that already has its parameters, see below.

## Impact

- A model parameter out of its range is an ordinary mistake, and `show` or
  `print @device[value]` behind the failed analysis is an ordinary thing to
  type. Together they end the process with a signal, and in `libngspice`
  that is the host program.
- The values that do not crash are not results. `@m1[vgs]` is 0 where the
  circuit has 1 V, and nothing says that no analysis has run.
- The front end has a rule for this case and it does not apply. Its comment
  names "a setup that failed" among the states in which a result does not
  exist (`src/frontend/spiceif.c:1201-1211`), but what it tests is true here.
- Not a matter of BSIM4 alone. `CKTtemp()` stops at the first device type
  that fails, so the devices of every type behind it have had no temperature
  step either.

## Root Cause

`CKTdoJob()`, `src/spicelib/analysis/cktdojob.c:164-176`:

```c
if (!error)
    error = CKTunsetup(ckt);

if (!error)
    error = CKTsetup(ckt);

if (!error)
    error = CKTtemp(ckt);

if (error) {
    return error;
}
```

- When `CKTtemp()` fails, what `CKTsetup()` has just made stays: `CKTisSetup`
  is 1 (`src/spicelib/analysis/cktsetup.c:311`), the state vectors are
  allocated (`:425-427`), and so are the solution vectors, by `NIreinit()`
  (`:437-440`, `src/maths/ni/nireinit.c:38`).
- `CKTtemp()` returns at the first device type that reports an error
  (`src/spicelib/analysis/ckttemp.c:28-33`). `BSIM4temp()` gives an instance
  its `pParam` at the top of its loop over the instances
  (`src/spicelib/devices/bsim4/b4temp.c:428`, `:449`) and checks the model
  at the bottom (`:2397-2403`). It returns at the first instance that fails,
  which is the last one of the deck here, and the instances behind it in the
  list keep `pParam == NULL`.
- The front end reads a value of an instance that can only be read if
  `ckt->CKTrhsOld` is not NULL: `instance_value_exists()`
  (`src/frontend/spiceif.c:1213-1217`), which `doask()` asks (`:1235`), and
  the same test for `show` (`src/frontend/device.c:771`, `:805`, `:847`). It
  is not NULL here.
- `BSIM4ask()` reads `here->pParam->BSIM4cgbo` for `cgbo`
  (`src/spicelib/devices/bsim4/b4ask.c:474-476`), through a null pointer for
  m1 and m2. It reads `vgs` from the state vector (`:253-255`), which is
  allocated and was never written.

## Acceptance Criteria

1. With the deck above, `print @m1[cgbo]`, `print @m2[cgbo]` and `show m1`
   behind the failed `op` end with a message, and ngspice goes on. No signal.
2. `print @m1[vgs]` behind the failed `op` prints no number that no analysis
   has computed. It is refused as a read before the first analysis is.
3. An analysis that follows on the same circuit is not changed: it begins
   with a complete setup, as it does today.
4. A committed test holds 1 and 2, in a directory whose driver can tell a
   signal from an error exit.

## Resolution

`CKTdoJob()` calls `CKTunsetup()` when `CKTtemp()` has failed
(`src/spicelib/analysis/cktdojob.c`), and returns the error of the
temperature step as before. The state vectors and the solution vectors
are freed and `CKTisSetup` is 0, so the rule of the front end refuses the
reads. A `print` of the table above gives one line for each value it
names,

```
Error: @m1[cgbo] is not available yet: it can only be read, and no analysis has set the circuit up.
```

a `show` lists the values that can be set and no others, and ngspice goes
on (run on 2026-12-12, one process for each command; once under valgrind
with a second circuit that fails in the same way and is removed: no
error). The next analysis finds a circuit that is not set up and sets it
up, which is what it did before by undoing the setup first.

Only for the temperature step. The check that found the defect proposed
the same call for a `CKTsetup()` that failed, and it is not made. After a
setup that failed the reads are refused already: the solution vectors are
the last thing `CKTsetup()` makes, and those of the analysis before were
freed by the `CKTunsetup()` in front of it
(`tests/regression/pipe/device-value-before-analysis.cmd`, part 6). And
`CKTunsetup()` ends ngspice when it finds a node that a device has not
taken back (`cktsetup.c:474-477`); whether a setup that stopped half way
can leave one was not tried. For such a circuit it runs at the next
analysis, as before.

The `snload` command sets the circuit of its deck up and runs the
temperature step itself, without `CKTdoJob()` (`com_snload()`,
`src/frontend/spiceif.c`). Behind a step that failed there the same
reads gave the same results, 0 for `@m1[vgs]` and a segmentation fault
for `@m1[cgbo]`, with and without the change above (found by the check
of that change, 2026-12-12). `com_snload()` makes the same call when its
`CKTtemp()` has failed. The reads are refused, `show m1` lists the
values that can be set, and the circuit stays loaded: with the card
repaired by `altermod` an operating point runs on it (run on 2026-12-12,
once under valgrind with `remcirc` behind it: no error).

Test: `tests/regression/pipe/device-value-failed-temp.cmd`, which fails
without the change: the three `vgs` and the `cgbo` of m3 are read as 0,
and the run ends at `@m1[cgbo]` with a segmentation fault. It also holds
that the same circuit, its card repaired with `altermod`, gives the
operating point of a circuit that never failed. Its part 6 is for
`snload`: without the call in `com_snload()` `@m1[vgs]` and the `cgbo`
of m3 are read as 0 there and the run ends at `@m1[cgbo]` with a
segmentation fault.

## Still open

- A second analysis on the circuit above, the card not repaired, is not
  refused: `BSIM4checkModel()` keeps the name of the model it checked
  last and does not check a model of that name again
  (`src/spicelib/devices/bsim4/b4check.c:50-59`). The operating point is
  then sought with the card as it is and does not converge, and the
  values of the devices can be read, since an analysis has run. The same
  before and after this change (run on 2026-12-12 with both binaries).
  For the same reason a deck that is loaded again in one process is not
  checked when its model has the name that was checked last.
- The analysis reports the failure as `doAnalyses: no such parameter on
  this device or parameter is missing`, the text of the error number the
  device returns. The lines above it name the parameter and the model.
- `CKTunsetup()` is called at both places without a look at what it
  returns. If the unsetup of a device reported an error, it would return
  before `NIdestroy()`, the solution vectors would stay and the reads
  would be allowed again (`cktsetup.c`; read only: no device was found
  that does so, and not all were searched).
- Two other callers of `CKTtemp()` do not undo the setup when it fails:
  the AC sensitivity analysis (`cktsens.c`) and the DC sweep, which
  ignores the result at five places (`dctrcurv.c`). In both the same
  step has succeeded in `CKTdoJob()` just before; read only, no way to
  the crash was built.
- The message of a failed temperature step can carry the name of the
  routine of an earlier error of the same process, `... detected in
  routine "OSDI setup_model"` behind a deck whose Verilog-A model had
  failed in its setup: the name is not reset (the second checker's run
  of 2026-12-12).
- A `snload` whose deck is in order and whose snapshot file cannot be
  opened (`Error: Couldn't open "none.snap" for reading`) returns with
  the circuit set up and marked as in progress, and no analysis has run;
  by reading, the same for a file of another version or one that is too
  short. Behind the file that could not be opened `@m1[vgs]` reads
  0 on a circuit whose gate is at 1 V, and `state` reports an operating
  point (the second checker's run of 2026-12-12; no temperature step
  failed, so the change above does not apply). Not fixed: each of the
  returns of `com_snload()` behind the setup would have to undo it.
- Met on the same path and fixed in a commit of its own: `snsave` on a
  circuit that no analysis had been asked for followed a null pointer
  (`task->jobs`) and ended ngspice with a segmentation fault; test
  `tests/regression/pipe/snsave-no-analysis.cmd`.
