# Issue: the Word `temper` Outside an Expression in Braces Ends ngspice

## Status

Resolved on 2026-12-26 on branch `ver_55`, on top of commit
`40782abd2`. `inp_temper_compat()` in `src/frontend/inpcom.c` takes the
word for a part of an expression only where a brace is open in front of
it on the card (`open_brace_before()`) and is closed behind it, and
takes the quotes of an expression in quotes itself
(`quoted_text_number()`, `unquote_text()`); `unquote_expressions()` in
the same file no longer looks for the word; `inp_compat()` there looks
for the word on the line of an F or H source only behind the name of
the controlling source (`gain_of_fh_line()`); `inp_parse_temper()` in
`src/frontend/inp.c` passes over a word between double quotes. Tests:
`temper-name-node.cir`, `temper-name-port.cir`,
`temper-name-model.cir`, `temper-name-expr.cir` and
`temper-name-source.cir` in `tests/regression/temper`,
`temper-brace-open.cir` and `temper-brace-open-text.cir` in
`tests/regression/exitstatus`, and `tests/osdi/strparam-temper.cmd`
with the decks `strparam-temper.cir` and `strparam-temper-reset.cir`.
Left as it was, and written down under Resolution: a resistor,
capacitor or inductor line whose model is named `temper`, a `.param`
card whose text has the word, the `m=` of an F line whose gain is an
expression with the word, and a text that holds an expression with the
word and more besides.

Recorded on 2026-12-26 on branch `ver_55` at commit `9ce350239`;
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

Looked into, and traced, when the cure was made:

