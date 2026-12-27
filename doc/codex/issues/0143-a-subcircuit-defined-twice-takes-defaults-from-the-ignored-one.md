# Issue: A Subcircuit Defined Twice Takes Its Defaults From the Ignored Definition

## Status

Resolved on 2026-12-27 on branch `ver_55`, on top of commit
`24bb3c5bd`. `add_subckt()` in `src/frontend/inpcom.c` enters a later
definition at the end of the list of the scope, behind every first
definition, so that a search for the name finds the definition that is
built. Tests: `tests/regression/pipe/subckt-twice.cmd` (24 decks, each
without a compatibility mode, with `set ngbehavior=hsa`, and with that
and KLU), `tests/regression/features/subckt-twice-warning.cli`,
`subckt-twice-warning-hsa.cli` and `subckt-twice-probe.cli` (the
warnings on the standard error, counted, and the pins that `.probe`
names) and `tests/regression/case/subckt-twice-case.cir` and
`subckt-twice-m-case.cir` (two spellings of the name under
`casemode=preserve`).

Recorded on 2026-12-27 on the same branch; the build that was measured
then, "before" below, is that of commit `bdb5d3acc`.

Met in the work on issue 0142, whose record names it under "Left as it
was".

## Summary

A deck that defines a subcircuit twice gets the warning "redefinition
of .subckt unit, ignored", and the body that is built is the one of
the first definition. The default values of its parameters, though,
are taken from the last definition, the one the warning calls ignored.
There is no further message.

    * a subcircuit defined twice, the defaults differ
    .subckt unit a b r=1k
    R1 a b {r}
    .ends
    .subckt unit a b r=2k
    R1 a b {r}
    .ends
    V1 n 0 1
    X9 n 0 unit
    .op
    .end

1 V over the 1 kOhm of the definition that counts: `i(v1)` has to be
-1 mA. It is -0.5 mA.

Where a parameter `m` comes to such a subcircuit the deck is not read.

Measured in batch mode, each deck with no compatibility mode and with
`set ngbehavior=hsa` in the init file; the two modes agree in every
row. Each row changes the deck above in the way it names:

| deck | right | has |
|---|---|---|
| the deck above | -1 mA | -0.5 mA |
| a third definition with `r=4k` behind the two | -1 mA | -0.25 mA |
| the two definitions inside a `.subckt cell`, which calls `unit` | -1 mA | -0.5 mA |
| the second definition with one parameter more (`r=1k k=2`) | -1 mA | not read: "Mismatch: 1 formal but 2 actual params." |
| the same definition twice, `X9 n 0 unit m=2` | -2 mA | not read: "Mismatch: 1 formal but 2 actual params." |
| the same definition twice, `X9 n 0 cell m=2` and `cell` holds `X1 a b unit` | -2 mA | not read: "Undefined parameter [m]" |
| no parameter, the bodies differ (`R1 a b 1k`, then `R1 a b 2k`) | -1 mA | -1 mA |
| the same definition twice, `X9 n 0 unit r=500` | -2 mA | -2 mA |
| the same definition twice, `X9 n 0 cell` and `cell` holds `X1 a b unit` | -1 mA | -1 mA |

The sixth row was read before commit `bdb5d3acc` where the `.subckt`
lines stand above the call, with one copy of `unit` and -1 mA, which
was wrong as well; issue 0142 has that.

## Impact

A wrong result behind a warning that says the opposite, where the two
definitions differ in a default. Where they are the same, which is
what a file that is included twice gives, the deck is read rightly
until an `m` comes to the subcircuit, from its own call or, since
issue 0142, from a call of a block above it; then it is refused with
words that do not name the cause.

## Root Cause

Shown by the change: with the list in another order and nothing else
changed, every row of the table has the value that is right.

`add_subckt()` in `src/frontend/inpcom.c` keeps the subcircuits of
each scope in a list. For a name that is in the list already it
prints the warning and puts `_` in the place of the first letter of
the name on the later `.subckt` line. That is what makes the first
definition the one that is built: numparam keeps the first entry of a
name anyway, but the expansion (`doit()` in `src/frontend/subckt.c`)
puts every definition at the head of its own list and takes the first
it finds there, the last of the deck, and after the rename it no
longer finds that one under the name. `add_subckt()` then entered the
later definition into the list of the scope all the same, under the
name it had, and at the head. `find_subckt_1()` returns the first
entry of the list with the name that is asked for, which was the
latest definition.

`find_subckt()` is asked in three places, all in
`inp_fix_inst_calls_for_numparam()` and
`inp_fix_subckt_multiplier()`: for the `.subckt` line that is given
the parameter `m`, twice, and for the parameters with which each call
is written anew. So the defaults of a call came from the renamed
definition, and an `m` was given to that one and to the lines behind
it, while the definition that is built knew nothing of it.

