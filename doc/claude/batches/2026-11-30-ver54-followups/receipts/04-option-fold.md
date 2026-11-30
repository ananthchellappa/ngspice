# Receipt 04: an option card is lower cased in every case mode

The owner's second round of answers, question 14: "Fix it: fold the whole
option card". Receipt 02 has what was wrong. Commit `ec05742ed`. Build
`build-ver_54/`, `ngheavy make -j4`.

## What the reader does now

`inpcom.c`, `inp_read()`, the branch for a deck that is not lower cased
(`casemode` preserve and distinguish). Under `fold` nothing is different:
the code is not reached.

- A line that starts with `.opt` opens an option card. A `+` line, or a
  line behind a line that ended in `\\`, continues the card that is open.
  A comment line (`*`, `#`, `$`, `;`, `//`) or an empty line leaves it
  open; any other line ends it (`opt_card_line()`).
- A line of an open option card is lower cased, except what stands
  between double quotes, single quotes and braces
  (`fold_option_line()`). An expression, in braces or in single quotes,
  may go on over the end of a line; a string in double quotes ends with
  its line. An end-of-line comment is no part of the card: `;`, `//`, or
  `$` behind a blank or a comma, the test of `inp_stripcomments_line()`,
  which takes the comment off later.
- **Two kinds of card.** `inp_fix_param_values()` leaves the values of
  `.option` and `.options` alone and puts braces around the values of a
  shorter form (`.opt`, `.opti`, `.optio`), which makes them expressions
  with the deck's own names. So on `.option` and `.options` the values
  are lower cased with the rest (`METHOD=GEAR` becomes `method=gear`),
  and on a shorter form only the names of the options are (`.OPT
  TEMP=Tval` becomes `.opt temp=Tval`). A value there ends where
  `inp_fix_param_values()` will end it: at the `]` or `>` that closes a
  value that began with `[` or `<`, otherwise at a blank outside
  parentheses, so `temp=max(Tval, Tb)` is one value.
- The state of the open card is one file-scope struct, shared by the
  nested reads of a deck: an option card at the end of an included file
  is continued by the file that includes it, and a line that continues
  the last card of an included file is no part of an option card that
  stood in front of the `.include` line. It is cleared when a read starts
  at depth 0 and before a library is read.
- The title line, a command file and a `.control` section are left alone.

What it does not do:

- The `option` command of the control language (`option METHOD=GEAR` in a
  `.control` section or behind `*#`) is not lower cased; under preserve it
  is still refused where `option method=gear` works. The guide says to
  type it in lower case, as it says of `set`.
- An unquoted value on `.option` or `.options` is lower cased:
  `rawfile=Out_U.raw` gives `out_u.raw`, as under fold. The owner chose
  this. Between quotes the value keeps its spelling, which under fold it
  does not (fold lower cases the whole card, quotes included).
- `.OPT METHOD=GEAR`, the short form with a keyword value, is `Undefined
  parameter [GEAR]` as before, and `[gear]` under fold: the short form
  makes every value an expression, in every mode.