- `search_identifier()` takes the word where the letter in front of it
  is the beginning of the card, a blank, one of `+-*/()<>?:|&^!%\` or
  one of `=`, `,`, `{`, and the letter behind it is the end of the
  card, a blank, one of those arithmetic letters, `,` or `}`. A double
  quote and an `=` behind the word are none of them: `"temper x"`,
  `"x temper"` and `temper=27` were never taken, and `" temper x"` and
  `"x temper "` were.
- Under valgrind the build of `9ce350239` reports for the deck above
  `Invalid read of size 1` at an address that `is 1 bytes before a
  block of size 15`: the block is the card `r1 temper 0 1k`, 14 letters
  and its end. The instruction is the comparison with `{` of that loop,
  line 8938 of `src/frontend/inpcom.c` at `40782abd2`, in
  `inp_temper_compat()`, which the compiler has put into
  `inp_readall_cards()`. The build is stripped, so valgrind names no
  function; the source as it was before the change was compiled once
  more as one object with line information, and the instructions of
  the report (`sub $0x1,%rbp`, `cmpb $0x7b,0x0(%rbp)`, `jne`, and
  behind them the call of `gettok_char()` with `}`) are those of that
  line there, byte for byte.
- The second report of the same run is a read at address 0 in
  `inp_modify_exp()`: the loop has met a `{` somewhere in the memory in
  front of the card, `gettok_char()` finds no `}` that closes it and
  returns NULL, and `inp_modify_exp(NULL)` reads it. That is the
  segmentation fault where the memory in front of the card is mapped.
- A second function took the word in a text for an expression, and the
  fault above hid it: `unquote_expressions()`, which `inp_casefix()`
  calls for the cards of a Verilog-A module, dropped the quotes of
  every text in which `search_identifier()` finds the word, on the
  understanding that `inp_temper_compat()` has taken the braces of an
  expression there. Measured in the compatibility mode `s3`, in which
  `inp_temper_compat()` is not run: `tag="mode temper x"` gave
  `n1 s l t mn tag= mode temper x`, `unknown parameter (temper)`,
  `Error: circuit not parsed.` on the build of `9ce350239`.
- A third did the same behind it: `inp_parse_temper()` in
  `src/frontend/inp.c`, which looks for the word on every card of a
  deck that has an expression with `temper`, and on every card of the
  copy of a deck that `reset` parses, goes back from the word to the
  `=` in front of it and takes what stands behind that `=` for an
  expression. A name stands in front of the first `=` of its card and
  is passed over. A word of a text stands behind one.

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

### What is changed

- `src/frontend/inpcom.c`, `inp_temper_compat()`: the way back from the
  word to the opening brace is the new `open_brace_before()`. It goes
  back from the word no further than the place where the expression
  that was taken last ended, at first the beginning of the card, and
  counts the braces that are closed on the way, so that it finds the
  brace that is open at the word. Where none is open, the word is a
  name or a word of a text: the search goes on behind it, the piece of
  the card is copied as it stands, and the function does not report an
  expression with `temper` for it.
- For every card that was prepared before, the brace is the one the old
  loop found, and the card is put together by the same statements. The
  old loop went to the nearest `{` in front of the word. Wherever the
  old code got through, that is the open one: where a `}` stood
  between the two (`area={2} temper`), or where the brace stood in
  front of the expression taken last, the piece between two
  expressions had its end in front of its beginning and ngspice ended
  with the `malloc` message.
- The same function, a brace that is opened in front of the word and
  never closed (`area={2*temper`, `tag="x { temper y"`).
  `gettok_char()` finds no closing brace and returns NULL, and
  `inp_modify_exp()` read that at address 0: status 139, on upstream
  45.2 as well. Such a brace holds no expression. The search of the
  card ends there, what is left of the card is copied as it stands,
  the function reports no expression with `temper` for it, and
  numparam, which reads the braces of a card next, refuses the card as
  it refuses the same card with another word.
- `inp_compat()` in the same file, the branches for the F and the H
  source. A source that is controlled by a current is made a B source
  where its gain is an expression with `temper`, and the word was
  looked for on the whole line. A net named `temper` was enough: the
  line `f1 0 temper vs 2 m=3` became `f1 0 temper vbf1 -1`,
  `bf1 f1_int1 0 i= i(vs) * ( 2 )` and `vbf1 f1_int1 0 dc 0`, and its
  `m=3` was lost on the way. The word is now looked for behind the
  first four words of the line (`gain_of_fh_line()`): the name of the
  source, its two nets and the name of the controlling source, which
  are the words that the branch itself takes off the line before it
  reads the gain. A line whose gain has the word is made a B source as
  before, whatever its nets are named.
- The same function, an expression in quotes
  (`tdue="{temper*1n+1u}"`). On the card of a Verilog-A module (N) and
  on a model card it loses its quotes here, when the card is put
  together again (`quoted_text_number()`, `unquote_text()`), because
  only this function knows that the word belongs to an expression.
  `unquote_expressions()` did it before, by looking for the word in
  every text; it now keeps to its other rule, a text that is one
  expression in braces and no more. So a text that merely has the word
  keeps its quotes. The quotes pair off from the beginning of the
  card, as in `unquote_expressions()`, and they are made blanks in the
  card that is put together, so the bytes between them are those of
  before.
- `src/frontend/inp.c`, `inp_parse_temper()`: a word between two double
  quotes is passed over, and the search goes on behind the closing
  quote. The cards that still have quotes there are those of a
  Verilog-A module and the file name of a code model; an expression in
  quotes has lost them. The parse entry is now made behind the two
  tests that pass over a word, where it was made in front of them and
  lost for every name.
- What the caller does with the result. `inp_readall()` hands it to
  `inp_spsource()`, which calls `inp_parse_temper()` only where it is
  true. A deck that has the word only as a name or in a text now gives
  false and is not searched. `reset`, and the other two ways that parse
  the stored copy of a deck, set it to true without asking, so
  `inp_parse_temper()` runs over names and texts there in any case:
  the tests do both.
- Nothing is kept between two cards or two decks: every new variable
  is local to one card. A `reset` parses the stored copy, which has
  been through `inp_temper_compat()` once and is not passed through it
  again; the shared library's `ngSpice_Reset` finds nothing left
  behind.

### Measured

"Before" is the build of `9ce350239` (sha256 `ba09f2ed...`), "with the
cure" the build of the changed source. One deck per run, batch mode
unless a command file is named; `set num_threads=1`.

| deck | before | with the cure |
|---|---|---|
| `v1 temper 0 1`, `r1 temper 0 1k`, `.op` | status 139 | `temper 1.000000e+00` |
| `r1 in temper 1k`, `r2 temper 0 3k`, `c1 temper 0 1n` | status 139 | `v(temper) = 7.500000e-01` |
| `r1 temper out 1k` in a subcircuit with a port `temper` | status 139 | `v(mid) = 7.500000e-01` |
| `x1 in mid temper`, `.subckt temper a b` | status 139 | `v(mid) = 7.500000e-01` |
| `d1 a 0 temper`, `.model temper d (is=1e-14 n=1)`, 1 mA | status 139 | `v(a) = 6.551180e-01` |
| `v1 temper 0 1`, `x1 temper mid sen` | status 139 | `v(mid) = 7.500000e-01` |
| `r1 in temper rt`, `.model rt r (r={1k*(1+0.01*(x-27))})`, `.param x=temper`, over 1 kOhm | `malloc: can't allocate 18446744073709550720 bytes`, status 1 (another number in another run) | 0.5 V, and 0.3333333 V with `option temp=127` |
| `r1 in temper r={1k*(1+0.01*(temper-27))}` over 1 kOhm | status 139 in one run, such a `malloc` message in another | 0.5 V, and 0.3333333 V at 127 degrees |
| `d1 temper 0 dt area={1+(temper-27)/10}` | status 139 | the voltage of a diode of area 1 at 27 degrees and of area 11 at 127 (the test) |
| `d1 a 0 dt area={2} temper` | `malloc: can't allocate 18446744073709551613 bytes`, status 1 | `unknown parameter (temper)`, the circuit is not parsed |
| `.model temper d (...)` and no instance of it | ran, in two runs of two | runs |
| `r1 in mid r=temper` over 81 Ohm | 0.75 V: 27 Ohm | the same |
| `.param x=temper`, `r2 b 0 r={x*100}` under 1 kOhm | `v(b) = 7.297297e-01` | the same |
| `f1 0 temper vs 2 m=3`, `r1 temper 0 100`, 1 mA in `vs` | status 139 | `v(temper) = 6.000000e-01`, as on a net `tempus` |
| the same with `vm temper 0 0` in the place of `r1` | `i(vm) = 2.000000e-03`, `@f1[gain] = -1`, where the twin on a net `tempus` has 6 mA (upstream 45.2 the same) | `i(vm) = 6.000000e-03`, `@f1[gain] = 6` and `@f1[m] = 3`, as the twin |
| `h1 temper 0 vs 1k` | 1 V, `@h1[gain] = -1`: made a B source (upstream 45.2 the same) | 1 V, `@h1[gain] = 1000`: the line as written |
| `f1 0 temper vs {temper/27}`, `r1 temper 0 100`, `h1 hout 0 vs {temper*10}` | status 139 | 0.1 V and 0.27 V at 27 degrees, 0.4703704 V and 1.27 V at 127: the numbers of the deck with the net named `tempus` on the build before |
| `d1 a 0 dt area={2*temper` | status 139 (upstream 45.2 the same) | `Closing "}" not found in line fragment`, `{2*temper.`, status 1, as the card with another word |
| `d1 a 0 dt area={1+(temper-27)/10} m={2*temper` | status 139 | the same two lines, status 1 |

What `v(temper)` is in a B source: the voltage of the net of that name,
never the temperature. With `v1 temper 0 2`, `b1 out 0 v=v(temper)*2`
and `b2 out2 0 v=temper*2`: `v(out)` is 4 V at 27 and at 127 degrees,
`v(out2)` 54 V and 254 V. `v(a,temper)`, the controlling nets of an E
and a G source and `vol='v(temper)*4'` read the net as well. Where no
net has the name, `v(temper)` makes one that nothing drives (`op
simulation(s) aborted`). The same on both builds; the reader does not
touch a B line.

The names `TEMPER` and `Temper` (`r1 in TEMPER 1k`, a port `TEMPER`,
and `area={1+(TEMPER-27)/10}` beside them), `ngspice -p`: status 139
before, in the default case mode already. With the cure the net is
`temper` in the default mode and `TEMPER` or `Temper` with
`casemode=distinguish`, the divider has 0.75 V in both, and the word in
the braces is the temperature in both (the keyword is found in any
case, as before).

In one `ngspice -p`: the first deck, `reset`, `op`, `reset`, `op`, a
second deck with a port `temper`, `reset`, `op`, a third with a net
`temper` and an expression on one card, `reset`, `op`: the values of
the table each time, status 0. Before: status 139 at the first
`source`. And for the F source: the deck with `f1 0 temper vs 2 m=3`
and `r1 temper 0 100`, `op`, `reset`, `op`, the deck with
`f1 0 temper vs {temper/27}`, `op`, `reset`, `option temp=127`, `op`,
and the first deck again: 0.6 V with a gain of 6 and an m of 3 each
time, and 0.1 V and 0.4703704 V for the second, status 0.

A quoted text, with the module `strparam` of
`tests/osdi/strparam_hs.osdi`, `ngspice -p`:

| text between the quotes | where | before | with the cure |
|---|---|---|---|
| `mode temper x`, `x Temper y`, `run at temper 27` | instance | status 139 | as written |
| `mode  temper  x` (two blanks) | instance | status 139 | as written, with both |
| `a temper ` (a blank at the end) | instance | status 139 | as written |
| `temper x`, `x temper` | instance | as written | as written |
| `mode temper x` | model card | status 139 | as written |
| `Mode  Temper  X`, no `=` in front | model card | status 139 | as written |
| `at temper now`, `tdue={temper*1n+1u}` behind it | model card | `malloc: can't allocate 18446744073709551583 bytes`, status 1 | as written, `@mn[tdue] = 1.027000e-06` |
| `a temper b`, `tdue="{temper*1n+1u}"` behind it | model card | such a `malloc` message | as written, `@mn[tdue] = 1.027000e-06` |
| `c temper d`, `tdue="{temper*1n+1u}"` in front | model card | such a `malloc` message | as written, `@mn[tdue] = 1.027000e-06` |
| `mode temper x`, mode `s3` | instance | `unknown parameter (temper)`, not parsed | as written |
| `{a} temper b`, `.param a=5` | instance | such a `malloc` message | `    5.000000000000000e+00     temper b` |
| `mode=9 temper x`, `mode=fast temper x` | instance | status 139 | as written |
| `vdd=2.5 temper mode=hot`, `k=abc Temper  x=y` | model card | status 139 | as written |
| `mode temper x`, `mode=9 temper x`, `file=` of the code model `filesource` | model card | status 139 | `cannot open file mode temper x`, `cannot open file mode=9 temper x` |
| `run temper x.txt`, `file=` of that code model | model card | status 139 | `cannot open file run temper x.txt` |
| `run temper.txt`, `file=` of that code model | model card | `cannot open file run temper.txt`: a dot behind the word, never taken | the same |
| `x { temper y`, a brace that is never closed | instance | status 139 | `Closing "}" not found in line fragment`, `{ temper y".`, status 1, as `x { tempus y` on both builds |

valgrind (`valgrind --error-limit=no ngspice -b -n deck`), five decks:
a net on a resistor line; a port, an element on it and a capacitor on a
net; a text on an instance line and on a model card; a text beside an
expression with `temper` on both; a subcircuit and a diode model of
that name.

| deck | before | with the cure |
|---|---|---|
| net on a resistor line | status 139, `ERROR SUMMARY: 1475 errors from 2 contexts` | status 0, `ERROR SUMMARY: 0 errors from 0 contexts` |
| port, element, capacitor | status 139, `2715 errors from 2 contexts` | status 0, `0 errors from 0 contexts` |
| text, instance and model | status 139, `1200 errors from 2 contexts` | status 0, `0 errors from 0 contexts` |
| text beside an expression | status 1, `107 errors from 9 contexts` | status 0, `0 errors from 0 contexts` |
| subcircuit and model name | status 139, `1501 errors from 2 contexts` | status 0, `0 errors from 0 contexts` |

The two contexts are the read in front of the card and the read at
address 0 (Root Cause). The nine of the fourth deck are the read in
front of the card (`1 bytes before a block of size 61`), seven reads
in a block that was freed, where the loop met a `{`, and `Argument
'nmemb' of function calloc has a fishy (possibly negative) value:
-81`, the copy of a piece whose end is in front of its beginning; the
run ends with `malloc: can't allocate 18446744073709551535 bytes`.

Three more decks, for the brace that is never closed and for the F
source: `d1 a 0 dt area={2*temper`; `tag="x { temper y"` on an instance
line; and `f1 0 temper vs 2 m=3` with `r1 temper 0 100`.

| deck | before | with the cure |
|---|---|---|
| unclosed brace on a diode line | status 139, `ERROR SUMMARY: 1 errors from 1 contexts` | status 1, `ERROR SUMMARY: 0 errors from 0 contexts` |
| unclosed brace in a text | status 139, `1 errors from 1 contexts` | status 1, `0 errors from 0 contexts` |
| F source into a net `temper` | not run under valgrind (status 139 without it, the resistor line) | status 0, `0 errors from 0 contexts` |

The one context of the first two is `Invalid read of size 1`, `Address
0x0 is not stack'd, malloc'd or (recently) free'd`: the brace is found
on the card, nothing is read in front of it, and the read is that of
`inp_modify_exp(NULL)`. The deck of `temper-name-source.cir` has 0
errors too, and the five decks of the table above have 0 errors each on
the build that has all of this.

What is prepared as before. The reader writes the deck as it leaves
`inp_readall()`, as it is after numparam and as it is parsed into three
files when `ngdebug` is set. All 50 decks of `tests/` and `examples/`
that have the word outside a comment (the new tests aside) were loaded
so on both builds, without their `.control` sections. 49 give the same
three files, byte for byte. The one that differs is
`tests/osdi/strparam-number.cir`, in the first file only and only in
the two quotes of `tdue="{temper*1n+1u}"`, which are blanks there now
and became blanks one stage later before. And a card on which the word
is a name or a word of a text is prepared as the same card with another
word is on the build before: the decks of the new tests with `tempus`
in the place of the name or the text word, loaded on the build before,
give the three files of the decks as written on the changed build, but
for the same two quotes of the two quoted expressions of
`strparam-temper.cir`. The 17 older decks of
`tests/regression/temper`, run in batch mode on both builds, print the
same 1137 lines (the lines of the run log and the dates aside), with
status 0. Both comparisons were made again on the build that also has
the change of the F and H branch and of the brace that is never
closed: the same 49 decks give the same three files and the one
differs in the same two quotes, among them the four decks of
`tests/regression/case` with an F or H line whose gain is an
expression with `temper` (`compat-f-temper-case.cir` and its three
neighbours); and the 17 decks print the same lines, with status 0.

### Tests

- `tests/regression/temper/temper-name-node.cir`: a net `temper` on two
  resistor lines and a capacitor line; the tap of the divider at the
  operating point, and at 1 kHz, where it has its value only with the
  capacitor on the net.
- `temper-name-port.cir`: a subcircuit with a port `temper` and a
  resistor on it, and one with an inner net `temper` with two resistors
  and a capacitor on it; three voltages.
- `temper-name-model.cir`: a subcircuit named `temper` and a diode
  model named `temper`; the divider, and the diode against one of a
  model with the same card and another name.
- `temper-name-expr.cir`: a net `temper` on the line of a diode whose
  area is an expression with `temper`, with a model card whose
  saturation current is one; against diodes with the numbers of 27 and
  of 127 degrees, at those temperatures.
- `temper-name-source.cir`: an F source with a gain of 2 and `m=3`
  into a net `temper`, beside its twin into a net `tempus` (0.6 V on
  each, and the gain of 6 and the m of 3 that such a line reports:
  ngspice keeps the gain times m); an H source on a port `temper` of a
  subcircuit (2 V, and its gain of 2 kOhm); and an F source into a
  port `temper` whose gain is `{temper/27}`, at 27 and at 127 degrees.
  On a build that has the change of `inp_temper_compat()` and not that
  of `inp_compat()` it fails with `the net temper is off 0.6 V by 0.4
  and off the net tempus by 0.4, f1 reports the gain -1 and m 0` and
  `the H source on the port temper has the gain -1`.
- Each asserts values that only a run to its end prints, with `quit 1`
  on a miss and the INFO lines in its reference. All five fail on the
  build before: `Segmentation fault`, and none of the lines of the
  reference. The first four pass on the build before with the name
  changed to another word, so it is the name that fails them. The
  references (`*.out`) are hidden by `tests/.gitignore` and have to be
  added with `git add -f`.
- `tests/regression/exitstatus/temper-brace-open.cir` and, in a build
  with OSDI, `temper-brace-open-text.cir`: the brace that is never
  closed, in a value of a diode line and in a text on the line of a
  Verilog-A module. Each asserts status 1 and the lines of numparam on
  the standard error, which are those of the same card with another
  word. On the build before, and on a build that has only the change
  of the way back to the brace, both fail with `rc=139 is 128+11,
  SIGSEGV`. The text stands there and not in `tests/osdi`, whose
  driver asks for status 0: numparam ends the run.
- `tests/osdi/strparam-temper.cmd`: `strparam-temper.cir` in the
  default case mode and with `casemode=distinguish`, and
  `strparam-temper-reset.cir` parsed once more by `reset`. The texts of
  the table on model cards and instance lines, among them two blanks on
  either side of the word and a blank with the word at the beginning
  and at the end of the text; three model cards and two instance lines
  with an expression with `temper` beside the text, in braces and in
  quotes, in front of the text and behind it, whose values are read
  back (`tdue` 1.027 us, 1.127 us and 1.227 us, `m` 2 and 3; after
  `reset` 1.027 us and 4). Each printed line once (`.once`); no message
  of the parser, of numparam or of malloc (`.absent`). It fails on the
  build before: `malloc: can't allocate 18446744073709544707 bytes` at
  the first `source`, status 1. With the word of the texts changed to
  another it passes there. One more model card and instance line have
  an expression in braces without `temper` in front of the text
  (`tdue={tt}`, `m={mult}`), read back as 1.3 us and 2. They hold that
  the brace must be open at the word: a reader that goes back to the
  nearest opening brace, also where it is closed again in front of
  the word, takes `{tt}` for an expression with `temper`, and the test
  fails with `Internal error: No tree to evaluate.`, status 1. That
  was checked on a build with a switch for such a walk, which is out
  of the source again; the test without the two cards passed on it.
- `make -k check` on the changed build: `tests/regression` temper 22,
  lib-processing 11, parser 5, subckt-processing 2, func 1, model 14,
  misc 67, sens 4, infotimes 25, pipe 109 and the known FAIL
  `resource-keyword-case.cmd`, pz 1, stb 59, probe 14, case 130,
  casedist 44, case-lt 8, case-pspice 8, exitstatus 81, rng 22,
  opserver 10, pipeserver 24, userinit 1, runlog 23, features 33;
  `tests/osdi` 182; `tests/xspice` analog 5, digital 14, case 21,
  casedist 18; `tests/lint` 2.
- The whole suite, `make -k check` in the build tree, on the changed
  build: 973 PASS and that one FAIL.

### Not changed

Each was probed on both builds, one deck per run.

1. A resistor or capacitor line that names a model `temper`:
   `r1 in mid temper` with `.model temper r r=1k` ends with `ERROR:
   mal formed resistor instance R: r1 in mid temper`, `{...} or '...'
   around equation's right hand side are missing!`, status 1, before
   and with the cure; `c1 mid 0 temper l=1u w=1u` with `mal formed
   capacitor instance C`. It is `b_transformation_wanted()` of
   `inp_compat()`, which looks at what stands behind the two nets of
   such a line for the words `temper`, `time` and `hertz` and for `v(`
   and `i(`, and takes a line that has one for a behavioural one. A
   resistor model named `time` ends the same way, and an inductor line
   goes through the same test: `l1 mid 0 1u temper` ends with `mal
   formed inductor instance L` on both builds (that line with another
   model name is refused as well, by the parser, so the run shows the
   message and no more). A message and no fault, another function and
   three words: not cured here.
2. A `.param` card whose text has the word between blanks.
   `.param tx="mode temper x"` with `tag=tx` on an instance line ends
   with `Expression err: "modetemperx")}` of numparam and the question
   `Run Spice anyway?`, status 1; `.param tx="k=abc temper x"` with
   `ERROR: internal error on line '.param tx="k=abc temper x"'!`,
   status 1 (issue 0140, "Not changed" 3). Before and with the cure:
   `inp_fix_temper_in_param()` makes a function of every `.param`
   whose card has the word, also in a text. The same text with another
   word is refused too, by the parser (`unknown parameter (tempus)`,
   the circuit is not parsed, issue 0140, "Not changed" 1), but there
   `ngspice -p` lives on. A `.param x="temper*100"` is a text and no
   expression on both builds (`r2 b 0 r=  temper*100`, `unknown
   parameter (temper)`).
3. The `m=` of an F line whose gain is an expression with the word.
   `f1 0 out vs {temper/27} m=3` into 100 Ohm with 1 mA in `vs` gives
   `v(out) = 1.000000e-01`, where 0.3 V is right: the line is made
   `f1 0 out vbf1 -1`, `bf1 f1_int1 0 i= i(vs) * ( temper / 27 )` and
   `vbf1 f1_int1 0 dc 0`, and the `m=3` is on none of them. Before and
   with the cure, and on upstream 45.2. Here the word is the
   temperature and the line is rightly made a B source; what is lost
   is the fault of that rewriting, in the F branch of `inp_compat()`,
   and not of this issue. What a net named `temper` lost in this way
   is cured (Resolution).
4. What stands in braces inside a text is an expression, as issue 0140
   has it ("Not changed" 5). A text that is one expression with
   `temper` is worked out (`tests/osdi/strparam-number.cmd`). A text
   that has such an expression and more, `label="pre {temper*2}
   post"`, ends with `Internal error: No tree to evaluate.`, status 1,
   before and with the cure, and `tag="at temper {temper}"`, which had
   the `malloc` message before, ends so now.
5. The file name of a code model that is an expression with `temper`,
   `file="{temper}"`, has no use and ends ngspice in another way than
   before: `Internal error: No tree to evaluate.` before, and now
   `Could not open file 27, altermod ignored` and `cannot open file
   filesource.txt`. Before, the name kept its quotes on the card
   (`inp_casefix()` keeps those of a file name) and the temper code was
   given them with the word; now an expression in quotes loses them on
   every model card.
6. `x1 in mid sen tx="mode temper x"`, a text for a parameter of a
   subcircuit that the subcircuit does not use: runs on both builds.
   The reader has cut the text at its first blank by then (the card is
   `x1 in mid sen "mode`; issue 0140, "Not changed" 1), and the word
   is no longer on it.
7. Found beside it, and of the kind of issue 0140, not of this one:
   `.model mn strparam tdue={temper*1n+1u} label "a=b"`, an expression
   with `temper` in front of a text that the model card gives without
   an `=` in front of it and that has an `=` in it. `@mn[tdue]` is
   1.027000e-06 and the module prints `label <none>`: the text is lost
   and nothing says so, before and with the cure. `inp_parse_temper()`
   ends the expression at the next `=` of the card
   (`find_assignment()`), which is the one inside the text. With
   `label="c d=e"` behind the expression the text arrives.
8. Not run: the shared library (this tree has no build of it), and a
   build without OSDI, in which `inp_casefix()` makes blanks of every
   quote as it did and what stands under `#ifdef OSDI` in
   `inp_temper_compat()` is not compiled.
9. Found beside it, and not of this issue: in `ngspice -p` a deck that
   numparam refuses is followed by the question `Numparam expansion
   errors: Run Spice anyway? y/n ?`. With a line `y` behind the
   `source` line of the command file, ngspice had not come back after
   30 seconds, on both builds (the deck with `tag="x { tempus y"`);
   with the lines `tran 0.5u 2u` and `quit 0` behind it, it asks three
   times and ends with status 1. Not looked into. It is why no test of
   `tests/osdi` holds a deck that numparam refuses.
