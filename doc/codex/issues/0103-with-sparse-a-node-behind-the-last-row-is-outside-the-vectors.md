# Issue: With Sparse, a Node without a Matrix Element behind the Last Row Is Read and Loaded behind the Solution Vectors

## Status

Fixed 2026-12-12 on branch `ver_55`. Old, and upstream's: an
ngspice-45.2 of upstream has the same values for the two circuits
below, the climbing node in the transient and the abort of the nine
current sources. Met while `0102` was fixed, which made the KLU matrix
one with a row and a column for every equation and left Sparse alone.
Sparse is the solver of this build unless a deck or the user says
`klu`.

## Summary

An equation that no device has a matrix element for, neither in its row
nor in its column, is solved by what was loaded into its right-hand
side: 0 for a node that nothing drives (see `0102`). With Sparse that
held only where an equation with an element stood behind it. Where such
an equation was the last of the circuit, or one of the last, it had no
entry in the solution vectors.

```
i1 0 a dc 1m
r1 a 0 1k
i2 0 w dc 2m ac 3m
```

a is equation 1, w is equation 2, and no device has an element for w.
With `.options sparse`, or with no option; the first four analyses one
after the other in one run, `tf` and `sens` each as the first of a run:

| analysis | v(w), before | v(w), now and with KLU |
| --- | --- | --- |
| `op` | 2 mV | 2 mV |
| `ac lin 3 1k 3k` | 9 mV, 5 mV, 12 mV | 3 mV, 3 mV, 3 mV |
| `tran 1u 4u` | 2, 6, 6, 10 ... 118 mV | 2 mV at every timepoint |
| `dc i2 1m 3m 1m` | 1 mV, 4 mV, 6 mV | 1 mV, 2 mV, 3 mV |
| `tf v(w) i2` | 1.004, and -4e-3 as the output impedance | 1, and 1 |
| `sens v(w)` | 8.0e+06 for i1, 2.0e+06 for i2 | 0 for i1, 1 for i2 |

No message, exit status 0. v(a) was right throughout.

A circuit in which no device has a matrix element at all, nine current
sources of 1 mA to 9 mA with a node each
(`tests/regression/pipe/emptyrow-only.cir`), `op`, `print all`: n1 =
16 mV, n2 = 20 mV, n3 = 24 mV, n4 = 8 mV, n5 = 32 mV, n6 to n9 right,
then "corrupted size vs. prev_size" and exit status 134.

A Verilog-A module with nets that nothing is connected to behind its
last connected net (`unconn_eight` of `tests/osdi/unconn.va`, four such
nets behind `mid`): the four nets were printed with what stood in the
storage behind the vectors, 0 in one run, 5e+199 in a transient, 2 V at
one point of a DC sweep.

## Impact

- Wrong values with no message at a node that only current sources
  drive, in every analysis but a first operating point, where the node
  is the last of the circuit. A node of the netlist is the last
  equation only in a circuit in which no device makes a branch or an
  inner node (no voltage source, no inductor): those are numbered at
  set-up, behind the nodes of the netlist. So are the nets of a
  Verilog-A module: the nets that nothing is connected to are the last
  equations where they are declared behind the others and the instance
  is the last to be set up.
- Storage behind the vectors was read, and written where a device loads
  the right-hand side of such a node. A circuit of current sources
  alone ended ngspice with a signal.
- A `.nodeset` or an `.ic` on such a node names it to Sparse after the
  vectors have been allocated: `CKTic()` makes an element for it. The
  size of the matrix then covered the node, the vectors did not, and
  the loops that clear them ran past their end as well.
- The circuits of `0102` with such a node between the others were
  right with Sparse, before and after.

## Root Cause

Lines are those of `31fa5122d`.

The length of the solution vectors is the size that the matrix reports.
`NIreinit()` (`src/maths/ni/nireinit.c` 29) reads `SMPmatSize()` and
allocates `CKTrhs`, `CKTrhsOld`, `CKTrhsSpare`, `CKTrhsAccepted`,
`CKTirhs`, `CKTirhsOld` and `CKTirhsSpare` with that many entries and
one for the reference node (37 to 44). `SMPmatSize()`
(`src/maths/KLU/klusmp.c` 1086, the glue of a build with KLU, which
serves both solvers; `src/maths/sparse/spsmp.c` 267 without) returns
`spGetSize(matrix, 1)`, which is `Matrix->ExtSize`
(`src/maths/sparse/spalloc.c` 793).

