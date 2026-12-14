# Issue: With KLU, a Matrix That Is Singular to Working Precision Is Solved Without a Word

## Status

One defect, found by the tests of the Verilog-A compiler. It is old:
the build of the commit before this one has it, and so has an
ngspice-45.2 of upstream, with the same digits.

| | defect | state on branch `ver_55`, 2026-12-14 |
| --- | --- | --- |
| 1 | With `option klu`, a circuit whose matrix is singular has an operating point, a dc sweep and a transient with node voltages of 1e+15 V, without a message and with the exit status 0, where Sparse says "singular matrix" | A warning, once in a run (an analysis command, `run`, or a whole deck in batch mode): the smallest pivot of the factors behind an accepted solution is compared with the option `pivtol`. No result, no exit status and no step of a solution method is changed |

Upstream 45.2, on the circuit of the summary, with `-n` and a home
directory of its own:

- `option klu`: `op` has v(a) 9.007199e+15 and v(c) 4.503600e+15, `dc
  va 0 1 0.5` has 3.002400e+15, 6.004800e+15 and 9.007199e+15 at the
  node a, and `ac lin 1 1k 1k` has 6.004800e+15 there. No message.
- `option sparse`: `op` has six lines "Warning: singular matrix:
  check node a", then "Note: Transient op finished successfully" and
  3.999644e+11 V at the node a; the ac analysis ends with "doAnalyses:
  matrix is singular".

The numbers are those of this branch before the change.

## Summary

```
* a circuit without an operating point
va as 0 1
ra as a 1
vc cs 0 -0.5
rc cs c 0.5
rca c a 0.5
f1 a 0 vc -2
.end
```

The two node equations contradict each other: with the current of
`vc` put in, the node a asks for v(a) - 2 v(c) = 1 and the node c for
v(a) - 2 v(c) = 0.5. The circuit has no operating point, and its
matrix is singular.

Through `ngspice -p -n` with `set num_threads = 1`, each analysis by
its command on a circuit that is built anew:

| | KLU, before | KLU, now | Sparse, before and now |
| --- | --- | --- | --- |
| `op`: v(a), v(c) | 9.007199e+15, 4.503600e+15, no message | the same values, and the warning once | six times "Warning: singular matrix:  check node a", gmin stepping and source stepping fail, "Note: Transient op finished successfully", 3.999644e+11, 1.999822e+11 |
| `dc va 0 1 0.5`: v(a) | 3.002400e+15, 6.004800e+15, 9.007199e+15, no message | the same values, and the warning once for the sweep | the messages of `op` for the first point, then 1.333215e+11, 2.666430e+11, 3.999644e+11 |
| `tran 1n 10n`: v(a) | 59 rows of 9.007199e+15, no message | the same rows, and the warning once | the messages of `op`, then 59 rows of 3.999644e+11 |
| `ac lin 1 1k 1k` with `ac 1` at `va`: vm(a) | 6.004800e+15, no message | the same value, and the warning once, of its operating point | "doAnalyses: matrix is singular", "ac simulation(s) aborted" |

The warning:

```
Warning: nearly singular matrix:  check node c (KLU pivot 5.55e-17 is below pivtol 1e-13); the solution may be meaningless
```

The exit status is 0 in every cell, before and now.

## Impact

1. **A result that means nothing, without a message.** 9e+15 V at a
   node, in an operating point that is found at once, at every point
   of a sweep and at every time point. A circuit that has no solution
   is a mistake of its author, a source that feeds back with the gain
   that cancels a conductance, and the simulator is where the author
   finds out.
2. **The two solvers disagree on one deck**, and the one that says
   nothing is the one that a user whose init file has `option klu`
   runs every day. The test suite runs Sparse.
3. **An option that is not read.** `pivtol` is documented as the
   smallest pivot that is accepted. With KLU it had no effect at all.

## Root Cause

- **KLU finds a matrix singular only where a pivot is exactly zero.**
  `SMPluFac()` and `SMPreorder()` (`src/maths/KLU/klusmp.c`) return
  `E_SINGULAR` where `klu_refactor()` or `klu_factor()` has left
  `Common->status == KLU_SINGULAR`, and KLU sets that where
  `IS_ZERO()` of a pivot holds (`klu_kernel.c:509`,
  `klu_factor.c:205`, `klu_refactor.c:399`). `klu_refactor()` does not
  test a block of one equation at all (`klu_refactor.c:331`). The
  argument `PivTol`, which is `ckt->CKTpivotAbsTol`, the option
  `pivtol` with the default 1e-13, is not read with KLU: `SMPluFac()`
  has `NG_IGNORE (PivTol)`, and `SMPreorder()` passes it to Sparse
  only.
