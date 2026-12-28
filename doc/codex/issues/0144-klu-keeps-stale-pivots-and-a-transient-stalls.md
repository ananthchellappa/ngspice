# Issue: With KLU, Pivots Kept From an Earlier Factorization Go Stale and a Transient Stalls

## Status

Fixed on 2026-12-28 on branch `ver_55`, in the commit that follows
`68ee4ec46`, with its test
`tests/regression/pipe/klu-stale-pivots.cmd`. With KLU, each solution
of the Newton loop is held against the equations it was solved from:
`NIiter()` (`src/maths/ni/niiter.c`) asks for the check, and
`SMPsolve()` (`src/maths/KLU/klusmp.c`) measures the residual behind
`klu_solve()` and, where it is above 1e-12, factors the loaded values
anew with fresh pivots and solves again.

Not done, and written down under "Not Done": the complex matrix of
the analyses over the frequencies, the copy of the solver calls that
CIDER uses, a warning where the residual stays above the limit, the
pivot tolerance with which KLU starts, and Sparse, which reuses a
pivot order in the same way.

A report with an example circuit and a trial patch brought the defect
to this branch. The trial patch asked `klu_rgrowth()` after every
`klu_refactor()`. The example of this record is the circuit of that
report.

## Summary

With `.options klu` a transient stops with "Timestep too small" where
Sparse runs the same deck to its end. Whether it stops depends on the
compiler that built ngspice: one build of a commit stops, another
build of the same commit does not. The build that does not stop is
not in order either: its DC operating point takes six times the
iterations of Sparse and ends in another state of the circuit.

The example is a two-stage divider: 61 MOSFETs with generic BSIM4
models, 108 voltage sources of 0 V that read currents, a supply `va4`
of 5 V, three sources that ramp over 50 ns, each behind 20 kOhm, and
`tran 2e-8 1.2e-7`. It has no option but the solver, and 267
unknowns. Its nodes are inside the subcircuit call `xa` and are
written here without the `xa.` in front.

The transient before the fix, with one thread:

| build | solver | accepted | rejected | transient iterations | the run |
| --- | --- | --- | --- | --- | --- |
| plain | Sparse | 77 | 2 | 255 | ends at 120 ns |
| plain | KLU | 77 | 1 | 275 | ends at 120 ns |
| fused | Sparse | 77 | 2 | 255 | ends at 120 ns |
| fused | KLU | 34 | 15 | 3236 | stops at 16.5 ns |

"Plain" is a build by a gcc that targets the first x86-64. "Fused" is
a build of the same source by the same gcc where it targets
x86-64-v3 and makes one instruction of a multiplication and an
addition. "Root Cause" has both. The stop:

    doAnalyses: TRAN:  Timestep too small; time = 1.64952e-08, timestep = 3e-21: trouble with node "va4#branch"

The DC operating point before the fix:

| build | solver | iterations | `out` | `net4` | `x3_net2` | current of `va4` |
| --- | --- | --- | --- | --- | --- | --- |
| plain | Sparse | 30 | 4.302756 V | 2.86e-8 V | 5.0 V | -1.2222e-4 A |
| plain | KLU | 183 | 0.358414 V | 5.0 V | 1.9e-7 V | -3.208e-5 A |

A plain build in which only KLU's own files are fused has the state
of Sparse after 44 iterations with KLU; the largest difference is
1.9e-5 V, at `x3_net8`.

## Impact

1. **A transient stops where the other solver finishes.** The message
   names the current of a supply and a time step of 3e-21 s. Nothing
   in it points at the solver.
2. **One source, two results.** A deck that runs on one machine stops
   on another, by the instruction set that the compiler of each was
   configured for. No line of the source differs.
3. **Where it does not stop, it is wrong on the way.** On the plain
   build the transient spends about twenty iterations of one time
   point on unknowns of up to 6e5 V, and the operating point comes
   out in another state of the latches after 183 iterations. Over 13
   values at which the ramp of one source ends, the transient took
   275 to 645 iterations and 77 to 91 points with KLU, against 255 to
   265 and 77 or 78 with Sparse.

## Root Cause

### The pivots of one moment serve the whole run