What Sparse counts. The matrix is created with the size 0
(`NIinit()`, `niinit.c` 40; `spCreate()` sets `ExtSize` to it,
`spalloc.c` 179), before the devices are set up and their inner nodes
and branches exist. It grows as elements are asked for:
`spGetElement()` hands the row and the column to `Translate()`
(`src/maths/sparse/spbuild.c` 426), which

- raises `ExtSize` to the larger of the two numbers where that is
  above it (443, 444): the external size is the largest equation number
  that an element was ever asked for;
- gives an external number that it sees for the first time the next
  internal number, `++CurrentSize` (449, 471), and enlarges the matrix
  to it (`EnlargeMatrix()`, 945): the internal size is the number of
  equations that have an element.

An element in row 0 or column 0 is answered with the trash can ahead of
`Translate()` (269, 270), so a device between a node and the reference
node on both sides (`g1 0 0 x 0 1m`) never names x to Sparse, and a
current source has no element at all. An equation without an element
that stands ahead of one with an element is inside the external size
and has no internal number. One that stands behind the last equation
with an element is outside the external size.

What the solve does. `spSolve()` (`src/maths/sparse/spsolve.c` 127)
copies the right-hand side of the internal rows 1 to `Size` through
`IntToExtRowMap` (146 to 151), solves, and writes the solution of the
internal columns through `IntToExtColMap` (186 to 188); the complex and
the transposed solves do the same. An external number without an
internal one is neither read nor written. `SMPsolve()` hands the same
array as right-hand side and as solution (`klusmp.c` 1027), so the
entry of such an equation stays what the devices loaded: that is its
solution, and it is why a node of this kind between the others was
right.

The loops that clear. `CKTload()` (`src/spicelib/analysis/cktload.c`
61 to 64), `CKTacLoad()` (`acan.c` 425), `CKTic()` (`cktic.c` 21),
`TFanal()` (`tfanal.c` 73), `NInzIter()` (`src/maths/ni/niniter.c` 27)
and `CKTpzLoad()` (`cktpzld.c` 22) set the entries 0 to `SMPmatSize()`
to 0 ahead of a load. `NIconvTest()` (`niconv.c` 32) compares the
entries 1 to `SMPmatSize()`.

Who reads and loads every equation. A device indexes the vectors with
the number of its node: `ISRCload()` adds its current to
`CKTrhs[node]` (`src/spicelib/devices/isrc/isrcload.c` 460), and an
OSDI module is handed `CKTrhsOld` and reads the potentials of its nets
there. The output takes `CKTmaxEqNum - 1` values from `CKTrhsOld + 1`
(`CKTdump()`, `cktdump.c` 42; `CKTacDump()`, `cktacdum.c` 35).
`CKTmaxEqNum - 1` is the number of equations of the circuit: every
node and branch gets the next number when it is made (`cktnewn.c` 37,
`cktlnkeq.c` 32).

So an equation behind the external size of Sparse had an index past
the end of every vector. It was read there, a device that drives it
added to it there, no loop cleared it between two loads, and the
convergence test did not see it. Every load of the current source of
the example added its 2 mA to what an earlier load had left: 2 mV at
the operating point, and 4 mV more at every second point of a
transient. With no element at all the external size is 0, the vectors
have one entry, and every node of the circuit is outside.

The pole-zero analysis builds a matrix of its own (`CKTpzSetup()`,
`cktpzset.c` 27, 28, 153), and its vectors were short in the same way.
There a behavioral source reads the nodes of its expression from
`CKTrhsOld` (`src/spicelib/devices/asrc/asrcpzld.c` 63).

`0102` wrote that the solution vectors "have the length of the matrix,
with Sparse too, and Sparse's matrix ends with the last equation that
has an element", and that "both come from the size that Sparse reports
for its matrix, which the vectors get and which the loops that clear
them run to". Both were read again in the code and hold. What it did
not say: the size in question is the external one, and Sparse has no
way to learn of an equation that no element names.

CIDER. The numerical devices have matrices of their own, made with the
number of their equations (`spCreate(numEqns)` through
`SMPnewMatrixForCIDER()`), and vectors that the device allocates by
that number, not by `SMPmatSize()`. The cause is not shared, and
nothing was changed there.

