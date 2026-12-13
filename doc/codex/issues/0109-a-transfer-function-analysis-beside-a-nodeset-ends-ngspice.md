# Issue: A Transfer Function Analysis on a Circuit With a `.nodeset` Card Ends ngspice With a Segmentation Fault

## Status

Fixed 2026-12-13 on branch `ver_55`. Old: the line is in the first
commit of the repository (`978f1c32a`, 2000-04-27), and an ngspice-45.2
of upstream ends the same way (the deck of the summary in batch mode:
exit status 139). Found on 2026-12-13 while the change of `0107` was
checked, and not caused by it.

## Summary

```
a nodeset beside a tf card
v1 in 0 dc 1
r1 in a 1k
r2 a 0 1k
.nodeset v(a)=0.6
.tf v(a) v1
.end
```

`ngspice -b` on this deck ended with a segmentation fault in the first
iteration of the operating point. So did `run` behind `source`, and the
command `tf v(a) v1`, as the first analysis and behind an `op`, with
Sparse and with KLU, on this circuit and on one with a diode.

| what was run | before the change | now |
| --- | --- | --- |
| the deck, `ngspice -b` | exit status 139 | transfer function 0.5, input resistance 2 kOhm, output resistance 500 Ohm: the values of the deck without the card |
| `source`, `option klu`, `run` | 139 | the same values |
| `source`, `op`, `tf v(a) v1`, with Sparse and with KLU | 139 at the `tf` | the same values |
| a diode in the place of r2, each of the three ways | 139 | the values of the deck without the card, as far as the operating point is solved |
| the diode deck with a `.disto`, `.noise`, `.sens` or `.pss` card beside the `.tf` card, `run` | 139 | the same values |
| the diode deck with an `.op`, `.dc`, `.ac` or `.tran` card beside the `.tf` card, `run` | ran | the same values as before |
| the diode deck with a `.pz` card beside the `.tf` card, `run`, with Sparse | ran; under a memory checker two writes into freed memory | the same values as in a plain run before, and nothing for the memory checker to report |
| `.ic v(a)=0.6` in the place of the `.nodeset` card | ran | the same values as before |
| `.ic` on a node without a diagonal element, `option klu`, `tf v(a) v1` | ran | the same values as before |
| `.ic` on a circuit with three operating points, `tf v(a) v1` | ran, at the point that the search from 0 V finds | the same values as before |
| `sens v(a)`, `sens v(a) ac lin 2 1k 2k`, `noise v(a) v1 dec 1 1k 10k` beside the card, with Sparse and with KLU, and `pz in 0 a 0 vol pz` with Sparse | ran | not touched: the values of the deck without the card |

## Impact

ngspice ends, in every mode. A batch run ends with the status of the
signal and without the results of the analyses that the deck has behind
the `.tf` card; a session, and a program that keeps one ngspice
running, lose the circuits and the plots they hold.

Met is a circuit with a `.nodeset` card whose transfer function
analysis is the first analysis behind a set-up of the circuit:

- the command `tf`, which sets the circuit up anew as every analysis
  command does, so also behind an `op`;
- at `run`, a `.tf` card that stands alone, or beside cards of analyses
  that come behind it in the order of the analyses only (`.disto`,
  `.noise`, `.sens`, `.pss`, `.sp`; `.stb` by that order, not run).

Not met was a deck that has an `.op`, `.dc`, `.ac` or `.tran` card
beside the `.tf` card, at `run`: it ran and had the right values (see
Root Cause). A deck with a `.pz` card there ran as well, on a pointer
into freed memory.

## Root Cause

A node with a `.nodeset` card is held at its voltage while the search
for the operating point starts. In the iterations of `MODEINITJCT` and
`MODEINITFIX`, `CKTload()` empties the row of the node and writes its
diagonal element through `node->ptr`
(`src/spicelib/analysis/cktload.c:122-135`). Setting the circuit up
does not make that pointer. `CKTic()` looks the element up
(`cktic.c:27-48`) and notes in `CKThadNodeset` that `NIiter()` owes one
more pass. `CKTunsetup()` clears the pointer (`cktsetup.c:478-479`),
and `CKTdoJob()` takes the circuit down and sets it up in front of the
analyses of a run (`cktdojob.c:209-212`).

`CKTdoJob()` calls `CKTic()` for an analysis whose entry in the table of
the analyses has `do_ic` set (`cktdojob.c:248-249`). Every analysis that
solves an operating point has it set but the transfer function
analysis: `TFinfo` in `src/spicelib/analysis/tfsetp.c` has 0 there,
and `TFanal()` begins with `CKTop()`. So in a transfer function
analysis the pointer was null at the first load, and the write
was `*(node->ptr) = 1`, `cktload.c:134` (`:130` for a node that a
voltage source is connected to). An `op` command in front of it does
not help: the circuit is taken down behind it.

The analyses of one run are done in the order of `analInfo[]`
(`analysis.c:37-62`: AC, DC, OP, TRAN and PZ, then TF, then DISTO,
NOISE, SENS, PSS, SP and STB), and the circuit is not taken down
between them. Where an analysis ahead of TF was in the same run, its
`CKTic()` had made the pointer, and it was still there for the
transfer function analysis. That is why a deck with an `.op` card
beside the `.tf` card ran.

