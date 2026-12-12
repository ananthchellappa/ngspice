# Issue: A Quoted Text for a String Parameter of a Verilog-A Model Arrives Lower Cased and Cut at Its First Blank

## Status

Fixed 2026-12-11 on branch `ver_55`, with the limits listed under "Still
not as written". The rule was decided by the owner on 2026-12-11: a text
in double quotes that a card gives to a string parameter of an OSDI model
keeps its spelling in every case mode. See Resolution.

## Summary

A Verilog-A module can have string parameters. A deck gives one a text in
double quotes, on the `.model` card or on the instance line:

```spice
* strparam of tests/osdi/strparam.va:
*   parameter string kind = "NMOS" from '{"NMOS", "PMOS"};
*   parameter string label = "none";
.model Mp strparam kind="PMOS"
.model Mq strparam label="Two Words"
Np selp labp tgp Mp
Nq selq labq tgq Mq tag="Tag of Inst"
.end
```

| card | what the module got before the fix |
| --- | --- |
| `kind="PMOS"`, default case mode | `pmos`, which the module's list refuses: `Parameter kind is out of bounds!`, `Error in model mp`, no analysis |
| `label="Two Words"`, default case mode | `two`, with `unrecognized parameter (words) - ignored` |
| the same with `casemode=preserve` or `distinguish` | `Two`, with `unrecognized parameter (Words) - ignored` |
| `tag="Tag of Inst"` on the instance line, every mode | `unknown parameter (of)`, `Simulation interrupted due to error!` |

## Impact

A module that compares a string parameter with a text in capitals could
not be used in the default case mode, and no module could be given a text
with a blank in any mode. The first is silent where the module does not
limit the parameter to a list: it gets another text than the deck wrote.

## Root Cause

Three places, each right for every other card:

- `inp_read()` lower cases the whole card in the default mode (fold).
- `inp_casefix()` replaces every double quote by a blank.
- `INPgetStr()` ends a token at a blank, also inside quotes.

The reader cannot leave the card of an OSDI model alone, because it does
not know one: the type of a `.model` card is only known once the `pre_osdi`
commands of the deck have run, which is after the deck is read and folded.

## Acceptance Criteria

- A text in double quotes behind a string parameter of an OSDI model
  reaches the module with its capitals and its blank, on a `.model` card
  and on an instance line, in the default mode, with `casemode=preserve`
  and with `casemode=distinguish`, and from the stored copy of the deck
  that `reset` parses.
- The same for a card that is not one line of the deck file: from an
  included file, from a `.lib` section, and written over several lines
  with `+` or with two backslashes.
- A value without quotes, a number or an expression in quotes, and every
  card of every other device are read as before.

## Resolution

- `inp_casefix()` keeps the quotes on an N card and on the `.model` card
  of a registered OSDI device. A `.model` card goes through it after the
  `pre_` commands of the deck (`inp_osdi_strings()`).
- In the default mode the text between the quotes gets its capitals back
  from the card as it was read, `struct card.line_case`
  (`restore_quoted_case()`), in the deck and in the stored copy. A card
  with a double quote takes that text along when it is copied
  (`inp_deckcopy_oc()`, `expand_section_ref()`), and a line that
  continues one ending in two backslashes gets the `+` in it that the
  card gets, so that the stitched card has one.
- `INPgetStr()` reads a token in quotes to its closing quote, and
  `create_model()` takes a quoted default of an instance parameter as one
  value.
- What stands in quotes and is no text is read as before: an expression
  in braces or with `temper` loses its quotes in `inp_casefix()`
  (`unquote_expressions()`), a number in `INPgetValue()`.

Tests, all in `tests/osdi`: `strparam-quoted.cmd`, `strparam-list.cmd`,
`strparam-instance.cmd` and `strparam-routes.cmd` fail without the change;
`strparam-number.cmd` holds the numbers and expressions in quotes. The rule
for users is in section 4 of `doc/claude/casemode-distinguish-guide.md`.

One thing changes outside OSDI, in the default mode only. The warning for
a node name that a deck spells two ways (issue 0068) reads the same
`line_case`, so it now also sees a card continued with two backslashes and
a library card that has a double quote. The warnings are true, and are
what the same card gives on one line of the deck file. A library card
without a double quote still gives none.

## Still not as written

Checked on the fixed program, 2026-12-11.

1. **A run of blanks, and a tab.** `label="  Lead  Two   Trail  "` arrives
   as `< Lead Two Trail >` and a tab between the quotes as one blank, in
   every case mode and on an instance line too. `inp_remove_ws()` makes
   one blank of several on every card and does not look at quotes.
   Nothing is printed.
2. **A comment ahead of the value that quotes the same words** (default
   mode only). On a card written over several lines,
   `.model Mp strparam   ; "pmos" in small letters is refused` followed
   by `+ kind="PMOS"` gives `Parameter kind is out of bounds!`:
   `restore_quoted_case()` takes the capitals from the first quoted text
   of the card as read that has the same letters, and the card as read
   still has its comments. A comment behind the value is passed over, and
   `casemode=distinguish` is not affected.
3. **A text that comes through a `.param` or a subcircuit parameter**, so
   that the card of the model has a name and no quotes, is lower cased in
   the default mode and cut at its first blank in every mode, as before.
   The rule is for the quoted text on the card.
4. **A quote that is never closed**, last on a card, is taken as the value
   to the end of the card without a message (before, the word behind the
   blank was reported). In the default mode that text is lower cased.
5. **Characters the reader gives a meaning to**, before and after alike:
   `label="Don't Stop"` ends with `Closing "}" not found`, `label="A = B"`
   with `Undefined parameter [b]`; a quote inside the text cannot be
   written; a byte that is not ASCII becomes an underscore, as on every
   card.
6. **A model card with a parenthesis right behind the type**,
   `.model Ma strparam(label="MixedCase PMOS" kind="PMOS")`, loses its
   first parameter (`unrecognized parameter ("MixedCase)`), because
   `create_model()` skips the type with `INPgetNetTok()`, which does not
   stop at `(`. Before the fix the same card lost it in another way. With
   a blank before the parenthesis the card is read whole.
7. **`.libsave`** writes the library as the reader folded it, so the
   saved file has the text in lower case. `listing` shows the folded card
   too; `listing e` shows the text the module gets.

## Older defects met on the way, not changed

- A quoted text with the word `temper` standing between blanks,
  `label="A temper B"`, ends ngspice with a segmentation fault, before and
  after: `inp_temper_compat()` walks back from the word to a `{` that is
  not there. `"temper"`, `"temper rise"` and `"Rise of temper"` arrive
  whole.
- `alter` and `altermod` cannot set a string parameter
  (`alter nq tag = "New Tag"` gives `Error: no such vector "New Tag"`),
  and `print @nq[tag]` cannot read one. `show nq : tag` prints it.
- The text of a string parameter is not freed with the circuit: for a
  deck with one-word texts that is loaded, run and removed twice
  (`remcirc`), valgrind has `definitely lost: 16 bytes in 3 blocks`,
  before and after.

Not run for this change: a build with `--disable-osdi` and the shared
library build.