## Acceptance Criteria

- With Sparse, every equation of the circuit has its entry in the
  solution vectors. An equation that no device has an element for holds
  what was loaded into its right-hand side, 0 if nothing drives it, at
  the operating point, at every frequency of an ac analysis, at every
  timepoint of a transient and at every point of a DC sweep, wherever
  it stands. The values are those of KLU.
- A circuit in which no device has a matrix element is solved with
  Sparse.
- No storage behind a vector is read or written for such a circuit, in
  these analyses and in a pole-zero analysis.
- No message for such a node.
- The order, the factorization and the solve of Sparse are as they
  were, and so is every result of a circuit in which the last equation
  has an element.

## Resolution

Sparse is told the number of equations of the circuit, and reports it
as its external size.

- `spSetExtSize()` (`src/maths/sparse/spbuild.c`) raises `ExtSize` to
  a given number and enlarges the two translation arrays to it, with
  the routine that `Translate()` uses. The new places of the arrays say
  "no internal number". Nothing else of the matrix changes: no row, no
  column and no element is made, the internal size and the order stay,
  and the size is never lowered.
- `CKTsetup()` calls it with `CKTmaxEqNum - 1` behind the set-up of
  the devices, ahead of everything that reads the size
  (`NIsenReinit()` of a build with `--enable-sense2`, `NIreinit()`).
  `CKTpzSetup()` calls it for the matrix of the pole-zero analysis,
  ahead of its `NIreinit()`. Neither calls it where the solver is KLU,
  which has no Sparse matrix.

`SMPmatSize()` is then the number of equations in every routine that
asks for it, so the vectors have their entries and the loops clear and
compare them. `spSolve()` leaves the entry of an equation without an
element as it was loaded, as it did for one between the others.

Nothing new is allocated. The two translation arrays, which every
matrix has, become longer, and `spDestroy()` frees them with the
matrix, where `NIdestroy()` frees the vectors: at `reset`, at the
set-up ahead of every analysis, when a circuit is removed.

Cost. For a circuit whose last equation has an element the call is one
comparison at set-up. Otherwise the loops that clear, copy and compare
the vectors run over the entries that are new, and nothing else.

The prototype of `spSetExtSize()` stands in `spdefs.h`, the header of
the package's own files, and the two callers declare it themselves, as
`src/ngmultidec.c` does for `spErrorMessage()`. Its place is
`src/include/ngspice/spmatrix.h`; that header is included by every
file of the tree, which would all be compiled again.

Tests:

- `tests/regression/pipe/emptyrow-values.cmd`: `emptyrow-last.cir`,
  the example above, with KLU and with Sparse (it ran with KLU only):
  operating point, ac analysis of three frequencies, transient, and a
  sweep of the current into w, which is new for both solvers. On the
  unchanged source it failed with "emptyrow-last, sparse, ac: expected
  v(a) = 0, v(w) = 3m at every frequency (off by 0.009)".
- `tests/regression/pipe/emptyrow-only.cmd`: the nine current sources
  with KLU and with Sparse (it ran with KLU only). On the unchanged
  source the run with Sparse ended with "corrupted size vs.
  prev_size".
- `tests/osdi/unconn-eight.cmd` and `unconn-op.cmd` assert on the nets
  behind the last row with Sparse too (they left them out). On the
  unchanged source `unconn-eight.cmd` failed in the transient, "f4 to
  f7 by 5.05338E+199". `unconn-op.cmd`, with one such net, passed: the
  net was read behind the vector (valgrind: "Invalid read of size 8",
  "0 bytes after a block of size 32") and the storage held 0.

Seen by hand and held by no test, since the suite runs no memory
checker. Under valgrind, with Sparse; the first three with operating
point, ac analysis, transient, `reset`, operating point, `remcirc`.
valgrind names a place once, however often it is reached, and the
binary has no symbols, so the numbers are places and no place is named
here:

| circuit | before | now |
| --- | --- | --- |
| `unconn-eight.cir` | 5 invalid reads | none |
| `unconn-last.cir` | 4 invalid reads | none |
| `emptyrow-only.cir` | 12 invalid reads, 6 invalid writes | none |
| the example with `.nodeset v(w)=3`: operating point, transient | 37 invalid reads, 40 invalid writes | none |
| the example with 1 uF at a and `b1 0 0 i=v(w)`: `pz a 0 a 0 cur pz` | 7 invalid reads, 2 invalid writes | none |

