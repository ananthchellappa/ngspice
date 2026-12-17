# Spec: `.option opvmax`, and an operating point that can be stopped

## Status

Implemented on `ver_54`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

Files:

| file | part |
| --- | --- |
| `src/spicelib/analysis/cktop.c` | `op_iter()`, `CKTopInRange()`, the chain of methods in `CKTop()` |
| `src/spicelib/analysis/optran.c` | the interrupt, the range and the smallest time step of the transient that is tried last |
| `src/spicelib/analysis/cktsopt.c`, `cktntask.c`, `cktdojob.c`, `optdefs.h`, `tskdefs.h`, `cktdefs.h` | the option |
| `src/include/ngspice/sperror.h`, `src/spicelib/parser/sperror.c` | `E_OPSTOPPED`, `E_OPVMAX` |
| `src/frontend/cpitf.c` | `opvmax_version` |
| `tests/regression/opserver/opvmax.cir` | the test |

## 1. The case

A current source forces a drain current into one transistor, and an ideal
amplifier drives the gate until the drain sits at a given voltage. When the
device cannot carry the current there is no operating point. Two things
were seen (sky130 `nfet_01v8`, W = 1, L = 0.15):

- 1 mA at 0.1 V: `op` ends with `Note: Source stepping completed`,
  `sim_status` is 0, and the solution is `v(d) = 1e9`, `v(g) = 1e15`.
- 20 mA at 0.9 V: source stepping fails, `Note: Transient op started`, and
  the process runs on. An interrupt does nothing.

## 2. An interrupt ends an operating point

`CKTop()` tries the direct iteration, gmin stepping, source stepping and
last a transient with the sources at their values (`OPtran()`, on by
default as `optran 1 1 1 100n 10u 0`). None of them asked the front end
whether to stop, as the transient analyses do once per time point.

Every Newton iteration of the first three now goes through `op_iter()`,
which asks first (`IFpauseTest`). On a yes the iteration is not made and
counts as one that did not converge. So the method in progress ends by its
own path for a failure, with the gmin and the factor of the sources put
back, the methods after it are not tried, and `CKTop()` returns
`E_OPSTOPPED`. `OPtran()` asks at every time point it accepts and after
every iteration.

The analysis then fails: `doAnalyses: operating point given up on an
interrupt`, `op simulation(s) aborted`, `sim_status` 1. It is not a pause:
there is nothing to resume. This holds for the operating point that
precedes an ac, tran or noise analysis as well.

## 3. The smallest time step of the transient

`OPtran()` gives up with "timestep too small" when the step is at
`CKTdelmin`. A tran job sets that (`TRANinit()`); an op job leaves it 0, and
the test was never met. It now takes, for the time of the transient, the
value a tran job with the same largest step has (1e-9 of it with XSPICE,
1e-11 without), and puts the old value back when the transient ends by
success, by an interrupt or by `opvmax`.

This is a floor, not a bound on the time. The second case of section 1 still
does not end by itself in useful time: its step shrinks slowly, from 1e-11 s
to 1e-12 s over tens of thousands of points, and the floor is 1e-16 s. It
ends

- on an interrupt (section 2),
- with `opvmax` (section 4): at once,
- with the transient switched off: `optran 1 1 1 0 0 0`, which has been
  there all along. Then `op` fails when source stepping has.

## 4. `.option opvmax=<volts>`

Off by default (0). With `opvmax > 0` a solution with a node voltage beyond
it, in either direction, or with a voltage that is not a number, is not
taken (`CKTopInRange()`):

```
Error: no operating point: node d is at 9.99984e+08 V, beyond opvmax = 1000 V.
```

- After the direct iteration, gmin stepping and source stepping: the method
  counts as failed and the next one is tried. Another method may find
  another solution.
- In the transient: at the first accepted time point with a node beyond the
  limit the transient is given up.
- When all have failed the analysis has: `doAnalyses: no operating point
  within opvmax`, `sim_status` 1, no plot.

Only node voltages are looked at, not branch currents.

In a deck it is `.option opvmax=1000`, which every `reset` keeps. Given
with the `option` command it is one of the current circuit, and a `reset`
builds a new one from the deck.

`opvmax_version` is 1 when sections 2 and 4 hold.

## 5. Limits

- An operating point that needs minutes inside one Newton iteration is not
  stopped before that iteration ends; the question is asked between
  iterations.
- An interrupt during the operating point of a tran analysis ends the
  analysis, where before it was kept until the first time point and then
  paused it.
- There is no test in the tree that sends a signal. The interrupt was tried
  by hand in the pipe server on the second case of section 1: the reply to
  the interrupted `op` arrives at once with `status=fail`, and the next `op`
  of the same circuit is solved.
- A branch current is not looked at (section 4), and the transient that is
  tried last can make one of the size of 1/gmin. Source stepping leaves
  gmin on the diagonal of the matrix once its first solution, with the
  sources at zero, has converged (`gillespie_src()`), whether it then
  completes or fails, and the transient runs with it. An equation that
  reads `0 = 5` at the solution, with an element on its diagonal that
  holds 0, is solved there as `gmin * x = 5`. Measured on 2026-12-17 with
  Sparse, on ngspice 45.2 as well: `b1 0 n i = v(c) > 0.5 ? 5 : -v(n)*1m`
  with `v(c)` at 0.75 V ends with `Note: Transient op finished
  successfully` and `v(n) = 5e12`, and with `5e10` for `gmin = 1e-10`,
  behind nine warnings of a singular matrix and of the steppings that
  failed. `opvmax = 1000` makes that deck fail, and with KLU it fails by
  itself ("timestep too small"). A Verilog-A branch whose equation reads
  the same was reported with 5e12 A as its current, with Sparse and with
  KLU (not measured here), and no `opvmax` stops that.

## 6. Tests

`opvmax.cir`: 1 kA into 1 kohm is 1e6 V. Without a limit `op` takes it; with
`opvmax = 1000` it fails and `sim_status` is 1; with `opvmax = 2e6` and with
`opvmax = 0` it takes it again.
