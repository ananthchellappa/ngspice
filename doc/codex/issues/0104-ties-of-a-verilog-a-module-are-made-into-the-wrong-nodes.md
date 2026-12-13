# Issue: The Ties of a Verilog-A Module Are Made into the Wrong Nodes where a Net Is the Reference Node Already, or a Tie Says Nothing New

## Status

Fixed 2026-12-12 on branch `ver_55`, for the nets of a module that are
not connected terminals. Old, and upstream's by its source:
`collapse_nodes()` of `src/osdi/osdisetup.c` was the function of
`acfaf023b` (2022-04-20, "prototype for Verilog-A integration using
OSDI and OpenVAF"), unchanged since; no upstream binary was run for
this. Reported on 2026-12-12 from the work on the Verilog-A compiler.

Not fixed, and now said in a warning: a tie between two terminals of
an instance, or between a terminal and the reference node. See "Ties
that are not made" below; that is a later item.

## Summary

`V(n1) <+ 0;` in a module makes the net n1 the reference node, and
`V(n1, n2) <+ 0;` makes n1 and n2 one node. The module has no equation
for such a branch. It lists the two as a pair of nodes that the
simulator collapses (`OsdiDescriptor.collapsible`; the second node is
`UINT32_MAX` for the reference node), and the instance says at its
setup which pairs are on, since a tie can stand under a parameter.

The loader took the pairs one after the other and got two kinds of
list wrong, with no message and exit status 0:

1. a pair that names a net which an earlier pair has made the
   reference node;
2. a pair whose two nets are one node already, or both the reference
   node: the same tie twice, a ring of three ties, a second tie to the
   reference node.

Module `top(a, b)`, a at 1 V, b at 0, 1 mS from a to each of its nets
n1, n2 and n3, 1 mS from n3 to the reference node, 1 uS from a to b.
The current of the source at a, in mA; KLU and Sparse have the same
numbers in every row. The modules are those of
`tests/osdi/collapse.va`, each alone in a circuit. Those with "n4"
have a fourth net with 1 mS from a and 1 mS to the reference node:

| ties, in the order of the pairs | right | before | now |
| --- | --- | --- | --- |
| `V(n1) <+ 0; V(n1, n2) <+ 0;` | 2.501 | 1.001 | 2.501 |
| `V(n1) <+ 0; V(n2, n1) <+ 0;` | 2.501 | 1.001 | 2.501 |
| `V(n2) <+ 0; V(n1, n2) <+ 0;` | 2.501 | 1.001 | 2.501 |
| `V(n1) <+ 0; V(n1, n2) <+ 0; V(n2, n3) <+ 0;`, n4 | 3.501 | 1.751 | 3.501 |
| `V(n1, n2) <+ 0; V(n2) <+ 0; V(n2, n3) <+ 0;`, n4 | 3.501 | 1.751 | 3.501 |
| `V(n1, g) <+ 0; V(n1, n2) <+ 0;` with `ground g` | 2.501 | 0.501 | 2.501 |
| `V(n1, n2) <+ 0; V(n1) <+ 0;` | 2.501 | 2.501 | 2.501 |
| `V(n2, n1) <+ 0; V(n1) <+ 0;` | 2.501 | 2.501 | 2.501 |
| `V(n1, n2) <+ 0; V(n2, n3) <+ 0; V(n3) <+ 0;`, n4 | 3.501 | 3.501 | 3.501 |
| `V(n1) <+ 0; V(n2) <+ 0; V(n1, n2) <+ 0;` | 2.501 | 3.001 | 2.501 |
| `V(n1, n2) <+ 0` twice, on two named branches | 0.501 | 0.751 | 0.501 |
| `V(n1, n2) <+ 0; V(n2, n3) <+ 0; V(n3, n1) <+ 0;` | 0.751 | 3.001 | 0.751 |
| `V(n1, n2) <+ 0; V(n1) <+ 0; V(n2) <+ 0;` | 2.501 | 3.001 | 2.501 |
| `V(n1) <+ 0; if (sw) V(n1, n2) <+ 0;`, sw = 1 and 0 | 2.501, 1.501 | 1.001, 1.501 | 2.501, 1.501 |
| `if (sw) V(n1) <+ 0; V(n1, n2) <+ 0;`, sw = 1 and 0 | 2.501, 0.501 | 1.001, 0.501 | 2.501, 0.501 |
| the ring with `if (sw)` at its third tie, sw = 1 and 0 | 0.751, 0.751 | 3.001, 0.751 | 0.751, 0.751 |

How the right current follows: 1 mA for each net that is the
reference node; nothing for a net, or for nets that are one node,
that n3 is not among; k/(k+1) mA for k nets that are one node with n3
among them (0.5 mA for n3 alone, 0.75 mA for the ring); 1 uA to b.

The first of these with three nets, `V(n1) <+ 0; V(n1, n2) <+ 0;
V(n2, n3) <+ 0;` without n4, had the right 3.001 mA before, by the
accident that is described under Root Cause.

## Impact

- A module whose ties stand in one of these orders was solved as
  another circuit: nets that the module has at the reference node
  floated, nets that it keeps apart were one node, and the last net of
  the instance was at the reference node. Nothing was printed.
- With more than one instance of the module in a circuit, the last
  net of such an instance took the node of an instance set up before
  it: two instances shared an unknown. In `collapse-param.cir` the
  three nets of a closed ring were the node of the open ring beside
  it.
- Which lists a module has is the compiler's doing as well as the
  author's. The compiler at `8ea6a5ae` of the fork writes the pairs in
  the order of the statements. A compiler that writes the pair with
  the reference node behind the pairs of two nets avoids the first
  kind for one group of nets. The second kind is the simulator's to
  see whatever the compiler does: which ties are on is known at the
  setup of the instance only.
- A compact model that collapses nothing, or whose pairs come in an
  order that was right before (the reference node last, no pair that
  says what is said), has the nodes, the node names and the results it
  had: the suite holds that for the models of its tests.

## Root Cause

`collapse_nodes()`, lines of `34c03361d`. It kept, in `node_mapping`,
the number of the node of the instance for every node of the module,
counted without a gap, and `UINT32_MAX` for the reference node. For a
pair it took the larger of the two numbers for `from`, the smaller or
the reference node for `to`, gave every node at `from` the number
`to`, moved every number above `from` down by one and counted one node
less (150 to 175).

1. A node that is the reference node already has the number
   `UINT32_MAX`. No branch looked for it: as `from` it is that number
   (the swap of 156 compares it as the larger one), so every node at
   the reference node got the number of the other node of the pair,
   nothing was moved down, since no number is above it, and the count
   went down by one.
2. For a pair whose two nodes had one number already, `from == to`:
   no node changed its number, every number above was moved down, onto
   that of the node below it, and the count went down by one. For two
   nodes that were both the reference node only the count went down.

The count that came back was then one below the largest number in
use. `OSDIsetup()` makes a node of the circuit for every number below
the count (497 to 512) and `write_node_mapping()` replaces each number
by the node from the list `node_ids` (203 to 215). The entry of the
number that was not counted had not been written for this instance.
The list has an entry for every node of the module, so the read is
inside it, and valgrind reports nothing: for the first instance of a
module the entry holds 0 from its allocation, the reference node, and
for a later one the node of the instance before it.

By hand, with a = 0, b = 1, n1 = 2, n2 = 3, n3 = 4 and R for
`UINT32_MAX`; the mapping is that of a, b, n1, n2, n3:

`V(n1) <+ 0; V(n1, n2) <+ 0;`, pairs (n1, R), (n1, n2)

| | before | now, the groups | now, numbered |
| --- | --- | --- | --- |
| start | 0 1 2 3 4, count 5 | 0 1 2 3 4 | |
| (n1, R) | 0 1 R 2 3, count 4 | 0 1 R 3 4 | |
| (n1, n2) | 0 1 2 2 3, count 3 | 0 1 R R 4 | 0 1 R R 2, count 3 |

Before: n1 and n2 were one node of the circuit (the number 2), which
nothing else is connected to, and n3 had the number 3 with a count of
3: it took the entry 3 of the list, 0. 1 mA into n3 at the reference
node and 1 uA: 1.001 mA.

`V(n1) <+ 0; V(n2) <+ 0; V(n1, n2) <+ 0;`

| | before | now, the groups | now, numbered |
| --- | --- | --- | --- |
| (n1, R) | 0 1 R 2 3, count 4 | 0 1 R 3 4 | |
| (n2, R) | 0 1 R R 2, count 3 | 0 1 R R 4 | |
| (n1, n2) | 0 1 R R 2, count 2 | 0 1 R R 4 | 0 1 R R 2, count 3 |

Before: no node was made, and n3 took the entry 2 of the list, 0:
three nets at the reference node, 3.001 mA.

`V(n1, n2) <+ 0; V(n2, n3) <+ 0; V(n3, n1) <+ 0;`

| | before | now, the groups | now, numbered |
| --- | --- | --- | --- |
| (n1, n2) | 0 1 2 2 3, count 4 | 0 1 2 2 4 | |
| (n2, n3) | 0 1 2 2 2, count 3 | 0 1 2 2 2 | |
| (n3, n1) | 0 1 2 2 2, count 2 | 0 1 2 2 2 | 0 1 2 2 2, count 3 |

Before: the three nets had the number 2 with a count of 2 and took the
entry 2 of the list, 0: 3.001 mA, where one node at 0.75 V gives
0.751 mA.

`V(n1, n2) <+ 0; V(n1) <+ 0; V(n2) <+ 0;`: (n1, n2) 0 1 2 2 3, count
4; (n1, R) 0 1 R R 2, count 3; (n2, R) the same with count 2. Before:
n3 at the reference node again, 3.001 mA.

The accident: in `V(n1) <+ 0; V(n1, n2) <+ 0; V(n2, n3) <+ 0;` all
three nets end with the number 2 and a count of 2, take the entry 2 of
the list, which is 0 for a first instance, and are at the reference
node, where the module has them. A second instance of that module
took the node of the first there.

The readers of the mapping were read and are in order: `repr_nodes()`,
`write_node_mapping()`, `init_matrix()`, `init_absdelay_matrix()` and
the KLU binding in `osdisetup.c`, the loads in `osdiload.c`,
`osdiaccept.c` and `osdinoise.c`. They take the node of the circuit
for every node of the module from the mapping and do not count.
`OSDIunsetup()` clears the marks of the pairs and deletes the nodes
that the instance made; the next setup marks and maps anew.

## Acceptance Criteria

For every list of pairs, in every order, with pairs that say nothing
new among them, and whichever of them the instance has on:

- The nets that the ties make one node are one node.
- A net that the ties join to the reference node, directly or through
  other nets, is the reference node.
- The number of nodes that `collapse_nodes()` returns is the number of
  different nodes that are left. Every entry of the mapping is below
  it or the reference node, and no entry of the list of nodes is read
  that was not written for the instance.
- A pair whose two nodes are one node already changes nothing.
- A net that is tied to a connected terminal is the node of that
  terminal, in whatever order the pairs come. Where the nets of a
  group are tied to a terminal and to the reference node, they are the
  reference node.
- A tie that is not made is named in a warning, once for a module and
  a run; a tie that the circuit makes true (the terminal is connected
  to the reference node, or the two terminals to one node) is not.
- A model that was right before has the node numbers, the node names
  and the results it had.

## Resolution

All in `src/osdi/osdisetup.c`.

`collapse_nodes()` makes the groups first and numbers them afterwards.
While the pairs are read, the entry of a node is its group: the
smallest index among the nodes of the group, or `UINT32_MAX` for the
group that the reference node is in. A pair joins two groups into the
one with the smaller index, or into that of the reference node; a pair
whose two nodes are in one group already is passed over. Then every
connected terminal is given its own index again, and the groups are
numbered in the order of their first nodes: the first node of a group
takes the next number, a later one the number of the first. The count
is the number of groups that are not the reference node.

What that gives:

- The order of the pairs has no part in the result.
- For a list that was right before, the numbers are the ones the old
  function made (it kept the order of the first nodes too), and a node
  has the name of the first net of its group, as `repr_nodes()` reads
  it. `tests/osdi/unconn-eight.cmd` holds the name of eight nets that
  are tied to a ninth.
- The inner nets of a group with one terminal are the terminal's
  node: the terminals have the smallest indexes, so the group is the
  terminal's. With several terminals in a group they are the node of
  the first.
- The inner nets of a group with a terminal and the reference node
  are the reference node. Before, they were the terminal's node where
  the pair with the terminal came first, and with the pair of the
  reference node first the count was one short as in 1.

A tie that is not made. A connected terminal is a node of the
circuit, allocated by ngspice, and stays what it is. `tie_not_made()`
looks, behind `write_node_mapping()`, for the first pair of the
instance that is on and whose two nodes are not one node of the
circuit. `OSDIsetup()` counts such instances for the module, over all
its models, and `warn_tie_not_made()` says it once for the module:

```
Warning: n8: module col_open_inst: the tie between a and b is not made.
    A potential of 0 between two nets makes them one node, and ngspice does
    not make a terminal one node with another terminal or with the reference
    node. The two are left unconnected to each other in the instance.
    This is one of 2 instances of the module that have such a tie.
```

The last line is there for more than one instance. The count is of
the instances that have any tie which is not made; the two nets are
those of the first such tie of the instance that is named. That
instance is the first of the deck where the module has one model.
With several models it is the first instance of the model that was
made first: the list of the models and the list of the instances of a
model are both added to at the front.

Once for a module and not for a model, because a model card inside a
subcircuit is a model for every use of the subcircuit (`showmod`
names it `x1:mo`), and that is how the transistors of a process are
written. The first version of this change said it once for a model: a
deck with five uses of such a subcircuit printed five warnings of
four lines, and the eight older tests named under "Ties That Are Not
Made" printed 69 warnings where they print 24 now.

It is said in the setup that
`CKTdoJob()` makes for the analyses of a run, when the circuit has no
job yet, so every run says it again: the other warnings of the loader
are said once for an instance and an analysis and start over with
every setup, and this one does as they do. It is not said in a setup
that an analysis makes for itself: `sens ... ac` takes the setup down
and makes it again at every frequency, and printed it four times for
three frequencies without the test of the job. No state is kept for
it.

Tests, `tests/osdi/`, on the library `collapse_compact.osdi` of
`collapse.va`, 33 modules that are one list of ties each. The first
five hold their currents and the potential of a net that is left with
KLU and with Sparse:

| test | holds | unchanged source | kind 1 fixed alone | kind 2 fixed alone |
| --- | --- | --- | --- | --- |
| `collapse-ref.cmd` | the first six rows of the table and the three controls | FAIL, n1: 1.5 mA off | PASS | FAIL |
| `collapse-twice.cmd` | the four rows of kind 2 | FAIL, n1: 0.5 mA off | FAIL | PASS |
| `collapse-param.cmd` | the rows with `sw`, on and off in one circuit, three instances of one model with `sw` a parameter of the instance, and the same behind `alter` and `altermod` | FAIL | FAIL at the closed ring | FAIL |
| `collapse-reactive.cmd` | 1 uF at a tied net, with the ties of the first row and with the ring: operating point, ac analysis at 1 kHz against the admittance, transient against the same network of resistors and a capacitor | FAIL | FAIL | FAIL |
| `collapse-terminal.cmd` | nets tied to a terminal in four orders; a net tied to a terminal and to the reference node in both orders; a terminal that is tied to the reference node, left out, connected to the reference node and connected elsewhere | FAIL | FAIL | FAIL |
| `collapse-open.cmd` | the warning, once for a module, for the five circuits below, for three instances of one model, of which two have the tie, and for three uses of a subcircuit that has its model card inside; none for a branch of 0 V with a current, for a module without such a tie and for two terminals that the circuit has at one node; once in a `sens ... ac` of three frequencies | FAIL, no warning | FAIL | FAIL |

"Kind 1 fixed alone" and "kind 2 fixed alone" were two builds of the
old function with one branch added each, to see which test holds
which: a node at the reference node taken for the reference node, and
`from == to` passed over. Neither was kept. Two more builds were made
of the fix with one thing taken out each, for the two tests of the
warning, and not kept either. Without the test of the job,
`collapse-open.cmd` fails with four lines for the instance of the
sensitivity analysis. With the tie judged by the numbers of the
instance, before `write_node_mapping()`, it fails with a warning for
the instance whose two terminals the circuit has at one node, and
`collapse-terminal.cmd` with one for the terminal that the circuit
has at the reference node. With the warning said once for a model,
`collapse-open.cmd` fails with three lines for the three uses of the
subcircuit.

The function was also run outside ngspice, with the old one beside
it, in a program that is not part of the tree: every list of up to
five pairs on two to four nodes and of up to four pairs on five
nodes, none to three of them connected terminals, the lists of up to
three pairs with every choice of the pairs that are on. That is
6957187 lists, each against a few lines that know only the groups.
The new function has the nodes and the count of the groups in every
one, and no number at or above the count. Without a connected
terminal the old one is wrong in every list that has a pair of kind 1
or 2 (1480829 lists) and right in every other (258934). With
connected terminals it is right in every list that has neither kind
and no tie between two terminals or a terminal and the reference node
(387730): those are the instances whose nodes were right, and they
have the same numbers now. Where such a tie is in the list, the nets
of the module beside the terminals have other nodes than before in
225548 of the 388681 lists without kind 1 or 2. Those are two
changes, both described below: in a group with a terminal and the
reference node they are the reference node, where they were the node
of the terminal, and in a group with two terminals they are the node
of the first terminal, where they were the node of the terminal whose
pair came first.

valgrind, on every deck of these tests with both solvers
(`collapse-open-sens.cir` with Sparse): no error before and none now.
The entry that was read is inside the list, as said above.

## Ties That Are Not Made

Carried out since, by the later item that this section names: `0105`
has the branch of 0 V, and with it the warning and the numbers under
"now" below are gone.

Not changed by this fix, and the reason for the warning. A module
that ties two terminals, or a terminal to the reference node, has no
equation for the branch: it has told the simulator that the two are
one node. ngspice leaves a connected terminal the node it is, so the
circuit has an open where the module has a wire. To carry such a tie
out the loader needs a branch of 0 V of its own, with a current as
unknown, which is the later item. The common case is the temperature
terminal of a transistor model with its self-heating off
(`V(t) <+ 0`): on an instance line that leaves the terminal out it is
a net of the module and is the reference node, and connected it is a
terminal.

`tests/osdi/collapse-open.cir`: `v1 x 0 1`, 1 kOhm from x to a, 1 kOhm
from b to the reference node, the instance at (a, b) with 1 uS from a
to a net n2 and 1 uS from there to the reference node. KLU and Sparse
alike:

| ties | right | before | now |
| --- | --- | --- | --- |
| `V(a, b) <+ 0;` | a = b = 0.4999 V, 0.5001 mA | a = 0.9995002, b = 0, 0.4998 uA | the same as before |
| `V(n1, a) <+ 0; V(n1, b) <+ 0;` | the same | a = 0.9995002, b = 0, 0.4998 uA | the same as before |
| `V(a) <+ 0;` | a = 0, 1 mA | a = 0.9995002, 0.4998 uA | the same as before |
| `V(n1, a) <+ 0; V(n1) <+ 0;` | a = 0, 1 mA | a = 0.9995002, 0.4998 uA | the same as before |
| `V(n1) <+ 0; V(n1, a) <+ 0;` | a = 0, 1 mA | a = 0.9990010, 0.9990 uA | a = 0.9995002, 0.4998 uA |
| `V(a, b) <+ 0.0 * I(a, b);`, a branch | a = b = 0.4998750 V | right | right |
| `V(a, b) <+ 0;` with a and b at one node of the circuit, 1 kOhm from there to the reference node | 0.4998750 V | right | right, no warning |

No test holds a number of the first five rows: they are not the
module's. In the fifth the number changed: before, the pair with the
terminal behind the one with the reference node was kind 1, n1 became
the node of a, and the last net n2 was read at the reference node.
The fourth and the fifth now have n1 at the reference node, where it
was the node of a; nothing but the ties is connected to n1 there.

What `collapse-terminal.cmd` holds of such groups is right in the
module as well: the current into a net that is tied to a terminal and
to the reference node, where the terminal is in no other statement.
`col_term_ref` and `col_ref_term` took 0.875 mA and 1.375 mA from
their source before, with their net at the 0.625 V of the terminal,
and take the 1.5 mA of the module now.

One module of the older tests has such ties: `tests/osdi/strparam.va`
gives its terminals `lab` and `tg` a potential by a string parameter,
and 0 for a string it does not know (`V(lab) <+ 0.0;`,
`V(tg) <+ 0.0;`). Eight tests run it, `strparam-quoted`, `-list`,
`-instance`, `-number`, `-routes`, `-blanks`, `-comment` and
`save-text-array`, and print the warning now, 24 of them in one run
of the eight. They pass as before: what they hold are the potentials
that are not 0, and no file of theirs forbids the line. The branch of
0 V of the later item will give those terminals their 0 V.

## Also Met, Not Changed

- A net that is declared `ground` stays a node of the module beside
  the reference node it stands for (`n6#g` in `collapse-ref.cir`): an
  unknown of the circuit that nothing is connected to, at 0. The pair
  itself names the reference node. That is the compiler's.
- `setup_again()`, the temperature update, calls `setup_instance`
  again and does not look whether the marks of the pairs have changed
  ("TODO check that there are no changes in node collapse?"). A tie
  under a condition that changes with the temperature would leave the
  nodes of the first setup. No such module was tried.
- With two terminals in one group, the inner nets are the node of the
  first terminal, where they were the node of the terminal whose pair
  came first. Neither is the module's circuit; the warning names the
  tie.
- `sens ... ac` with KLU ended with a segmentation fault, with or
  without a Verilog-A module: fixed since (see `0102`, "Also Met", and
  `tests/regression/pipe/sens-klu.cmd`, which has no module; with the
  two modules of `sens-divider.cir` it was run by hand and has the
  values of Sparse). The part of `collapse-open.cmd` that runs it uses
  Sparse, as before.
- valgrind reports 15 bytes in 4 blocks as definitely lost at the end
  of the run over the decks, before and now. Not looked into.