- `listing` shows an option card in lower case under preserve.
- A `.lib <file> <section>` line ends the option card in front of it,
  while fold, which reads the stitched deck, goes on: a section that ends
  in an option card which the deck continues, or an option card, a
  section of comments only, and then a `+` line, are read as before the
  change (the reviewer's `g07`, `g08`).

## Tests

`tests/regression/case` (preserve) and `tests/regression/casedist`
(distinguish). "Before" is the build of `5bcdd9027` (md5 `eae9fcea…`),
through `check.sh`.

| test | what it asserts | before |
|---|---|---|
| `case/option-card-scale-case.cir`, `casedist/option-card-scale.cir` | `.OPTION SCALE=1u` bins a MOS on `card.2` | FAIL: the deck does not load |
| `case/option-card-fold-case.cir`, `casedist/option-card-fold.cir` | `.Option Interp` gives 41 points; `$temp`, `$numdgt` exist; `.OPTION MyTag="MixedCase"` leaves `mytag` with `MixedCase` | FAIL: 85 points, no such variables |
| `case/option-card-cont-case.cir`, `casedist/option-card-cont.cir` | `METHOD=GEAR` on a continuation line, behind a `*` and a `#` comment line and behind an end-of-line comment with an apostrophe in it: 92 points | FAIL: 85 points |
| `case/option-card-backslash-case.cir` | `METHOD=GEAR` on a line that continues a card ending in `\\`: 92 points | FAIL: 85 points |
| `case/option-card-wnflag-case.cir`, `casedist/option-card-wnflag.cir` | under hsa, by `circbyline`: `.OPTION WNFLAG=0` and `.Option Scale=1u WnFlag=0` select `card.2` | FAIL: `card.1` |
| `casedist/option-card-short.cir` | `.OPT TEMP=max(Tval, Tb)` with `Tval=40`, `tval=90`, `Tb=50`, `tb=7` runs at 50; `.Opt Interp` gives 41 points | FAIL: 59 points (the temperature is right before as well) |
| `casedist/option-card-include.cir` | an option card at the end of an included file takes `+ METHOD=GEAR` from the deck: 97 points; a `+ Nout 1k` behind another `.include` continues the resistor at the end of that file and keeps `Nout` | FAIL: 90 points |
| `casedist/option-card-brace.cir` | `.OPTIONS TEMP={Tval}` takes `Tval`, not `tval` | PASS: a guard |
| `casedist/option-card-cont-brace.cir` | `.OPTIONS TEMP={10+` and `+ Tval}`: 50 degrees, not 100; `.OPTIONS TNOM='20+` and `+ Tfive'`: 25 degrees, not 37 | PASS: a guard |

Eleven of thirteen fail before and all thirteen pass after. The two
guards, and the temperature in `option-card-short`, hold before the
change as well: they are there for what a careless form of the change
breaks, and each of them was broken by a form of it (below).

The header of `case/option-card-case.cir` said the deck hands `TEMP` to
the option parser in upper case. It does not any more; the header says
so. Its assertion and its `.out` are unchanged.

## The first form, and the review

A first form of the change passed the gates (518 PASS, 1 FAIL) and went
to an independent reviewer. It had two regressions under distinguish and
one hole, all found by the reviewer and all reproduced here:

1. **`.OPT TEMP=Tval`.** It lower cased the value, and the short form
   makes the value a parameter name: `Undefined parameter [tval]`, or,
   with `tval` also defined, the wrong temperature and no message. My
   check had used `.OPTIONS TEMP=Tval`, which is refused in every mode,
   and I concluded a bare name is never a parameter there.
2. **A brace that stays open over a continuation line.** The state of
   quotes and braces was per line, so `+ Tval}` was lower cased: 100
   degrees for 50, no message.
3. A `#` comment line, a `\\` continuation and the end of an included
   file each cut an option card off its continuation line; a `+` line
   behind an `.include` was taken for a line of the option card in front
   of it; a title that starts with `.opt` was lower cased.

A second form carried the state of the card over lines and files and
treated the short form apart. Reading the reviewer's decks against it
showed one more hole, of my making in that second form: with the quote
state carried over the end of a line, an apostrophe in an end-of-line
comment (`$ don't use Trap`), or a double quote with no partner, left
the rest of the card unread, 85 points where fold gives 92; the
reviewer, on the same build, saw the quote state flip and a temperature
of 90 for 40. A third form ends a comment and a string with their line.

The reviewer's second pass was on that third form. All nine earlier
findings were gone, fold was identical on 491 decks of the tree and
about 60 of its own, and it found one more regression: on the short
form, `temp=max(Tval, Tb)` was cut at the blank and `Tb` lower cased,
40 degrees for 50 with no message, or `Undefined parameter [tb]`. The
fourth form, the one described above, ends a value of the short form
where `inp_fix_param_values()` ends it.

On the reviewer's 81 decks of both passes, the build before the change
against the fourth form:

| mode | decks that differ |
|---|---|
| fold | 0 of 81 |
| distinguish | 60 of 81 |

I read the 60 differences under distinguish. Each is an option card that
is now read (92 points for 85, 97 for 90, 41 for 85, a model bin found),
or the text of an option card in a listing or in a message, or, in one
deck, the unquoted `rawfile=Out_U.raw` that is now `out_u.raw`. The decks of the findings:
`.opt` with a bare parameter runs at the temperature of `Tval` and does
not differ from before; a brace or a single quote over a continuation
line gives 50 degrees; the `+` line behind an `.include` keeps `Nout`; a
title that starts with `.opt` is left alone.

The reviewer's third pass was on the fourth form, on the binary that
went through the gates (md5 `2db9865d…`): nothing blocking. Its two
decks of the last finding run at 50 degrees as before the change. It
ran nested parentheses, a value that starts with `(`, `==` and `<=`
inside a value, a value in parentheses over a `+` line, `[a b]` and
`<a b>`, each with names behind the value: the values are those of the
build before the change and the names behind them are lower cased as
under fold. Fold is identical on 494 decks of the tree and 76 of its
own. Four minor notes: the `.lib` limit above; two test headers, which
are corrected; and that an unbraced `TRUE` on the short form stays
`TRUE` where fold has `true`, with no effect that it or I could find.

Not checked by anyone: the shared library with a deck in upper case
under preserve (the reader is the same code); CIDER; Windows.

## Gates

Receipt 03.
