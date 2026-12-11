# Issue: An `N` Line Whose Nodes Are in Parentheses Never Ends Parsing

## Status

Open. Found on 2026-12-11 by the check of the change that frees the node
words of an `N` line (`43664895a`). Older than that change and not touched
by it: the build before it hangs in the same way.

## Summary

An instance line of a Verilog-A (OSDI) model that has its nodes in
parentheses, as other simulators write them, is never parsed to its end.
ngspice stays in a loop in `INP2N()` and uses a processor until it is
stopped. No message is printed.

```
vin in 0 dc 0.5
.model dup crossdet vth=0.6 dir=1
np (in op tp vp cp) dup
.end
```

With `osdi cross_hs.osdi` (of `tests/osdi`) loaded, `source` of this deck
does not return: the run was ended by its time limit of 8 s, with the
build of `58f23e985` and with the one before `43664895a`.

## Impact

- A deck with such a line hangs ngspice: batch mode, the interactive
  prompt and a program that keeps one ngspice running alike. Nothing says
  which line it is.
- The same line without the parentheses is read as intended.

## Root Cause

- `INP2N()` looks for the name of the model by reading the line word by
  word until the line ends or a word has a `=`
  (`src/spicelib/parser/inp2n.c:46-55`):
  `for (...; *c != '\0'; ...) { ...; token = gettok_instance(&c); ... }`.
- `gettok_instance()` (`src/misc/string.c:758-785`) ends a word at a blank,
  at `(` and at `)`, and then skips blanks only. It does not step over the
  parenthesis it stopped at.
- With `c` at the `(`, every call returns an empty word and leaves `c`
  where it is. The empty word has no `=`, and `*c` is never `'\0'`: the
  loop does not end. Each round frees one word and allocates one, so the
  memory does not grow.

## Acceptance Criteria

1. A deck with an `N` line whose nodes are in parentheses is either read
   with the nodes it names, or refused with a message that names the line;
   ngspice goes on in both cases.
2. The same for a single parenthesis, an empty pair and a parenthesis
   behind the name of the model.
3. A committed test holds 1, in a form that can tell a hang from a pass
   (a time limit in the driver, or the pipe-server tests).

## Resolution

None yet. Writing the line without parentheses avoids it.
