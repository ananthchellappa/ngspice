# Issue: An Analysis That Is Given a Net inside an Instance Works on a Node with No Connection, or Reads One That Was Freed

## Status

Fixed 2026-12-13 on branch `ver_55`. Old: the parser has made a node
for a name it does not find since Spice3, and the set-up of the devices
has made its own beside it. No upstream binary was run for this. Met
on 2026-12-12 by the job on `0103` and by its checker, as `tf
v(n1#mid) va` on `tests/osdi/unconn-eight.cir` ("Also Met, Not
Changed" there).

## Summary

An instance makes the nets it has inside when the circuit is set up, at
the start of an analysis, and takes them away when the circuit is taken
down, at the start of the next: the net between the series resistance
and the junction of a diode (`d1#internal`), the inner collector of a
transistor (`q1#collector`), a net of a Verilog-A module (`n1#mid`),
the unknown of the current of a voltage source (`v1#branch`). `tf`,
`sens`, `noise` and `pz` take a node as their output, by name, on a
card or on a command. `pss` takes one as well, the node of the
oscillation, which it keeps and does not use.

```
v1 in 0 dc 1 ac 1
r1 in a 1k
d1 a 0 dser
r2 in b 1k
rx b x 10
d2 x 0 dnone
.model dser d(is=1e-14 rs=10)
.model dnone d(is=1e-14)
```

`x` is at the potential of `d1#internal`. Before the change, with
Sparse and with KLU:

| command | as the first analysis, and on a card | behind an `op` or a sweep | on `x` |
| --- | --- | --- | --- |
| `tf v(d1#internal) v1` | transfer function 0 | 0 here, three reads of a freed node | 6.52058e-02 |
| `sens v(d1#internal)` | 0 for every parameter | 0 here, one read of a freed node | -2.39389e-05 for the resistor, 6.52058e-02 for v1 |
| `noise v(d1#internal) v1 lin 1 1k 1k` | output noise 0 | 0 here, one read of a freed node | 7.62511e-10 |
| `pz in 0 d1#internal 0 vol pz` | "The input signal is shorted on the way to the output" | as on `x` | one zero, two poles |
| `tf v(v1#branch) v1` | 0 | three reads of a freed node | -1.85108e-03 as `tf i(v1) v1` |

With the Verilog-A divider of `tests/osdi/unconn.va` behind 100 Ohm
(`tests/osdi/instance-net.cir`), `tf v(n1#mid) va` as the first
analysis gave 0 and an output resistance of 1 Ohm, where the net has
0.357143 and 214.286 Ohm. On `tests/osdi/unconn-eight.cir` the
operating point behind such a `tf` had a second vector for the net,
with a name that was read from freed storage, and the same `tf` behind
that ended ngspice with a segmentation fault. No message in any of
these.

What "behind an `op`" gave was what the allocator had put into the
freed node: 0, or the number of another node, or a segmentation fault
(`0103` has -1.2e-03 for both numbers, and status 139).

A node that no card has (`tf v(nosuch) v1`) gave 0 and 1 Ohm as the
first analysis, with no message, and behind another analysis ended
ngspice: "Internal Error: incomplete CKTunsetup(), this will cause
serious problems, please report this issue !", exit status 1. So did
a net that the instance does not have, `d2#internal` of a diode
without a series resistance.

## Impact

- A result of 0, with exit status 0 and no message, for every `.tf`,
  `.sens`, `.noise` card and command whose output is a net inside an
  instance, in the first analysis of a circuit. A deck card got the
  warning of the parser, "no node named 'd1#internal'; it is referenced
  but no card defines it", and then the 0.
- Behind another analysis: reads of freed storage in every such
  command, a result that depends on what ran before, or a segmentation
  fault.
- Every later analysis of that circuit had a second node of the name of
  the net, with no connection, in its matrix and in its plots, and from
  the second analysis on the name of that node was read from freed
  storage.
- A command that names a node that is not there ended ngspice when it
  came behind another analysis.

A circuit in which no card and no command names a net of an instance
is not touched.

## Root Cause

Two things, and neither is an analysis.

1. **A name that is not found is made into a node of the netlist, and
   the instance makes a second node of that name.** The card of an
   analysis resolves its node with `INPtermInsertRef()`
   (`src/spicelib/parser/inpsymt.c`, called from `dot_tf()`,
   `dot_sens()`, `dot_noise()`, `dot_pss()` of `inp2dot.c` and from
   `INPgetValue()` for the four nodes of `.pz`), which makes a node on
   a miss: a card may name a node that a later card defines. Before the
   first set-up no net of an instance exists, so its name is a miss.
   `CKTmkVolt()` (`src/spicelib/analysis/cktmkvol.c`) then asks the
   front end for the name, `IFnewUid()` answers that the name exists
   and hands back the same string, and the instance's node is linked in
   beside the first with that string as its name. The job holds the
   first node, which no device has an element for: 0, and 1 Ohm from
   the unit current that `TFanal()` leaves in its row.
   When the circuit is taken down, `CKTdltNNum()` gives the name of the
   instance's node back, `INPremTerm()` finds the entry of the first
   node by that string, removes it and frees the string: the first node
   stays in the circuit with a name that is freed.
2. **Behind a set-up the name is found, and what is found is freed
   before it is read.** `IFnewUid()` enters the net of the instance in
   the table of the parser, so a command behind an analysis gets the
   instance's node (`job->TFoutPos = value->nValue`, `tfsetp.c`).
   `CKTdoJob()` then takes the circuit down and sets it up
   (`cktdojob.c`, "normal reset"), which frees that node and makes
   another, and the analysis reads `->number` through the old pointer
   (`tfanal.c`, `cktsens.c`, `noisean.c`, `dcpss.c`; the last reads
   the number and does nothing with it). `pz` keeps the
   numbers of its nodes and not the nodes, and the set-up gives the
   same numbers again: that is why it had no such read.
   A name that is not found at that moment is made into a node behind
   the nets of the instances, where `CKTunsetup()` expects none and
   ends the program.

Resolving the name once more at the start of the analysis would not do:
the sensitivity analysis takes the circuit down and sets it up for
every frequency (`cktsens.c`), and the node of the netlist that the
first case leaves behind is in every later plot.

## Acceptance Criteria

1. `tf`, `sens`, `noise` and `pz` on `d1#internal` give what they give
   on `x`, with KLU and with Sparse (`pz` with Sparse), as the first
   analysis of a circuit, behind an `op` and behind a sweep; `.tf` on a
   card as well; `tf v(v1#branch) v1` gives the transfer function of
   `tf i(v1) v1`.
2. The same for `n1#mid` of the Verilog-A divider against the numbers
   of the circuit, the output resistance included.
3. An analysis that is given a net that the instance does not have, or
   has stopped having behind an `altermod`, or a node that no card has,
   makes no plot and ends with one line that
   names the analysis and the node; ngspice goes on and the operating
   point behind it is that of the circuit.
4. valgrind reports no invalid read or write in the command files of
   the tests.
5. No reference output of the suite moves.
6. `gnd` on a `tf`, `sens`, `noise` or `pz` command is ground, as the
   reader of a deck makes it on a card: the command gives what it gives
   with `0`.
7. `pss` runs with a node of the netlist, with a name that is no node
   and with a net inside an instance, as the first analysis of a
   circuit, behind an `op` and on a card: it does not use the node, and
   the decks of `examples/pss` name a node `1` that their circuits do
   not have.
8. A `tf`, `sens` or `noise` command on nodes of the netlist that
   cannot be read leaves the circuit as it was: the values of the
   devices from the analysis before it are still read. One that names
   a net inside an instance, or a name that is no node, has taken the
   circuit down by then ("What changes for a deck that ran before").

## Resolution

A net of an instance that a card or a command has named is one node,
the one that the parser made for the name.

- `struct CKTnode` (`cktdefs.h`) has two flags. `refOnly`: the parser
  made the node for a name that was not found, and no card has
  connected anything to it; `term_insert()` sets it and clears it with
  its own `t_unclaimed`. `instNet`: an instance has such a node as one
  of its nets in this set-up.
- `CKTmkVolt()` and `CKTmkCur()`: where the name of the net is that of
  a `refOnly` node, the net is that node, and no second one is made.
- `CKTdltNNum()` leaves such a node when the circuit is taken down: it
  is a node of the netlist, and what named it still holds it. Any other
  node from before the set-up is the internal error it was.
- `CKTunsetup()` clears `instNet` of every node before the devices take
  their nets away. A plain device hands the node to `CKTdltNNum()`; the
  unsetup of an OSDI instance leaves every node of the netlist alone
  (`osdisetup.c`), so the flag cannot be left to that call. Without
  this a net that the instance has stopped having, `n2#mid` behind
  `altermod m1 tie = 1`, stayed marked, and `tf` on it gave 0 and 1 Ohm
  again.
- `INPtermInsertAnalysis()` (`src/spicelib/parser/inpsymt.c`) resolves
  the node of the card of an analysis, in place of
  `INPtermInsertRef()`: for `dot_tf()`, `dot_sens()`, `dot_noise()`,
  `dot_pss()` and for the four nodes of `.pz` (`INPgetValue()`). Such
  a card is read with the circuit set up only where it is the card
  that `if_run()` makes of a command behind another analysis. Where
  the name is then no node of the netlist - it is not found, or it is
  a net that the set-up of an instance has made - the circuit is taken
  down ahead of the node, as the job of the command does at its start
  anyway. The command is then read as a card of the deck is, with no
  net of an instance in the table: its name is made into a node of the
  netlist, which the instance takes at the set-up. A name that is a
  node of the netlist leaves the circuit as it is: a command on such a
  node is read as it was before the change, and one that cannot be
  read (`tf bogus v1`) leaves the values of the devices to be read.
- `CKTnamedNode()` (`cktfnode.c`): `TFanal()`, `sens_sens()`,
  `NOISEan()` and `PZinit()` ask it, behind the set-up,
  whether the node they were given is one that only a name made and
  that no instance took. Such an analysis has no result and ends:
  "doAnalyses: tf: no node named 'd2#internal': no card connects
  anything to it, and no instance has a net of that name".
  `DCpss()` does not ask: it has no use for its node, and an analysis
  that ran with a name that is no node, as the decks of `examples/pss`
  have it, runs.
- `if_run()` (`src/frontend/spiceif.c`) hands the card that it makes of
  a `tf`, `sens`, `noise`, `pz` or `pss` command to
  `inp_fix_gnd_command()` (`inpcom.c`), which has the rule of the
  reader of a deck applied to it: `gnd` is `0`, unless `no_auto_gnd`
  is set. The reader leaves the commands of a control section alone,
  so `gnd` on such a command was the name of a node, one that nothing
  is connected to.

`CKTsetup()` is unchanged, `CKTunsetup()` does what it did beside that
one flag, and so does every circuit in which no card and no command
names a net of an instance.

Tests: `tests/regression/pipe/instance-net-analysis.cmd` (the diode,
criteria 1, 3, 6 and 8), `tests/osdi/instance-net.cmd` (the module,
criteria 2 and 3) and `tests/regression/pipe/instance-net-pss.cmd`
(criterion 7, in a build with `--enable-pss`). On the binary before the
change the first fails
with five checks of the first analysis with KLU, each a 0, and then
ends with a segmentation fault behind the `op`; the second fails at
its first check: "tf v(n1#mid) va gives 0, 933.333 Ohm at va and 1 Ohm
at mid". The second also changes `tie` of the model between three `tf`
on `n2#mid` (`instance-net-alter.cir`): the command works, is refused
and works again. With the flag left to `CKTdltNNum()` that part fails:
"with tie = 1 the instance has no net n2#mid, and tf v(n2#mid) va made
a plot". The third ends ngspice on the binary before the change, where
the name `1` is made into a node behind the nets of the instances
("Internal Error: incomplete CKTunsetup()").

A first form of the change took the circuit down in `if_run()` ahead of
every such command, asked `CKTnamedNode()` in `DCpss()` as well and
left `gnd` to the parser. On it the sections of the first test for
criteria 6 and 8 fail ("tf v(x,gnd) v1 left no plot", "behind a tf
command that cannot be read, the current of d1 reads 0"), and the third
test fails for the node `1` ("pss with the node 1, as the first
analysis, left no plot").

What changes for a deck that ran before:

- A `tf`, `sens`, `noise` or `pz` on a node that nothing defines ends
  with the error above where it gave 0, on a card as well as on a
  command. A batch run of a deck with such a card (`.tf v(nosuch) v1`)
  ends with exit status 1, as with any analysis that fails, where it
  ended with 0 and "Transfer_function = 0.000000e+00"; the other
  analyses of the deck run and print as before.
- `gnd` on a `tf`, `sens`, `noise`, `pz` or `pss` command is ground.
  It was a node of its own with nothing connected to it: as the first
  analysis of a circuit `tf v(a,gnd) v1` gave the transfer function
  and an output resistance that was 1 Ohm too high, and where the name
  was first used behind another analysis ngspice ended.
- A B source whose expression names a net of an instance
  (`V(d1#internal)`) reads that net: it goes through the same call of
  the parser. It read the node without a connection, and the operating
  point of such a deck was not found ("singular matrix: check node
  d1#internal").
- A net that was named stands among the nodes of the netlist in the
  order of the unknowns and in a plot, not behind them.
- `.ic` on a net inside an instance that a card of an analysis names
  as well (`.ic v(d1#internal)=0.3` beside `.tf v(d1#internal) v1`)
  sets that net: it finds the node that the parser made for the name,
  which is the net now. It set the node without a connection, and a
  transient of such a deck ended with "singular matrix: check node
  d1#internal".
- `pss` that is given a net inside an instance as the first analysis
  of a circuit (`pss 0.5e6 100e-6 la#branch 50 10 50 5e-3 uic`) no
  longer gets a second node of that name with nothing connected to it.
  That node was an unknown of the matrix, and the frequency at which
  the analysis ends is now the one it has with a node of the netlist:
  4.371893634e6 Hz for the oscillator of `examples/pss/vdp_osc_pss.cir`
  with KLU, where it was 4.590456891e6 Hz.
- A command that names a net inside an instance, or a name that is
  no node, takes the circuit down when it is read, where its job did
  so a moment later. Where such a command cannot be read behind that
  name, a value of a device (`@d1[id]`) is not there until the next
  analysis: `pz` without an argument, which reads four empty names, is
  one.

## Also Met, Not Changed

- The parser's warning for a deck card, "no node named 'd1#internal';
  it is referenced but no card defines it", is still printed for a card
  that names a net of an instance: when the deck is read, no instance
  has made a net yet. The analysis then works on the net.
- The output resistance of `tf v(d1#internal) v1` is computed and is
  not in the plot. Its vector is named
  `output_impedance_at_V(d1#internal)`, and the rule that keeps the
  inner nets of the plain devices out of a plot (`#internal`,
  `#collector`, `#base`, `#emitter`, `#drain`, `#source` in a name,
  `outitf.c`) takes it for one. A net of a Verilog-A module is not
  under that rule.
- A card that connects an element to a node with the name of a net of
  an instance (`r5 d1#internal 0 1k`) still gets a second node: the
  node is the deck's, and the instance is not given it. That pair still
  shares one string for its name, which is freed when the circuit is
  taken down.
- `.nodeset` and `.ic` look a node up and do not make one: on a net of
  an instance that no card of an analysis names they say that there is
  no such node ("IC on non-existent node - d1#internal, ignored"), as
  before.
- The node that the parser makes for a name stays in the circuit when
  the analysis is refused: `nosuch` is in the plots of the analyses
  behind it, at 0, as it was behind a first `tf v(nosuch) v1` before.
- A net whose name has upper case in it, the `q1#collCX` of a
  transistor with a collector resistance, is that net only where the
  command writes it so: `tf v(q1#collcx) v1` is refused as a node that
  is not there. A card cannot name such a net in the default mode, in
  which the reader of a deck writes every card in lower case: `.tf
  v(q1#collCX) v1` is refused as `q1#collcx`, where it gave 0.
- A command that has an empty name where its node stands (`tf v(x`,
  `pz` without an argument) behind another analysis leaves a node with
  an empty name in the circuit, and the plots behind it have a vector
  with an empty name. Before the change ngspice ended there ("Internal
  Error: incomplete CKTunsetup()"), and such a command as the first
  analysis of a circuit made that node as it does now.
- `alter` of a B source to an expression that names a node which is
  not there makes that node behind the nets of the instances, as `tf`
  did: not tried.
- `.hb`, in a build with RFSPICE and WITH_HB, keeps a node as `.pss`
  does. Its card resolves the node with `INPtermInsertRef()` as
  before: not built here, not changed.
- `remcirc` behind an analysis command that could not be read (`op`,
  `tf bogus v1`, `remcirc`) reads the job of the analysis before it,
  which `if_run()` has freed with the task of that analysis ahead of
  the command: `ckt->CKTcurJob` still points to it, and
  `DCtran_step_quit()` (`dctran.c`, from `com_remcirc()`) reads its
  type. valgrind reports one invalid read of size 4, before the change
  and after it; with an analysis between the two commands it reports
  none.
