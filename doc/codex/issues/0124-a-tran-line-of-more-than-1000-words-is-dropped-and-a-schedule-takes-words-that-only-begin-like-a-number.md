# Issue: A `tran` Line of More Than 1000 Words Is Dropped While the Batch Run Ends With Status 0, and a Schedule Takes Words That Only Begin Like a Number

## Status

Resolved on 2026-12-17 on branch `ver_55`, on top of commit
`098f048a1`. Found by a program that writes a schedule of the
temperature on the `tran` line, and repeated that day on the build of
`098f048a1` in four ways: a `.control` section of a batch run, a `.tran`
card, the standard input of `ngspice -p`, and `ngspice --pipe-server`.

Two defects, with one thing in common: a line or a value that is not
what it looks like went by without an error.

The first is upstream's and old. `/usr/bin/ngspice`, upstream ngspice
45.2, answers an `ac` line of 1001 words with `ac: too many args.` and
ends the batch run with status 0 as well (measured 2026-12-17). The
second is the fork's: the schedule is. Nothing was sent upstream.

Not changed, and found on the way: at the prompt of `ngspice -p` in an
executable built with readline, reading a line takes a time that goes
with the square of its length, 17 s for 49 kB. See "Not Changed".

## Summary

**A line with too many words.** The command reader counts the words
behind the name of a command and does not run a line that has more than
the command takes. Most commands that take a list take 1000, `tran`
among them. A schedule of the temperature
(`doc/claude/specs/tran-temperature.md`) is a list of pairs on that
line, two words for a pair:

```
tran 1u 599u param=temp param_vec=[1u 27.5 2u 28 ... 499u 34]
```

With 498 pairs the line has 999 words behind `tran` and runs. With 499
it has 1001, and this is all that happened:

```
tran: too many args.
```

No `Error:`, no transient, no plot. The commands behind it went on with
the plot of the analysis before. `$sim_status` stayed what that analysis
had left, so a batch run ended with `Note: Simulation executed from
.control section` and status 0. It is the number of words and not the
length of the line: the `.tran` card of a deck never had such a bound,
and 20000 pairs on one card run.

Measured on the build of `098f048a1`, an operating point and then the
line:

| where | 498 pairs | 499 pairs, and 2000 | a `tran` that fails, `tran 0 1m` |
| --- | --- | --- | --- |
| `.control` of `ngspice -b` | runs, 2612 rows, status 0 | `tran: too many args.`, `$sim_status` 0, plot `op1`, status 0 | `Error: TSTEP is invalid, must be greater than zero.`, `tran simulation(s) aborted`, `$sim_status` 1, then `Error: incomplete or empty netlist ... no simulations run!`, status 1 |
| `.tran` card of `ngspice -b` | runs, status 0 | runs: 2617 rows, and 10116 for 2000 pairs | `Error on line 7 or its substitute: ... TSTEP is invalid`, status 1, no rawfile |
| `ngspice -p` | runs, `endreply` says `status=ok errors=0` | `tran: too many args.`, `status=fail errors=1`, `$sim_status` 0 | the two lines of the error, `status=fail errors=1`, `$sim_status` 1 |
| `ngspice --pipe-server` | as `-p` | as `-p` | as `-p` |

In the last two the process ends with the status of `quit`, 0, whatever
has failed.

**A value that only begins like a number.** The values of the schedule
were read by `INPevaluate()`, which takes the number at the front of a
word and passes over the rest. Measured on the same build, as a
temperature and as a time, on the line and on the card, each without a
message:

| written | read as |
| --- | --- |
| `0x55` | 0 |
| `1e`, `1e+`, `1e-`, `1..2` | 1 |
| `4k7` | 4000 |
| `1e5.2` | 100000 |
| a point alone | 0 |

`1x` was 1 too, and still is: a letter behind a number is a unit, as on
every card (`1ms`, `27degC`).

## Impact

A program that writes a long schedule on the `tran` line got no
transient and no sign of it that a program reads: the status of the
batch run was 0 and `$sim_status` was 0. What it then read was the plot
of the analysis before.

A schedule with a value such as `0x55` ran at 0 degrees where 85 was
meant, and one with `1e` for `1e-3` changed the temperature at 1 s and
not at 1 ms. Nothing in the plot shows the temperature of a row.

A line of any other command that had too many words, or too few, was
said without `Error:`, which is the word that a reader of the standard
error looks for.

## Root Cause

1. `spcp_coms[]` in `src/frontend/commands.c` gives `tran` the bound
   `LOTS`, 1000, in `co_maxargs`, as it gives it to 84 other entries, and
   `docommand()` in `src/frontend/control.c` refuses a line whose
   `nargs` is above it. Nothing behind the bound needs it for `tran`:
   `if_run()` makes the card of the line as long as the line and hands
   it to `dot_tran()`, which reads the `.tran` card of a deck with no
   bound.

2. Where `docommand()` refuses a line for the number of its words it
   printed `"%s: too many args.\n"` or `"%s: too few args.\n"` and
   counted the line in `cmd_errors`, which is what `endreply` reports.
   It did nothing to `sim_status`. That variable is written by
   `dosim()` in `src/frontend/runcoms.c`, which a refused line never
   reaches, and read by `main()` when a batch run comes back from its
   `.control` section: 0 there is status 0. So the value of the
   analysis before was taken for the analysis that was not run.