The last row is the reason for the call in `CKTpzSetup()`: with the
call of `CKTsetup()` alone that run still had 2 invalid reads "0 bytes
after a block of size 16". The value that is read there goes into a
source between the reference node and itself, so no result shows it:
the pole at -1000 is the same in the three builds.

Other analyses of the example with 1 nF at a, Sparse against KLU, by
hand: `dc i1 1m 3m 1m`, `dc i2 1m 3m 1m`, `tf v(a) i1`, `tf v(w) i2`,
`tf v(a) i2`, `noise v(a) i1 dec 1 1k 10k`, `noise v(w) i2 dec 1 1k
10k`, `sens v(a)` and `sens v(w)` print the same numbers with both
solvers. The same for a node that nothing drives (`g1 0 0 x 0 1m` in
the place of i2: operating point, ac analysis, transient, sweep) and
for `unconn-eight.cir` (`dc va 1 3 1`, `tf v(a) va`, `noise v(a) va dec
1 1k 10k`, `sens i(va)`). `pz a 0 a 0 cur pz` has the pole at -1e+06
with Sparse, as before the change; KLU refuses the analysis.

## Also Met, Not Changed

- A `.nodeset` or an `.ic` on a node without an element, with Sparse.
  `CKTic()` makes an element on the diagonal for it (`cktic.c` 39, 62),
  which is 0 behind the first iterations: "singular matrix: check node
  w", the gmin and source stepping fail, and the operating point comes
  from "Transient op". `0102` has this for a node that nothing drives,
  where the values are KLU's. For a node that a current source drives
  they are not: `.nodeset v(w)=3` on the example gives w = 2e+09 V with
  Sparse and 2 mV with KLU, and so does `.ic v(w)=3`, at the operating
  point and in a transient with `uic`. Before the change and after it,
  and the nodeset also with w between other nodes. With the change
  such a run no longer reads and writes behind the vectors.
- `tf` with a net of an instance as its output (`tf v(n1#mid) va`)
  reads a node structure that was freed. The job keeps the pointer
  that the command found (`tfsetp.c` 25), the set-up at the start of
  the job (`cktdojob.c` 166, 169) frees the nets of every instance and
  makes them again, and `TFanal()` reads the number through the old
  pointer (`tfanal.c` 113, 145, 153). Under valgrind, behind an `op`:
  three reads "12 bytes inside a block of size 56 free'd", with KLU
  and with Sparse, before the change and after it, and a result of 0.4
  and 200 Ohm. Outside valgrind the result is what the allocator left
  in that block, and it differs from one sequence of commands to
  another. Behind a sweep and a `print all`: 0 and 1 Ohm with Sparse
  before the change and with KLU, a segmentation fault with Sparse
  after it, and `sens v(n1#mid)` behind them ended with a segmentation
  fault with Sparse before the change. Behind a sweep alone: 0 and
  1 Ohm with Sparse before the change and after it, and -1.2e-03 for
  both numbers with KLU. As the first analysis of a circuit the
  command frees nothing, valgrind is silent, and the result is 0 and
  1 Ohm, not those of mid. Not traced further here: `0107` has the
  cause, which is the same for `sens`, `noise` and `pss` and for the
  inner nets of the plain devices, and the change. The command now
  gives the numbers of mid in each of these sequences.
- A pole-zero analysis with a differential output whose negative node
  has no element (`pz a 0 a w vol pz`, with `b1 0 0 i=v(w)` and w
  last) ends with a segmentation fault with Sparse, before the change
  and after it. `SMPcAddCol()` (`klusmp.c`, the glue of a KLU build)
  finds no internal number for the column of that node and indexes the
  columns of the matrix with it. Not changed.
- A build with `--enable-sense2` or `--enable-predictor`, and one
  without KLU, were not built: this tree has one build, with KLU. The
  call stands ahead of `NIsenReinit()` for the first and outside every
  `#ifdef KLU` for the last.
- A snapshot of `snsave` holds the vectors in their length. One that an
  older ngspice wrote for a circuit with such a node has them one or
  more entries shorter than `snload` now expects, which it reports
  ("expected ..., but got ...").
