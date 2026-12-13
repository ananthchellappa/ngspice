# Issue: Four Old Defects Beside a `.nodeset` Card and a Transfer Function Analysis

## Status

Four defects that were met while `0109` was repaired, and written down
there under "Also Met, Not Changed". All four are old: an ngspice-45.2
of upstream has each of them.

| | defect | state on branch `ver_55`, 2026-12-13 |
| --- | --- | --- |
| 1 | With Sparse, an operating point beside a `.nodeset` card, and the operating point of a transient beside a `.ic` card, end ngspice with a segmentation fault where the circuit has a node without a column | Fixed |
| 2 | A transfer function analysis goes on after its operating point has failed | Fixed |
| 3 | With KLU, the refusal of a `.nodeset` or `.ic` card ends with "out of memory" | Fixed |
| 4 | A batch deck with a control section that calls `run` prints the result of its `.tf` card twice | Traced. It is what batch mode does with every analysis. Not changed |

Upstream 45.2, on the decks of the summary:

1. Exit status 139 with Sparse, on the plain decks with a current
   source at a node of its own, on the deck with the Verilog-A module,
   and on the diode deck behind `noise v(nope) v1 dec 1 1k 10k` in the
   place of the `tf` command. (Upstream refuses no analysis for a node
   that is not there, and its `tf` beside a `.nodeset` card ends
   ngspice by itself, `0109`; that noise command is refused for the
   source, which has no ac value, and leaves the node.)
2. The assertion with Sparse, and the plot with a transfer function of
   0 with KLU. (Upstream has no `option opvmax`.)
3. "doAnalyses: out of memory".
4. The result twice.

## Summary

### 1. Sparse: a node without a column beside a `.nodeset` or `.ic` card

```
source tf-nodeset-diode-with.cir     (tests/regression/pipe; .nodeset v(a)=0.6)
option sparse
tf v(nope) v1                        refused: the circuit has no node nope
op                                   segmentation fault, exit status 139
```

The command that is refused leaves the node it named in the circuit: a
node that no device is connected to. What counts is that no device
makes an element of the matrix at the node, and two more ways to such
a node have no refused command in them. The plainest is a node at
which only an independent current source stands, which loads the
right-hand side and makes no element:

```
v1 in 0 dc 1
r1 in a 1k
d1 a 0 dser
i1 0 x 0                             (with 1m in the place of 0 the same)
.model dser d(is=1e-14 rs=10)
.nodeset v(a)=0.6
.end

option sparse
op                                   segmentation fault, exit status 139
```

The other is an instance of a compiled Verilog-A module with nets
that nothing is connected to (`tests/osdi/unconn_compact.osdi`, module
`unconn_eight`).

| what was run, with Sparse | before the change | now, and with KLU before and now |
| --- | --- | --- |
| the diode deck, `tf v(nope) v1`, `op` | exit status 139 | v(a) = 6.328714e-01, as without the refused command |
| the same, `tf v(a) v1` in the place of `op` | 139 | 7.446136e-02, as without the refused command |
| a resistor and a capacitor, `.ic v(a)=0.25`, `tf v(nope) v1`, `tran 1u 20u` | 139 | runs, starts at 0.25 V |
| the diode deck with `i1 0 x 0` at a node of its own, `op` | 139 | v(a) = 6.328714e-01, as without the source |
| the resistor and the capacitor with `.ic v(a)=0.25` and the same source, `tran 1u 20u` | 139 | runs, starts at 0.25 V, 59 rows as without the source |
| 1 V behind 1 kOhm at an instance of `unconn_eight`, `.nodeset v(a)=0.6`, `op` | 139 | v(a) = 4.545455e-01 (5/11 V) |
| the same with `.ic v(a)=0.6`, `tran 1u 4u` | 139 | runs, starts at 0.6 V, then 5/11 V |
| each of these decks without its `.nodeset` or `.ic` card | ran | runs |

### 2. A transfer function analysis goes on after its operating point failed

```
two voltage sources on one node
v1 a 0 dc 1
v2 a 0 dc 2
r1 a 0 1k
.end
```

