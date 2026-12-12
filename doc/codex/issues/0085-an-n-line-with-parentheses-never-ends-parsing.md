# Issue: An `N` Line Whose Nodes Are in Parentheses Never Ends Parsing

## Status

Fixed 2026-12-12 on branch `ver_55`, with the limit listed under "Still
open". Found on 2026-12-11 by the check of the change that frees the node
words of an `N` line (`43664895a`). Older than that change and not touched
by it: the build before it hangs in the same way. See Resolution.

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

The loop of `INP2N()` was not the first one to meet the parenthesis. The
deck of the Summary never reached the parser: a backtrace of the hanging
run (2026-12-12, the build of `f541702ef`) has it in the same loop of
`get_number_terminals()`, case `'n'` (`src/frontend/inpcom.c`), called by
`comment_out_unused_subckt_models()` while the deck is prepared. With that
loop alone repaired, a line whose parenthesis is still there when it is
parsed (`nc a b c d) mod`) did not return either, now behind the
`Circuit:` line of the deck, which is where `INP2N()` has its loop.

- Both loops step over a parenthesis behind a word, and `INP2N()` over one
  in front of the first node and where it reads the nodes again. A
  parenthesis separates two words as a blank does, which is how the lines
  of the other devices are parsed (`INPgetNetTok()`). `gettok_instance()`
  is as it was: the other cases of `get_number_terminals()` and
  `inpc_probe.c` use it, with a limit on the number of words.
- The nodes in parentheses are read as the nodes of the line: the pair
  behind the name of the instance is made blanks before the line is
  parsed (`inp_subcktexpand()`, as for every device), and the model of the
  line is found before that, since the words are now counted. One
  parenthesis without the other, a pair or a single one behind the name
  of the model, and a second pair are read as well.
- `np () mod`, a pair and no node, is refused as `np mod` is: `could not
  find a valid modelname`, under the line.
- The name of the instance ends at an opening parenthesis: `n1(a b c d)
  mod` is the instance `n1` on four nodes. `INP2N()` takes the name with
  `INPgetNetTok()`, which does not end a word there, while
  `get_number_terminals()` and the expansion of a subcircuit do
  (`gettok_instance()`, `gettok_node()`). With the two loops repaired and
  nothing else, such a line at the top level was read without a message
  as an instance `n1(a` on the nodes `b c d`, each of them one terminal
  early, when another line of the deck kept the card of the model (found
  by the check of this change, 2026-12-12; on a line of a subcircuit the
  nodes were read as written). `INP2N()` now cuts the name at the
  parenthesis.

Test: `tests/osdi/nline-parens.cmd`. A ngspice without the change does not
return from its first deck, and the time limit of `tests/bin/check_osdi.sh`
ends the run: 300 s, on a host that has the `timeout` program. Without
that program the driver has no limit. A ngspice with the two loops
repaired and the name not cut returns from the deck and fails by a wrong
result: `Ni(sci sni ski sii) mi` has no node `sci`.

## Still open

A parenthesis that stands as a word of its own, with a blank on either
side, is refused, and so is an empty pair in front of the nodes:

```
np ( in op tp vp cp ) dup
np () in op tp vp cp dup
```

```
warning, can't find model 'cp' from line
    np ( in op tp vp cp ) dup
Error on line 4 or its substitute:
  np   in op tp vp cp   dup
Unable to find definition of model dup
```

ngspice goes on, and the messages name the line, but not the reason.
`get_model_name()` (`inpcom.c`) finds the model of a line by counting the
words that blanks separate, takes the parenthesis for one of them, and
`inp_rem_unused_models()` then drops the card of the model as unused. It
is no better for the other devices with a model: `m1 (d g 0 0) nch`,
`q1 (d g 0) qn` and `d1 (a 0) dm` are refused with `could not find a valid
modelname` (run on 2026-12-12 before the change, which does not touch
them; as the code reads, their cases of `get_number_terminals()` count
empty words at a parenthesis up to a limit). The other side of it: the
first line above is read when another line of the deck names `dup` and
so keeps the card.

The same for a line with no blank in front of the parenthesis:

```
np(in op tp vp cp) dup
```

Its model is not among the words that `get_model_name()` counts either.
As the only line that names `dup` it is refused, with `Unable to find
definition of model dup` under the line; with another line that names
`dup` it is read with the nodes it names (run on 2026-12-12 with
`vecparam.va` of `tests/osdi`, and `tests/osdi/nline-parens.cmd` holds
the second). It is also read as the only line that names its model in a
deck with an `.if` clause, where the scan for unused models is skipped
(the second checker's probe of 2026-12-12; the same must hold for the
form with a blank on either side, which was not tried). `.probe alli` leaves out the currents of such an instance
and says so, `probe: I(np) not inserted: no instance named np`: the
card of a probed instance is looked up by a name that `INPgetNetTok()`
cuts (`stb_first_token()` in `inpc_stb.c`), which does not end at the
parenthesis.
