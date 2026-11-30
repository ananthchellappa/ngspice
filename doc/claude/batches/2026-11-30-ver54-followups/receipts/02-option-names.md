# Receipt 02: option names under `casemode=preserve` and `distinguish`

The owner's answer to question 9: investigate, then propose a fix. Nothing
in `src/` was changed for this receipt. Binary: `build-ver_54/src/ngspice`
as built on the morning of 2026-11-30 from the first pair of fixes of
receipt 01, which touch nothing an option goes through. The reviewer
reran six rows of the table on that binary and found them true. Decks:
`../decks/`.

## What the case-mode rules say

`doc/claude/specs/case-sensitive-identifiers.md`, compatibility contract,
rule 2: "Language keywords are case-insensitive in **all** modes", with
`.TRAN`, `PULSE`, `UIC` and `.model` type names as examples. The name of
an option is a word the language defines, not a name the deck chose, so
the rule covers it. The same holds for a keyword an option takes as its
value (`method=gear`).

`doc/claude/casemode-distinguish-guide.md` section 7 has one sentence on
this, for the control language only: "Type option variable names in lower
case (`set numdgt=6`)". Nothing in either document says that an option
*card* of the deck has to be in lower case.

## What happens

Under `fold` the reader lower cases every card, so every consumer of an
option sees lower case, and they were all written for that. Under
`preserve` and `distinguish` the card keeps the spelling of the deck
(`inp_casefix()` lower cases nothing then), and the consumers divide:

| consumer | how it finds the option | an upper-case card |
|---|---|---|
| the simulator's own options (`if_option()`, `INPdoOpts()`) | name without regard to case | works: `.OPTION TEMP=50` runs at 50 |
| a keyword value of such an option (`cktsopt.c`, `strcmp(val->sValue, "gear")`) | byte for byte | **refused**: `unsupported integration method` |
| the variable that the card leaves behind (`inp_getopts()` to `cp_setparse()`) | is named as the card wrote it | `$TEMP` exists, `$temp` does not |
| front-end code that reads that variable (`cp_getvar("scale")`, `"wnflag"`, `"interp"`, ...) | byte for byte, lower case | **not found**: the option has no effect |
| `acct`, `noacct`, `noinit`, `norefvalue`, `list`, `node`, `opts`, `nopage`, `nomod` (`if_option()`, `eqc()`) | without regard to case | works |

Measured, the same deck with the option card in lower and in upper case
(`.Option Scale=1u`, mixed, behaves as upper):