`NIiter()` asks for a factorization that chooses pivots,
`SMPreorder()` and with KLU `klu_factor()`, only while
`NISHOULDREORDER` is set. In a transient that is at `MODEINITJCT`, in
the operating point, and where `MODEINITTRAN` begins, at the first
time point, with both solvers. Every iteration after that calls
`SMPluFac()`, which with KLU is `klu_refactor()`: it keeps the pivot
order of the last `klu_factor()` and works the factors out again in
that order. It looks at no pivot again, but for one that is exactly
zero (`IS_ZERO()` in `klu_refactor.c`), which it reports as a
singular matrix; `NIiter()` then calls `SMPreorder()` on the same
values in the same iteration. A pivot of 1e-21 is not zero and
passes. Issue 0116 has the same test for exactly zero, on a matrix
that is singular.

### Pivots that are couplings between nodes

KLU's ordering (BTF) takes the 267 equations of the example apart
into 230 blocks: 229 of one equation and one of 38. In the block of
38, ten of the pivots that `klu_factor()` chose at the first time
point are not the diagonal entry of a node but a coupling between two
nodes, the gain of a transistor. Three of them, from a dump of the
plain build, at the first time point and at a later refactorization:

| column (unknown) | pivot row (equation) | pivot at the first time point | later |
| --- | --- | --- | --- |
| `net4` | `out` | -0.116 | -9.7e-7 |
| `x2_net2` | `x2_net0` | 2.80e-2 | -1.79e-9 |
| `x2_net0` | `x2_net3` | -331 | 1.4e7 |

When the transistors switch, these pivots collapse, and the factors
lose most of their digits. The matrix stays well conditioned all the
while: its condition number in the 2-norm is 3e5 to 4e5 in the dumps.
The loss is in the order of the elimination, not in the equations.

### The error of a voltage is multiplied by C/dt

Five linear systems were dumped from a run before the fix, on a build
with KLU's files fused, each with KLU's solution, and solved again by
an elimination in 80-bit arithmetic. "Error" is that of KLU's
solution against it, for the voltages and for the currents. "Measure"
is the one of "The measure that separates" below.

| solve | where | error, V | error, A | residual of the node equations | measure |
| --- | --- | --- | --- | --- | --- |
| 45 | first time point, fresh factorization | 2.6e-13 | 8.2e-14 | 1.6e-13 A | 2.9e-14 |
| 85 | t = 2.6e-10 s | 1.5e-12 | 1.7e-16 | 2.4e-16 A | 1.9e-13 |
| 336 | stuck, dt = 1.5e-10 s | 2.0e-7 | 4.0e-11 | 5.2e-11 A | 3.3e-8 |
| 770 | stuck, dt = 1.5e-13 s | 5.8e-8 | 1.7e-9 | 2.4e-9 A | 6.3e-9 |
| 1671 | stuck, dt = 2.4e-20 s, condition number 2.4e12 | 1.9e-8 | 4.5e-3 | 4.4e-3 A | 1.9e-9 |

The error of the voltages is below `vntol` in every row. But a
transient has C/dt in its matrix, and the error of a voltage comes
out as C/dt times as much in a current. The current of the supply is
an unknown with a convergence test of its own, `reltol` of the
current plus `abstol`. The iteration does not converge, so the step
is cut; the cut raises C/dt; the current gets noisier: 4.0e-11 A at a
step of 1.5e-10 s, 1.7e-9 A at 1.5e-13 s, 4.5e-3 A at 2.4e-20 s,
while the error of the voltages does not grow. The test of the
current can never pass. That is the "Timestep too small", and why it
names that current.

### Why two builds of one source differ

The two builds are of the same commit, by the same gcc 15.2.0, with
the same glibc 2.43, the same arguments of `configure` and the same
CFLAGS in the Makefiles. They differ in what that gcc targets where
no option says so. For the fused build it is configured with
`--with-arch-64=x86-64-v3`, as the amd64v3 variant of Ubuntu has it:
`-mfma` and `-mavx2` are on by default, and with `-std=gnu11` gcc
then makes one fused multiply-add instruction of `a*b+c`, which
rounds once where the two operations round twice. The fused binary
has 43019 fused or wide-vector instructions, the plain one none.

It is the binary, not the machine. The plain binary runs the example
to its end on the machine of the fused build (77 accepted, 1
rejected, 275 transient iterations), and the fused binary stops on
the machine of the plain build as the table of the Summary has it.

It is KLU's own arithmetic, not that of the device models. A plain
build in which only the files of `src/maths/KLU` are compiled with
`-march=x86-64-v3` stops in the same way: 34 accepted, 15 rejected,
3258 iterations, at 1.64624e-08 s. Six variants of the example, in
which the ramp of the source `vd1` ends at 1.80, 1.88, 1.92, 1.96
(the example), 2.00 and 2.08 V, all stop on that build. This is also
the way to see the stop with a compiler that does not fuse.

