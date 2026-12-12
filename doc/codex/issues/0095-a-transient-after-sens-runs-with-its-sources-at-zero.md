# Issue: A Transient After the `sens` Command Runs With Every Independent Source at Zero

## Status

Open. Met on 2026-12-12 by the checker of `tests/osdi/analysis-values.cmd`,
in a probe of its own, and run again by hand the same day on the build of
`4424111c4`. Old: the checker saw the same on the build of `b438ff513` and
on the ngspice 45.2 of the system. No Verilog-A device is needed. Nothing
is changed.

## Summary

In one session, a transient analysis that follows a `sens` command is
solved with every independent voltage source at 0 V, at every timepoint,
without a message. An `op` after it is right again, a second `tran` is
at 0 V again, and `reset` cures it (the last two from the checker's run).

Measured with a divider, `vs s 0 <source>`, `r1 s a 1k`, `r2 a 0 1k`, and
`tran 100n 300n`; the value is `v(s)` at the sixth timepoint:

```
source                           after `sens v(a)`   after `op`
dc 0.1 ac 1 pwl(0 0.3 1u 0.6)    0                   0.300144
dc 0.1                           0                   0.1
dc 0.1 sin(0.3 0.1 1meg)         0                   0.300302
```

An `op` behind the transient gives 0.1 V in all six runs. After the
`sens`, the "Initial Transient Solution" already has `s` at 0 (checker's
run).

In batch mode it was not seen: one deck with the cards `.sens v(a)` and
`.tran 100n 300n`, run with `-b`, has 0.3 V at time 0, on this build and
on the system's ngspice. Which of the two analyses ran first in that task
was not looked at.

## Impact

- A session, or a `.control` section, that runs `sens` and then `tran`
  gets a transient of a circuit without its sources, and nothing says so.
- Current sources and a `sens ... ac` in front were not tried.

## Root Cause

Not looked into.

## Acceptance Criteria

1. The cause is named before anything is changed.
2. A test in `tests/regression` runs `sens` and then `tran` in one
   session and holds the source values of the transient, for a source
   with a DC value alone, with a pwl and with a sin waveform, and for a
   current source.
3. The same after `sens ... ac`.
4. The values of the `sens` analysis itself, of an `op` and of a second
   `sens` behind it are unchanged.

## Resolution

None yet.
