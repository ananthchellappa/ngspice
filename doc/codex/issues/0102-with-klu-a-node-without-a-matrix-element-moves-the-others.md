# Issue: With KLU, a Node without a Matrix Element Gives 0 V at Every Node, with No Message

## Status

Fixed 2026-12-12 on branch `ver_55`. Old: the KLU glue has left such
equations out of its matrix since `b08eb2266` (2023-05-28, "Added
initial KLU support for node collapsing"), and an ngspice-45.2 of
upstream gives the same wrong values for the two circuits below.
Sparse was never affected and is not changed.

## Summary

A Verilog-A module that declares a net and connects nothing to it:

```
module top(a, b); inout a, b; electrical a, b, unused, mid;
analog begin I(a, b) <+ 1m * V(a, b); I(a, mid) <+ 1m * V(a, mid); end endmodule
```

with `va a 0 1`, `n1 a 0 m1`, `op`, `print all`:

| | a | n1#mid | n1#unused | va#branch | message |
| --- | --- | --- | --- | --- | --- |
| `.options klu` | 0 | 0 | 0 | 0 | none, exit status 0 |
| `.options sparse` | 1 | 1 | 0 | -1e-3 | none |
| `.options klu`, `unused` declared behind `mid` | 1 | 1 | 0 | -1e-3 | none |

No Verilog-A is needed. `unused` is an equation that no device has a
matrix element for, neither in its row nor in its column, and a plain
netlist has one in the controlling node of a source whose output is
grounded:

```
v1 a 0 1
r1 a 0 1k
g1 0 0 x 0 1m
v2 b 0 2
r2 b 0 1k
```

KLU: a = 0, v1#branch = 1, x = 2, exit status 0, no message. Sparse:
a = 1, b = 2, x = 0, -1 mA and -2 mA. The temperature node of a VBIC
transistor whose thermal resistance is 0 is such a node too, and it is
the case the code was written for (the commit came with an example
`self-heat-Rth_0.sp`, since removed). The output circuit of
`examples/vbic/self-heat.sp` with RTH of its model set to 0 had v(c) =
0 V and 24 uA in its supply with KLU, and 2 V and 17.5 mA with Sparse.

What else the same cause did, all with `.options klu`:

- In an ac analysis the values stood at the wrong nodes: with the net
  ahead of the inner node of a divider, the 0.4 V of the inner node
  were printed for the net and 0 for the inner node. A transient had 0
  everywhere.
- A module with eight such nets (`if (tie) V(fK, mid) <+ 0;` with
  tie = 0) ended with a segmentation fault, or with `v(a) = inf`, or
  with 0 V, by what stood in the storage behind the solution vectors;
  a transient of it ended with "Timestep too small; initial timepoint:
  trouble with node "a"".
- A matrix that is singular in numbers behind such a node was reported
  with the wrong name: `c1 x 0 1p`, `c2 x a 1p` behind a node `s` that
  no device has an element for said "singular matrix: check node s".
- A node with elements in its row and none in its column (`g1 x 0 a 0
  1m`, x being nothing else) makes the matrix singular by structure.
  Sparse says "singular matrix: check node x" and the analysis fails.
  KLU solved another circuit and printed its values with no message
  (a = 0, b = 2 with x between a and b; a = 2, b = 0 with x last).

Beside it, and as old: a circuit in which no device has a matrix
element at all (nine current sources, each into a node of its own) got
a matrix of the size 0 and solution vectors of one entry. The nodes
were read and written behind it and never cleared between two loads: a
node showed a multiple of its current (16 mV for 1 mA), and the run
ended with a signal ("munmap_chunk(): invalid pointer", or a
segmentation fault).

## Impact

- Every result of a circuit with such a node was wrong with KLU where
  the node was not the last equation, at the operating point, in a
  transient and in an ac analysis, and nothing said so. KLU is the
  solver a user takes for a large circuit.
- A model could end the simulator: a module that leaves several nets
  unconnected made the loader read and write behind the solution
  vectors.
- This build takes Sparse unless a deck or the user says `klu`, so a
  deck without the option was never affected.

## Root Cause

All in `src/maths/KLU/klusmp.c`; lines are those of `4721a10c2`.

`SMPconvertCOOtoCSC()` looked for columns without an element and took
them out (211 to 254): every row and column behind such a column was
moved up, and `KLUmatrixN` became the number of columns that were left
(270). The table that was to lead back, `KLUmatrixNodeCollapsingNewToOld`,
was filled with the old number of a column at the place of its new
number, both counted from 0 (218, 246). `SMPsolve()` read it at the
place `i + 1` and took what stood there for the number of an entry of
the right-hand side, which is counted from 1 with the reference node at
0 (979, 980, 1017, 1018). The entry that belongs to row `i` is the
table's value at `i`, plus 1. The value at `i + 1` is the same number
only where the columns `i` and `i + 1` of the compacted matrix were
neighbours before, so with no column out nothing shows. With a column
out, the last row ahead of the gap got the right-hand side of the
equation that was taken out, the last row of the matrix got the one
that a place of the table behind its used part named, and the two
solutions went back to those places.

For the module above the unknowns are a (1), va#branch (2), unused (3)
and mid (4). The matrix that KLU got has three rows, a, va#branch and
mid, and the table was {0, 1, 3, 3, 4}. The right-hand side of the
first iteration was {0, 0, 1, 0, 0}, the 1 being the voltage of the
source in the equation of va#branch. Row 1 took entry 1, row 2 took
entry 3 (unused) where it had to take 2, row 3 took entry 3 again
where it had to take 4: KLU was handed {0, 0, 0} and returned it.

KLU itself reported nothing, in either order of the nets, because the
matrix it was given is regular: `klu_analyze` status 0 with a
structural rank of 3 of 3, `klu_factor` status 0 with a numerical rank
of 3, `klu_solve` and `klu_refactor` returned 1 with status 0 in every
call. No status was dropped. The "FIXME: Do we need a 'return
E_SINGULAR' here?" of `SMPsolve()` is not on this path: `klu_solve`
never returned 0.

With the net declared last there is no column behind the gap, the table
is the identity, and the solution vectors happen to have one entry more
than the matrix has rows, which is where that net is.

The rest follows from the same compaction:

- Only `SMPsolve()` used the table. The complex solves
  (`SMPcSolve()`, `SMPcaSolve()`), `SMPfindElt()`, `SMPgetError()`,
  `SMPcZeroCol()`, `SMPmultiply()` and `SMPmatSize()` took the number
  of a row of the compacted matrix for the number of an equation: the
  ac values at the wrong nodes, the wrong name behind "singular
  matrix".
- `NIreinit()` gives the solution vectors the length of the matrix
  (`KLUmatrixNrhs`), so with several equations out they ended before
  the last unknowns of the circuit, which devices read and load. Under
  valgrind the module with eight nets has invalid reads and writes "16
  bytes after a block of size 40" in the evaluation and the load of the
  module.
- A gap of more than one column left places of the table that nothing
  had written (the `malloc` of 214), and `SMPsolve()` read them
  ("Conditional jump or move depends on uninitialised value(s)" under
  valgrind for the module with eight nets). Behind a second gap the
  table got the number that the first gap had moved a column to, not
  the number of its equation.
- Rows were moved by the gaps of the columns alone, so a row without a
  column of its own landed on another row.

Sparse numbers its rows and columns as elements are made (`Translate()`
in `src/maths/sparse/spbuild.c`) and never has a row or a column for an
equation without an element. `spSolve()` leaves the entry of such an
equation in the right-hand side as the devices loaded it, which is its
solution: 0 for a net that nothing drives.

A matrix without any element had a path of its own at the head of
`SMPconvertCOOtoCSC()` (143 to 168), which gave it the size 0 whatever
the number of equations of the circuit was.

## Acceptance Criteria

- With KLU and with Sparse, a circuit with an equation that no device
  has a matrix element for has the same values, at the operating point,
  in an ac analysis and in a transient, wherever the equation stands:
  the other unknowns are solved, and the unknown of that equation is
  what was loaded into its right-hand side.
- A module with eight such nets is solved, and no storage behind the
  solution vectors is read or written with KLU.
- A matrix that is singular, in numbers or by structure, is reported
  with KLU, and the analysis has no values or right ones. Where the
  singular row stands behind a node without an element, or is a row
  without a column, the message names the node that Sparse names.
- A circuit in which no device has a matrix element is solved with
  KLU: every node holds what was loaded into its right-hand side, and
  no storage behind the solution vectors is read or written.
- A matrix in which every equation has an element is handed to KLU as
  before. A factorization of it does one comparison more, a solve does
  none.

## Resolution

The KLU matrix has a row and a column for every equation of the
circuit, so the number of an equation is the number of its row and of
its column in every routine of the glue and in the vectors.

- `SMPconvertCOOtoCSC()` takes no column out. The size of the matrix is
  the largest number that an element has, or `KLUmatrixN` as the caller
  left it where that is larger; `CKTsetup()` sets it to the number of
  equations of the circuit, because a circuit may have equations behind
  its last element. A circuit with equations and without any element
  gets the matrix of its equations like any other; the size 0 is left
  to a circuit without an equation.
- An equation that no device has an element for, neither in its row
  nor in its column, would make that matrix singular by structure. It
  gets one element on its diagonal, made once, where the matrix is
  built. It has no pointer of a device, so it sorts ahead of every
  other entry of the binding table; `LoadEmptyRows()` and
  `LoadEmptyRowsComplex()` set it to 1 ahead of a factorization where it
  is 0. With 1 the unknown is what was loaded into its right-hand side,
  which is what Sparse returns. gmin is not loaded onto it. A `.nodeset`
  or an `.ic` of such a node finds the element and loads onto it, and
  what it loaded stays.
- An equation with elements in its row and none in its column, or the
  reverse, is left as it is: the matrix is singular and `klu_factor`
  says so. For a row without a column the message names the node, as
  Sparse's does. For a column without a row (`g1 a 0 x 0 1m`, x being
  nothing else) KLU names another node, v1#branch, where Sparse names
  x, as it did before the change.