A fourth reader of the list is `get_terminal_name()` in
`src/frontend/inpc_probe.c`, which goes through the list of the scope
of a call by itself and takes the first entry with the name: `.probe
i(x9)` named the currents into such a subcircuit by the pins of the
definition that is ignored.

## Acceptance Criteria

- Each row of the table has the value of the column "right", with and
  without the compatibility mode, and a test holds it.
- The warning stays, once for each later definition.
- A deck in which no subcircuit is defined twice is read as before.
- `make check` passes as before.

## Resolution

`add_subckt()` enters a later definition at the end of the list of
its scope, not at the head. The entry keeps the name, and the card is
renamed as before. A search for the name goes through the list from
the head and ends at the first definition, in `find_subckt_1()` and
in `get_terminal_name()` alike, so the defaults of a call, the
parameter `m` and the pins of `.probe` are those of the definition
that is built. The first definitions stand in the list as they do in
a deck that has every subcircuit once, so no search goes past the
entry of a later definition on its way to one of them. Nothing else
is changed: the warning, the rename, and the three functions that go
through the whole list, `inp_rem_levels()`, `rem_unused_xxx()` and
`inp_free_models()`, which reach the scope of a definition, with its
own subcircuits and models, through its entry.

Three other ways were built for a comparison and not taken. Each of
them gives every row of the table of the Summary, and of the test as
it was when it was built, the value that is right.

- Not to enter the later definition at all. The scope that
  `inp_add_levels()` makes for its lines is then reached from nowhere:
  valgrind has 137 bytes in six records lost for a deck with two such
  definitions, one of which holds a subcircuit and models of its own,
  where the way that was taken and the build before have none, and
  the models of such a scope are neither marked nor freed.
- To enter it under the name that its card has after the rename. A
  call that names the renamed definition is then given its defaults
  and an `m`, where it was and is refused as soon as that definition
  has a parameter. And the name is one that a deck may use itself: a
  subcircuit `_nit` of the deck below two definitions of `unit` gets
  the warning "redefinition of .subckt _nit, ignored", and one above
  them is called with the default of the second `unit`.
- To enter it right behind the entry of the first definition of its
  name. The results are the same: 99 decks with and without a second
  definition, each in both modes, print the same with it as with the
  way that was taken, byte for byte but for the lines that hold the
  time of the run. But the entries of the later definitions then
  stand between those of the first ones, and a search goes past two
  entries for each name on its way where it went past one. A deck
  that includes a file twice and calls its subcircuits often is then
  read slower than before; "Time" below has the numbers.

A deck in which no subcircuit is defined twice does not come to the
changed lines. The 248 decks without a second definition of ten test
directories (`tests/general` and, in `tests/regression`,
`subckt-processing`, `lib-processing`, `parser`, `model`, `func`,
`opserver`, `temper`, `pipe` and `misc`), each read without a mode and
with `hsa`, leave the reader as the same text with both builds, byte
for byte in what `listing e` and the run print, the number in the
prompt aside; of the 23 new decks with a second definition the 19
that have to differ do, and the three that were read rightly and the
one with a name that begins with an underscore do not.

### Measured

"Before" is the build of `bdb5d3acc` (sha256 `7d789fdd...`), "with the
cure" the build of the changed source. One deck per run, batch mode,
`set num_threads=1`; the current of the source of 1 V. Without a
compatibility mode and with `set ngbehavior=hsa` the two builds have
the same in every row but the one that says otherwise. Each deck of
the test was run a third time, with `hsa` and KLU, with the number of
`hsa`.

