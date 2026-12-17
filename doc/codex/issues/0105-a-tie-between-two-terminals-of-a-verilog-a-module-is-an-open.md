# Issue: A Tie between Two Terminals of a Verilog-A Module, or between a Terminal and the Reference Node, Is an Open in the Instance

## Status

Fixed 2026-12-13 on branch `ver_55`. Old, and upstream's by its
source: the loader has never carried such a tie out
(`collapse_nodes()` of `src/osdi/osdisetup.c`, `acfaf023b`,
2022-04-20); no upstream binary was run for this. Found on 2026-12-12
with `0104`, which made it a warning and left it for this item. The
owner decided the way on 2026-12-12 (decision AW): the loader makes
the branch itself. Three things were added in review on 2026-12-13 and
go past the decision as it was worded: where the module has the
current of the tie as a node of its own, the branch is the module's;
the current of the loader's branch is not named as a current of the
module is; and no second branch is made between two nodes that another
instance has tied.

## Summary

`V(a, b) <+ 0;` between two terminals of a module, and `V(a) <+ 0;`
at a terminal, are ties: the module tells the simulator that the two
are one node (`OsdiDescriptor.collapsible`). A terminal that an
instance line connects is a node of the circuit, which ngspice
allocates, and the loader leaves it the node it is. So the tie was not
made: the instance had an open where the module has a wire, unless the
circuit happened to connect the two. Since `0104` a warning named one
such instance for each module; before that nothing was said.

Such a tie is now carried out with a branch of 0 V between the two
nodes of the circuit, as a voltage source of 0 V is one. The branch is
the module's own where the module has its current, and the module then
reads the current that flows; elsewhere it is the loader's, with an
unknown of the loader's for the current. Two nodes that are tied
already get no second branch. The warning of `0104` is gone. One case
is left that the branch does not set right, and it has a warning of
its own: a module that reads the current of a tie and is not given it.

## Impact

Wrong results with exit status 0, in every analysis, for an instance
with such a tie. `tests/osdi/collapse-open.cir`: 1 V behind 1 kOhm at
the terminal a, 1 kOhm from the terminal b to the reference node, the
module with 2 MOhm from a to the reference node. KLU and Sparse alike:

| ties | right, and now | before |
| --- | --- | --- |
| `V(a, b) <+ 0;` | a = b = 0.4998750 V, 0.499875 mA in `n1#tie:a:b#branch` | a = 0.9995002 V, b = 0 |
| `V(n1, a) <+ 0; V(n1, b) <+ 0;` | the same, `n2#tie:a:b#branch` | a = 0.9995002 V, b = 0 |
| `V(a) <+ 0;` | a = 0, 1 mA in `n3#tie:a#branch` | a = 0.9995002 V |
| `V(n1, a) <+ 0; V(n1) <+ 0;` | the same, `n4#tie:a#branch` | a = 0.9995002 V |
| `V(n1) <+ 0; V(n1, a) <+ 0;` | the same, `n5#tie:a#branch` | a = 0.9995002 V |
| `if (tie) V(a, b) <+ 0;` with tie = 1 | as the first row | a = 0.9995002 V, b = 0 |
| the same with tie = 0 | a = 0.9995002 V, b = 0, no such unknown | the same |
| `V(a, b) <+ 0;` with a and b at one node of the circuit | 0.4998750 V, no such unknown | the same |
| `V(a, b) <+ 0.0 * I(a, b);`, a branch of the module | a = b = 0.4998750 V, `n6#flow(a,b)` is the module's | the same |

The common case is a transistor model that ties its temperature
terminal to the reference node while its self-heating is off
(`V(t) <+ 0;`): with the terminal connected, it floated.

`tests/osdi/strparam.va` has such ties (`V(lab) <+ 0.0;`,
`V(tg) <+ 0.0;` for a text it does not know), and a current of the
module for each of the two branches. The seven `strparam-*.cmd` tests
and `save-text-array.cmd` connect nothing else to these terminals and
hold the potentials that are not 0, so they pass as they did. In
`strparam-instance.cir` the three terminals `lab` were at 0 before, as
a node that nothing drives, with the warning of `0104`; now they are
at 0 by the tie, the plot has the module's `ni#flow(lab)`,
`nd#flow(lab)` and `ne#flow(lab)` with 0 A, and nothing is printed.
With 3 V behind 1 kOhm at a tied `tg` (ns1 of
`collapse-branch-name.cir`), that terminal was at 3 V before, with no
`flow(tg)` in the plot, and is at 0 V now, with 3 mA in
`ns1#flow(tg)`.

## Root Cause