- `SMPsolve()` copies the right-hand side and the solution without the
  table.

Cost. For a matrix in which every equation has an element nothing is
added to the matrix, and the columns that KLU gets are the ones it got
before. A factorization tests once whether the first entry of the
binding table has a pointer; a solve does less than before (no table,
no loop that cleared the vector first). For a matrix with such
equations a factorization looks at one number for each of them.

Tests:

- `tests/osdi/unconn-op.cmd`, `unconn-eight.cmd` with `unconn.va`: a
  net that nothing is connected to, ahead of the other unknown of the
  module and behind it, and eight of them; operating point, ac
  analysis and transient with KLU and with Sparse.
- `tests/regression/pipe/emptyrow-values.cmd`: the plain netlist, with
  a node that nothing drives (0) and one that a current source loads
  (2 mV for 2 mA, 3 mV in the ac analysis) between the other nodes,
  with both solvers, and the loaded node behind the last element of the
  matrix, with KLU when this issue was closed and with both solvers
  since `0103`.
- `tests/regression/pipe/emptyrow-singular.cmd`: a row that is zero in
  numbers, the same behind a node without an element, and a row
  without a column; both solvers say "singular matrix" and name x.
- `tests/regression/pipe/emptyrow-only.cmd`: nine current sources, a
  node each, and nothing else, with KLU when this issue was closed and
  with both solvers since `0103`: K mV at the node nK at the
  operating point and at every timepoint, ten times that at every
  frequency.