| `tf v(a) v1` | before the change | now |
| --- | --- | --- |
| with Sparse | "spsolve.c:137: spSolve: Assertion `IS_VALID(Matrix) && IS_FACTORED(Matrix)' failed", exit status 134 | "TF operating point failed -", the last node voltages, "doAnalyses: TF:  Timestep too small; cause unrecorded.", "tf simulation(s) aborted"; no plot; ngspice goes on |
| with KLU | "Error (Solve): KLUnumeric object is NULL. A problem occurred" twice, and a plot `tf1` with a transfer function of 0, an input resistance of -1 and an output resistance of 1; exit status 0 | the same as with Sparse |

### 3. With KLU, the refusal of a `.nodeset` or `.ic` card ends with "out of memory"

```
a .nodeset on a node without a diagonal element
v1 in 0 dc 1
v2 in a dc 0
r1 a 0 1k
.nodeset v(in)=1
.end
```

With `option klu`, `op` and `tf v(a) v1` print, on the standard output,

```
Warning: The needed element doesn't exist in the matrix, but KLU mode cannot create a new element. Please specify an existing element for .nodeset
```

and behind it, on the standard error,

| | before the change | now |
| --- | --- | --- |
| `.nodeset`, `op` | `doAnalyses: out of memory` | `doAnalyses: operation not supported` |
| `.nodeset`, `tf v(a) v1` | `doAnalyses: out of memory` | `doAnalyses: operation not supported` |
| `.ic` in the place of `.nodeset`, `op` | `doAnalyses: out of memory` | `doAnalyses: operation not supported` |

and "op simulation(s) aborted" or "tf simulation(s) aborted", as before.

### 4. The result of a `.tf` card printed twice in batch mode

```
a .dc card, a .tf card and a control section with run
v1 in 0 dc 1
r1 in a 1k
r2 a 0 1k
.dc v1 0 1 0.5
.tf v(a) v1
.control
run
.endc
.end
```

`ngspice -b` prints "Transfer function information:" and the three
values twice. So does the deck without its `.dc` card. Without the
control section the result is printed once.

## Impact

1. ngspice ended, with Sparse, which is the solver of a deck that does
   not ask for another one. A session and a program that keeps one
   ngspice running lose their circuits and plots. Met is a circuit with
   a `.nodeset` card at any analysis that begins with an operating
   point, and one with a `.ic` card at a transient, where the circuit
   has a node at which no device makes an element of the matrix: a
   node at which only an independent current source stands, the node
   that a refused analysis command has left, and the nets without a
   connection of a Verilog-A module.
2. With Sparse ngspice ends. With KLU the analysis has a result that is
   made up, and no error: a script that reads the transfer function
   reads 0. Where `option opvmax` refused the operating point, the
   analysis printed the refusal and left a result behind it.
3. A user who reads "out of memory" looks for the wrong thing. Nothing
   else is wrong: the analysis is refused either way.
4. None beyond the second copy of the result, and the time of a second
   run of every analysis of the deck.

## Root Cause

### 1.

A node with a `.nodeset` card is held at its voltage in the iterations
of `MODEINITJCT` and `MODEINITFIX`, and a node with a `.ic` card in the
operating point of a transient. To hold it, `CKTload()` empties the row
of the node: `ZeroNoncurRow()` (`src/spicelib/analysis/cktload.c:182-201`)
asks `SMPfindElt()` for the element of that row in the column of every
node of the circuit.

Sparse numbers its rows and columns as elements are made. The table
from the number of a node to the number of its column,
`ExtToIntColMap[]`, has -1 for a node that no element was made for.
The table is long enough for every node of the circuit:
`CKTsetup()` sees to that with `spSetExtSize()` (`0103`).

There are two functions `SMPfindElt()`, and a build has one of them:

- `src/maths/sparse/spsmp.c:492-510`, in a build without KLU
  (`src/maths/sparse/Makefile.am:16-18` compiles the file only then).
  It returns NULL for a column of -1: upstream put that test in on
  2020-05-13 (`80ad645b4`, "prevent crash if Col==-1").
- `src/maths/KLU/klusmp.c`, in a build with KLU. Its part for a Sparse
  matrix was the body that `spsmp.c` had before that commit, without
  the test: `Col = Matrix->ExtToIntColMap [Col]` was -1, and
  `Matrix->FirstInCol [Col]` read the pointer in front of the list of
  the columns (`:1903-1905` before the change).
  `spcFindElementInCol()` followed it.

So the build without KLU had the test, and the build with KLU did not.
The build of this branch is one with KLU; a build without KLU was not
built or run here, and what is said of it is read from `spsmp.c`.