3. `tran_words()` in `src/spicelib/parser/inp2dot.c` read the list
   with `INPevaluate(&t, &error, 1)` in a loop that ended when `error`
   was set. `INPevaluate()` sets it only for a word that begins with no
   digit, sign or point. For any other word it returns the number at
   its front, and with `gobble` the rest of the word is thrown away:
   `value` was that number and `error` was 0.

## Acceptance Criteria

1. A `tran` line of 2000 pairs, 4003 words behind `tran`, runs, in
   `ngspice -p`, and the temperature behind eight of its pairs, the
   pairs 499 and 500 among them, is the one worked out by hand; every
   row has the value of the pair before it. 600 pairs, 1203 words, run
   in the pipe server.
2. A `tran` line of up to 999 words runs as before, with the same rows.
3. A line that has more words than its command takes, or fewer, is an
   error that begins with `Error:` and names the command, the number of
   words and the bound. Where the command starts an analysis,
   `$sim_status` is 1 behind it and a batch run whose control section
   ends there ends with status 1, as with an analysis that failed.
   `endreply` counts the line as before.
4. A value of `param_vec` that is no number is an error that names the
   value and its place, as a time and as a temperature, on the line and
   on the card, and the analysis does not run. The rule is in section
   4.1 of `doc/claude/specs/tran-temperature.md`, and every row of its
   table is held by a test.
5. `ngspice --features` has a line for the bound of a command line and
   one for that of `tran`, and no other line of it changes.
6. The schedules of the existing tests and the answers of the pipe
   server for commands that run are as they were.

## Resolution

**The bound.** The entry of `tran` in `spcp_coms[]` takes `NOLIMIT`
words, a new name for `INT_MAX` in `src/include/ngspice/cpdefs.h`. The
other 84 entries keep `LOTS`: what their commands do with a long list
was not looked at. Measured with pair *k* at *k* us: 20000 pairs, 40003
words behind `tran` and 208725 characters, run in 0.45 s in the control
section of a batch run and in 0.27 s in the pipe server; 200000 pairs,
400003 words and 2.3 MB, in 2.7 s and 2.0 s with the million rows of
that transient. A line of 498 pairs gives the same 2612 rows as on the
build before, byte for byte with 15 digits.

**A line that is not run.** `refuse()` in `control.c` says

```
Error: ac: too many args, 1001: the command takes at most 1000.
Error: strcmp: too few args, 2: the command takes at least 3.
```

counts the line as before and calls `sim_refused()` in `runcoms.c`,
which sets `sim_status` to 1 where the command is one of those that
`dosim()` runs: `op`, `dc`, `ac`, `tran`, `pz`, `tf`, `sens`, `disto`,
`noise`, `stb`, `pss`, `sp` and `run`. The status of a batch run is not
touched: it follows `sim_status` as it did. Measured on the new build,
an operating point and then `ac` with 1001 words:

| where | before | now |
| --- | --- | --- |
| `.control` of `ngspice -b` | `ac: too many args.`, `$sim_status` 0, status 0 | the error, `$sim_status` 1, `Error: incomplete or empty netlist ... no simulations run!`, status 1 |
| `ngspice -p`, `--pipe-server` | `ac: too many args.`, `status=fail errors=1`, `$sim_status` 0 | the error, `status=fail errors=1`, `$sim_status` 1 |

That is how a `tran` that fails is reported in each place, see the
table of the summary.

The exit status of a batch run is a rule of the control language that
this issue leaves as it is, measured on the build of `098f048a1`: the
run ends with what `$sim_status` is when its control section has
ended. An analysis that fails and is followed by one that runs leaves
status 0. A command that fails and is no analysis (`let x = nosuchvec +
1`) leaves status 0. So a line of `strcmp` or `let` that is refused is
the error and the count of `endreply`, and no status.

**The numbers.** `tran_words()` takes the list apart as before, with
`INPgetUTok()`, and each word has to be a number as a whole
(`sched_number()`): an optional sign, digits with at most one point, an
optional exponent, and behind that a scale factor and a unit, which
have no digit, no point and no sign; the letter of an exponent has
digits or letters behind it. A sign stands in an exponent only behind
`e`. Behind `d` it begins the next value, as `INPgetUTok()` has it on
every card (a source with `dc 1d-3` is refused there with `unknown
parameter (-3)`), so `1d-3` is `1d` and `-3`: it was read as two
values, 1 and -3, and is refused now as `1d`, an exponent with nothing
behind it. The value of a word that is a number is still the one
of `INPevaluate()`. The list ends at the next word of the card or at
its end, and whatever else stands in it is an error:

```
Error: param_vec has a value that is no number: 0x55, value 4, the temperature of pair 2
Error: param_vec has an empty value between two commas: value 3, the time of pair 2
Error: param_step has a value that is no number: 0x10u
```