A check of these tests passes where its sum is below the bound, so a
sum that is not a number fails it; the storage behind a vector can hold
one. When this issue was closed, two of the tests did not assert on a
net behind the last row of Sparse's matrix, and did not read it; since
`0103` they do.

The tests of the suite that run with KLU besides these five are the six
of `tests/regression/stb/` with `.option klu` (`stb-klu.cir`,
`stb-klu-hertz.cir`, `stb-keepop-klu.cir`, `stb-localgnd-klu.cir`,
`term-loopgain-klu.cir`, `term-uic-klu.cir`).

Seen by hand and held by no test: with KLU, the module with eight
nets, a circuit with a loaded node behind the last element and the
circuit of nine current sources run under valgrind with no error
(operating point, ac analysis, transient). The suite runs no memory
checker.

## Also Met, Not Changed

- Sparse and an equation behind its last row: fixed since, see `0103`.
  The solution vectors had the length of the matrix, with Sparse too,
  and Sparse's matrix ends with the last equation that has an element.
  A node without an element that stood behind it was read, and loaded
  by a device that drives it, behind the end of the vectors, and
  nothing cleared the entry between two loads; a circuit without any
  element was the same with every node. Sparse is now told the number
  of equations of the circuit. The tests above assert on such a node
  with Sparse too, and `emptyrow-values.cmd` and `emptyrow-only.cmd`
  run `emptyrow-last.cir` and `emptyrow-only.cir` with both solvers.