| deck | right | before | with the cure |
|---|---|---|---|
| the deck of the Summary | -1 mA | -0.5 mA | -1 mA |
| a third definition with `r=4k` behind the two | -1 mA | -0.25 mA | -1 mA |
| the two definitions inside a `.subckt cell`, which calls `unit` | -1 mA | -0.5 mA | -1 mA |
| the second definition with one parameter more (`r=1k k=2`) | -1 mA | not read | -1 mA |
| the same definition twice, `X9 n 0 unit m=2` | -2 mA | not read | -2 mA |
| the same definition twice, `X9 n 0 cell m=2` and `cell` holds `X1 a b unit` | -2 mA | not read | -2 mA |
| no parameter, the bodies differ (`R1 a b 1k`, then `R1 a b 2k`) | -1 mA | -1 mA | -1 mA |
| the same definition twice, `X9 n 0 unit r=500` | -2 mA | -2 mA | -2 mA |
| the same definition twice, `X9 n 0 cell` and `cell` holds `X1 a b unit` | -1 mA | -1 mA | -1 mA |
| three definitions inside `cell`, 1k, 2k and 4k | -1 mA | -0.25 mA | -1 mA |
| `unit` at the top level, and inside `cell` two more with 2k and 4k; `X9 n 0 cell`, `X8 n 0 unit` | -1.5 mA | -1.25 mA | -1.5 mA |
| `unit` at the top level and one inside `cell`, 2k: two scopes, no redefinition, no warning | -1.5 mA | -1.5 mA | -1.5 mA |
| two sections of a library define `unit`, 1k in the one that is read first | -1 mA | -0.5 mA | -1 mA |
| the second definition has other nodes, one more, and 2k | -1 mA | -0.5 mA | -1 mA |
| `.SUBCKT UNIT` with 1k, then `.subckt unit` with 2k, called as `Unit` | -1 mA | -0.5 mA | -1 mA |
| the same definition twice with `R1 a b {r} m=3`, `X9 n 0 unit m=2` | -6 mA with `hsa` | not read | -2 mA, -6 mA with `hsa` |
| the two definitions inside `cell`, `X9 n 0 cell m=2` | -2 mA | not read | -2 mA |
| `unit` calls `leaf`, its second definition twice; `X9 n 0 unit m=2` | -2 mA | not read | -2 mA |
| a file with `unit` included twice, `X9 n 0 unit m=2` | -2 mA | not read | -2 mA |
| the same, `unit` below `cell`, `X9 n 0 cell m=2` | -2 mA | not read | -2 mA |
| a section of a library read twice, `X9 n 0 unit m=2` | -2 mA | not read | -2 mA |
| the same definition twice in a deck with `.if`, `X9 n 0 unit m=2` | -2 mA | not read | -2 mA |
| `.SUBCKT Unit` with 1k, then `.subckt UNIT` with 2k, called as `UNIT` and as `unit`, `casemode=preserve` | -1 mA each | -0.5 mA each | -1 mA each |
| the same definition in those two spellings, `X9 N1 0 UNIT M=2` and a block above it called with `M=2`, `casemode=preserve` | -2 mA each | not read | -2 mA each |
| `_u` with `r=1k` and `R1 a b {r}`, then with `r=2k` and `R1 a b {2*r}`, `X9 n 0 _u`: left as it was, see below | -1 mA | -0.25 mA | -0.25 mA |

"Not read" is "Mismatch: 1 formal but 2 actual params.", with
"Undefined parameter [m]" before it where the `m` comes from a block
above; for the deck in which `unit` calls `leaf` it is "Mismatch: 0
formal but 2 actual params." without a compatibility mode and
"Mismatch: 0 formal but 1 actual params." with `hsa`. Without a
compatibility mode the `m=2` of
the call takes the place of the `m=3` on the line inside, as for a
subcircuit that is defined once (issue 0142).

The warning comes once for each later definition, with both builds: a
deck with three definitions of `unit` and two of `cell` has three,
two that name `unit` and one that names `cell`. With the cure the
standard error of that run has nothing else.

`.probe i(x9)` on a call of a subcircuit with the pins `a`, `b` and
`c` that is defined once more with `p`, `q` and `s` makes the vectors
`x9:a#branch`, `x9:b#branch` and `x9:c#branch`. Before, they were
named `x9:p#branch`, `x9:q#branch` and `x9:s#branch`.

`reset`, `savedeck` with `loaddeck`, and `alterparam unit r=500` with
`reset` build the same circuit again from such a deck, with the
parameter of the first definition.

valgrind (memcheck, with a full leak check) on a deck in which
definitions that are ignored hold a subcircuit and models of their
own, at the top level and inside another subcircuit: no error and no
lost block with the cure, with and without an `m` on the calls.

### Time

A file of 900 subcircuits with a parameter each (`.subckt s0001 a b
r=1k`, `R1 a b {r}`, `.ends`), included once or twice, and 36000
calls of them, read and solved once in batch mode under `hsa` with
one thread; seconds of the whole run as its run log has them, five
runs with each build in turn, on a machine that other work kept busy
(a load of 14 to 22).

| deck | before | with the cure |
|---|---|---|
| the file twice, 900 warnings, the calls spread over the 900 | 0.354 0.351 0.352 0.349 0.351 | 0.356 0.359 0.356 0.356 0.356 |
| the file twice, the calls name the first ten of the file | 0.258 0.262 0.257 0.255 0.258 | 0.258 0.261 0.262 0.259 0.256 |
| the file once, the calls spread over the 900 | 0.345 0.346 0.343 0.348 0.345 | 0.348 0.346 0.348 0.352 0.348 |
| the file once, the calls name the first ten | 0.250 0.252 0.249 0.250 0.247 | 0.262 0.254 0.251 0.250 0.251 |
| the file once, the calls spread, each with `m=2` | 0.461 0.470 0.464 0.464 0.461 | 0.471 0.459 0.466 0.470 0.473 |
| the file twice, the calls spread, each with `m=2` | not read | 0.460 0.466 0.465 0.463 0.463 |

