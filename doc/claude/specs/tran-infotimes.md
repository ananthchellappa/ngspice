# Times of a transient analysis at which the values of the devices are kept: `infotimes`

Status: the first part of the work is built and is described here as it
is, 2026-12-17. The word is Spectre's: the user lists times on the line
of a transient analysis, the solver lands on each, and a second plot of
the run holds the operating-point values of the devices at those times.

| | |
| --- | --- |
| built | the word `infotimes` on the `.tran` card and on the `tran` line is read, checked and kept in the job of the analysis (sections 1 to 3) |
| not built | the run does not use the list: the solver does not land on the times, and no values of the devices are kept |
| not built | the plot of those values |
| not built | the line of `ngspice --features` that says an executable has the word |

So at this commit a line with a list that can be read gives the run of
the same line without the word, row by row, and a list that cannot be
read is an error.

For a program that writes the deck, such as a schematic editor: do not
write the word yet. Whether an executable does what the word is for
will be one line of `ngspice --features` (`features-switch.md`, beside
this file), and no executable prints it at this commit. An executable of
this commit takes the word and does nothing with it. An executable of
the commit before it refuses it as it refuses every word it does not
know: a batch run of a deck whose `.tran` card has the word ends with
` Error: unknown parameter on .tran - ignored`, status 1 and no rawfile,
and a `tran` line with it is not run (measured 2026-12-17).

## 1. What the user writes

```
.tran 1n 100n infotimes=[10n 25n 80n]
tran 1n 100n uic infotimes=[10n 25n 80n]
```

```
.tran tstep tstop [tstart [tmax]] [uic] [param=temp param_vec=[...] [param_step=h]] [infotimes=[t1 t2 ...]]
```

- The `.tran` card and the `tran` command are read by the same code and
  take the same words. `infotimes` stands behind the positional values,
  with or without the words of a schedule of the temperature
  (`tran-temperature.md`), before, between or behind them, and before or
  behind `uic`.
- The list is read as the list of `param_vec` is (`tran-temperature.md`,
  sections 1.1 and 4.1). The square brackets are accepted and not
  required: they are read as blanks, and the list ends at the next word
  of the card (`uic`, `param`, `param_vec`, `param_step`, `infotimes`)
  or at its end. A list of `param_vec` without brackets ends at
  `infotimes` too. Blanks or commas separate the values. One comma
  behind the last value is passed over. A comma before the first value
  is passed over on a `tran` line; on the card it is an error of the
  reader of the deck, which ends the run (section 2).
- A value is a number as a card has one, with the scale factors of the
  card and with letters behind it as a unit: `10n`, `1e-8`, `25ns`,
  `0.08u`, `+5n`, `4.e-8`, `.06u`. What is a number and what is none is
  section 4.1 of `tran-temperature.md`, and holds here word for word.
- On the card a value may be an `{expression}` of `.param`, as anywhere
  on it. Within brackets a bare name of a parameter is taken for one
  too, as on every card: the reader of the deck puts braces around it.
- The times are in seconds, in any order. They need not rise, and a time
  may stand twice. A time before tstart is allowed. The job keeps the
  times as they are written; they are not sorted, and a time that stands
  twice is kept twice. Only a time that is tstop in another spelling is
  kept as tstop (section 3).
- A word that is given twice counts once, the last time: the list of the
  first is forgotten, also one that could not be kept (section 2, the
  two last rows of the table).
- The word is read in any case, on the card and on the line.
- The line is as long as its times make it: neither the card nor the
  `tran` line has a bound on its words (`limit.tran-words=none` of
  `ngspice --features`). Tested with 2000 times on a `tran` line of
  13806 characters, 2002 words behind `tran`.

## 2. A list that cannot be read

It is an error of the card that names what is wrong, in the manner of a
schedule of the temperature that cannot be read (`tran-temperature.md`,
section 4), and the analysis is not run. On a `tran` line the message is
printed as `Error: <reason>` with the line behind it, no plot is made,
and the commands behind it run. A batch run with such a `.tran` card
ends with status 1 and writes no rawfile; the reason is on a line of its
own behind the card. One reason is given.

| what | the reason |
| --- | --- |
| a value that is no number | `infotimes has a value that is no number: <value>, value <n>`: the value as it is written and its place in the list, counted from 1 (of `1d-3` the value is `1d`) |
| two commas with no value between them, where the reader of the card gets them (below, "Commas") | `infotimes has an empty value between two commas: value <n>` |
| `infotimes=` with no value, or a list with no number in it (`infotimes=[]`) | `infotimes has no values: it takes the times at which the values of the devices are kept` |
| a time that is not finite (`1e999` is read as infinity) | `infotimes has a time that is not finite: <t> s` |