`collapse_nodes()` gives every connected terminal its own index again
after the groups are made ("terminals created by the simulator cannot
be collapsed"), because the node of a terminal belongs to the circuit
and other devices hold its number. Nothing stood in for the tie.

## Acceptance Criteria

- The two terminals of such a tie are at one potential, and a terminal
  that is tied to the reference node is at 0 V, in the operating
  point, a DC sweep, a transient, an ac, a noise, a transfer function,
  a sensitivity and a pole-zero analysis, with KLU and with Sparse
  where the analysis runs with both.
- The current of the tie can be read by a name, with its direction,
  and the current of a branch that the loader makes can be saved by
  its name.
- A module that reads the current of its tie reads the current that
  flows. Where it is not given that current, a warning names the
  instance.
- Ties alone make no loop of branches of 0 V: two nodes of the circuit
  that are tied have one branch between them, however many terminals,
  ties and instances tie them.
- An instance without such a tie has the unknowns, the names, the
  vectors and the results it had: one whose ties are among its own
  nets, one whose tie is off, one whose terminals the circuit has at
  one node or at the reference node.
- A parameter that switches the tie makes and takes away the branch
  behind `alter` and `reset`.
- Nothing is allocated that is not freed, and the unknown is deleted
  with the setup.
- Nothing is printed about a tie that is carried out.

## Resolution

All in `src/osdi`: `osdisetup.c`, `osdiload.c`, `osdiacld.c`,
`osdipzld.c`, `osdidefs.h`. `osdi.h` is not changed.

**Which branches.** `collapse_nodes()` hands out the group of every
connected terminal as it stands before the terminals get their own
indexes back; there is no second rule for the groups. `make_ties()`
runs behind it, in front of the making of the nodes. What is tied is
kept for the nodes of the circuit and not for the terminals of one
instance: a branch between two nodes makes them one part
(`tied_node()`), and no branch is made between two nodes of one part.
The parts are those of the whole circuit: the list starts from the
branches of every instance that is set up, of every module
(`tied_nodes()`), and is made once in a call of `OSDIsetup()`, with
the first instance that has such a group. So k different nodes of the
circuit that ties join get k - 1 branches, whether the ties are those
of one group, of two groups that the circuit joins
(`V(a, b) <+ 0; V(c, d) <+ 0;` with a and c at one node and b and d at
another), of a group with the reference node around another
(`V(a) <+ 0; V(b, c) <+ 0; V(d) <+ 0;` with a, c and d at one node),
or of several instances: transistors with their temperature terminals
at one node of the circuit have one branch among them, in the
instance that the setup comes to first, with the current of all of
them. A group whose terminals are one node gets none, and an instance
without such a group is not touched: `make_ties()` returns before it
allocates or looks at the circuit.

**The module's branch.** A module that reads the current of a branch,
or whose branch is a tie under one value of a parameter only, has that
current as a node (`flow(a,b)`, `flow(b,a)`, `flow(a)`, `flow(br)`) and
has the equation of the branch, with the tie as without it. With the
tie it says of that node, too, that it is the reference node, and the
loader followed that: the module read 0 for a current that flowed.
Now `tie_of_flow()` looks for the tie that such a node belongs to. The
descriptor does not say it. The two ends of the branch are the nodes
that have the current in their rows of the Jacobian and are in the row
of the current; they have to be one or two connected terminals with a
pair that is on between exactly them. Where these are two nodes of the
circuit that are not tied yet, the node is left an unknown, numbered
behind the nodes that `collapse_nodes()` counted, and the module's own
equation is the branch of 0 V. The loader adds nothing to the matrix
for it; the branch is in the list of the instance so that no second
one is made. The unknown has the module's name, with the tie on and
off. These branches are made first, in the order of their first
terminals.

**The loader's branch.** The terminals of one group that are not tied
by then are tied to its head: the reference node if the group has it,
else the first terminal of the group that the circuit has at the
reference node, else its first terminal. `CKTmkCur()` makes the
unknown, in front of the inner nodes of the instance, whose names do
not move. `OsdiExtraInstData` keeps the list (`OsdiTie`: the two
nodes, the unknown, four pointers). `init_tie_matrix()` makes the
entries (pos, br), (neg, br), (br, pos), (br, neg), none in the row or
column of the reference node; `osdi_load_ties()` loads 1, -1, 1, -1
and nothing on the right-hand side. `OSDIunsetup()` deletes the
unknown with `CKTdltNNum()`, `free_setup_data()` frees the list, also
on the way of `OSDIdelete()`. With KLU the pointers are bound in
`OSDIbindCSC()` and switched between the real and the complex matrix
in `OSDIupdateCSC()`, as the entries of an absdelay are.

**The name.** `inst#tie:a:b#branch` between the terminals a and b, in
the order of the terminals, and `inst#tie:a#branch` from a to the
reference node; the current is counted from a to b through the
instance. It was to be `flow(a,b)`, what the compiler calls the
current of such a branch, and is not, for two reasons. The `save`
command and a `.save` line cut a word with parentheses down to what
stands between them (`copynode()` of `src/frontend/breakp2.c`, old,
and true of every current of a module): `save n3#flow(a)` saved the
node a, or nothing. And where the module has a node of that name the
branch is the module's now, so the loader has no name to keep in step
with. A name that ends in `#branch` is a current to the frontend: the
plot has it as one, `i(n1#tie:a:b)` reads it, `save` takes it in both
forms and `save nointernals` keeps it, as it does for a voltage
source. No node of a module has a colon in its name, and `tie:` in
front keeps a terminal that is called `drain` or `internal` away from
the endings that the frontend leaves out of a plot by default.

**The warning.** The warning of `0104` and its counting are gone. One
case is left in which the result is wrong with the tie made: a module
that reads the current of a tie and has 0 for it, because the branch
that makes the tie is not its own. That is so where `tie_of_flow()`
does not find the tie (one end of the branch is an inner net, as in
`V(n1, a) <+ 0; V(n1, b) <+ 0; I(c) <+ -I(n1, b);`, or a third node
is in the equation of the branch) and where another instance has tied
the two nodes first. `reads_zero()` finds it: the node of the current
is the reference node, two ends of its branch are in one group, that
group is two nodes of the circuit, and the current is in the row of a
node outside that group. The two ends themselves need not be two nodes
of the circuit: the half of a tie between an inner net and the terminal
whose node the net is counts, and so does the half between an inner net
and the reference node (`col_sense_n1a`, `col_sense_an1` and
`col_sense_n1ref` of the test library). A module that has the current only because its
branch is not a tie under another value of a parameter is not named.
Once for a module in the setup of a run, as the warning of `0104` was:

```
Warning: n23: module col_sense_n1: the current flow(n1,b) of a tie is 0 for the module.
    The tie joins two nodes of the circuit, and the branch of 0 V that makes it
    is the simulator's or that of another instance: the current flows there,
    and what the module makes of it is made of 0.
    This is one of 2 instances of the module that read such a current.
```

**The analyses,** for the loader's branch. The module's branch is in
the module's own load in each of them, as it is with the tie off.

| analysis | where the branch is loaded | held by |
| --- | --- | --- |
| op, DC sweep, transient | `OSDIload()`, behind `load()` of each instance, in the walk that loads the matrix; not in the evaluations that are divided among threads, so no thread but the caller writes it | `collapse-open.cmd`, `collapse-branch-alter.cmd`, `collapse-branch-analyses.cmd`, KLU and Sparse |
| ac | `OSDIacLoad()`, the real part | `collapse-branch-analyses.cmd`, KLU and Sparse |
| noise | the matrix of the ac analysis, `OSDIacLoad()` | the same, output noise against the same network of plain elements |
| transfer function | no load of its own: the matrix of its operating point | the same, gain and output resistance |
| sens, DC | the operating point; then `OSDIsetup()` gives the instance the matrix of the change of one parameter (`instance_new_matrix()`), and the entries of the branch go there with those of the module, where the two loads cancel | the same, with the sensitivity to the multiplier of the instance, KLU and Sparse |
| sens, ac | takes the setup down and makes it again at every frequency: the unknown is deleted and made each time; then as ac and as sens, DC | the same, and `collapse-open.cmd` with Sparse |
| pole-zero | `OSDIpzSetup()` gives the instance the matrix of the analysis, `OSDIpzLoad()` loads the branch | `collapse-branch-analyses.cmd`, Sparse (the analysis refuses KLU) |

Each row was seen to fail with its part taken out, in builds that were
not kept: without the load in `OSDIacLoad()` the ac analysis has no
values; without the one in `OSDIpzLoad()` the pole-zero analysis has
no plot; without the entries in `instance_new_matrix()` the pole is at
-1000 rad/s and the sensitivity to the multiplier is wrong with
Sparse, whose factored matrix the loads then write into; without the
binding under KLU the run ends with a signal; without the switch to
the complex matrix the ac analysis with KLU has no values; without the
`CKTdltNNum()` the next setup ends ngspice ("fatal error"). And of
`make_ties()`: without the module's branches `collapse-branch-name.cmd`
fails at the first current of a module; without the look at the other
instances, and without the joining of the two nodes of a branch, the
matrix of its circuit is singular; with the warning for every current
that is left at the reference node it names an instance whose module
does not read the current.

**A loop of sources.** The branch is a voltage source. A deck that has
a voltage source, or an inductor at DC, between the two terminals of
such a tie, or from a terminal that is tied to the reference node to
the reference node, has a loop of two voltage sources. It ran while
the tie was open. ngspice answers it as it answers two plain sources
side by side, and nothing was done about it:

```
Warning: singular matrix:  check node n1#tie:a:b#branch
```

or the same with the current of the source (`vs#branch`). With KLU
the operating point ends there ("The operating point could not be
simulated successfully"). With Sparse the last resort of the operating
point, the transient, gets through in `collapse-branch-loop.cir`: the
potentials are those of the circuit and the two currents of the loop
are about half an ampere each way, with the right sum. Two plain
sources of 0 V in the same network have the same from both solvers.
The deck needs the source taken out, or a resistor in series with it.
Ties alone do not make such a loop any more, see "Which branches".

Tests, `tests/osdi/`, on `collapse_compact.osdi`, which was built
again for eight modules more (README):

| test | holds | loader of `6bff086ab` |
| --- | --- | --- |
| `collapse-open.cmd` | the table above with both solvers, each instance alone; three instances of one model, three uses of a subcircuit with its model card inside; which instances have the unknown; nothing printed about a tie; `sens ... ac` at three frequencies | FAIL, n1: a = 0.9995 V |
| `collapse-terminal.cmd` | as before, and the terminal of a group with the reference node at 0 V with the current of its resistor | FAIL, n5: b = 0.25 V |
| `collapse-branch-alter.cmd` | the tie switched by a parameter: deck, `alter` on, DC sweep, `alter` off, the other instance, `reset` | FAIL |
| `collapse-branch-analyses.cmd` | the analyses of the table above | FAIL |
| `collapse-branch-name.cmd` | which branch is the module's and which the loader's, the names and directions, the count of the branches in one instance and among several, the head at the reference node, the module reading the current of its tie, the warning where it cannot, the loader's current saved by name | FAIL, ns1: tg = 3 V |
| `collapse-branch-loop.cmd` | the loop of sources: the warning, values that are the circuit's if there are any, the next circuit solved | FAIL |

## Not Covered

- A module that reads the current of a tie is given it only where the
  branch runs between two terminals, or a terminal and the reference
  node, and nothing else is in its equation. With a tie over an inner
  net, or a third node in the equation of the branch, the tie is made
  by the loader's branch, the module has 0 for the current, and the
  warning says so. The result of such an instance is wrong in what it
  makes of that current, and right in the tie.
- Of several instances that tie the same two nodes one has the branch.
  If the others read the current of their tie they read 0, with the
  warning. The module's circuit does not say how the current divides
  among ties side by side either.
- The warning looks for the current in the row of a node outside the
  tied group. A module that uses the current of its tie only in the
  equations of the tied nodes themselves is not named.
- The warning goes by the rows the library lists for the module, and
  those are the same for every instance. A module that reads the
  current only in the part that runs while the branch is no tie, as in
  `if (p) V(b) <+ 0; else begin V(b) <+ r*I(b) + e; I(c) <+ 3*I(b); end`,
  is named too where the current is not made an unknown: with a second
  branch of 0 V between the same two nodes in the instance, and with a
  second instance across the same two nodes (both measured at an
  operating point, 2026-12-17). The instance makes nothing of the
  current and its values are right, so the warning is not needed
  there. Telling the two apart needs word from the compiler on what an
  instance reads. A look at the values the instance loads would not
  do: it would miss a module that squares the current.
- In a group of three terminals or more the loader's branches run from
  the head: `tie:a:b` and `tie:a:c` for `V(a, b) <+ 0; V(b, c) <+ 0;`.
  Their sum at the head is right; none of them is the current of the
  module's branch from b to c.
- `save` and `.save` do not take the name of a current of a module,
  `n1#flow(a,b)`, see "The name"; the cause is in the frontend and is
  not changed here. `save all` has it, and `print "n1#flow(a,b)"`
  reads it. `display` shows it as a voltage. Neither is so for the
  loader's `tie:a:b#branch`.
- `setup_again()`, the temperature update, does not make or take away
  a branch where a tie changes with the temperature (see `0104`, "Also
  Met").
- A node of a module with a colon in its name, which an escaped name
  could have, is not looked for.
- `collapse-branch-loop.expect` holds the lines of an operating point
  that failed, which the round with KLU prints. Whether a solver gets
  through a loop of sources rests on its rounding.
- The walk of `OSDIload()` for a build without OpenMP has the same
  call; no such build was made.