- `sens ... ac` with KLU: fixed since. It ended with a segmentation
  fault at the first parameter, on every circuit: the matrix that
  `sens_sens()` builds for the change of one parameter is a Sparse
  matrix with either solver, and in an analysis that is not dc a block
  of `cktsens.c` that asked for the solver of the circuit, not for
  that of this matrix, bound the device back to the circuit matrix and
  wrote `delta_Y->SMPkluMatrix->KLUmatrixIsComplex` through a NULL
  pointer. It asks the matrix now, and `sens ... ac` has the values of
  Sparse with KLU, as `sens ... dc` had and has:
  `tests/regression/pipe/sens-klu.cmd`.
  One kind of circuit is refused instead. With a numerical device of
  CIDER the analysis ended with a segmentation fault by another way,
  before the first parameter, in the factorization of the matrix of
  the device: the small signal code of CIDER has no KLU, and its
  routines refuse by the mode of the circuit (`small_signal_check()`),
  which the ac analysis sets and the sensitivity analysis does not.
  `sens_sens()` now refuses an ac sensitivity analysis with KLU of a
  circuit that has such a device, with a message that names
  `option sparse`; no plot is made and ngspice goes on:
  `tests/regression/pipe/sens-klu-cider.cmd`, in a build with CIDER.
  The dc analysis of such a circuit runs with KLU and is as it was.
- `sens ... ac` and a diode: fixed since, see `0123`. The analysis
  took a diode at 0 V and without its capacitance, not at the
  operating point, with Sparse and with KLU alike. A diode behind
  1 kOhm at 5 V: `ac` has 5.97 mV across it, and `sens ... ac` had 1
  for the sensitivity of that voltage to the amplitude of the source,
  also with a junction capacitance of 100 nF at 1 kHz. Read, not
  traced, when this was written: the analysis takes the setup down
  and makes it again at every frequency, which clears the solution and
  the states, and loads the circuit once. Issue `0123` traced it, for
  every device that is not linear, and the analysis now has the
  devices of the operating point at every frequency:
  `tests/regression/pipe/sens-ac-bias-diode.cmd`.
- `sens ... ac` and the parameter `ac` of a resistor: fixed since, see
  `0108`. The analysis perturbed the `ac` of every resistor and set
  the old value again, and `RESparam()` notes a parameter that is set
  as given: the resistor had an ac resistance of its own from then
  on, with either solver. The sensitivity to the resistance was 0 from
  the second frequency on, and behind the analysis `alter r4 = 8k`
  moved the operating point and not an ac analysis: `show r4` had the
  resistance 8000 and `ac` 4000. The analysis now puts back what
  setting a parameter changed in the device, so every row has the
  values of its frequency and the resistor follows `alter`:
  `tests/regression/pipe/sens-rows-dec.cmd` and `sens-keep-alter.cmd`.
