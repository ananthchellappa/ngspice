# Issue: A Deck That Is Not Parsed Loses Its Whole Circuit

## Status

Open. Found by the shared-library check of 2026-12-10.

## Summary

When a card of a deck has an error, `source` prints it and ngspice goes on.
The circuit that the parser had built for that deck is neither freed nor
kept: every such deck loses it.

```spice
* a deck that is not parsed: the model type is unknown
v1 in 0 1
r1 in out 1k
d1 out 0 dmod
.model dmod nosuchtype
.end
```

```
Error on line 4 or its substitute:
  d1 out 0 dmod
could not find a valid modelname
    Simulation interrupted due to error!
```

Under valgrind (`--leak-check=full`), with that deck read by `source` several
times in one session and then `quit 0`:

| times read | definitely lost | indirectly lost |
| --- | --- | --- |
| 0 | 0 bytes | 0 bytes |
| 1 | 424 bytes in 4 blocks | 1,914 bytes in 39 blocks |
| 3 | 3,720 bytes in 18 blocks | 22,786 bytes in 287 blocks |
| 5 | 7,016 bytes in 32 blocks | 43,658 bytes in 535 blocks |

Every further failed deck adds 1,648 bytes that are definitely lost and
10,436 that are indirectly lost, 12,084 bytes together. The same deck
without its `.model` line, an instance without its model, prints the same
error and adds 11,593 bytes for each further read (424 and 1,611 bytes after
one read, 3,720 and 21,501 after three). The same deck with `.model dmod d`,
read and removed with `remcirc` once and three times, loses 0 bytes.

Run on 2026-12-11 with the `ngspice` binary built from `2d4b91852`. The check
of 2026-12-10 met the loss through the library and noted a larger amount for
each of its decks, about 36 kB; that number was not reproduced here.

## Impact

- About 12 kB for each failed read of a deck of six lines, and more for a
  larger deck: what is lost is the circuit as far as it was built.
- It is of no weight in a batch run. It adds up in a process that lives long
  and is given decks by a program or by a person who corrects a deck and
  reads it again: an interactive session, and a host of `libngspice`.
- A deck that is read under the load guard (the pipe server, `reset`,
  `loaddeck`) takes another path, see below.

## Root Cause

`inp_dodeck()` in `src/frontend/inp.c`:

- It makes a new `struct circ` (`:1803`) and has the parser build the
  circuit, `ckt = if_inpdeck(deck, &tab)` (`:1866`). `if_inpdeck()` makes
  the symbol tables and the `CKTcircuit` (`src/frontend/spiceif.c:112-115`).
- On a card with an error it returns 1 (`:1937-1953`), through
  `inp_dodeck_failed()`, which returns at once unless the load guard is
  active (`:1641-1642`).
- The line that hands the circuit to its `struct circ`, `ct->ci_ckt = ckt`
  (`:2015`), is behind that return. Nothing that the front end keeps points
  at the `CKTcircuit`, so `remcirc`, `reset` and `quit` cannot free it.

The largest loss record after five reads is `24,552 (4,192 direct, 20,360
indirect) bytes in 4 blocks`: four blocks of 1,048 bytes, which is the size
of a `CKTcircuit` in this build. The fifth circuit is not reported. By
reading, that is because `g_mif_info.ckt` still points at it
(`src/spicelib/devices/cktinit.c:131`) until the next `CKTinit()`.

Under the load guard (`load_guard_wanted || ft_pipeserver`, `:689`)
`inp_dodeck_failed()` takes the new circuit apart and makes the circuit that
was the current one current again (`:1644-1683`).

## Acceptance Criteria

1. The deck above, read N times by `source` in one session, loses no bytes
   that grow with N: valgrind reports for 5 reads what it reports for 1, and
   that is no part of a circuit.
2. The same for the deck without its `.model` line.
3. The same through `ngSpice_Circ()` and `ngSpice_Command("source ...")` in
   the library.
4. What a later command finds as the current circuit after the failed read
   is either unchanged or changed on purpose and written down.

## Resolution

None yet.