| deck | option | `fold` | `preserve`, `distinguish` |
|---|---|---|---|
| `B-upper.cir`, a binned MOS at the top level, no compatibility mode | `.OPTION SCALE=1u` | `card.2`, `i(vd) = -2.59637e-03`, as in lower case | **`could not find a valid modelname`, the deck does not load** |
| `C-upper.cir`, a transient | `.OPTION INTERP` | 41 rows, `Interpolated raw file data`, as in lower case | **85 rows, as with no option at all; no message** |
| `C-mup.cir` | `.OPTION METHOD=GEAR` | 92 rows, as in lower case | **`unsupported integration method`, 85 rows (the default method)** |
| `E-upper.cir`, hsa, a binned MOS in a subcircuit, w=15 nf=15 | `.OPTION WNFLAG=0` | `card.2`, the whole w, as in lower case | **`card.1`, the default w/nf; no message** |
| `option-variables.cir` | `.OPTION TEMP=50 NUMDGT=3 NoAcct` | `$temp`, `$numdgt`, `$noacct` | `$TEMP`, `$NUMDGT`, `$NoAcct`; the analysis runs at 50 |
| `A-upper.cir`, hsa, a binned MOS in a subcircuit | `.OPTION SCALE=1u` | `card.1` | `card.1`: works |
| `D-upper.cir`, `F-upper.cir` | `.OPTION SAVECURRENTS`, `.OPTION SEED=3` | as in lower case | as in lower case: works |
| `K-cont.cir`, a transient (the reviewer's deck) | `.OPTION RELTOL=1e-3` and `+ METHOD=GEAR` on a continuation line | 92 rows | **`unsupported integration method`, 85 rows** |

So under `preserve` or `distinguish` a deck written in upper case, which
is how many older decks are written, can stop (`SCALE`), can be refused an
option with a message (`METHOD=GEAR`), or can silently run without an
option it asked for (`INTERP`, `WNFLAG`). Under `fold`, the default, none
of this happens. The reviewer of 2026-11-29 saw the `WNFLAG` case on
`ver_53` as well; everything in the table was run on `ver_54` only.

## Proposal

Fold an option card in every case mode, in the reader.

`inp_read()` (`inpcom.c`, the block that starts `if (inp_case_folding())`)
lower cases a card under `fold` and has an `else` that leaves it alone.
In that `else`: a card that starts with `.opt`, outside a `.control`
section, **and every continuation line of it**, is lower cased as under
`fold`, except the text between quotes and the text between braces. The
reader works line by line there and the continuation lines are stitched
on later, so it has to remember that the card it is in is an option card:
a flag that a `.opt` line sets, a `+` line or a comment line keeps and
any other line clears. The first draft of this proposal looked at the
start of each line only; the reviewer's `K-cont.cir` showed that a `+
METHOD=GEAR` line would have stayed as it was. Quotes hold file names. Braces hold
expressions with parameter names, which are the deck's own names and must
keep their spelling under `distinguish`.

After that every consumer sees what it sees under `fold`: the pre-reads of
`inp.c` (`inp_set_wnflag()`, which uses `strstr()`), `inp_getopts()` and
the variables it makes, `cp_getvar()` of `scale`, `wnflag` and `interp`,
and the `strcmp()` on the value of `method`. One place, and no consumer
has to be found and changed.

Size: one helper of about fifteen lines and one call. Tests in
`tests/regression/case/`: the four failing rows of the table above under
`preserve` and under `distinguish`, RED first, `$temp` after
`.OPTION TEMP=50`, and an option on a continuation line. `casemode-distinguish-guide.md` section 7 gets a line.

What the proposal leaves as it is:

- `set NUMDGT=6` and `option TEMP=50` typed in the control language. The
  guide documents that an option variable is typed in lower case there,
  and a variable of the control language is the user's name.
- An option card with an expression in braces is not taken by
  `inp_getopts()` in any case mode; its comment says such a card is
  handled after parameter substitution, by `INP2dot()`, `dot_options()`
  and `INPdoOpts()`. Not run here.

Two things to decide before it is written:

1. **A value with no quotes and no braces.** Folding the whole card lower
   cases `rawfile=Out.raw` too, as `fold` does today. If a value should
   keep its case, the helper folds only the name before each `=` and the
   bare flags, and `method` needs its own change in `cktsopt.c`. I
   recommend folding the whole card: it is what `fold` has always done,
   and the quotes are there for a name that must keep its case.
2. **`listing`** then shows an option card in lower case under `preserve`,
   where the mode otherwise shows the deck's spelling. I think that is
   acceptable for a keyword card.

## Not done

- No option beyond those in the table was run. The list of front-end
  variables that an option card can set was taken from the
  `cp_getvar("...")` calls in `src/`; `warn`, `maxwarns`, `xtrtol` and
  `cshunt_value` are read the same way as `interp` and were not run.
- `casemode=preserve` and `distinguish` under `hs`, `ps` and `lt` modes
  were not run, except `A-upper.cir` under hsa.

## Corrections, 2026-11-30, after the proposal was written as code

The receipt above stays as written. The owner chose to fold the whole
card; receipt 04 has what was built. Three things above are wrong or
were decided otherwise:

- "Quotes hold file names" and "the quotes are there for a name that
  must keep its case" describe the change, not fold. Under fold the
  reader lower cases the whole option card, quoted text included
  (`rawfile="Out_Q.raw"` gives `out_q.raw`). So after the change a
  consumer does not see exactly what it sees under fold: it sees the
  quoted text as written.
- The proposal folds "a card that starts with `.opt`" as a whole. On
  the short form `.opt` a value is a parameter expression
  (`inp_fix_param_values()`), so only the names are lower cased there.
  Three forms of the change got this or a neighbour of it wrong before
  the fourth; receipt 04.
- "An option card with an expression in braces ... Not run here": it was
  run for receipt 04. `.OPTIONS TEMP={Tval}` works, and what is between
  the braces keeps its spelling.