With a `.pz` card ahead, the pointer was there and no longer good.
`CKTpzSetup()` destroys the matrix and makes it anew
(`cktpzset.c:31-32`), so the pointer that the `CKTic()` of the
pole-zero analysis had made points into freed memory, and the
`CKTload()` of the transfer function analysis wrote through it: under
valgrind, two invalid writes into a freed block, and the transfer
function of the deck without the card (7.446137e-02 on the diode deck
at the tolerances of the program, where a plain run has 7.443032e-02).

A `.ic` card does not come this way in a transfer function analysis.
`CKTload()` writes through the pointer of such a node only in the
operating point of a transient (`cktload.c:146`).

The other analyses that solve a second system with the matrix of the
operating point (`sens`, `noise`, `pz`) have `do_ic` set. The ac
sensitivity analysis takes the circuit down and sets it up once more
for each frequency (`cktsens.c:488-494`), which clears the pointers,
and loads without `CKTic()`; that load is one of `MODEINITFLOAT`, where
nothing is written through them.

## Acceptance Criteria

1. A deck with a `.nodeset` card and a `.tf` card runs at `run`, and
   the command `tf` runs behind an `op`, with Sparse and with KLU.
2. On a circuit with one operating point the transfer function, the
   input resistance and the output resistance are those of the deck
   without the card: to rounding on a linear circuit, and as far as the
   operating point is solved on one with a diode. Where a circuit has
   more than one operating point, the card chooses among them as it
   does for `op`.
3. What a `.nodeset` card does to an operating point is not changed,
   and no reference output of the suite moves.
4. A deck without a `.nodeset` card is as it was. A transfer function
   analysis beside a `.ic` card has the values it had: with KLU on a
   node without a diagonal element, and on a circuit with more than one
   operating point.

## Resolution

`TFanal()` makes the nodes of the `.nodeset` cards ready in front of its
operating point: `tf_nodesets()` in `src/spicelib/analysis/tfanal.c`.
For each such node it does what `CKTic()` does for it: it looks up the
diagonal element (Sparse makes one that is not there; KLU cannot, and
the analysis is refused with the message and the error of `CKTic()`),
sets `CKThadNodeset`, and writes the value of the card where the search
starts. `TFinfo` keeps `do_ic` at 0, with a comment that says why.
`CKTic()`, `CKTload()` and `CKTdoJob()` are as they were. The element
is looked up in the matrix that is there, so the write into freed
memory behind a `.pz` card is gone as well: valgrind has nothing to
report on that deck.

The matrix that the transfer function is solved with is the one of the
last iteration of the operating point, which has no held row.

Decided against:

- `do_ic` set in `TFinfo`, so that `CKTdoJob()` calls `CKTic()` as it
  does for the others. It is one line and was the first form of this
  change. `CKTic()` takes the `.ic` cards as well, and that changed two
  things for decks without a `.nodeset` card, which ran before:
  - With KLU, `CKTic()` refuses a `.ic` on a node that has no diagonal
    element: one where every device has a branch current, such as a
    node with nothing but voltage sources at it, or one between a
    voltage source and an inductor. `tf v(a) v1` on such a deck gave
    0.5, 500 Ohm and 2 kOhm before; with the flag it ended with
    "Please specify an existing element for .ic", "doAnalyses: out of
    memory", "tf simulation(s) aborted", and a batch run with exit
    status 1.
  - The values of a `.ic` card became the first guess of the operating
    point. On a ring of two inverting stages with three operating
    points and a `.ic` that names one of the outer two, the transfer
    function went from 1.265680e-01 (the point at 0 V, where the
    search from 0 V ends) to -1.07113e-02 (the point of the card).
    The second is the point that `op` has on that deck, so it may be
    what is wanted; it is a change of results of its own and no part
    of the repair of a crash (see "Also Met, Not Changed").
- A call of `CKTic()` in `TFanal()`: the same as the flag.
- A test of the pointer in `CKTload()`. The analysis would run with the
  card left out and no word about it, at another operating point than
  `op` has on the same deck where a circuit has more than one, and a
  missing `CKTic()` in front of any other caller would no longer show.

What it costs: `tf_nodesets()` is a second copy of the twenty lines
that `CKTic()` has for a `.nodeset` card (`cktic.c:27-48`). A function
that both call would be the tidier form; `CKTic()` serves every other
analysis and has no defect, so it was left alone.

With KLU, a `.nodeset` on a node that has no diagonal element is
refused: "The needed element doesn't exist in the matrix, but KLU mode
cannot create a new element. Please specify an existing element for
.nodeset", then "doAnalyses: out of memory", and the analysis is
aborted. `op` does that already; a transfer function analysis on such
a deck ended with the segmentation fault. With Sparse the element is
made and the analysis runs.

Test: `tests/regression/pipe/tf-nodeset.cmd`, in two parts.