In a debugger on the build before the change, with either way to such
a node: the fault is in `spcFindElementInCol()`, called with the column
-1 and with 0x41 as the first element of that column, and the function
that called it reads the two tables and then `FirstInCol[]` with no
comparison between them.

With KLU as the solver the same function goes through the columns of
the KLU matrix, which has a column for every node (`0103`), and
returns NULL where the row is not in it.

### 2.

`TFanal()` (`src/spicelib/analysis/tfanal.c`) begins with `CKTop()`,
kept what it returns in `converged`, and never read it. It went on to
`SMPsolve()` with a matrix that the last iteration had not factored.
`spSolve()` asserts that its matrix is factored
(`src/maths/sparse/spsolve.c:137`). The solve of KLU says "KLUnumeric
object is NULL" (`src/maths/KLU/klusmp.c:1013`) and solves nothing.
The values of the plot are those of a right-hand side that is read as
it was loaded: 0 at the output, -1/1 for the input resistance from the
1 in the row of the source, and 1 for the output resistance.

### 3.

`CKTic()` (`src/spicelib/analysis/cktic.c`) and `tf_nodesets()`
(`tfanal.c`) need the diagonal element of a node with a card. With
Sparse they make one that is not there, and no element then means no
memory. With KLU they look it up, print the message when it is not
there, and then fell through to the same `return(E_NOMEM)` (`cktic.c:45`
and `:68`, `tfanal.c:48` before the change). The front end prints the
text of the code behind "doAnalyses:" (`ft_sperror()`,
`src/frontend/error.c:72`; the text is that of `SPerror()`,
`src/spicelib/parser/sperror.c`, where no routine has set `errMsg`).

The message of `CKTic()` is written with `printf()`, to the standard
output. The line behind it goes to `cp_err`, the standard error.

### 4.

