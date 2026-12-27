# Issue: `m` on a Subcircuit Call Is Lost One Level Down

## Status

Resolved on 2026-12-27 on branch `ver_55`, on top of commit
`bd354ccf1`. `inp_fix_subckt_multiplier()` in `src/frontend/inpcom.c`
gives the subcircuit of an inner call the parameter `m` at once, and so
on down the calls, it keeps to the body of the subcircuit it is given,
where a subcircuit defined inside it is passed over, and it gives no
dot card an `m`. Tests: `tests/regression/pipe/mult-levels.cmd` (33
decks, each without a compatibility mode, with `set ngbehavior=hsa`,
and with that and KLU) and
`tests/regression/case/subckt-mult-levels-case.cir` (upper case under
`casemode=preserve`).

Recorded on 2026-12-27 on the same branch; the build that was measured
then, "before" below, is that of commit `af315a946`.

From a report written for upstream ngspice, which has the first deck
below and the next three rows of the table, run on upstream 45.2 with
the same results. Upstream was not run again for this record.

## Summary

A subcircuit that is called with `m=2` and holds a call of another
subcircuit without an `m` of its own is built with one copy of the
inner subcircuit, not two, when its `.subckt` line stands above the
call. There is no message.

    * m lost one level down
    .subckt unit a b r=1k
    R1 a b {r}
    .ends
    .subckt cell a b
    X1 a b unit
    .ends
    V1 n 0 1
    X9 n 0 cell m=2
    .op
    .end

1 V over 1 kOhm, twice: `i(v1)` has to be -2 mA. It is -1 mA.

Measured in batch mode, each deck with no compatibility mode and with
`set ngbehavior=hsa` in the init file. Each row changes the deck above
in the one way it names; the two modes agree but where the row says
otherwise:

| deck | right | has |
|---|---|---|
| the deck above | -2 mA | -1 mA |
| `V1` and `X9` above `.subckt cell` | -2 mA | -2 mA |
| `X1 a b unit m=1` | -2 mA | -2 mA |
| `unit` without a parameter (`.subckt unit a b`, `R1 a b 1k`) | -2 mA | not read: "Mismatch: 0 formal but 1 actual params." |
| `.subckt unit` below `.subckt cell` | -2 mA | -1 mA |
| `X9 n 0 cell m={mm}` with `.param mm=2` | -2 mA | -1 mA |
| a second call `X8 n 0 cell`, without `m` | -3 mA | -2 mA |
| a call `X7 n 0 unit` at the top level besides | -3 mA | -2 mA |
| three levels: `cell` holds `X2 a b mid m=3`, `mid` holds `X1 a b unit` | -6 mA with `hsa` | -1 mA |
| `X1 a b unit m=3` | -6 mA | -6 mA with `hsa`, -2 mA without |
| no inner subcircuit, `R1 a b 1k m=3` in `cell` | -6 mA | -6 mA with `hsa`, -2 mA without |

The last two rows are another matter, and an older one: without the
compatibility mode `hs` the `m` of the call takes the place of an `m`
that a line inside the subcircuit already has, where `hs` multiplies
the two. That is why the row with three levels names its right value
with `hsa` only. The two rows stand here so that a cure of this issue
does not change them unnoticed.

## Impact

A wrong result without a message. Process design kits model resistors
and capacitors as subcircuits, often without a parameter `m`; a block
that holds one and is called with `m=2` is simulated with half the
devices that its netlist asks for. The way round is `m=1` on the inner
call.

## Root Cause

Shown by the change: with the three changes of the Resolution every
row is right, and the test fails as soon as one of them is taken out.