- **KLU scales the rows.** `klu_defaults()` sets `Common->scale = 2`:
  every row is divided by its largest entry before the matrix is
  factored (`klu_scale.c`; `klu_kernel.c:263`, `klu_factor.c:198`,
  `klu_refactor.c:371`). Here the row of the node a, (-1, 3, -2, -2),
  becomes thirds. The arithmetic is no longer exact, and the pivot
  that is zero comes out as 5.55e-17, which is 2^-54. The solution is
  the right-hand side divided by it: the 9.007199e+15 V at the node a
  are 2^53, the 0.5 by which the two equations differ over that
  pivot.
- **Sparse finds this circuit singular because its arithmetic is
  exact here.** It does not scale, the elimination of these entries
  has no rounding, and the pivot is exactly zero. A small pivot that
  is not zero is accepted by Sparse too: see "Also Met, Not Changed".

The pivot of 5.55e-17 is rounding noise, so it belongs to this
compiler and this processor (gcc, x86-64). Where the same elimination
rounds to exactly zero, KLU says "singular matrix" as Sparse does.

## Acceptance Criteria

1. With `option klu`, an operating point, a dc sweep and a transient
   of the circuit of the summary print the warning, once in a run,
   and a second run prints it again. The line names a node of the
   circuit, the pivot and `pivtol`.
2. Nothing else changes: the analyses end as they did, with the
   values they had and the exit status they had. An error at this
   place would end circuits that solve today, an island of nodes that
   only a leakage holds or a controlled source into a node that only
   gmin holds, so it is a warning.
3. With Sparse nothing changes, and the warning is never printed.
4. A circuit with an operating point does not warn: a divider, a
   diode behind a resistor, and two nodes that 1 Ohm joins and
   1e11 Ohm hold, whose smallest pivot is 2e-11.
5. The option `pivtol` governs the warning and nothing else: with
   `option pivtol=1e-9` the last of these circuits warns, and its
   node voltages are bit for bit what they are with the default.
6. A solution with the sources stepped down is not looked at: an
   operating point that begins with source stepping does not warn of
   the point with the sources at zero, and it does warn of what the
   stepping ends with.
7. Without KLU in the build nothing is compiled that was not, and no
   reference output of the suite moves.

## Resolution

### A warning where the iteration accepts a solution

`SMPkluSmallestPivot()` (`src/maths/KLU/klusmp.c`, declared in
`src/include/ngspice/smpdefs.h` inside `#ifdef KLU`) looks through
the pivots of the real factors that KLU holds, `Numeric->Udiag`, and
returns the magnitude of the smallest one and the number of the
equation of its column. `Udiag [k]` is the pivot in the column k of
the permuted matrix, which is the column `Symbolic->Q [k]` of the
matrix that was loaded: the same mapping by which KLU reports a pivot
of zero in `Common->singular_col`, and `SMPgetError()` adds 1 to it
for the number of the equation. A block of one equation, which the
ordering of KLU makes of an equation that depends on no later one,
has its only element in `Udiag` as well. The pivots are those of the
scaled matrix, so each is a part of the largest entry of its row.
Nothing of KLU's own files is changed.

`NIiter()` (`src/maths/ni/niiter.c`) calls it where it leaves with a
solution that has converged: the factors are then the ones that made
that solution. A pivot below `ckt->CKTpivotAbsTol` is reported with
the name of the node of its column (`NODENAME`, as the message of a
singular matrix names it). A counter beside `msgcount`, the one that
limits the lines "singular matrix", is set by the first warning and
ends the looking, and `NIresetwarnmsg()` clears both. `dosim()`
(`src/frontend/runcoms.c`) calls that at the start of every run: of
each analysis command, of `run`, and of a deck in batch mode. A deck
in batch mode with `.op`, `.dc` and `.tran` is one run and has one
line for the three, where the same analyses by their commands have
three. The
shared library starts its analyses through the same commands, and
the counter is a number that belongs to no circuit, so a reset of the
library (`ngSpice_Reset()`) needs nothing more.

What is not looked at: the iterations that do not converge, the
complex matrix of an analysis over the frequencies, the matrices of
the numerical devices of CIDER, which are iterated outside
`NIiter()`, the factors that `op_reload()`
(`src/spicelib/analysis/cktop.c`) makes behind the transient method,
which a transfer function and a dc sensitivity then use, and Sparse.

