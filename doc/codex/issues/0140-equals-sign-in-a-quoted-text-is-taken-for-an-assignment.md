# Issue: an `=` inside a Quoted Text of a Parameter Is Taken for an Assignment

## Status

Resolved on 2026-12-26 on branch `ver_55`, on top of commit
`838f9fcc0`: one rule at the head of the loop of
`inp_fix_param_values()` in `src/frontend/inpcom.c`, with the comment
at it. Tests: `tests/osdi/strparam-equals.cmd` with the decks
`strparam-equals.cir` and `strparam-equals-reset.cir`,
`tests/xspice/analog/filesource-equals.cir` with the file
`filesource-equals-mode=fast.txt`, and
`tests/xspice/digital/string-array-equals.cir`. Left as it was, and
written down under Resolution: such a text handed on by a `.param` or a
subcircuit parameter, a text with a blank in it inside a vector in
brackets, and a text with the word `temper` in it.

Recorded on 2026-12-25 on branch `ver_55` at commit `344ec3d4e` (the
build that was measured is that of `1c0efde89`; the commit behind it
changes comments only).

Reported by the session that maintains the compiler (OpenVAF-Reloaded)
from a probe of its own for `$sscanf`, whose decks give a module a text
such as `"w=2.5 n=3 tag=abc"` to read values from. The table under
Summary was measured again here with the module of the tests of this
directory, `tests/osdi/strparam.va`, and is the same as that session's.
Its probe was not run here.

## Summary

A deck that gives a string parameter a quoted text with an `=` in front
of a letter is not run. With the library `strparam_hs.osdi`, whose
module prints the texts it is given:

    .model mn strparam tdue=1n
    n1 s l t mn tag="w=2.5 n=3 tag=abc"

    Error in netlist line no. 4, new internal line no. 3:
    Undefined parameter [abc]
     Expression err: abc"}
    Cannot compute substitute

In `ngspice -p` the question "Numparam expansion errors: Run Spice
anyway? y/n ?" follows, which takes the rest of the standard input for
its answer; in batch mode the run ends with "ERROR: fatal error in
ngspice, exit(1)".

One text per run, on the build of `1c0efde89`:

| where | text between the quotes | result |
|---|---|---|
| instance | `w=2.5 n=3 tag=abc` | not run: `Undefined parameter [abc]` |
| instance | `tag= abc` | not run: `Undefined parameter [abc]` |
| instance | `Tag=Abc9` | not run: `Undefined parameter [abc9]` |
| model card | `vdd=2.5 temp=hot` | not run: `Undefined parameter [hot]` |
| instance | `tag=9abc` | runs, the module prints `<tag=9abc>` |
| instance | `vdd=1.8 temp=27` | runs, the module prints `<vdd=1.8 temp=27>` |
| model card | `vdd=2.5 temp=77` | runs, the module prints `<vdd=2.5 temp=77>` |

So an `=` with a number behind it passes, and one with a word behind it
is taken for the assignment of an expression, anywhere in the text, on
an instance line and on a model card.

It is not a matter of Verilog-A modules alone, and it is older than the
fork: upstream ngspice 45.2 answers a code model
`.model fs filesource (file="tag=abc" ...)` with the same three lines
(`Undefined parameter [abc]`, `Expression err: abc"} ...`), and takes
`file="tag=9abc"` as written ("cannot open file tag=9abc").

## Impact

- A text with `name=word` in it cannot be given to a model at all: a
  list of settings that the module reads with `$sscanf`, a file name
  with an `=`, a label.
- The run is lost, not only the text: no analysis runs, and a command
  file on the standard input of `ngspice -p` is eaten by the question.
- Not measured, and to be looked at with the cure, because the same
  code decides it: a text in which the word behind the `=` is the name
  of a `.param` (the text may then be changed without a message), and a
  text with `=[` or `=<` in it, which that code rewrites as a vector or
  a complex value.

## Root Cause

`inp_fix_param_values()` in `src/frontend/inpcom.c` puts braces around
the value behind every `=` of a card, so that numparam computes it. It
finds the `=` with `find_assignment()`, which knows nothing of quotes.
A value that begins with `"` is among "all cases where no {} have to be
put around selected token" and is left as it is, but the search for the
next `=` goes on right behind the one that was found
(`line = equal_ptr + 1`), which is inside the text. An `=` of the text
is the next assignment. If a digit, a sign with a digit, `.`, `{`,
`true` or `false` stands behind it, it is left alone again, which is
why `"vdd=1.8 temp=27"` arrives as written. Anything else is a token up
to the next blank, with the closing quote if that comes first, and gets
braces: `tag="w=2.5 n=3 tag={abc"}`. Numparam then looks for a
parameter `abc`.

