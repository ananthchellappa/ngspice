# Issue: the Word `temper` Outside an Expression in Braces Ends ngspice

## Status

Open. Recorded on 2026-12-26 on branch `ver_55` at commit `9ce350239`;
the build that was measured is that of this commit.

Found beside issue 0140, whose file lists a quoted text with the word
`temper` in it under "Not changed". Measured again here: it is not a
matter of quoted texts. A node that is named `temper` is enough.

## Summary

A deck whose resistor, capacitor or subcircuit line has the word
`temper` on it, where the word is not part of an expression in braces,
ends ngspice with a segmentation fault:

    * node named temper
    v1 temper 0 1
    r1 temper 0 1k
    .op
    .end

`ngspice -b` ends with status 139 and prints nothing about the cause.
Upstream ngspice 45.2 does the same.

One deck per run, batch mode; "fork" is the build of `9ce350239`:

| deck | fork | upstream 45.2 |
|---|---|---|
| `v1 temper 0 1`, `r1 temper 0 1k` | status 139 | status 139 |
| `v1 in 0 1`, `r1 in temper 1k`, `c1 temper 0 1n` | status 139 | status 139 |
| `r1 temper out 1k` in a subcircuit with a port `temper` | status 139 | status 139 |
| `v1 temper 0 1`, `i1 temper 0 1m` and nothing else | runs | runs |
| `v1 temper 0 1`, `b1 out 0 v=v(temper)*2`, `r2 out 0 1k` | runs (value not looked at) | runs (value not looked at) |
| node `temperx`, resistor `rtemper` | runs | runs |
| `r1 a 0 r={1k*(1+0.01*(temper-27))}` | runs | runs |

A quoted text for a string parameter, with the module `strparam` of
`tests/osdi/strparam_hs.osdi` on the fork and the code model
`filesource` on upstream:

| text between the quotes | where | result |
|---|---|---|
| `mode temper x` | instance, fork | status 139 |
| `x Temper y` | instance, fork | status 139 |
| `run at temper 27` | instance, fork | status 1, `malloc: can't allocate 18446744073709546655 bytes` |
| `mode temper x` | model card, fork | status 1, a `malloc: can't allocate` message of that kind |
| `mode temper x` | `file=` of a code model, upstream | status 1, `malloc: can't allocate -2017 bytes` |
| `mode=9 temper x` | `file=` of a code model, upstream | status 139 |
| `temper=27 x`, `x temper=27`, `vdd=1.8 temper=27 mode=fast` | instance, fork | arrives as written |
| `a temper`, `temperature=27 x`, `mytemper x y` | instance, fork | arrives as written |

What a run ends with is not the same from run to run: one deck gave
status 139 in three runs and the `malloc` message in a fourth.

## Impact

- A circuit with a node, a subcircuit port or another name `temper` on
  a line of a resistor, a capacitor, a subcircuit instance and so on is
  not run, and nothing says why. `temper` is a likely name for the node
  of a temperature signal.
- A program that keeps one ngspice running (`ngspice -p`, the pipe
  server) loses the process with the deck.
- A text for a string parameter must not have the word between blanks.

## Root Cause

Read from the code; the fault itself was not traced with a debugger.

`inp_temper_compat()` in `src/frontend/inpcom.c` prepares the
expressions of a deck that have `temper` in them. It looks at every
card but comment lines, the elements V, B, I, E, G, F and H, and the
dot commands other than `.model`. Where `search_identifier()` finds the
word, the function takes it to be inside an expression in braces and
goes back to the opening brace:

    while ((*beg_tstr) != '{')
        beg_tstr--;

The loop has no bound. Where no `{` stands in front of the word, it
leaves the card and reads the memory in front of it, until it meets a
byte that is a `{` or a page that is not mapped (status 139). With a
`{` found by chance, the piece "between the last expression and this
one" has its end in front of its beginning, and the copy of it asks for
a negative number of bytes, which is the `malloc` message.

Which forms `search_identifier()` takes for the word (`temper=27` and
`a temper"` are not taken) was not looked into.

## Acceptance Criteria

- The decks of the first table that end with status 139 run, and their
  node voltages are right: `temper` is a name there.
- A quoted text with the word in it reaches the model as written.
- The reader does not read in front of a card: no error of valgrind on
  such a deck.
- An expression in braces with `temper` in it is prepared and computed
  as before, and every test of `tests/regression/temper` passes
  unchanged.
- What `v(temper)` gives in a B source where a node has that name is
  measured and written down.

## Resolution

Open.
