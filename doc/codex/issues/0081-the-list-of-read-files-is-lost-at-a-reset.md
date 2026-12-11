# Issue: `ngSpice_Reset()` Frees Only the Last Entry of the List of Read Files

## Status

Open. Found by the shared-library check of 2026-12-10.

## Summary

The front end keeps the names of the files it has read in one word list,
`sourceinfo`: the init script `spinit`, `.spiceinit`, every deck and every
included file. `ngSpice_Reset()` frees the last entry of that list and drops
the pointer. The entries before it, and their names, are lost. After a reset
`ngSpice_Init()` has to be called again (issue 0062); it reads the init
script again and the list begins anew. So every cycle of reset and
initialisation loses the list of the cycle before, less its last entry.

Seen on 2026-12-10 under valgrind, in two independent sets of library runs
that agree: 24 bytes definitely and 124 bytes indirectly lost with each
cycle, with and without an OSDI model in the deck, allocated in `inp_read()`
below `ngSpice_Init()`, `ft_cpinit()` and `inp_spsource()`. Not rerun: the
tree has no shared-library build. The sum fits two entries of 24 bytes and
two names: `.spiceinit`, which the run directory held, and a path of 88
characters, which is the length of the installed `spinit` below the prefix
of those runs: 24 + 24 + 89 + 11 = 148. The amount therefore depends on the
length of the installation path and on what was read before the last file.

## Impact

About 150 bytes with each reset. It is small, and it adds up only in a host
that resets in a loop, which is what `ngSpice_Reset()` is there for.

## Root Cause

- `sourceinfo` (`src/frontend/inpcom.c:124`) is filled by
  `wl_append_word(&sourceinfo, &sourceinfo, ...)`: in `inp_read()` for every
  file it reads (`:2061`) and for the name on an `.include` card (`:2375`).
- The same variable is passed as the first and as the last entry of the
  list. `wl_append_word()` ends with `(*last) = w`
  (`src/misc/wlist.c:377-390`), so the variable always points at the newest
  entry, and the older ones hang on its `wl_prev`.
- `totalreset()`, which `ngSpice_Reset()` calls, does
  `wl_free(sourceinfo); sourceinfo = NULL;` (`src/sharedspice.c:2589-2590`).
  `wl_free()` follows `wl_next` only (`wlist.c:32-40`), and that is NULL in
  the newest entry: one entry and one name are freed.
- `inp_dodeck()` copies the pointer into the circuit,
  `ct->ci_sourceinfo = sourceinfo` (`src/frontend/inp.c:2027`), and `setcirc`
  copies it back (`src/frontend/runcoms.c:115`): again the newest entry of
  that moment.
- In the shared library `com_quit()` calls `wl_delete()` on the pointer of
  every circuit (`src/frontend/misccoms.c:97`). `wl_delete()` frees the
  entries from there on and not their words (`src/misc/wlist.c:45-52`). A
  repair has to take this third place into account.

Nothing in `src/` reads the words of the list. It is appended to, handed on
and freed.

## Acceptance Criteria

1. A cycle of `ngSpice_Init()`, a deck and `ngSpice_Reset()`, repeated N
   times in the library under valgrind, loses no bytes of this list: no loss
   record with `inp_read()` below `ngSpice_Init()` grows with N.
2. The same with a `.spiceinit` in the working directory and with a deck
   that has an `.include` card.

## Resolution

None yet.