The cure costs nothing that these runs show. The first row has
0.005 s more with it, and the third, whose deck does not come to the
changed lines, 0.003 s. A first definition is entered as before. A
later one is entered with one walk from the entry of the first
definition to the end of the list, where the search that
`add_subckt()` made already for the warning came from the head to
that entry; no name is compared on that walk.

`find_subckt()` is asked for every call of a subcircuit that has
parameters, and once more for a call that has an `m`, and it goes
through the list of the scope from the head, so where the entries
stand is what a deck with many calls pays for. With the entry of a
later definition right behind that of the first, the way that was
not taken, the first row took 0.438 0.409 0.429 0.421 0.418 s against
0.397 0.392 0.411 0.384 0.370 s of the build before in turn, and the
second row, whose calls name the subcircuits that stand last in the
list, 0.364 0.365 0.367 0.376 0.391 s against 0.261 0.259 0.258 0.259
0.308 s; the third and the fourth row, with the file once, were as
before (0.380 0.402 0.385 0.397 0.378 s against 0.365 0.382 0.381
0.383 0.377 s, and 0.281 0.283 0.277 0.275 0.301 s against 0.286
0.288 0.284 0.274 0.290 s).

### Left as it was

- A subcircuit whose name begins with an underscore and that is
  defined twice. The rename puts `_` where one is, so the two cards
  keep one name, and of two such definitions the expansion builds the
  last, whatever the warning says. Its entry therefore stays at the
  head of the list, as before: `_u` with `r=1k` and `R1 a b {r}`,
  then with `r=3k` and `R1 a b {5*r}`, is built as the second one,
  15 kOhm, before and now, and with bodies of 1 kOhm and 5 kOhm and no
  parameter as 5 kOhm. The same definition twice is read rightly, and
  refused when an `m` comes to it ("Mismatch: 1 formal but 2 actual
  params."), because numparam takes the parameters of the first card.
  With the entry at the end of the list, as for every other name,
  that deck was read and built once where 2 mA are right, with no
  message, and the first of the decks above had the default of the
  one definition and the body of the other. A row of
  `subckt-twice.cmd` holds it: `_u` with `r=1k` and `R1 a b {r}`,
  then with `r=2k` and `R1 a b {2*r}`, is 4 kOhm and 0.25 mA in the
  three arms, and 0.5 mA where the entry goes the way of the others.
  The cure of it is a rename that changes such a name too; it changes
  which of two different definitions is built, so it is another
  matter than this one.
- The name that the rename makes can be the name of a subcircuit of
  the deck. A deck with a `.subckt _nit` of its own and two
  definitions of `unit` has two cards with that name; a call of
  `_nit` gets the body of the later of the two cards and the default
  of the deck's own, as before. An `m` on such a call is lost, as
  before: `.subckt _nit a b r=4k` with `R1 a b {r}` above two equal
  definitions of `unit`, `X9 n 0 unit` and `X8 n2 0 _nit m=2` on a
  source of its own, draws 0.25 mA from that source with both builds
  in both modes, one copy where two are right, and there is no
  message. With `m=2` on the call of `unit` as well that deck was
  refused and is read now, with 2 mA for `unit` and the same 0.25 mA
  for `_nit`.
- Two definitions of one name in the two branches of an `.if`. Both
  are entered, with the warning, and the first one is built whatever
  the condition says; the default of a call now follows it. With
  `.param sel=0`, `.if (sel == 1)`, `.subckt unit a b r=1k`, `.else`,
  `.subckt unit a b r=2k`, `.endif` and `R1 a b {r}` in both, the
  call draws 1 mA now. It drew 0.5 mA before, which is what the
  author of such a deck means, but by the defect and not by the
  condition: with `sel=1` it drew 0.5 mA as well, and with the bodies
  `{r}` and `{3*r}` 0.5 mA, which is neither branch. Without a
  parameter (1 kOhm, 2 kOhm) both builds have 1 mA, and a `.subckt
  unit` in a branch that is not taken, with no `.else`, is called by
  both builds all the same. That an `.if` does not choose between two
  definitions of a subcircuit is another matter than this one.
- A call that names the renamed definition (`X9 n 0 _nit`) is built
  as that definition when it has no parameter and refused when it has
  one ("Mismatch: 1 formal but 0 actual params."), as before.
- `get_terminal_name()` takes the last entry of the list when the
  scope of a call has subcircuits and none with the name that is
  called. `.probe` looks at the calls of the top level only, so that
  is a call of a subcircuit which the deck has not, and such a deck
  is refused ("Error: unknown subckt: ..."), with the same words
  before and now. In a deck with a later definition that last entry
  is now the one of the latest of them, where it was the first
  subcircuit of the deck.
- Upstream ngspice was not run for this cure; there is no upstream
  binary on the machine it was made on.
