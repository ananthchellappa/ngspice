# Issue: `$simparam("iniLim")` at the Set-Up of a Verilog-A Module Is Left Over from the Analysis Before

## Status

Open, recorded on 2026-12-23 on branch `ver_55`, on top of commit
`482190f43`.

Reported by the session that maintains the compiler (OpenVAF-Reloaded)
from a probe of its own on the build of `482190f43`; the numbers under
Summary are that session's account. The cause was read in the code by
the main session of this work. Neither has been run by the main session
yet.

## Summary

A module can ask for `$simparam("iniLim")` where its set-up code runs:
in the first value of a variable (`real x = $simparam("iniLim", -1.0);`)
and, in a library built with `-s` by a compiler at `eac387dd` or later,
in an `analog initial` block. The value that ngspice gives there depends
on the analysis that ran before in the same session.

In one run of `op`, `dc`, `op`, `dc`, `tran`, `tran` the probe read at
the set-up, for the six analyses in turn:

- 0, 1, 1, 1, 0, 0 for a module that keeps a variable from one point to
  the next (hidden state), and
- 0, 0, 1, 0, 1, 0 for a module that keeps nothing.

The set-up that follows a DC sweep is given 1 once, whatever the module
keeps. A module with hidden state is set up again where a DC sweep
starts, and that set-up is given 1 as well.

VACASK, by the same probe, gives 0 at the set-up.

## Impact

The same deck gives a module another value at its set-up when an
analysis is put in front of it. What the module makes of it stays for
the whole analysis: for a `$simparam` in an `analog initial` block of a
library built with `-s`, the evaluations read what the set-up was given
(the compiler session's account). No model known to this work reads
`iniLim` at its set-up, and
the flag has no meaning there (no iteration runs), so the damage is to
repeatability, not to a known result.

## Root Cause

`get_simparams()` in `src/osdi/osdiload.c` makes the value from the
mode of the circuit, `ckt->CKTmode & MODEINITJCT`, for an evaluation
and for a set-up alike. A set-up of a job runs before the analysis sets
the mode (`CKTsetup()` and `CKTtemp()` in `cktdojob.c`), so it reads
what the analysis before left there. `DCtrCurv()` sets `MODEINITJCT`
where a sweep variable has passed its stop value and leaves the loop
with it. `DCop()` ends with `MODEINITSMSIG`; where a transient leaves
the mode was not read, and the probe read 0 behind one. The set-up
again inside a sweep (`setup_again()` in `src/osdi/osdisetup.c`) reads
the mode of the point it stands at.

The line is upstream's: it came with commit `778b73039` (2024-11-30),
which the upstream tags from `ngspice-44` on hold.

## Acceptance Criteria

- Every call of the set-up code of a module (`setup_model`,
  `setup_instance`: where a circuit is set up, where a module with
  hidden state is set up again, where a temperature changes) is given
  `iniLim` 0, whatever analysis ran before.
- An evaluation is given what it was given before: 1 while
  `MODEINITJCT` is set, 0 otherwise.
- No other simulator parameter changes.
- A test in `tests/osdi` runs several analyses in one session, a DC
  sweep among them, and fails on the build before the cure.

## Resolution

Open.