That is one way into a text, and there are two more, because
`find_assignment()` finds every `=` that the search reaches. A model
card may give a parameter without an `=` in front of its value,
`label "vdd=2.5 temp=hot"` or `file "name"` on the card of a code
model: no `=` stands in front of such a text, and the search runs
straight into it. And behind a vector in brackets the search goes on
behind the `=` of the vector, through its elements:
`process_params=["a=b"]`.

## Acceptance Criteria

- A quoted text reaches a Verilog-A module as the deck writes it,
  whatever stands behind an `=` in it: a word, a word that is the name
  of a `.param`, `[`, `<`; on an instance line and on a model card,
  and on a model card also where no `=` stands in front of the text.
- The same for a string parameter of an XSPICE code model.
- An assignment behind the closing quote, on the same card, is treated
  as before: a value that is an expression or the name of a `.param`
  is still computed.
- The texts that arrived as written before still do, and every test of
  `tests/osdi` and of the reader's directories passes unchanged.
- A quote that is not closed does not make the reader read outside the
  card.

## Resolution

### What is changed

- `src/frontend/inpcom.c`, `inp_fix_param_values()`, at the head of
  the loop over the assignments of a card: the double quotes of the
  card in front of the `=` that `find_assignment()` found are counted.
  Where their number is odd and one more double quote follows, the `=`
  is inside a text. Nothing is done with it, and the search for the
  next assignment goes on behind that quote. The count goes on from
  the `=` before (two local variables, `counted` and `in_text`), so
  the card is passed once; the branches that write the card anew
  leave it as it is up to their `=`.
- Why the quotes of the card are counted, and not the value behind
  the `=` looked at. A rule "a value that begins with a double quote
  ends at the next one, and the search goes on behind it" keeps the
  search out of a text that stands behind an `=`, and out of no other:
  not out of `label "vdd=2.5 temp=hot"`, not out of an element of a
  vector. And where the search is inside such a text and the `=` is
  its last letter, the quote behind the `=` closes the text; taken for
  an opening one, everything up to the next quote of the card is
  passed over. Measured on a build with that rule:
  `.model Mn strparam label "a=" tdue=per kind="NMOS"` gave
  `unrecognized parameter (per) - ignored` and `@mn[tdue]` 0, where
  the build before the change has 3e-09; and
  `.model dp d_process (process_params=["--gain="] clk_delay=td
  process_file="none")` gave `MIF-ERROR - model: dp - Bad real value`,
  where the build before the change reads the card. Both are in the
  tests now.
