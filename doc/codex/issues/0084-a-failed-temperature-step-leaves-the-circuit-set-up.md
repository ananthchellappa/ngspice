# Issue: After a Failed Temperature Step the Circuit Counts as Set Up, and Reading a Device Value Segfaults

## Status

Open. Found on 2026-12-11 by the check of device values that are read before
an analysis. That check saw it on the binary from before its own change as
well.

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

None yet.

Proposed by the check that found it, and not tried: `CKTdoJob()` calls
`CKTunsetup()` when `CKTsetup()` or `CKTtemp()` has failed, so that such a
circuit counts as not set up. `CKTunsetup()` frees the state vectors and,
through `NIdestroy()`, the solution vectors (`cktsetup.c:455-457`, `:483`),
and the rule of the front end then refuses the reads.