Which reason is given when several apply, with the rows of
`tran-temperature.md`, section 4:

1. that of the first word of the line that cannot be read, where there
   is one: a value of either list that is no number, an empty value
   between two commas, a `param_step` with no value, a word that the
   card does not know;
2. then the rows of a schedule of the temperature, in their order;
3. then the two last rows above, in their order, the check of a time
   taken time by time, so the first time that is not finite is the one
   that is named.

`infotimes=[1e999 4k7]` is refused for `4k7`, and `infotimes=[]
param=temp` with `param=temp needs param_vec, ...`.

On the card:

- `infotimes=` with no value reaches the card reader and has the reason
  of the table, at the end of the card, before the next word that has an
  `=` (`infotimes= param=temp ...`) and before `uic`. The reader of a
  deck puts braces around what stands behind an `=` for numparam; on a
  `.tran` card it leaves such an `=` alone (`inp_fix_param_values()`),
  and `uic` behind the `=` of `infotimes` too.
- A word in a list with brackets is an error of the deck reader before
  the card reader is reached, `Undefined parameter [abc]`, as in a list
  of `param_vec`: the name is taken for a parameter.

Commas. The reader of the card (`tran_words()`, `sched_list()`) passes
over commas before the first value and one comma behind the last, and
has the error of the table for two commas with no value between them.
But the card and the `tran` line come to it through two other readers,
the reader of the deck and the command reader, and each has changed the
commas of one of the two forms of the list before. What comes of it
(measured 2026-12-17; the two rows of two commas on a `tran` line were
measured for a list of `param_vec` too, and are the same there):

| | without brackets, `infotimes=10n,,25n` | with brackets, `infotimes=[10n,,25n]` |
| --- | --- | --- |
| two commas on the card | the error of the table | no error, two times: the reader of the deck takes a list in brackets apart and puts it together with blanks |
| two commas on a `tran` line | no error, two times: the command reader drops a comma that stands directly behind a word outside brackets, so the reader of the card gets `10n ,25n` | the error of the table |
| a comma before the first value, on the card | an error of the deck reader, `Expression err: ...`, and the run ends: status 1, no rawfile | the same |
| a comma before the first value, on a `tran` line | passed over | passed over |
| one comma behind the last value | passed over, on the card and on the line | passed over, on the card and on the line |

So `tran 1n 100n infotimes=10n,,25n` runs, and so does
`.tran 1n 100n infotimes=[10n,,25n]`. On a `tran` line without brackets
only commas that do not stand directly behind a word reach the reader
of the card: `infotimes=10n , , 25n` and `infotimes=10n,,,,25n` are the
error of the table.

## 3. A time that the run does not reach

A program that writes the line for its user may write a time that the
run does not reach. That is no error and does not stop the run. Such a
time is dropped, and the line gets one warning, whatever the number of
such times:

```
Warning: infotimes: 3 of 5 times are outside the run and are dropped, the first of them 2e-07 s
```

the number dropped, the number written, and the first dropped one in the
order written. A time is outside the run

- when it is below 0;
- when it is later than tstop. tstop itself is in the run, however it is
  written (below);
- when it is 0 on a line that has `uic`: a run with `uic` does not solve
  the instant 0. `uic` may stand before or behind the list. Without
  `uic` 0 is in the run.

tstop in another spelling. `100n` and `1e-7` are one time, but the
number that is read from the one differs from that of the other in its
last digit, and `100n` is the larger one: held against each other to
the last digit, `tran 1n 1e-7 infotimes=[100n]` would lose its time,
with a warning that 1e-07 s is outside a run to 1e-07 s. A program that
has computed a time may have it less exactly than that. So a time that
differs from tstop by no more than 1e-12 of tstop, to either side, is
tstop: it is in the run, and the job keeps it as tstop, the number of
the line. `tran 10n 1u infotimes=[1000n 1e-6 1u]` keeps three times,
each tstop. A time that is later than that is outside the run:
`1.00001u` on that line is dropped.

The job keeps the times that are left, in the order written. When none
is left the job has no list, as if the word had not been written.

The time of the warning is printed with six digits, as the numbers of
the errors of the line are. A time that is behind tstop only in its
seventh to twelfth digit is dropped with a warning that prints it as
tstop is printed: `tran 1n 1e-7 infotimes=[100.00000001n]` gets
`... 1 of 1 times are outside the run and are dropped, the first of
them 1e-07 s` (measured 2026-12-17).