The control section of a deck is run when the deck is read
(`src/frontend/inp.c:1564`), in batch mode too. Its `run` runs the
analyses of the deck. Batch mode then runs them itself
(`src/main.c:1715-1719`) where `ft_savedotargs()` finds a card that
asks for output: `.print`, `.plot`, `.four`, `.meas`, `.op` or `.tf`
(`src/frontend/dotcards.c:107-160`). That the control section has run
a simulation is looked at only behind that (`main.c:1722`, "Note:
Simulation executed from .control section"). So every analysis of such
a deck is run twice.

`ft_cktcoms()` then prints the output of the cards. For a `.tf` card it
prints every plot whose type begins with "tf"
(`dotcards.c:287-297`), which is how a deck with several `.tf` cards
gets all its results: two runs have left two such plots. For an `.op`
card it prints the one plot that `setcplot("op")` finds (`:236`), so
an operating point that was run twice is printed once. A `.print tran`
card with a control section that calls `run` prints its table twice,
as the `.tf` card does.

Upstream 45.2 does the same with each of these decks.

## Acceptance Criteria

1. With Sparse, an operating point beside a `.nodeset` card and a
   transient beside a `.ic` card run where the circuit has a node
   without a column, by each of the three ways, and have the values
   that KLU has.
2. A transfer function analysis whose operating point fails ends with
   the error of the operating point, with Sparse and with KLU. It
   leaves no plot, and ngspice runs the next command. So does one
   whose operating point `option opvmax` refuses.
3. With KLU, the line behind the refusal of a `.nodeset` or `.ic` card
   says what happened, by `op` and by `tf`. A lack of memory with
   Sparse is still reported as one.
4. Nothing to hold.
5. No reference output of the suite moves.

## Resolution

### 1. Fixed

The part for Sparse of the `SMPfindElt()` in `klusmp.c` returns NULL
for a column of -1, behind the two lines that read the tables: the
test that `spsmp.c` has. `ZeroNoncurRow()` takes NULL for "no element
in this column" already, as it does where the column is there and the
row has nothing in it.

Decided against:

- A change of `spsmp.c`. The file is not compiled in a build with KLU,
  it has the test already, and the tables are long enough since `0103`.
- A change of the caller, `ZeroNoncurRow()`. It cannot know which node
  has a column: nothing of the interface to the solvers
  (`src/include/ngspice/smpdefs.h`) says so, and the nets of the
  Verilog-A module are nodes of the circuit like any other. To leave
  out the nodes that a refused command has left would repair the first
  way and not the second.
- A test of the row as well. The row is that of the node with the
  card, whose diagonal element `CKTic()` or `tf_nodesets()` has made,
  and a row of -1 with `CreateIfMissing` at 0 finds nothing and
  returns NULL.
- Anything else in `klusmp.c`. The part of the function for a KLU
  matrix is as it was, and so are the other functions of the file that
  read the tables of a Sparse matrix.

Tests, both failing on the build before the change with the exit
status 139 at the first analysis with Sparse behind such a node, and
the same way with the two lines taken out again:

- `tests/regression/pipe/nodeset-nocolumn.cmd`: the diode deck of
  `0109` behind `tf v(nope) v1`, by `op` and by `tf v(a) v1`, and a
  resistor and a capacitor with a `.ic` card
  (`nodeset-nocolumn-ic.cir`) by `tran`, with Sparse and with KLU,
  each compared with the same deck without the refused command (1e-9
  of the value) and Sparse with KLU (1e-6). It holds that the
  operating point behind the refused command has the node `nope`:
  without it the test would not come to a node without a column.
  And the two plain decks with a current source of 0 A at a node of
  its own (`nodeset-nocolumn-isrc.cir`, `nodeset-nocolumn-isrc-ic.cir`)
  by `op` and by `tran`, each compared with the deck without the
  source (1e-9 of the value), with the node `x` at 0 V. These two
  decks alone end the build before the change, and upstream 45.2,
  with the exit status 139 at their first analysis with Sparse.
- `tests/osdi/unconn-nodeset.cmd`: an instance of `unconn_eight`
  beside a `.nodeset` card by `op` (5/11 V, 2/11 V inside, 6/11 mA;
  `unconn-nodeset.cir`) and beside a `.ic` card by `tran`
  (`unconn-ic.cir`), with KLU and with Sparse.

### 2. Fixed

`TFanal()` reads what `CKTop()` returns. Where it is an error, it
prints "TF operating point failed -" and the last node voltages
(`CKTncDump()`), and returns the error: what `DCop()` and `ACan()` do
("DC solution failed -", "AC operating point failed -"). The plot of a
transfer function analysis is begun behind its solves, so none is
left.

One more case follows from it: an operating point that is found and
that `option opvmax` refuses. `CKTop()` returns an error for it, which
`TFanal()` did not read either. The analysis printed "Error: no
operating point: node a is at 1e+09 V, beyond opvmax = 1000 V." and
then left a plot with numbers, since the iteration had come to its
end and the matrix was factored. It now ends with "doAnalyses: no
operating point within opvmax" and leaves no plot, with Sparse and
with KLU: what `doc/claude/specs/opvmax.md` says of an analysis whose
operating point is refused. A deck with `opvmax` and a `.tf` card that
got values behind the error now gets the error alone. Behind `option
opvmax=0` the same command on the same circuit has its plot.

Test: `tests/regression/pipe/tf-op-failed.cmd`, with the deck of the
summary (`tf-op-failed.cir`), with Sparse and with KLU, by the command
`tf v(a) v1` and by `run` on the `.tf` card. The analysis leaves no
plot; then the divider of `0109` is read, and its analysis has a plot
and the transfer function 0.5. On the build before the change it ends
on the assertion with Sparse (exit status 134); with KLU ahead of
Sparse in the loop: "ERROR: klu, command: the transfer function
analysis of a circuit without an operating point left a plot, tf1,
with the transfer function 0". With the `return` taken out of the new
lines it fails on the assertion again. The test also has a third deck
(`tf-op-failed-opvmax.cir`, 1 A into 1 GOhm): behind `option
opvmax=1000` its analysis leaves no plot, and behind `option opvmax=0`
it has one with 1 GOhm within 1 percent, with each solver. A copy of
the test without the first deck fails on the build before the change
with "ERROR: sparse, opvmax: the transfer function analysis of a
circuit whose operating point is beyond opvmax left a plot, tf1, with
the transfer function 9.99001E+08".

### 3. Fixed

Where KLU has no element for the node, `CKTic()` (for the `.nodeset`
card and for the `.ic` card) and `tf_nodesets()` return `E_UNSUPP`
behind their message: "operation not supported". It is the code that
the other things have which KLU does not do, a pole-zero analysis
(`pzan.c:33`) and the ac sensitivity of a CIDER device
(`cktsens.c:272`). `E_NOMEM` stays where Sparse could not make the
element. No new code.

Decided against:

- `E_NOTFOUND`, "not found": true of the element, and not the reason.
  Sparse does not find it either, and makes it.
- `E_NOCHANGE`, "unsupported action; no change made": the words fit,
  but the code is the one of a circuit that is set up already
  (`CKTsetup()`), and no analysis ends with it.
- A text of its own in `errMsg`, as `CKTnamedNode()` has: it would say
  a second time what the message in front of it says.
- No line at all: the front end prints one for every error, and
  "simulation(s) aborted" behind it.

Test: `tests/regression/pipe/nodeset-klu-refused.cmd`, with
`nodeset-klu-refused-nodeset.cir` (the deck of the summary) and
`nodeset-klu-refused-ic.cir`. The driver of the directory reports an
exit status only, and the line is on the standard error, which the
driver of `tests/regression/pipeserver` does not compare. So the
command writes into a file (`op >& nkr_msg.txt`), which takes what goes
to `cp_out` and `cp_err`, and the test reads the file back: one line
that begins with "doAnalyses:", that line is "doAnalyses: operation
not supported", and no line has "out of memory". With Sparse the three
analyses run and have 1 V and a transfer function of 1. On the build
before the change: "ERROR: klu, .nodeset, op: the refusal of the card
ends with 'out of memory' (1 lines)". With `E_NOMEM` put back for the
`.ic` card alone it passes the two analyses of the `.nodeset` card and
fails at the third: "ERROR: klu, .ic, op: the refusal of the card ends
with 'out of memory' (1 lines)".

### 4. Not changed

See Root Cause: the analyses of the deck are run twice, and two
transfer function plots are printed. It is not a defect of the
transfer function analysis. To run the cards of a deck once where its
control section has run them would change what batch mode does for
every deck with a control section, and upstream does the same.

## Also Met, Not Changed

- An analysis command that is refused because its node is not there
  leaves that node in the circuit, as `0109` says. It is a node of
  every analysis behind it: the plot of the next `op` has a vector
  `nope` at 0 V. `INPtermInsertAnalysis()`
  (`src/spicelib/parser/inpsymt.c`) makes the node when the command is
  read, since the name may be that of a net inside an instance, which
  is known only when the circuit is set up; `CKTnamedNode()` refuses
  the analysis then, and nothing takes the node out again.
- A build has one of two files for the interface to the solvers,
  `spsmp.c` or `klusmp.c`, and a repair of one does not reach the
  other: the part for Sparse of `SMPfindElt()` in `klusmp.c` was the
  body that `spsmp.c` had before 2020-05-13. That test is the only
  one in `spsmp.c` of a table entry of -1, and the history of the file
  has no repair behind it; the other functions of the two files were
  not compared line by line. Three more functions of `klusmp.c` read
  the tables of a Sparse matrix without a test: `SMPcZeroCol()` and
  `SMPcAddCol()`, which the pole-zero analysis calls
  (`src/spicelib/analysis/cktpzld.c:36-41`), and `SMPzeroRow()`, which
  nothing calls. Whether the pole-zero analysis can come to them with
  a node without a column was not looked at.
- A node at which only an independent current source stands has the
  current as its voltage: with `i1 0 x 1m` the operating point has
  v(x) = 1.000000e-03, with Sparse and with KLU, before and behind
  this change. Nothing says that the node floats. Upstream 45.2 has
  the same value with Sparse; with KLU it has other values for the
  whole circuit (v(a) = 0 in a divider of two resistors), which was
  not looked into.
- The message of `CKTic()` begins with "Warning:" and ends the
  analysis, and it goes to the standard output while the line behind
  it goes to the standard error.
- An operating point analysis that fails leaves a plot, `op1`, whose
  vectors have no values: `DCop()` begins its plot ahead of
  `CKTop()`. Upstream 45.2 does the same. So does an `op` that
  `option opvmax` refuses, in a session and in batch mode: the plot
  is there and its vectors are 0 long, where
  `doc/claude/specs/opvmax.md` says "no plot". The transfer function
  analysis leaves none.
- The deck of the summary of 4 ends with the exit status 1, with and
  without its control section: batch mode saves what the `.print` and
  `.plot` cards name, the `.dc` card has nothing that is saved, and
  the run of batch mode ends with "Error: no data saved for D.C.
  Transfer curve analysis; analysis not run", "doAnalyses: not found",
  "run simulation(s) aborted". The transfer function is printed all
  the same. Upstream 45.2 does the same.