- The `.nodeset` cards: `tf-nodeset-divider-with.cir`,
  `tf-nodeset-diode-with.cir` and each without its `.nodeset` card.
  Each deck is read anew, with Sparse and with KLU, and run by `run`
  and by `op`, `tf v(a) v1`. The three values with the card are
  compared with those without it, within 1e-9 of the value for the
  divider and 1e-3 for the diode. On the binary before the change the
  first `run` ends with the segmentation fault, and the driver reports
  the status 139. That the comparison can fail was shown on the first
  form of the change, with a `CKTload()` that holds the node in
  `MODEINITFLOAT` too, built for this and taken out again:
  "transfer_function with the .nodeset card is 1 of its value away
  from what it is without the card".
- The `.ic` cards: `tf-nodeset-icsource-with.cir` (a `.ic` on a node
  with nothing but voltage sources and on one between a voltage source
  and an inductor), `tf-nodeset-icbistable-with.cir` (the ring) and
  each without its `.ic` card, with Sparse and with KLU, by `run` and
  by `tf v(a) v1`, within 1e-9 of the value. This part passes on the
  binary before the change. On a binary with `do_ic` set it fails: at
  the first deck with KLU, "the transfer function analysis left no
  plot", and, with the decks in the other order, at the ring,
  "transfer_function with the .ic card is 1.08463 of its value away
  from what it is without the card".

## Also Met, Not Changed

- A transfer function analysis whose operating point fails goes on.
  `TFanal()` keeps what `CKTop()` returns and never reads it. Two
  voltage sources of 1 V and 2 V on one node and
  `tf v(a) v1`: with Sparse ngspice ends with "spsolve.c:137: spSolve:
  Assertion `IS_VALID(Matrix) && IS_FACTORED(Matrix)' failed", exit
  status 134; with KLU it prints "Error (Solve): KLUnumeric object is
  NULL" twice and leaves a plot with the transfer function 0, exit
  status 0. Old: the build before this change does both, and an
  ngspice-45.2 of upstream ends with the assertion. Another cause, no
  nodeset in it. Repaired since: the analysis ends with the error of
  its operating point and leaves no plot, see `0111`.
- `op` takes the values of a `.ic` card as its first guess (`CKTic()`
  writes them where the search starts, `cktic.c:70`), and a transfer
  function analysis does not, before this change and behind it. On a
  circuit with more than one operating point the two can be at
  different points: on the ring of the test, `op` with the `.ic` card
  ends at 0.98 V, and `tf` is done at 0 V, where the output resistance
  is negative. With an `.op` card ahead of the `.tf` card in one run,
  the transfer function analysis is done at the point of the `.op`
  (-1.07113e-02 on the ring, against 1.265680e-01), before this change
  and behind it. Whether `tf` should follow `op` on its own is a
  question of its own.
- With KLU, `CKTic()` refuses a `.ic` on a node without a diagonal
  element for every analysis that goes through it, though `CKTload()`
  writes through the pointer of such a node in the operating point of
  a transient only. And the message for a `.nodeset` or a `.ic` on
  such a node ends with "doAnalyses: out of memory", which is not what
  happened: `CKTic()` returns `E_NOMEM` for it (`cktic.c:45`, `:68`),
  and `tf_nodesets()` does the same, so that the two read alike. The
  message is repaired since: both return `E_UNSUPP`, and the line reads
  "doAnalyses: operation not supported", see `0111`.
- With Sparse, an operating point on a circuit with a `.nodeset` card
  ends ngspice with a segmentation fault when the circuit has a node
  that the matrix has no column for. `ZeroNoncurRow()`
  (`cktload.c:183-200`) asks `SMPfindElt()` for the element of every
  node of the circuit in the row of the held node. One way to such a
  node: an analysis command that is refused for a node that is not
  there leaves that node in the circuit. `tf v(nope) v1`, refused, and
  then `op` on the diode deck with the card: exit status 139, on the
  build before this change and on this one, and a `tf v(a) v1` in the
  place of the `op` ends the same way. Another way, with no refused
  command in it: an instance of a compiled Verilog-A module that has
  nets without a row (`tests/osdi/unconn_compact.osdi`, module
  `unconn_eight`) beside a `.nodeset` card. `op` with Sparse ends with
  exit status 139, on the build before this change and on this one;
  with KLU it runs. Another cause than the one of this issue, and `op`
  has it too; it would make an item of its own. Repaired since: the
  matrix answers that a column which it does not have holds no
  element, see `0111`.
- With the tolerances of a deck that sets none, a nodeset near the
  solution moves the operating point within them. The diode of the
  test with RELTOL at 1e-3: v(a) is 0.6328846 V with the card and
  0.6328715 V without it, from `op` as well, and the transfer function
  follows by 4e-4 of its value, since the conductance of a diode
  follows its voltage by 1/26 mV. That is what a nodeset does to an
  operating point. The decks of the test set RELTOL to 1e-6, where the
  two agree to 1e-7 of the value.
- `pz` is refused with KLU ("Pole/zero analysis is not (yet) supported
  with 'option KLU'"), so beside a `.nodeset` card it was run with
  Sparse only.