The warning is on the standard error, where an error of the line would
be, and is printed when the line is read: for a `tran` line before the
analysis starts, for a `.tran` card when the deck is read, and again
each time the deck is read again (`reset`). A line that is refused, for
a list that cannot be read or for anything else, gets no warning beside
its error. Where a word is given twice only the last list counts, here
too.

## 4. Limits

- The run does not read the list (the table at the top).
- No test holds what the job keeps. At this commit nothing reads the
  list but the code that frees it, so a test cannot tell a job that has
  the list from one that has none. That the times left are kept in the
  order written, a time that stands twice twice and tstop in another
  spelling as tstop, that a job with no time left has no list, that the
  list is freed with the job and that `snload` clears it rest on
  reading the code and on probes (a trace line in a build made for it;
  valgrind, which sees a list that is not freed). The part of the work
  that first reads the list brings these tests, one of `snload` with a
  list among them (a stopped run saved, the circuit removed, loaded,
  resumed).
- A snapshot (`snsave`) does not hold the list. A run that `snload`
  brings back goes on without one (probe, not a test).
- Not run: the shared library (no tree is configured for it). The job
  owns the vector of its times and nothing of the list is static, so a
  reset of the library frees it with the task.
- `param_vec=` and `param_step=` with `uic` behind them on the card are
  as they were: numparam ends the run with `Undefined parameter [uic]`
  (measured 2026-12-17). Only the `=` of `infotimes` is left alone
  before `uic`.
- An `Error:` of a `tran` line that is refused is not freed, as the
  error of any line that `if_run()` refuses (`tran-temperature.md`,
  section 5).

## 5. Where the code is

| file | what |
| --- | --- |
| `src/include/ngspice/trandefs.h` | `TRANan`: the times that are left (`TRANinfoCount`, `TRANinfoTimes`); `TRAN_INFOTIMES` |
| `src/spicelib/analysis/transetp.c` | `TRANsetParm()` takes `infotimes` (the job keeps the vector); `TRANparms[]` |
| `src/spicelib/parser/inp2dot.c` | `tran_words()`, called by `dot_tran()` with tstop: the word, the checks of section 2, tstop in another spelling, the times outside the run and their warning; `sched_list()`, the values of a list, which reads the list of `param_vec` and this one; `sched_value()` ends a list at `infotimes` |
| `src/frontend/inpcom.c` | `inp_fix_param_values()` leaves `uic` behind `infotimes=` on a `.tran` card as it is |
| `src/spicelib/analysis/cktdelt.c` | `job_free()`: `CKTdelTask()` frees the times with the job |
| `src/frontend/spiceif.c` | `com_snload()` clears the list of the job it reads: the snapshot has the address the vector had in the run that wrote it |

The list is in the job, as the schedule of the temperature is, because
a run that is stopped goes on with its job and two `.tran` cards of one
deck each have their own.

## 6. Tests

| where | what |
| --- | --- |
| `tests/regression/infotimes/infotimes-line.cir` | the forms that can be read on the `tran` line: brackets or none, commas, numbers, any order, capitals, the word given twice. Each gives the rows of the line without the word |
| `tests/regression/infotimes/infotimes-card.cir` | the same on the `.tran` card, and values that are expressions of `.param` |
| `tests/regression/infotimes/infotimes-words.cir` | the word before, between and behind `uic` and the words of a schedule of the temperature, and with tstart |
| `tests/regression/infotimes/infotimes-2000.cir` | 2000 times on a `tran` line |
| `tests/regression/infotimes/infotimes-outside.cir` | lists of which some times, and of which all times, are outside the run: the run is the one without the word |
| `tests/regression/exitstatus/tran-infotimes-refused-line.cir` | every reason of section 2 on `tran` lines, and which reason is given where several apply. Its `.err` is the whole standard error: `Error:` with the one reason of each line and the line behind it, in the order of the lines |
| `tests/regression/exitstatus/tran-infotimes-refused-*.cir`, the five others | a reason each on the `.tran` card of a batch run: status 1, no rawfile |
| `tests/regression/exitstatus/tran-infotimes-outside.cir`, `-outside-card.cir` | the warning of section 3 with its numbers, once for a line, on `tran` lines and on the card; the lines that get none, one of them with tstop in other spellings than that of the line; a time just behind tstop beside one that is tstop |

In one `run` of a deck with several `.tran` cards the transient that
runs first has other rows than those behind it, with the word and
without it (137 and 108 rows in `infotimes-card.cir`; so it was before
this work). The decks with cards therefore hold a card with the word
against a second card without it.