- The closing quote is the next double quote. That is where every
  reader of the card ends the text: `INPgetStr()` for a string
  parameter, `create_model()` in `inpgmod.c` for a text of the
  instance on a model card, `INPgetOsdiArray()` for the values of an
  array in quotes, `get_string()` of `MIFgetValue()` for a code model,
  and
  `remove_ws()`, `restore_quoted_case()` and `unquote_expressions()`
  in the front end. None of them knows an escaped quote, so none is
  made here: a backslash in front of the closing quote is the last
  letter of the text (`tag="p=dir\"` arrives as `p=dir\`), and
  `label="a\"b=c"` is the text `a\` with `b=c"` behind it, refused as
  before. Only the stripper of end-of-line comments skips a quote
  behind a backslash.
- A quote that is never closed is left as it was: where no double
  quote follows the `=`, the `=` is treated as every other.
  `strchr()` ends at the end of the card, so nothing is read outside
  it. What such a card gives is unchanged: `tag="open a=per` is the
  text `open a=` with the value of `per` behind it, the rest of the
  card. Where other texts follow a quote that is never closed, the
  quotes pair off from the beginning of the card, as the readers pair
  them: `label="open a=per kind="NMOS"` is the text
  `open a=per kind=`, which now arrives as written, and `NMOS"` behind
  it is an unrecognized parameter as before.
- Nothing else is changed. `find_assignment()` and its other callers
  are as they were, and so are the branches for a value that is left
  alone, a vector, a complex value and an expression. A card without
  a double quote goes through the same statements as before with the
  same result; one with double quotes differs only where an `=` that
  `find_assignment()` takes for an assignment stands between an
  odd-numbered double quote of the card and the next one. Outside a
  control section, the decks of `tests/` and `examples/` have one
  such card apart from the new tests (a scan with `awk` that joins
  the continuation lines): `sim_args=["./mc.so" "-gTarget=4500"]` in
  `examples/xspice/ghdl/mc.cir`, with a number behind the `=`, which
  was left alone before and reaches the model as before (probed).

The function keeps nothing between two cards or two decks: the place
where the search goes on and the count of the quotes are local
variables. A `reset` does not run it again: it parses the copy of the
deck that `inp_readall()` left (`mc_deck`, made in `inp.c` from what
`inp_readall()` returns), and that copy has been through the function
once and carries its braces, `tdue={per}` behind a text that is whole
(looked at with `set ngdebug`, file `debug-out-mc.txt`). So a second
deck, a `reset` and the shared library's `ngSpice_Reset` find nothing
left behind.

### Measured

"Before" is the build of `1c0efde89` (sha256 `b66d019c...`), "with the
cure" the build of the changed source. `ngspice -p`,
`set num_threads = 1`, the module `strparam` of `strparam_hs.osdi`;
one text per run, but for `Mode= Fast`, `v=[per 2] w=[ a b ]` and
`p=dir\`, whose "before" is the message for their card in the deck of
the test. The default case mode; with `casemode=preserve` and
`casemode=distinguish` the texts arrive as written too.

| where | text between the quotes | before | with the cure |
|---|---|---|---|
| instance | `w=2.5 n=3 tag=abc` | not run: `Undefined parameter [abc]` | as written |
| instance | `tag= abc` | not run: `Undefined parameter [abc]` | as written |
| instance | `Tag=Abc9` | not run: `Undefined parameter [abc9]` | as written |
| model card | `vdd=2.5 temp=hot` | not run: `Undefined parameter [hot]` | as written |
| model card | `Mode= Fast` | not run: `Undefined parameter [fast]` | as written |
| instance | `a=per b`, `.param per=2n` | runs, the module prints `<a=    2.000000000000000e-09     b>` | as written |
| instance | `a=per` | not run: `Syntax error: letter ["]`, `Expression err: per"}` | as written |
| instance | `v=[abc per] c`, `.param abc=7` | runs, `<v=[    7.000000000000000e+00        2.000000000000000e-09    ]  c>` | as written |
| instance | `z=<abc per> c` | runs, `<z=<    7.000000000000000e+00        2.000000000000000e-09    >  c>` | as written |
| model card | `v=[per 2] w=[ a b ]` | not run: `Undefined parameter [a]` | as written |
| instance | `mode=temper` | not run: `Undefined parameter [temper]` | as written |
| instance | `p=dir\` | not run: `Undefined parameter [dir]` | as written |
| instance | `tag=9abc`, `vdd=1.8 temp=27`, `b=` | as written | as written |
| instance | `open a=per`, never closed | `<open a=    2.000000000000000e-09   >` | the same |
| model card | `a\"b=c` | not run: `Undefined parameter [c]` | the same |
| model card, no `=` in front: `label "..."` | `vdd=2.5 temp=hot` | not run: `Undefined parameter [hot]` | as written |
| model card, no `=` in front | `rise=per fall`, `.param per=3n` | runs, the module prints `<rise=    3.000000000000000e-09     fall>` | as written |
| model card, no `=` in front | `vdd=2.5 temp=27`, `a=` | as written | as written |

So the text with the name of a `.param` behind an `=` was changed
without a message, and what stood in brackets or angle brackets behind
an `=` was rewritten with the values of the parameters and one blank
more.

An assignment behind the text: `.model Mn strparam label="a=b c=d"
tdue=per` with `.param per=3n` was not run before
(`Undefined parameter [b]`). With the cure `@mn[tdue]` is 3e-09 and
the instance prints in a transient of 4 ns; with `tdue=per*2` on the
card of another model `@ml[tdue]` is 6e-09 and its instance prints
nothing there. Behind a text that ends with an `=`,
`.model Me strparam label "a=" tdue=per kind="NMOS"`, `@me[tdue]` is
3e-09 before and with the cure (see "What is changed" for the rule
that lost it).

A code model: `.model fs filesource
(file="filesource-equals-mode=fast.txt" amplscale=[sc] amploffset=[0])`
with `.param sc=3` was not run before
(`Undefined parameter [fast.txt]`, `Expression err: fast.txt"}
amplscale=[{sc}]  amploffset=[0] )`). With the cure the file is found
and the output is three times its values, to 1e-9 V at every row of a
transient. The same card with `file "filesource-equals-mode=fast.txt"`,
no `=` in front of the name, was not run before either
(`Undefined parameter [fast.txt]`) and gives the same output with the
cure.

An array of texts of a code model, read back with `showmod` (no
analysis, so `d_process` starts no program):

| `process_params=` | before | with the cure |
|---|---|---|
| `["a=b"]` | not run: `Undefined parameter [b]` | the model holds `a=b` |
| `["--gain=" "--mode=fast"]`, `clk_delay=td` behind it | not run: `Undefined parameter [fast]` | `--gain=` and `--mode=fast`, `clk_delay` 2e-09 |
| `["--gain="]`, `clk_delay=td` behind it | `--gain=`, `clk_delay` 2e-09 | the same |
| `["a=9" "cd"]` | `a=9` and `cd` | the same |
| `["c d"]`, `["a=b c"]` | not run: `Undefined parameter [d]`, `[b]` | not run: `Undefined parameter [d]`, `[c]` ("Not changed" 2) |

Cards that come another way are cured with it, because they pass the
function when they are in the deck: a model card and an instance line
of a subcircuit in a `.lib` section and those of an `.include` file
(not run before, as written with the cure; probes, not tests).

### Tests

- `tests/osdi/strparam-equals.cmd`: `strparam-equals.cir` in the
  default case mode and with `casemode=distinguish`, and
  `strparam-equals-reset.cir` parsed once more by `reset` before its
  only transient. The texts of the table on model cards and instance
  lines, the two cards with an assignment behind the text (read back,
  and by what prints in 4 ns), the backslash and the quote that is
  never closed; three model cards that give the text without an `=`
  in front of it (`Mx`, `My`, and `Me`, whose text ends with an `=`
  and has `tdue=per` behind it, read back as 3 ns). Each printed line
  once (`.once`); no message of numparam or of the model parser
  (`.absent`). It fails on the build before the change: the deck is
  not loaded, status 1. The `reset` part holds that the copy of the
  deck parses again with its texts whole; it does not pass the
  function a second time.
- `tests/xspice/analog/filesource-equals.cir`: the code model above,
  with and without an `=` in front of the name of the file.
  It stands in that directory because its driver is `check.sh` with
  the `spinit` that configure writes there, which names the build's
  `analog.cm` (the model `filesource` is in it), and because the
  driver hands the deck by its path, so the file beside the deck is
  found. `tests/regression/parser` has the `spinit` that loads no code
  model and is entered in a build without XSPICE too;
  `tests/xspice/digital` loads `digital.cm` only. It fails on the
  build before the change: the deck is not run.
- `tests/xspice/digital/string-array-equals.cir`: the array
  `process_params=["--gain=" "--mode=fast"]` of a `d_process` model
  with `clk_delay=td` behind it. The delay is read back as 2 ns and
  `showmod` prints the two texts; no analysis is run. It fails on the
  build before the change (`Undefined parameter [fast]`). Its
  reference was written by hand before the change and is what the
  changed build prints.
- The references `tests/xspice/analog/filesource-equals.out` and
  `tests/xspice/digital/string-array-equals.out` are hidden by
  `tests/.gitignore` (`*.out`) and have to be added with `git add -f`.
- `make -k check` on the changed build: `tests/osdi` 181 PASS;
  `tests/regression` lib-processing 11, parser 5, subckt-processing 2,
  func 1, model 14, misc 67, sens 4, temper 17, infotimes 25, pipe 109
  and the known FAIL `resource-keyword-case.cmd`, pz 1, stb 59, probe
  14, case 130, casedist 44, case-lt 8, case-pspice 8, exitstatus 79,
  rng 22, opserver 10, pipeserver 24, userinit 1, runlog 23, features
  33; `tests/xspice` analog 5, digital 14, case 21, casedist 18;
  `tests/lint` 2. `tests/general` is not a directory of `make check`
  and its eight references are out of date: its eight decks were run
  by hand on the build before the change and on the changed build,
  and the filtered output, the error output and the exit status of
  each are the same from both.
- The whole suite, `make -k check` in the build tree, on the changed
  build: 965 PASS and that one FAIL.

### Not changed

Each of these was probed before and with the cure, one deck per run,
with the module `strparam` and, for the second, the code model
`d_process`; the cards that matter are quoted.

1. A text handed on by a parameter of numparam. `.param tx="k=abc"`
   with `tag=tx` on an instance line, `x1 s l t cell tx="w=abc"` for a
   subcircuit parameter, and `.subckt cell sel lab tg params:
   tx="k=abc"`. Before: not run, a message of numparam
   (`Expression err: "k={abc"`). With the cure the first two end as
   the same texts with a number behind the `=` always did
   (`tx="k=9"`): numparam puts the text into the instance line without
   its quotes, `tag=  k=abc`, and the parser reads `abc` as a
   parameter: `unknown parameter (abc)`, the circuit is not parsed.
   The third ends as `tx="k=9"` did: numparam counts the `=` of the
   default text among the formal parameters of the `.subckt` line
   (`Mismatch: 2 formal but 1 actual params.`). A text with a blank
   and no `=` is cut the same way. The cause is in numparam and in
   `inp_get_params()`, not in `inp_fix_param_values()`. A text without
   blank and `=` goes through (`tx="plain"`).
2. A text with a blank in it inside a vector in brackets, for an
   array of texts of a code model: `process_params=["c d"]` of
   `d_process` is not run (`Undefined parameter [d]`), and so is
   `["a=b c"]` (`Undefined parameter [c]`), before and with the cure.
   The branch for a vector cuts the vector at every blank with
   `gettok()`, also inside a text, and the second piece gets braces.
   Behind this stage `inp_casefix()` makes blanks of the quotes on the
   card of a code model, so a text with a blank cannot be one element
   there in any case. A text without a blank is an element as written,
   with or without an `=` in it (the table under Measured). No module
   of `tests/osdi` has an array of texts.
3. A `.param` card whose text has an `=` and the word `temper` or a
   call of `gauss` between blanks: `.param tx="k=abc temper x"` and
   `.param tx="k=abc gauss(1,2,3)"` end ngspice with
   `ERROR: internal error on line ...` (`inp_fix_temper_in_param()`,
   `inp_fix_agauss_in_param()`: a second `=` on a `.param` card that
   has such a word). Before and with the cure. The second function is
   called for `agauss`, `unif`, `aunif` and `limit` too (read, not
   run). Issue 0141 cures nothing of this: a `.param` card whose text
   has the word `temper` ends ngspice as before, with this message or
   with one of numparam (issue 0141, "Not changed" 2).
4. A text with the word `temper` between blanks on an instance line
   ends ngspice with a segmentation fault, status 139, with or without
   an `=`: `tag="mode temper x"`. `inp_temper_compat()` goes back from
   the word to an opening brace, which a text does not have, and
   leaves the card (read from the code, not traced). Older than this
   issue and not a matter of `=`: `tag="mode=9 temper x"` ends the
   same way. With an `=` and a word (`tag="mode=fast temper x"`) the
   run ended before the cure with `malloc: can't allocate
   18446744073709551610 bytes`, status 1, where the text had the
   braces of the reader in it; with the cure it ends as the other
   texts with that word do, status 139 in most runs. What it ends
   with is not the same from run to run: of four runs of one deck
   in batch mode on the changed build, three ended with status 139
   and one with a `malloc: can't allocate` message and status 1. On
   a model card (`label="mode temper x"`) the end is such a
   message, before and with the cure. Upstream ngspice 45.2 has
   both ends with a code model: `file="mode temper x"` gives
   `malloc: can't allocate -2017 bytes`, and
   `file="mode=9 temper x"` status 139. `tag="mode=temper"` and
   `tag="mode temper"`, where a quote stands behind the word, arrive
   as written. Cured by issue 0141: a text with the word arrives as
   written, on an instance line, on a model card and as the file name
   of a code model, with or without an `=` in it
   (`tests/osdi/strparam-temper.cmd`).
5. What stands in braces inside a text is an expression, as before:
   `tag="a={per} b"` arrives as `a=    2.000000000000000e-09     b`,
   before and with the cure. A text that is one expression in braces
   loses its quotes (`unquote_expressions()`; read, and held by
   `tests/osdi/strparam-number.cmd`). Since issue 0141 a text that
   merely has the word `temper` keeps its quotes, and an expression
   with the word in quotes loses them in `inp_temper_compat()`.
6. An instance line takes no parameter without an `=`:
   `n1 s l t Mn tag "w=9"` was and is refused by the parser
   (`Unable to find definition of model tag`, the circuit is not
   parsed). `tag "w=abc"` got numparam's message before
   (`Undefined parameter [abc]`) and ends as `tag "w=9"` with the
   cure.