`param_step` is read by the same rule: it was read by the same call.
On a `tran` line the error is followed by the line and by `tran
simulation(s) aborted`, as for every schedule that cannot be read, and
`$sim_status` is 1. A batch run with such a `.tran` card ends with
status 1 and writes no rawfile.

**The feature list.** `ngspice --features` has 301 lines for 299, the
two new ones behind the capabilities:

```
limit.command-words=1000
limit.tran-words=none
```

The first is `LOTS`, the second is read from the entry of `tran` in the
command table. `doc/claude/specs/features-switch.md`, section 4.5. No
capability number was raised: a schedule that was right runs as it ran,
and an executable that has the line `limit.tran-words` has the rule for
the numbers too.

### What else changes

The path is that of every command, 133 names in `spcp_coms[]`. For
each, a line with the wrong number of words has the new text. For the
thirteen named above it also sets `sim_status`.

Tests that print the old text when they run, found by a look through
the command lines of `tests/` for a count that the table refuses, and
in the output of the directories that were run:

| test | line | what it holds | changed |
| --- | --- | --- | --- |
| `tests/regression/opserver/endreply-count.cir` | `endreply`, `endreply a b` | the count of `endreply`, in its `.out` | no: it passes as it is |
| `tests/regression/pipeserver/serve-errors.srv` | `endreply` | `D status=fail errors=2` | no: it passes as it is |

`tests/regression/pipe/curcasemode-effect.cmd` names `too few args` in
a comment, for a case that a run that passes does not come to. No
reference file of the tree holds either text. The look reads a line as
it is written, so a line whose count depends on a variable is not in
it: the output of the whole suite has to be searched for `too many
args` and `too few args` once.

### Tests

Each failed on the build of `098f048a1` for the reason named.

| test | what it holds | on the build before |
| --- | --- | --- |
| `tests/regression/pipe/tran-temp-2000.cmd` | criterion 1 | `tran: too many args.`, `ERROR: the line with 2000 pairs left no plot` |
| `tests/regression/pipeserver/serve-longline.srv` | 600 pairs run in the server; `run one two` is counted and leaves `$sim_status` at 1; an operating point behind it puts 0 back | `B status=fail errors=1`, 27 degrees for 36, `sim_status 0` behind `run one two` |
| `tests/regression/exitstatus/control-refused-analysis.cir` | criterion 3 for `ac` with 1028 words: the error, `$sim_status` 1, status 1 | status 0, `ac: too many args.`, `STATUS-BEHIND-AC=0` |
| `tests/regression/exitstatus/control-refused-command.cir` | criterion 3 for `strcmp` with two words and with four: the two errors, status 0 | the two lines without `Error:` |
| `tests/regression/exitstatus/tran-temp-number-line.cir` | criterion 4 on the line: 17 lines with a number run with its value, 15 without one are refused with their reason | 6 of the 15 were refused: `abc`, twice, `1d-3`, twice, by the odd count of the two values it was read as, `-40` as a time, and the empty value by its odd count |
| `tests/regression/exitstatus/tran-temp-number-card.cir` | criterion 4 on the card, `0x55` | status 0, a rawfile |
| `tests/regression/features/limit-words.cli` | criterion 5 against a run: `ac` with 1000 words is taken and with 1001 refused, with the number of the switch; `tran` with 1003 words runs | no `limit.` line; `tran: too many args.` |
| `tests/regression/features/format.cli` | the grammar, the order and the names of the two lines | no `limit.` line |

Run on the new build: `tests/regression/pipe` 105 PASS and the one FAIL
that is known (`resource-keyword-case.cmd`), `pipeserver` 11,
`exitstatus` 40, `features` 21, `temper` 15, `runlog` 18, `opserver` 9,
`tests/lint` 2, `tests/osdi` 137. The whole suite was not run here.

## Not Changed

- **The prompt of `ngspice -p` with readline.** A line is read there
  by that library (`app_rl_readlines()`, `src/main.c`), which echoes
  it. Measured 2026-12-17: a `tran` line of 2000 pairs, 19 kB, takes
  2.5 s; 5000 pairs, 49 kB, 17 s; 20000 pairs, 209 kB, were not read
  in 300 s: the time goes with the square of the length. An `echo`
  line of 49 kB takes 16 s on the build before this change and on the
  new one. Where in the reading the time goes was not looked for. The
  pipe server and a deck read the same lines in a fraction of a
  second.
- **The other lists of numbers of a deck** are read by `INPevaluate()`
  as before: the value of a source and the list of a `pwl` source take
  `0x55` as 0 and `1e+` as 1 (measured 2026-12-17).
- **The positional values of the card**, `tstep`, `tstop`, `tstart` and
  `tmax`, are read as before.
- **A word in the list on the card** is an error of the deck reader
  before `tran_words()` is reached, `Undefined parameter [abc]` and
  status 1, as before.
- **`echo` and `wrdata`** take 10000 words and have no line in
  `--features`.
- **The table of ngnutmeg** (`nutcp_coms[]`) keeps `LOTS` for `tran`,
  which it does not run.
- The shared library was not built: no tree is configured for it.
  `sim_refused()` and the two lines of the feature list keep no state.
