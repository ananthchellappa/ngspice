# Issue: A Subcircuit Defined Twice Takes Its Defaults From the Ignored Definition

## Status

Open. Recorded on 2026-12-27 on branch `ver_55`; the build that was
measured is that of commit `bdb5d3acc`.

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

As read in the source, and not yet shown by a change.

`add_subckt()` in `src/frontend/inpcom.c` keeps the subcircuits of
each scope in a list. For a name that is in the list already it
prints the warning and puts `_` in the place of the first letter of
the name on the later `.subckt` line, so that numparam and the
expansion know that definition under another name and build the
first. It then enters the later definition into the list all the
same, under the name it had, and at the head. `find_subckt_1()`
returns the first entry of the list with the name that is asked for,
which is the latest definition.

`find_subckt()` is asked in three places, all in
`inp_fix_inst_calls_for_numparam()` and
`inp_fix_subckt_multiplier()`: for the `.subckt` line that is given
the parameter `m`, twice, and for the parameters with which each call
is written anew. So the defaults of a call come from the renamed
definition, and an `m` is given to that one and to the lines behind
it, while the definition that is built knows nothing of it.

## Acceptance Criteria

- Each row of the table has the value of the column "right", with and
  without the compatibility mode, and a test holds it.
- The warning stays, once for each later definition.
- A deck in which no subcircuit is defined twice is read as before.
- `make check` passes as before.

## Resolution

Open.
