# Issue: `.options defas` Sets the Default Drain Area and Leaves the Default Source Area at 0

## Status

Fixed 2026-12-13 on branch `ver_55`. Old: the line is in the first
commit of the repository (`978f1c32a`, 2000-04-27). No upstream binary
was run for this. Found on 2026-12-13 by reading, while the option
table was read back for `ngspice --features`
(`doc/claude/specs/features-switch.md`).

## Summary

`defad` and `defas` are the areas that a MOS device takes for its drain
and its source when its line names none. `CKTsetOpt()` stored both in
the field of the drain area:

```
case OPT_DEFAD:
    task->TSKdefaultMosAD = val->rValue;
    break;
case OPT_DEFAS:
    task->TSKdefaultMosAD = val->rValue;
    break;
```

So `.options defas=3p` gave every device without `AS` a source area of
0 and every device without `AD` a drain area of 3p, and of `defad` and
`defas` on one card the one that was read last was the drain area.

## Impact

Wrong junction capacitances and leakage currents of the source and the
drain of every MOS device that relies on the default, with exit status
0 and no message. The devices that read the default source area are
those of six directories of `src/spicelib/devices` (a search for
`CKTdefaultMosAS`). A deck that names `AS` and `AD` on each device, or
that sets neither option, is not touched: both defaults are 0.

## Root Cause

A copied line in `CKTsetOpt()`, `src/spicelib/analysis/cktsopt.c`.
`CKTdoJob()` hands both fields of the task to the circuit
(`CKTdefaultMosAD`, `CKTdefaultMosAS`), and the field of the source
area was never written.

## Acceptance Criteria

1. With `.options defad=1p defas=2p` a level 1 transistor without `AS`
   and `AD` has `@m1[as]` = 2p and `@m1[ad]` = 1p.
2. With `defas` alone the drain area stays 0; with `defad` alone the
   source area stays 0.
3. No reference output of the suite moves.

## Resolution

`case OPT_DEFAS` writes `TSKdefaultMosAS`.

Test: `tests/regression/pipe/option-defas.cmd`, the three cases above.
On the binary before the change it fails at the first check, "both
given: the source area is not defas".

A deck that set `defas` and relied on what it did gets other numbers
now: the source area it asked for, and the drain area of `defad` or 0.