- `sens ... ac lin` of more than one point: fixed since, see `0108`.
  It did not have the frequencies it was asked for, with either
  solver: `lin 3 1k 3k` was 1 kHz, 666.7 kHz and 444.4 MHz.
  `inc_freq()` of `cktsens.c` asked for `LINEAR`, which is 3, where
  the steps of this analysis are `SENS_LINEAR`, 15, and its
  neighbours, and so multiplied always. The sweep is 1 kHz, 2 kHz and
  3 kHz now: `tests/regression/pipe/sens-rows-lin.cmd`.
- A transient behind a sensitivity analysis: fixed since, see `0108`.
  Behind any sensitivity analysis, dc or ac, a transient had every
  plain voltage source at 0 V, with either solver, and upstream's 45.2
  does the same. The analysis perturbed the parameters `pwr` and
  `freq` of the source and set the old values again, and `VSRCparam()`
  makes the source a port source for either. The diode deck of
  `sens-klu.cmd`: `tran 1u 2u` had 5 V at the source and 3.127 V at
  node 3 before `sens v(3) dc`, and 0 V and 6e-19 V behind it. It is
  the cause of the first of these three, and the same change: the
  transient behind the analysis has the values of the one before it,
  `tests/regression/pipe/sens-keep-tran.cmd`.
- With an analog code model of XSPICE in the circuit a sensitivity
  analysis ends ngspice, dc and ac, with either solver: "Internal
  Error: node allocation in DEVsetup() during sensitivity analysis",
  exit status 1. A resistor divider with a `gain` model in it.
- The circuit whose row is zero in numbers (`c1 x 0 1p`, `c2 x a 1p`)
  has no operating point with KLU, which says "singular matrix: check
  node x" and ends with "Transient op failed, timestep too small".
  Sparse says the same line and then finds an operating point in that
  transient (x = 0.5 V). Before the change and after it.
- A circuit without an equation keeps the path of its own at the head
  of `SMPconvertCOOtoCSC()` and the size 0, as before.
- `option klu` typed as a command, with no `.options klu` in the deck,
  is lost at `reset`: the circuit is then set up with Sparse. Set in an init
  file it holds across `reset` and across a second `source`.
- `disto` with KLU ends with "doAnalyses: matrix is singular" on a
  transistor amplifier that Sparse runs, with no node without an
  element in the circuit. `distoan.c` has no code for KLU. Repaired
  since: the analysis runs with KLU and has the values of Sparse, see
  `0112`.
- A status that is read and not acted on. `SMPsolve()` returns nothing:
  where `klu_solve` returns 0 it prints, and the analysis goes on with
  the right-hand side for a solution. The branch with the FIXME tests
  for `KLU_SINGULAR`, which `klu_solve` does not set. `SMPcSolve()`,
  `SMPcaSolve()` and `SMPsolveKLUforCIDER()` assign what the solve
  returns and never read it. `KLU_EMPTY_MATRIX` is answered with a line
  and the value for success in `SMPpreOrder()`, `SMPreorder()`,
  `SMPcReorder()`, `SMPluFac()` and `SMPcLUfac()`.
- `CKTpzSetup()` converts a matrix as well and does not set its size.
  The pole-zero analysis refuses KLU before it gets there (`pzan.c`); it
  will need the line of `CKTsetup()` when it no longer does.
- `KLUmatrixNodeCollapsingNewToOld` of `klu.h` is no longer filled or
  read and stays NULL. It is left in the structure: every file of the
  tree that includes `klu.h` would be compiled again for its removal.
- With `.nodeset v(x)=3` and `.ic v(x)=3` on a node without an element
  Sparse makes an element for it, which is 0 behind the first
  iterations, prints "singular matrix: check node x" and finds the
  operating point with another method. KLU has the same values and no
  message there.
