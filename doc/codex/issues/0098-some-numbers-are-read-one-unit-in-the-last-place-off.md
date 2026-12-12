# Issue: Some Numbers of a Netlist Are Read One Unit in the Last Place Off

## Status

Open, recorded 2026-12-12 on branch `ver_55`; nothing changed. Seen on
2026-12-12 by the session that works on the Verilog-A compiler, in a
comparison with another simulator, and measured here the same day on the
build of `a7f92c7fa` and on the system's ngspice 45.2, which gives the
same figures. Old, and upstream's.

## Summary

Some decimal numbers reach a device one unit in the last place away from
the double that is nearest to what was written. Measured with seven
capacitors and `@c[capacitance]`, against the quotient of two exact
doubles (`3/1e8`, `6/1e9`, ...), which is rounded once:

| written | value read minus nearest double |
| --- | --- |
| `3.0e-8` | +6.61744E-24 (one unit in the last place) |
| `30n` | +6.61744E-24 |
| `6e-9` | +8.27181E-25 (one unit in the last place) |
| `6n` | +8.27181E-25 |
| `0.006u` | +8.27181E-25 |
| `5e-9` | 0 |
| `8e-9` | 0 |

A number typed in a command is off the same way: `let e = 3.0e-8 - 3/1e8`
gives 6.61744E-24, and the same for `30n` and `6e-9`.

## Impact

- A relative error of 2.2e-16 in a parameter. No result of a circuit
  that is well conditioned changes in a digit anybody reads.
- A comparison of two simulators to the last bit, or of ngspice with a
  value computed elsewhere, differs where the other side rounds once.

## Root Cause

Both readers round twice. `INPevaluate()`
(`src/spicelib/parser/inpeval.c`) collects the digits of the mantissa as
an integer in a double, adds the scale factor and the exponent to one
power of ten, and returns `mantis * pow(10.0, exponent)`. The reader of
the command language (`src/frontend/parser/numparse.c`) does the same
with `mant * pow(10.0, expo)`. A negative power of ten is not a double,
so `pow()` rounds once, and the product rounds again. `3.0e-8` is
30 times the double nearest to 1e-9, `6n` is 6 times that double.

## Acceptance Criteria

1. A number written in a netlist or a command is the double nearest to
   its decimal value, for every scale factor.
2. A number that is read right now is read as before.

## Resolution

None. A reader that rounds once (`strtod()` on the digits and the summed
exponent) would move the last digit of very many values in every deck,
and with them reference outputs of the test suite and of users, for a
gain no circuit shows. Recorded so that a comparison to the last bit
knows where a difference of one unit comes from.