The rounding decides only how the defect shows, not whether it is
there. Both builds keep the pivots of the first time point. On the
plain build, at t = 1.8595e-08 s, the run does about twenty
iterations on solutions that mean nothing, with unknowns of up to
6e5 V and pivots of 1e-18 to 1e-21 in the column of `x2_net2`, until
a pivot comes out as exactly zero. That is the one thing
`klu_refactor()` reports: `NIiter()` factors anew, in the iterations
24 and 25 of that time point, and the run goes on. On the fused build
no pivot ever comes out as exactly zero. The run has the two fresh
factorizations of its first time point and no other, and it stalls.
Whether a pivot that has collapsed is 0 or 1e-21 is a matter of the
last bit.

### Two witnesses that do not serve

**The reciprocal pivot growth**, `klu_rgrowth()`, which the trial
patch asked with a limit of 1e-6. It leaves out the blocks of one
equation, 229 of the 230 here, and the growth in L. In the traces of
the example, solutions behind a growth of 1e-3 and more were garbage,
and others behind a growth below 1e-6 were in order. In the stuck
phase the growth was 2.74e-7: a limit of 1e-6 catches that by a
factor of four.

**The componentwise residual**, |r_i| / (sum over j of |a_ij x_j| +
|b_i|) for the equation i. A row whose terms are all tiny, a node at
0 V with currents of nA, measures 1e-5 for a solution that is right
to 1e-13 V, and LAPACK's own solution of such a system measures 3e-8.
A large value of it does not tell a solution that is wrong from one
that is right.

### The measure that separates

    rho = max over the equations i of
          |b_i - (A x)_i| / (m_i * x_B + e_i + |b_i|)

    m_i   the largest entry of the row i within its own block of
          KLU's block triangular form
    x_B   the largest unknown of that block
    e_i   the sum of the magnitudes of the terms of the row that
          belong to other blocks

The residual of an equation is taken as a part of what the equation
is made of. Within a block the elimination mixes the rows, so its
rounding goes with the largest unknown of the block; the terms from
other blocks and the right-hand side are data of that block's solve.
For a block of one equation this is the residual against the sum of
the magnitudes of its terms, which back substitution always meets.
Solutions from factors whose pivots fit measure 1e-15 to 2e-13, a few
up to 1e-11. The solutions that stalled the transient measure 2e-9
and more; the last column of the table of the five systems has both
kinds. The limit that is used is 1e-12.

The numbers of this record up to "Measured" were taken with the
largest unknown of the whole circuit in the place of x_B, which is
the same number in the example. A review showed what that costs: a
source of 1e7 V on a node of its own, connected to nothing else, made
every residual look small, and the run stalled as before the fix.
With the largest unknown of the block that source changes nothing
(see "A second circuit" under "Measured").

It is a measure of the residual, not of the error of an unknown: in
the last row of that table a measure of 1.9e-9 goes with an error of
4.5e-3 A, in a matrix with a condition number of 2.4e12.

## Acceptance Criteria

1. With KLU the example runs to its end on a plain build and on a
   build whose KLU files are fused, in the six variants of
   "Measured", with the points and the iterations of Sparse.
2. The DC operating point of the example with KLU is that of Sparse,
   in as many iterations.
3. Nothing changes with Sparse, and a build without KLU compiles
   nothing that it did not.
4. A test fails on the build before the fix and passes behind it,
   also on a plain build, where the transient did not stop.
5. `make check` passes as before.

## Resolution

### What is changed

`NIiter()` sets a flag of the KLU matrix, `KLUcheckSolve`, in front
of its `SMPsolve()`, inside `#ifdef KLU` and only in KLU mode. At
that place the values that are loaded are the ones that were just
factored, with gmin in them, so a solution can be held against them.

`SMPsolve()` reads the flag behind `klu_solve()` and clears it: the
check is for one solution at a time, and only for the one that the
Newton loop asks for. The other callers of `SMPsolve()`, the transfer
function analysis among them, are solved as before.

`KLUsolveResidual()` works out the measure above from the values in
the compressed columns and the solution, in one pass over the entries
of the matrix and one over the equations, and gives the number of the
equation of the largest residual as `SMPgetError()` numbers one. The
blocks are read from KLU's own ordering (`Symbolic->Q`, `Symbolic->R`,
`Numeric->Pnum`). Its work space, four numbers and the block for each
equation (`KLUmatrixCheckWork`, `KLUmatrixCheckBlock` in
`src/include/ngspice/klu.h`), is made at the first use, given up
where the matrix is built again, and freed with the matrix. A
residual that is not finite counts as the largest there can be.
Without memory for the work space nothing is checked.