`inp_fix_inst_calls_for_numparam()` in `src/frontend/inpcom.c` goes
through the deck once, in the order of its lines, and looks at each
subcircuit call. For a call with an `m` whose subcircuit has no
parameter `m`, `inp_fix_subckt_multiplier()` gives the `.subckt` line
`m=1` and adds `m={m}` to the lines inside it, a call of another
subcircuit among them. That inner call has an `m` from then on, and the
subcircuit which it calls needs the parameter as well. Nothing gave it
one: the function did not look at the call, and the loop looks at it
only if it has still to come to it, that is, if the inner call stands
below the call that gave it the `m`. With the `.subckt` lines above the
circuit the loop is past it. The second loop of the function writes
each call anew with the parameters of its subcircuit, and `m` is not
among those of the inner one: the `m={m}` of the inner call is dropped
there without a word, or, where the inner subcircuit has no parameter
at all, stays on the call and numparam refuses the deck ("Mismatch: 0
formal but 1 actual params.").

A second fault of the same function was in the way of the cure. It
took the first `.ends` behind the `.subckt` line for the end of the
body, and every line up to there for a line of the body. With a
subcircuit defined inside the one it was given, the inner `.subckt`
line got `m={m}` like a device (`.subckt unit a b params: r=1k
m={m}`), the lines of the inner subcircuit got it, and the lines of
the outer one behind the inner `.ends` got nothing. Two shapes of such
a deck were right all the same, because the `m` of the inner
subcircuit then had the outer one as its default; the others were not
(the table below). Going down into the subcircuit of an inner call
needs the body as it is: without the second change a subcircuit
defined inside, below its call, was given the parameter twice.

A third fault of the same function went down the calls with the `m`.
Every dot card of the body but `.model` got `m={m}` like a device line
(`.ic v(x)=0.2 m={m}`, `.options reltol=1e-4 m={m}`, `.if {r>100}
m={m}`). Most of them are read all the same. A `.ic`, a `.nodeset` or
a `.options` card that ends so is not, and the deck is refused (".ic
syntax error.", ".nodeset syntax error.", "Error: unknown option m -
ignored"). That was so for the subcircuit which the call with the `m`
names. With the first change alone it became so for every subcircuit
below that one: a deck with such a card there had been read until
then, with one copy of the subcircuit, and was refused.

## Acceptance Criteria

- Each row of the table whose two columns differ, but the last two,
  has the value of the column "right", with and without the
  compatibility mode, and a test holds it. The row with three levels
  has -6 mA with `hsa`.
- The rows that are right stay right, and the last two rows keep what
  they have.
- A deck with many subcircuits is not read noticeably more slowly;
  the time is measured before and after.
- `make check` passes as before.

## Resolution

### What is changed

- `inp_fix_subckt_multiplier()`: a line of the body that is a call of
  another subcircuit and had no `m` gets `m={m}`, as before, and the
  subcircuit that it calls, found with `find_subckt()` in the scope of
  the calling line, is given the parameter there and then if it has
  none, by the same function, and so on down the calls. A subcircuit
  has its `.subckt` line changed before its body is gone through and
  is asked for the parameter before it is given one, so it gets it
  once, however many calls lead to it and whatever the order of the
  deck is. A call that had an `m` of its own is left to the loop of
  `inp_fix_inst_calls_for_numparam()`, which looks at every call with
  an `m` and has done, or will do, the same for it: looking its
  subcircuit up a second time is the one part of this that costs time
  on a large deck.
- The same function goes through the body of the subcircuit it is
  given and no further: it counts the `.subckt` and `.ends` lines
  inside, passes over a subcircuit that is defined there, and ends at
  the `.ends` of its own. A subcircuit defined inside gets the
  parameter like any other, when a call of it has an `m`.
- The same function gives no dot card an `m`. It passed over `.model`
  cards; it passes over every line that begins with a dot. A `.ic`, a
  `.nodeset` and a `.options` card in a subcircuit that is given the
  parameter are read as they are in one that is not. That holds for
  the subcircuit which the call with the `m` names as well, where
  such a deck was refused before this issue. `.param` and `.func`
  cards are no lines of a body by then; `.if`, `.else`, `.endif`,
  `.global`, `.temp` and `.csparam` cards were read with the `m={m}`
  at their end and are read without it, with the same result.
- `line_has_mult_param()` is the question "has this line a parameter
  `m`", asked of a `.subckt` line and of a call, with
  `inp_get_params()` and `found_mult_param()` as the loop asked it
  before; the loop asks it through this function now. The two arrays
  of `NPARAMS` pointers that `inp_get_params()` fills are those of
  `inp_fix_inst_calls_for_numparam()` and are handed down, because a
  function that calls itself cannot have them on the stack at every
  level.
- Not taken: to repeat the first loop of
  `inp_fix_inst_calls_for_numparam()` until a pass changes no
  subcircuit. It comes to the same subcircuits, but it reads every
  call of the deck once more for each level that the `m` has to go
  down, where this change looks only at the calls inside a subcircuit
  that is given the parameter; and it leaves the subcircuits defined
  inside another as they were.
- A deck in which no call has an `m` does not come to
  `inp_fix_subckt_multiplier()`. The 245 older decks of seven test
  directories, each without a mode and with `hsa`, leave the reader
  as the same text with both builds; of the 35 new ones the 25 that
  have to differ do.

### Measured

"Before" is the build of `af315a946` (sha256 `aae9b67c...`), "with the
cure" the build of the changed source. One deck per run, batch mode,
`set num_threads=1`; mA that the source of 1 V delivers. Where a row
has two numbers, the first is without a compatibility mode and the
second with `set ngbehavior=hsa`. Each deck of the test was run a
third time, with `hsa` and `option klu`: the run prints "Using KLU as
Direct Linear Solver" and has the number of `hsa` in every row, with
both builds.

| deck | right | before | with the cure |
|---|---|---|---|
| the deck of the Summary | 2 | 1 | 2 |
| `V1` and `X9` above `.subckt cell` | 2 | 2 | 2 |
| `X1 a b unit m=1` | 2 | 2 | 2 |
| `unit` without a parameter | 2 | not read | 2 |
| `.subckt unit` below `.subckt cell` | 2 | 1 | 2 |
| `X9 n 0 cell m={mm}` with `.param mm=2` | 2 | 1 | 2 |
| a second call `X8 n 0 cell`, without `m` | 3 | 2 | 3 |
| a call `X7 n 0 unit` at the top level besides | 3 | 2 | 3 |
| three levels: `cell` holds `X2 a b mid m=3`, `mid` holds `X1 a b unit` | 6 with `hsa` | 1 | 2, 6 |
| `X1 a b unit m=3` | 6 | 2, 6 | 2, 6 |
| no inner subcircuit, `R1 a b 1k m=3` in `cell` | 6 | 2, 6 | 2, 6 |
| four levels, `m=2` on the call at the top only | 2 | not read | 2 |
| the same, each `.subckt` below its call | 2 | 2 | 2 |
| `unit` in two blocks, called with `m=2` and `m=3` | 5 | 2 | 5 |
| `unit` in two blocks, one called with `m=2`, one without | 3 | 2 | 3 |
| `unit` reached on two ways from one call with `m=2` | 4 | not read | 4 |
| `cell` called with `m=2` and with `m=3` | 5 | 2 | 5 |
| `X1 a b unit r=500` | 4 | 2 | 4 |
| `params:` on both `.subckt` lines, `X1 a b unit r={q}`, 500 Ohm | 4 | 2 | 4 |
| `unit` with a parameter `m` of its own | 2 | 2 | 2 |
| `X1 a b unit m=3`, `V1` and `X9` above `.subckt cell` | 6 | 2, 6 | 2, 6 |
| the three levels, each `.subckt` below its call | 6 with `hsa` | 2, 6 | 2, 6 |
| `unit` defined inside `cell`, above its call | 2 | 2 | 2 |
| `unit` defined inside `cell`, below its call | 2 | 2 | 2 |
| the same, above its call, and `R2 a b 500` of `cell` behind its `.ends` | 6 | 4 | 6 |
| `unit` defined inside `cell`, `X1 a b unit m=3` | 6 | 3, 9 | 2, 6 |
| `unit` defined inside `cell` calls `leaf` of the top level | 2 | not read | 2 |
| `unit` is two resistors of 500 Ohm around a node `x`, with `.nodeset v(x)=0.5` | 2 | 1 | 2 |
| the same with `C1 x b 1n` and `.ic v(x)=0.2` | 2 | 1 | 2 |
| `unit` holds `.options reltol=1e-4` | 2 | 1 | 2 |
| no `unit`: `cell` has the node `x`, the capacitor and the `.ic` card | 2 | not read | 2 |
| no call has an `m` | 1 | 1 | 1 |
| the deck of the Summary in upper case | 2 | 1 | 2 |
| the same and the nested one with `R2`, upper case, `casemode=preserve` | 2 and 6 | 1 and 4 | 2 and 6 |
| a sky130 resistor (`sky130_fd_pr__res_high_po_0p35`, no parameter `m`) in a block, the block called with `m=2`, against the block called once; `hsa`, KLU | twice the current | the same current | twice the current |

"Not read" is "Mismatch: 0 formal but 1 actual params.", for the
deck in which `unit` calls `leaf` "Too few parameters for subcircuit
type", and for the one in which `cell` has the `.ic` card ".ic syntax
error.". The three rows above that one were not read either while the
cure went down the calls and still gave a dot card the `m`. A
transient with `uic` of the deck with the `.ic` card in `unit` starts
at 0.20012 V at the node `x`, with and without `hsa`; without the card
it starts at 0.0002 V.

The row with three levels has 2 mA without a compatibility mode: the
`m=2` of the call of `cell` takes the place of the `m=3` on the line
inside it, as in the two rows below it, and goes down to `unit` from
there. A deck whose inner call names a subcircuit that is not there is
refused as before, with the same words ("Error: unknown subckt: x9.x1
n 0 nosuch m={m}"), and ngspice reads the next deck.

In the third arm of the test the circuit is given KLU with `set klu`
and is asked for the option before its operating point is found. An
`option` line in the helper did not do it: in a sourced file such a
line is kept for the circuits that are read later and is a command
only where a circuit is loaded when the file is read, so inside the
loop of the helper it was never run, and the arm was solved with
Sparse. What the test prints has "Using KLU as Direct Linear Solver"
34 times and the line of Sparse 70 times, for its 102 operating points
and two transients. The simulator writes that line to its standard
output directly, where no redirection of a command catches it, so the
test asserts on the option of the circuit and not on the line.

### Time

A deck of 3784 subcircuits in five levels, every one of them used,
27097 lines, read and solved once in batch mode under `hsa`; seconds of
processor time of the whole run, user and system together, three runs
with each build in turn, on a machine that other work kept busy (a
load of 22).

| deck | before | with the cure |
|---|---|---|
| no call has an `m` | 1.25 1.27 1.25 | 1.25 1.26 1.22 |
| every other call has `m=2`, the others `m=1` | 1.43 1.42 1.39 | 1.44 1.40 1.38 |
| every other call has `m=2`, the others none | not read, after 1.38 1.32 1.33 | 1.42 1.39 1.39 |
| the same with a parameter on every block, 1912 subcircuits, 13609 lines | 0.37 0.37 0.37, and 31.62 A where 58.464 A is right | 0.40 0.40 0.39 |
| the deck with the sky130 resistor | 1.16 1.16 1.16 | 1.13 1.12 1.13 |

Where no call has an `m`, and where every call has one, the cure does
no work and costs nothing that can be measured. Where it has work to
do, the run is longer by what it takes to give more subcircuits the
parameter, 1672 of the 1912 where it was 956, and to build the devices
that were missing.

### Left as it was

- Without the compatibility mode `hs` the `m` of the call takes the
  place of an `m` that a line inside the subcircuit already has; `hs`
  multiplies the two. The last two rows of the first table, the rows
  with `m=3` behind them and the row with three levels without a mode
  have what follows from that. The test holds these values, so that a
  change of them is seen.
- A subcircuit that is defined twice ("Warning: redefinition of
  .subckt unit, ignored") and is given the parameter. `find_subckt()`
  found the definition that is ignored, which had been renamed and
  made a comment by then, and the lines behind it got `m={m}`: the
  deck was refused ("Undefined parameter [m]", "Mismatch: 1 formal but
  2 actual params."). Before, that happened where the call with the
  `m` named such a subcircuit, or where the loop came to the inner
  call; with this cure it happened for an inner call in either order
  of the deck. Without any `m`, a call of such a subcircuit took the
  defaults of the definition that is ignored. Another matter than
  this one, issue 0143: with its cure `find_subckt()` finds the first
  definition, which gets the parameter and gives the defaults, and
  the deck is read.
- The reader takes at most 4000 names of subcircuits with parameters
  (`N_SUBCKT_W_PARAMS`; a subcircuit whose `.subckt` line has
  parameters counts twice, one that is only given `m` once). A deck
  in which the `m` now reaches more subcircuits comes to that limit
  sooner ("N_SUBCKT_W_PARMS overflow").
- `params:` on a call under `hs` ("Error: unknown subckt: x9 n 0 cell
  params: m=2"), and a subcircuit defined inside another with the name
  of one at the top level ("Mismatch: 1 formal but 2 actual params."
  from numparam, which does not know the scope): refused before and
  now, with the same words.
- Upstream ngspice was not run for this cure; there is no upstream
  binary on the machine it was made on.
