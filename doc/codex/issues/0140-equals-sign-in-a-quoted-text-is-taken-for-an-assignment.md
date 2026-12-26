# Issue: an `=` inside a Quoted Text of a Parameter Is Taken for an Assignment

## Status

Open, recorded on 2026-12-25 on branch `ver_55` at commit `344ec3d4e`
(the build that was measured is that of `1c0efde89`; the commit behind
it changes comments only).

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

## Acceptance Criteria

- A quoted text reaches a Verilog-A module as the deck writes it,
  whatever stands behind an `=` in it: a word, a word that is the name
  of a `.param`, `[`, `<`; on an instance line and on a model card.
- The same for a string parameter of an XSPICE code model.
- An assignment behind the closing quote, on the same card, is treated
  as before: a value that is an expression or the name of a `.param`
  is still computed.
- The texts that arrived as written before still do, and every test of
  `tests/osdi` and of the reader's directories passes unchanged.
- A quote that is not closed does not make the reader read outside the
  card.

## Resolution

Open.