`KLUsolveChecked()` compares the measure with `KLU_RESIDUAL_MAX`,
1e-12. Above it, the loaded values are factored anew by
`klu_factor()` at the pivot tolerance in force, which is the option
`pivrel`, and solved and measured again. If the measure is still
above the limit the same is done at a tolerance of 0.1 and then of 1,
which is plain partial pivoting; a step that is not stricter than the
tolerance in force is passed over. The tolerance is put back
afterwards. The new factors take the place of the old ones, so the
refactorizations that follow keep the new pivots. Where
`klu_factor()` finds the matrix singular, the factors in hand and
their solution stay.

Three things keep the check from doing work that cannot help:

- `SMPreorder()` and `SMPluFac()` keep a flag, `KLUfactorsFresh`,
  that says whether the factors are of `klu_factor()`. If they are,
  the same factorization is not made a second time: the first step
  is the next stricter tolerance.
- If the residual is not finite and the matrix or the right-hand side
  holds a value that is not finite, nothing is done. No factorization
  mends such values, and an operating point can pass through a
  hundred such iterations.
- If plain partial pivoting leaves the residual above the limit, the
  next 16 solutions go unchecked (`KLU_CHECK_PAUSE`), so that a
  matrix that cannot be solved better does not cost three
  factorizations in every iteration.

With `set ngdebug` each such factorization has a line on the standard
error: "Warning (Solve): KLU solution leaves a residual of ... in
equation ... Factoring again with pivot tolerance ...", and one where
`klu_factor()` could not factor. Otherwise nothing is printed.

### Measured

Six variants of the example, by the value at which the ramp of the
source `vd1` ends. Each cell is accepted points / rejected points /
transient iterations / all iterations. Sparse has the same numbers on
both builds.

| the ramp of `vd1` ends at | Sparse | KLU before, KLU's files fused | KLU with the fix, KLU's files fused | KLU with the fix, plain build |
| --- | --- | --- | --- | --- |
| 1.80 V | 78 / 2 / 260 / 290 | stops | 78 / 2 / 260 / 290 | 78 / 2 / 260 / 290 |
| 1.88 V | 78 / 2 / 258 / 288 | stops | 78 / 2 / 258 / 288 | 78 / 2 / 258 / 288 |
| 1.92 V | 78 / 2 / 264 / 294 | stops | 78 / 2 / 264 / 294 | 78 / 2 / 264 / 294 |
| 1.96 V, the example | 77 / 2 / 255 / 285 | stops | 77 / 2 / 255 / 285 | 77 / 2 / 255 / 285 |
| 2.00 V | 78 / 2 / 262 / 292 | stops | 78 / 2 / 262 / 292 | 78 / 2 / 262 / 292 |
| 2.08 V | 78 / 2 / 265 / 295 | stops | 78 / 2 / 265 / 295 | 78 / 2 / 265 / 295 |

With the fix KLU has the numbers of Sparse in every cell, on both
builds. Before it the plain build ran the example with 77 / 1 / 275,
and the 13 variants of "Impact" with 275 to 645 transient iterations.

The DC operating point of the example with the fix, on the plain
build: KLU 30 iterations and `out` at 4.302756472478e+00 V, Sparse 30
iterations and 4.302756472478e+00 V. Before, KLU took 183 iterations
to 0.358 V.

The limit was tried in a prototype of the check, at the same place,
on the build with KLU's files fused:

| limit | fresh factorizations in the run of the example | the run |
| --- | --- | --- |
| 1e-9 | 2 | 77 / 2 / 255 / 285 |
| 1e-10 | 2 | 77 / 2 / 255 / 285 |
| 1e-11 | 3 | 77 / 2 / 255 / 285 |
| 1e-12 | 3 | 77 / 2 / 255 / 285 |
| 1e-13 | 4, and one more at the tolerance 0.1 | 77 / 2 / 255 / 285 |

The measure behind such a factorization was 1e-15 to 1e-13. With the
limit at 1e-11 the solutions of the run measured, before anything was
factored anew for them: 266 below 1e-13, 10 from 1e-13 to 1e-12, 6
from 1e-12 to 1e-11, and 3 above, which were factored anew.

#### A second circuit

A review of the change drove the same divider with a clock: `vd1` a
pulse from 0 V to 5 V with a period of 20 ns, `ra1` 200 ohm,
`tran 0.1n 400n`. Sparse takes 4256 points, rejects none and needs
11536 iterations. Before the fix KLU stopped at the first time point
on both builds (1 accepted, 9 rejected). With the fix KLU has the
numbers of Sparse, on the plain build and with KLU's files fused,
and also with a source of 1e7 V or of 1e9 V on a node of its own.