A solution with the sources stepped down, `ckt->CKTsrcFact` not 1, is
not looked at either. It is a stage of source stepping or of the ramp
of the transient method, not what the analysis gives, and devices
that are off there can leave a small pivot that the final solution
does not have. Measured: 5 V behind 1 kOhm, a diode, two nodes a and
b that 1 mOhm joins, a diode to ground. With `option noopiter
gminsteps=0` the operating point begins with source stepping, and
the point with the sources at zero has a pivot of 2.66e-15 at the
node b, because only the leakage of the two diodes holds the two
nodes there. Without this condition that point printed the warning,
"the solution may be meaningless", beside an operating point of
6.884187e-01 V at the node a that has no small pivot and is the one
of the plain run. What source stepping ends with has the sources at
1 and is looked at: the circuit of the summary with the same options
has its line.

A converged solution inside gmin stepping, or a time point that is
rejected later, is looked at, and the one warning of a run may come
from there.

The cost is one pass over as many numbers as the circuit has
equations, at each accepted solution, until the warning of the run
is out.

### What warns and what does not

Measured with `op`, KLU:

| circuit | smallest pivot | default `pivtol` | `option pivtol=1e-9` |
| --- | --- | --- | --- |
| the circuit of the summary | 5.55e-17, node c | warns | warns |
| two nodes that 1 Ohm joins, each with 1e11 Ohm to ground, 1 pA into one | 2e-11, node b | no warning | warns; the two voltages are bit for bit those of the default |
| two nodes that 1 mOhm joins, each with 1e12 Ohm to ground, 1 pA into one | 2e-15, node b | warns | warns |
| two nodes that 1 mOhm joins, a diode in reverse from each to a rail, 0 V and 1.8 V | 2e-15, node b | warns | warns |
| `v1 y 0 dc 1`, `g1 0 x y 0 1`, `r1 x 0 1e15` | 1e-15, node x, a block of one equation | warns | warns |

The two islands of 1 mOhm are circuits in order whose solution has
lost its digits, and the warning is right: the first one is at 0.5 V
by hand, KLU has 5.003999586e-01 and Sparse 4.629522643e-01; the
second one is at 0.9 V by symmetry, KLU has 9.007208835e-01 and
Sparse 8.333150092e-01. Sparse prints no message for either.

The last row is a warning beside a solution that is right: 1 A into
1e15 Ohm is 1e+15 V, and both solvers have that. The pivot of the
node x is 1e-15 of the transconductance in its row. So the line says
"may be meaningless".

With KLU the voltages of the island differ from those of Sparse by
1.0e-11 of the value (4.99999958624817789e-02 and
4.99999958629817887e-02 at the node a).

A survey for warnings on circuits that are in order: every deck that
`check.sh` runs in `tests/general`, `filters`, `resistance`,
`transmission`, `vbic`, `mesa`, `jfet`, `mos6`, `polezero`,
`sensitivity`, in the directories of `tests/regression` that use that
driver and in those of `tests/xspice`, 467 decks, each run once in
batch mode with an init file that has `option klu`. 451 of them ran
an analysis with KLU. None printed the warning. The circuit of the
summary, run the same way, printed it. The survey was run before the
condition on the sources was added, which only takes warnings away.

### The build

`smpdefs.h` is included nearly everywhere: `make -j1` compiled 1226
files in 4 minutes. `niiter.c` compiles without a warning with the
flags of the build, and `klusmp.c` with the ones it had. The new
lines of `niiter.c` and of the header are inside `#ifdef KLU`.

### Tests

`tests/regression/pipe/klu-near-singular.cmd`, with the helper
`klu-near-singular-count.sp`, which counts the lines of the warning
in what an analysis wrote and checks the node that each one names.

- The circuit of the summary with KLU and with Sparse: `op` twice,
  `dc va 0 1 0.5`, `tran 1n 10n`. KLU: the line once in each of the
  four runs, naming the node a or c; the sweep has its 3 points and
  the transient more than 10 rows. Sparse: never, and its first run
  has the lines "Warning: singular matrix:".
- A divider, a diode behind a resistor and the island, each with
  Sparse and with KLU: no line, and the two nodes with KLU within
  1e-9 of Sparse.
- The island with KLU and `option pivtol=1e-9`: the line once, and
  the two voltages bit for bit those of the run with the default.
