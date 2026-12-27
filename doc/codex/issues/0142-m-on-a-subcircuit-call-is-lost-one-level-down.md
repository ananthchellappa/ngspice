# Issue: `m` on a Subcircuit Call Is Lost One Level Down

## Status

Open. Recorded on 2026-12-27 on branch `ver_55`; the build that was
measured is that of commit `af315a946`.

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

As read in the source, and not yet shown by a change.

`inp_fix_inst_calls_for_numparam()` in `src/frontend/inpcom.c` goes
through the deck once, in the order of its lines, and looks at each
subcircuit call. For a call with an `m` whose subcircuit has no
parameter `m`, `inp_fix_subckt_multiplier()` gives the `.subckt` line
`m=1` and adds `m={m}` to the lines inside it, a call of another
subcircuit among them. That inner call has an `m` from then on, but it
stands above the call that gave it one, and the loop is past it: the
subcircuit which it calls gets no `m`, and its lines no `m={m}`. The
second loop of the function writes each call anew with the parameters
of its subcircuit, and `m` is not among those of the inner one.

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

Open.