In this deck fresh pivots are the trouble, not stale ones: factors
that `klu_factor()` had just made at the tolerance 1e-3 left 3.7e-8
and 4.6e-8, and the tolerance 0.1 cured them. `option pivrel=0.1`
alone also runs this deck on the build before the fix. Of the 11536
iterations 8 had a fresh factorization, two of them at 0.1, none at
1.

In 30 further decks of that review (floating nodes, resistors of
1e-6 and 1e12 ohm in one deck, inductor loops, a transformer, a ring
of 101 inverters, a mesh, a star of 20000 leaves, gmin and source
stepping, twelve decks of the test suite) the check asked for a fresh
factorization in at most 1 iteration of a run, and in most in none.

#### The cost where the pivots fit

Two circuits whose pivots fit, one thread, the build before the fix
against the build with it, three runs of each in turn on a machine
with other load. Both builds take the same points and iterations.

| circuit | unknowns | iterations | solve time before | solve time with the fix | of the run |
| --- | --- | --- | --- | --- | --- |
| 1500 inverters in a chain, BSIM4 | 1504 | 4394 | 0.089 s | 0.145 s | 0.7 % of 8.6 s |
| 80 by 80 grid of resistors and capacitors | 6402 | 1241 | 0.212 s | 0.298 s | 1.8 % of 4.8 s |

The solve time is ngspice's own timer (`rusage solvetime`), median
of three. That is 13 microseconds and 69 microseconds a solution.
The time of the whole run scatters by more than that from run to
run, so outside the solve time no difference is resolved.

### Tests

`tests/regression/pipe/klu-stale-pivots.cmd`, with the example as its
deck, `klu-stale-pivots.sp`. For Sparse and for KLU it checks that
the operating point is in the state that Sparse has, and that the
transient reaches its end without many more points than Sparse
takes. The operating point is what fails on a plain build before the
fix. The header of the test has the numbers and where they are from.

## Related Work

The Ledare project met the same cause earlier. Its pull request 332
on GitHub (ledare-eda/ledare, "ngspice's KLU refactors anew where
pivots grow", merged on 8 December 2026) carries a patch for
ngspice 47. As its page describes it, the patch asks `klu_rgrowth()`
behind `klu_refactor()` and `SMPreorder()` and factors again with a
pivot tolerance of 0.1, 0.5 and 1.0 where the growth is bad, with a
check of the residual in `SMPsolve()` where the growth stays severe.
The code here was written anew and takes the residual as its only
witness, for the reasons under "Two witnesses that do not serve".

## Not Done

- **The complex matrix.** `SMPcLUfac()` is `klu_z_refactor()` and
  keeps the pivots of the last `klu_z_factor()` in the same way, for
  the analyses that solve a complex matrix over the frequencies: ac,
  noise and the others that go through `NIacIter()`, and the
  distortion analysis through `NIdIter()`. Nothing checks those
  solutions. A pole-zero analysis is refused with KLU and does not
  come there. One comparison was made and shows nothing: an AC sweep
  of the example from 1e-3 Hz to 1e13 Hz differed between KLU and
  Sparse by up to 5.5e-3 of the value, but the two operating points
  differed as well, by 1.9e-5 V at a floating node.
- **The copy for CIDER.** `SMPluFacKLUforCIDER()` refactors the
  matrix of a numerical device in the same way, and
  `SMPsolveKLUforCIDER()` solves it without a check.
- **A warning.** Where the residual stays above the limit after plain
  partial pivoting, the last solution is used, the next 16 solutions
  go unchecked, and no message says so but with `set ngdebug`. That
  case was not met in a run with finite values.
- **The pivot tolerance of KLU.** `klu_factor()` takes the diagonal of
  its own ordering where it is no less than `pivrel` (1e-3) times the
  largest entry of the column, and that diagonal can be a coupling
  between two nodes. The second circuit shows that such fresh pivots
  can be as poor as stale ones. The check mends each case as it
  comes; whether KLU should start with a stricter tolerance was not
  looked into.
- **Sparse.** `spFactor()` also factors in the pivot order of the
  factorization before and tests a pivot against exactly zero only.
  It was not seen to fail: Sparse ran every deck of this record.
- **Larger circuits.** The cost was measured up to 6402 unknowns
  (see "The cost where the pivots fit"), not on a circuit of 1e5
  unknowns, and not with more than one thread.