- The two diodes with KLU, plain and with `option noopiter
  gminsteps=0`: no line in either, the second run did begin with
  source stepping, and its nodes a and b are within 1e-4 of the plain
  run.
- The circuit of the summary with KLU and `option noopiter
  gminsteps=0`: the line once.
- 18 analyses, counted.

On the build before the change it fails at the first check: "no
operating point, klu, op, first run: 0 lines 'nearly singular
matrix:', expected 1". On a build that looks at every accepted
solution it fails with "diodes, klu, op, stepped: 1 lines 'nearly
singular matrix:', expected 0".

The test rests on the rounding of the circuit of the summary; see
the last paragraph of "Root Cause". The island with the larger
`pivtol` and the two diodes do not. The header of the test says so.

`emptyrow-singular.cmd` of the same directory looks for "singular
matrix" in a line, which the new line contains. It passes: its decks
are found singular by KLU itself.

`make check`: 742 PASS and 1 FAIL, `resource-keyword-case.cmd`, which
failed before; one PASS more than before, this test.

## Also Met, Not Changed

- **With Sparse, the circuit of the summary gets an operating point
  from the transient method.** The iteration, gmin stepping and
  source stepping fail on the singular matrix, and the transient
  method ends with "Note: Transient op finished successfully" and
  3.999644e+11 V at the node a, in a circuit without a capacitor and
  without an operating point. The exit status is 0. A dc sweep behind
  it has 1.333215e+11, 2.666430e+11 and 3.999644e+11 V and no message
  at any point; a transient has 59 rows of 3.999644e+11 V.
- **Behind a source stepping, a later analysis of the circuit has
  another matrix.** The circuit of the summary with KLU and `option
  noopiter gminsteps=0`: the first `op` ends with "Source stepping
  completed" and 9.007199e+15 V at the node a, a second `op` of the
  same circuit with 8.572570e+11 V, and it has no warning, because
  no pivot is small then. The same 8.572570e+11 V, without a line,
  are what an `op` with KLU has behind an `op` with Sparse on that
  circuit, whose source stepping failed. By reading, not traced:
  `gillespie_src()` (`src/spicelib/analysis/cktop.c`) ends with
  `ckt->CKTdiagGmin = ckt->CKTgmin`, where the routines of gmin
  stepping end with `ckt->CKTgshunt`, so that gmin would stay on the
  diagonal of every later matrix. The build before this change and
  upstream 45.2 have the same two values.
- **Source stepping fails on the two diodes.** With `option noopiter
  gminsteps=0` the operating point of the two diodes that 1 mOhm
  joins has "Warning: source stepping failed" with KLU and with
  Sparse, and the transient method finds the 6.884187e-01 V. Upstream
  45.2 does the same with Sparse. Not looked into.
- **Sparse accepts a pivot that is small and not zero, without a
  message.** Where no element of the reduced matrix passes `pivtol`
  and `pivrel`, `SearchEntireMatrix()`
  (`src/maths/sparse/spfactor.c`) takes the largest one and sets
  `spSMALL_PIVOT`, and `src/include/ngspice/spmatrix.h` defines that
  as `OK`: the caller is told nothing. `spFactor()`, which factors in
  the order of the factorization before, tests a pivot against
  exactly zero only. So Sparse says "singular matrix" on the circuit
  of the summary because its arithmetic is exact there, not because
  of a tolerance. On the two islands of 1 mOhm under "What warns and
  what does not" it is 7 % off the value, without a message.
- **The complex matrix is not looked at, with either solver.** `v1 in
  0 dc 0 ac 1`, `l1 in out 1`, `c1 out 0 1` and `ac lin 1
  0.15915494309189535 0.15915494309189535`, the resonance: vm(out) is
  2.251800e+15 with Sparse and with KLU, no message. The ac analysis
  of the circuit of the summary has the warning of its operating
  point, and 6.004800e+15 as before.
- **With an init file that has `option klu`, 30 of the 467 decks of
  the survey end with the exit status 1.** Not looked into; by the
  first message: "incomplete or empty netlist" 14, "Pole/zero
  analysis is not (yet) supported with 'option KLU'" 7, "We need
  exactly 5 nodes" 2, "Error (Factor Complex): KLUnumeric object is
  NULL" 2, "no data saved for" an analysis 3, "doAnalyses: operation
  not supported" 1, and `regression/stb/stb-singular`. Some of these
  decks end that way with Sparse too; which ones was not measured.
