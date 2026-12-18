# Times of a transient analysis at which the values of the devices are kept: `infotimes`

Status: two parts of the work are built and are described here as they
are, 2026-12-17. The word is Spectre's: the user lists times on the line
of a transient analysis, the solver lands on each, and a second plot of
the run holds the operating-point values of the devices at those times.

| | |
| --- | --- |
| built | the word `infotimes` on the `.tran` card and on the `tran` line is read, checked and kept in the job of the analysis (sections 1 to 3) |
| built | the run has a time point at each time of the list, at the time to its last digit, and such a point is no breakpoint (section 4) |
| not built | no values of the devices are kept at those times |
| not built | the plot of those values |
| not built | the line of `ngspice --features` that says an executable has the word |

So at this commit a line with a list that can be read gives the run of
the same line without the word with a row more at each listed time,
within the tolerances of the run, and nothing else: no second plot. A
list that cannot be read is an error.

For a program that writes the deck, such as a schematic editor: do not
write the word yet. Whether an executable does what the word is for
will be one line of `ngspice --features` (`features-switch.md`, beside
this file), and no executable prints it at this commit. An executable of
this commit takes the word, lands on the times and keeps no values. An
executable of the first part takes the word and does nothing with it. An
executable of the commit before that refuses it as it refuses every word
it does not know: a batch run of a deck whose `.tran` card has the word
ends with ` Error: unknown parameter on .tran - ignored`, status 1 and
no rawfile, and a `tran` line with it is not run (measured 2026-12-17).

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
  may stand twice. A time before tstart is allowed. The reader of the
  line keeps the times as they are written; the run puts them in rising
  order and takes a time that stands twice once (section 4.1). Only a
  time that is tstop in another spelling is kept as tstop (section 3).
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

The job keeps the times that are left, in the order written, until the
run begins (section 4.1). When none is left the job has no list, as if
the word had not been written, and the run is the one of the line
without the word, row by row.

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

## 4. The run has a time point at each time

A transient analysis whose job has a list has an accepted time point at
each time of it. Without a list the code does nothing: the run of a
line without the word is the run it was before this work, bit for bit
(section 4.7).

### 4.1 The list of the run

When the analysis begins, the times of the job are put in rising order,
and a time that stands in the list more than once, the same number to
the last digit, is taken once. This is done in the job, so its list is
in rising order from then on, and a second run of the same card finds it
so. `infotimes=[80n 10n 25n 10n]` is the run of `infotimes=[10n 25n
80n]`, row by row.

The tests hold the order. That a time which stands twice is taken once
is not held by a test at this commit and cannot be through the rows:
one point reaches both, so a run that kept it twice would have the same
rows (section 7).

### 4.2 The time of the point

The time of the point is the number of the list, with no difference:
the run does not add the step to the time before it, which may be off
in the last digit, it takes the number. In the plot of a transient that
is not interpolated the vector `time` has it.

- A number that a deck writes twice is the same number only where one
  reader reads both. The reader of the card and the reader of
  expressions differ in the last digit for some spellings (`77.7n`,
  `47000p`, `{2.5*t1}` against `25n`). A check of a deck that needs the
  number of the list takes it from a place the reader of the card has
  read, such as the value of a source.
- A time before tstart is landed on as every other. The plot begins at
  tstart and does not have it.
- The time 0 of a run without `uic` is the first point of every run,
  and tstop is the last: nothing is done for either, and the last row
  is the one the run has without the word. `infotimes=[0 12.35n 100n]`
  on `tran 1n 100n` is the run of `infotimes=[12.35n]`, row by row.

### 4.3 A time as near to another point as two breakpoints may be

The run keeps a smallest distance between two breakpoints,
`CKTminBreak`: in this build, which has XSPICE, ten times the smallest
step and not less than 1 fs (1 fs for `tran 1n 100n`), or the value of
`.options minbreak=`. No step as short as that is made for a time of
the list:

- A time that lies closer than that distance to a breakpoint of the
  run, before it or behind it, is reached by the point of the
  breakpoint and gets no point of its own. The breakpoints are those of
  the sources, the updates of a schedule of the temperature
  (`tran-temperature.md`), the start and the end of the run, and those
  that the commands `stop when time ...` set. The run is then the run
  of the line without that time, row by row.
- Two times of the list that are closer together than that distance are
  reached by one point, the point of the first.
- In general: a time that is no further than that distance behind an
  accepted point is reached by that point.

"Reached" here means: the run goes on to the time behind it. The later
part of the work, which keeps the values of the devices, has to take
the values of that point for such a time; the point is at most
`CKTminBreak` away from it.

So `tran 1n 100n infotimes=[26n]` with a source that turns at 26 ns is
the run of the line without the word, and so are 0.5 fs before 26 ns
and 0.5 fs behind it. 10 ps before the breakpoint and 10 ps behind it
are points of their own.

### 4.4 Such a point is no breakpoint

A breakpoint restarts the integration: the step behind it is a tenth of
the step before it, the order is cut to 1, and the devices are told
(`CKTbreak`). None of that is done for a time of the list.

- Where the step of the next time point is chosen (`DCtran()`, behind
  the handling of the breakpoints, before the events of the step are
  worked off), a step that would end on the time that is next or pass
  it is shortened so that it ends on it. Where two steps of that size
  would pass the time and one does not, the way to it is made in two
  equal steps, as the way to a breakpoint is, so that no sliver of a
  step is left in front of the time.
- Nothing is done while a breakpoint lies between the time point and
  the time, or as near to the time as section 4.3 says: the point of
  the breakpoint comes first.
- The order of the integration is not cut and `CKTbreak` is not set. A
  step that had been cut to end on a breakpoint and is shortened to end
  on a time before it does not end on the breakpoint any more, and is
  no longer marked as such.
- Behind the point the step is what the truncation error allows, up to
  the step that was shortened. `CKTtrunc()` allows at most twice the
  step it is given, which here is the shortened one; where that bound
  is what it returns, it is asked again with half of the step that was
  shortened, whose double is that step. Twice a short step would cost
  the run several steps for each time.
- A step that is shortened and then refused, for its truncation error
  or because it does not converge, or that an event of XSPICE cuts, is
  tried again shorter as every step is, and does not end on the time.
  The next choice of a step lands on it.
- The first step of a run is not checked for its truncation error, and
  the second is as long as the first was chosen. Where the first step
  is shortened for a time, the second is as long as the first was
  chosen too. On `tran 1n 100n`, whose first step is 10 ps, a time at
  0.1 ps is row 1, the step from it is 10 ps and the run has no row
  more; with the second step left at 0.1 ps it had 7 more.
- A time may stand shortly before a breakpoint, further from it than
  section 4.3 says. The step from its point is cut to end on the
  breakpoint and is short, and the run would begin behind the
  breakpoint with twice that short step instead of a tenth of the step
  before it. For that step the step as it was before the cut is kept in
  the same way, so the first step behind the breakpoint is tried as
  long as it is without the word. Where that step is taken, the time
  costs one row. Where it is refused, the time costs three or four:
  section 4.5, "Near a breakpoint".

### 4.5 What it costs

With K times away from the breakpoints of the run, the run has few more
accepted points than without the word. The tests hold less than
2 K + 1 more with K = 20 on an LC tank (1 uH, 1 nF, 2 us, times every
93.7 ns). Measured there, 2026-12-17, rows of the run without the word,
with it, and with the same 20 times as breakpoints:

| reltol, tstep | without | with the word | as breakpoints |
| --- | --- | --- | --- |
| 1e-3, 40 ns | 87 | 95 | 146 |
| 1e-3, 5 ns | 411 | 416 | 475 |
| 1e-5, 40 ns | 570 | 578 | 626 |
| 1e-5, 5 ns | 571 | 577 | 625 |
| 1e-6, 40 ns | 1217 | 1235 | 1300 |
| 1e-6, 5 ns | 1218 | 1239 | 1302 |

On a ring oscillator with a diode clipper and 200 times the run had
33952 accepted points for 33828 without the word (trapezoidal, Sparse;
with KLU 33938; Gear 46371 and 46377 for 46280), each of the 200 a
point, and no "timestep too small".

Near a breakpoint. The bound of 2 K is for times away from the
breakpoints. A time shortly before or behind one, further from it than
section 4.3 says, makes between two rows fewer and four rows more on
the circuit below, and up to eight more behind an update of the
temperature. Measured 2026-12-17 on `tran 1n 100n` with
`pulse(0 1 5n 1n 1n 20n 60n)` behind 1 kOhm on 10 pF, 137 rows without
the word. The pulse begins to rise at 5 and at 65 ns, where the circuit
has come to rest, and to fall at 26 and at 86 ns, where it is still
moving. Rows more than without the word, for one time:

| the time stands | 10 ps | 1 ps | 0.1 ps | 10 fs | 2 fs |
| --- | --- | --- | --- | --- | --- |
| before 26 ns, before 86 ns | 1 | 1 | 1 | 1 | 1 |
| before 65 ns | 3 | 3 | 3 | 3 | 3 |
| before 5 ns | 4 | 4 | 4 | 4 | 4 |
| behind 26 ns, behind 86 ns | 1 | 1 | | | 1 |
| behind 65 ns | 0 | 0 | | | 0 |
| behind 5 ns | -2 | -2 | | | -1 |

Further before 5 ns: 3 rows at 0.1 ns, 2 at 0.5 ns. Three times in one
run, 10 ps before 5, 65 and 86 ns: 8 rows more, which is above 2 K.

Why a time before 5 or 65 ns costs more. Behind a breakpoint the order
is 1, and the truncation error of the first step is estimated from
that step and the step in front of the breakpoint: the estimate goes
with one over the sum of the two. The step in front is the short one
from the time, 10 ps or less, where the run without the word has
0.86 ns before 5 ns, so for a first step of 0.1 ns the estimate is 8.7
times larger there (0.96 ns over 0.11 ns; 9.6 times for a time 2 fs
before). At 26 and 86 ns the step of 0.1 ns is taken all the same. At
5 ns it is refused in every run, and it is made again with 1.56 ps
(1.41 ps for a time 2 fs before) where the run without the word makes
it again with 13.57 ps, 8.7 and 9.6 times as long. At 65 ns it is
refused only with the time in front of it, and made again with 30 ps.
From there the run doubles its step, which are the rows.

The step that is kept for the breakpoint (section 4.4, the last item)
is what makes the row of 26 and 86 ns one. The same times with that
step not kept, the run beginning behind the breakpoint with twice the
short step:

| the time stands | 10 ps | 1 ps | 0.1 ps | 10 fs | 2 fs |
| --- | --- | --- | --- | --- | --- |
| before 26 ns, before 86 ns | 4 | 7 | 11 | 14 | 16 |
| before 65 ns | 3 | 6 | 10 | 13 | 15 |
| before 5 ns | 0 | 3 | 7 | 10 | 12 |

So keeping the step is dearer in two places, 10 ps and 1 ps before
5 ns (4 rows for none and for 3), the same in one, and cheaper in the
twelve others.

Behind 5 ns the run has fewer rows with the time: the first step behind
the breakpoint is the short one to the time, the step of 0.1 ns from
there is taken, and the run without the word has it refused. Each step
has passed the check of its truncation error, and the run has fewer of
them on the rise: from 5 to 6 ns the largest difference from the
solution, at 6 ns, where the voltage is 48 mV, is 91 uV with a time
10 ps behind 5 ns and 43 uV without the word (41 uV with a time 2 fs
behind it, 48 uV with one 10 ps before it).

Behind an update of the temperature, on the same pulse with a
resistor and a capacitor that have `tc1`, a diode, and
`param=temp param_vec=[0 27 50n 85]`: a time 1 ps behind 50 ns costs 3
rows, 0.1 ps behind it 2, 2 fs behind it 8, 1 ps or 2 fs before it 3,
0.3 ns behind it none. None of these six runs had an error, and the
voltage at the end of each differed by less than 1e-7 V from the run
without the word. Ten times, each 1 ps behind an update of a schedule
with `param_step=5n`, cost 14 rows.

Of the numbers of this part the tests hold one: `infotimes-break.cir`
has the time 10 ps before 5 ns, with at most four rows more, beside
the times 10 ps before and behind 26 ns, with at most two more for
each.

### 4.6 The waveform

The waveform is that of the run without the word within its
tolerances. On the tank of section 4.5, against cos(w t): the largest
error of the run with the word is not above that of the run without it
(0.0788 V against 0.0804 V at reltol 1e-5; the error of both is the
phase error of the trapezoidal rule at this step). The trapezoidal rule
keeps v^2 + (L/C) i^2 of a tank without loss at every step, whatever
the steps are, and a step of the first order loses some of it: at the
end of the run the sum is the same with the word and without it to the
digits printed (0.999750902 at reltol 1e-5), and 0.003 lower with the
20 times as breakpoints. That sum tells a cut of the order at a listed
time; the error against the cosine does not, because more steps make
the phase error smaller.

### 4.7 A line without the word

Every part of the code is behind `TRANinfoCount > 0`. Compared
2026-12-17: the rawfiles of five decks (a pulse on an RC, a diode
rectifier, a schedule of the temperature, an XSPICE code model with an
event node, an LC tank with `uic`), each with Sparse and with KLU,
written by this build and by the build before the word existed, have
the same data to the last bit.

### 4.8 What the job keeps

| field of `TRANan` | what |
| --- | --- |
| `TRANinfoCount`, `TRANinfoTimes` | the list; from the start of the run in rising order, each time once |
| `TRANinfoNext` | the time that is next; the run has reached those before it |
| `TRANinfoAt` | not 0 where the time point that the run stands on is one that a step was shortened for (the last item of section 4.4) |

So a run that is stopped and resumed goes on with the times that are
left, also when it is stopped on the point of a time; two `.tran` cards
of one deck each have their own list and their own place in it; an
analysis that is run a second time begins with the first time of its
list; a second `tran` line has nothing of the line before it; and
`reset` reads the card again. The step that was shortened is not in the
job: it is chosen and used within one step, and the run cannot be
stopped between.

### 4.9 With a schedule of the temperature

An update of the schedule is a breakpoint and stays one. A time of the
list that is the time of an update is reached by the point of the
update (section 4.3), and the run is the one of the line without that
time. A time beside the updates is a point of its own, and the
temperature of that point is the one the schedule has there.

## 5. Limits

- No values are kept and no plot is made (the table at the top).
- A snapshot (`snsave`) does not hold the list, and `snload` clears the
  list of the job it reads. A run that `snload` brings back goes on to
  its end without an error and without a point at the times that were
  left.
- An interpolated plot (the variable `interp`) has the rows of the grid
  of tstep. The run has its points at the times; the plot has a row at
  one only where it is on the grid (measured 2026-12-17: 101 rows, and
  138 accepted points for 137 without the word).
- The periodic steady-state analysis (`pss`) has its own choice of the
  step (`dcpss.c`) and no such word. It is not touched.
- The build without XSPICE is not built and not tested here. Its code
  is written: the place where the step is shortened is one for both
  builds. Only `dctran.c` was given to the compiler without XSPICE,
  with the switch of the shared library and without it, to see that it
  is accepted; no object was made of it. There `CKTminBreak` is 5e-5 of
  the largest step and not less than 1 fs, so section 4.3 reaches
  further.
- After a `resume` this build takes the `CKTminBreak` of the build
  without XSPICE (5e-5 of the largest step: 50 fs for `tran 1n 100n`),
  as it did before this work. A run that is stopped on a point less
  than that before a breakpoint drops the breakpoint when it is
  resumed. With the word a run can be stopped on such a point: a time
  10 fs before a pulse turns, stopped on and resumed, gave 132 rows
  for 138 of the run that was not stopped; with `.options
  minbreak=1e-15` both have 138 (measured 2026-12-17). Not cured here.
- A time shortly before or behind a breakpoint can cost the run
  several rows where one away from the breakpoints costs one or two:
  up to four before the start of a pulse, up to eight behind an update
  of the temperature (section 4.5, "Near a breakpoint"). The bound of
  2 K rows for K times does not hold for such times. Not cured here.
- A time shortly before a breakpoint that a code model of XSPICE asks
  for during the run is not treated as the last item of section 4.4
  treats one before a breakpoint of a source: the run begins behind
  that breakpoint with twice the short step. Not measured.
- The last row of the run is what it is without the word. Where the
  run ends one digit off tstop, a list with tstop does not change
  that.
- No test tells a time that is kept as tstop from one that is kept as
  it is written (section 3): the end of the run reaches both.
- That the list is freed with the job rests on reading the code and on
  a probe of the first part (valgrind).
- Not run: the shared library (no tree is configured for it). The job
  owns the vector of its times and the state of section 4.8, and
  nothing of the word is static, so a reset of the library frees it
  with the task. The call by which a caller of the library sets the
  step (`sharedsync()`) stands before the place where the step is
  shortened for a time; a step that the caller has redone after it was
  accepted is tried again as every other step.
- `param_vec=` and `param_step=` with `uic` behind them on the card are
  as they were: numparam ends the run with `Undefined parameter [uic]`
  (measured 2026-12-17). Only the `=` of `infotimes` is left alone
  before `uic`.
- An `Error:` of a `tran` line that is refused is not freed, as the
  error of any line that `if_run()` refuses (`tran-temperature.md`,
  section 5).

## 6. Where the code is

| file | what |
| --- | --- |
| `src/include/ngspice/trandefs.h` | `TRANan`: the times that are left (`TRANinfoCount`, `TRANinfoTimes`), the time that is next (`TRANinfoNext`), `TRANinfoAt`; `TRAN_INFOTIMES` |
| `src/spicelib/analysis/transetp.c` | `TRANsetParm()` takes `infotimes` (the job keeps the vector); `TRANparms[]` |
| `src/spicelib/parser/inp2dot.c` | `tran_words()`, called by `dot_tran()` with tstop: the word, the checks of section 2, tstop in another spelling, the times outside the run and their warning; `sched_list()`, the values of a list, which reads the list of `param_vec` and this one; `sched_value()` ends a list at `infotimes` |
| `src/frontend/inpcom.c` | `inp_fix_param_values()` leaves `uic` behind `infotimes=` on a `.tran` card as it is |
| `src/spicelib/analysis/cktdelt.c` | `job_free()`: `CKTdelTask()` frees the times with the job |
| `src/frontend/spiceif.c` | `com_snload()` clears the list of the job it reads: the snapshot has the address the vector had in the run that wrote it |
| `src/spicelib/analysis/dctran.c` | section 4. `info_start()`: the list in rising order, each time once, when the run begins. `info_reached()`: at every accepted point (`nextTime:`), before the run can be stopped there, the times that the point reaches. `info_step()`: the step that ends on the time that is next, the two equal steps in front of it, the breakpoints that come first; called once in `DCtran()` behind the breakpoints and `sharedsync()` of both builds, before the events of XSPICE. In `DCtran()`: the time of the point is the number of the list (top of the loop of a step), the step behind the point (where a point is accepted, and for the first step), in the locals `info_save`, `info_delta`, `info_land` |

The list and the time that is next are in the job, as the schedule of
the temperature is, because a run that is stopped goes on with its job
and two `.tran` cards of one deck each have their own.

In `DCtran()` the call of `sharedsync()` of the build without XSPICE
was moved up, to directly behind the breakpoints of that build, so that
the code of both builds meets in one place before the events of XSPICE
are worked off. Nothing lies between the old place and the new one in
that build.

## 7. Tests

| where | what |
| --- | --- |
| `tests/regression/infotimes/infotimes-line.cir` | the forms that can be read on the `tran` line: brackets or none, commas, numbers, any order, capitals, the word given twice. The line without the word has no row at 10, 25 and 80 ns; with brackets each is a row; every other form is that run, row by row |
| `tests/regression/infotimes/infotimes-card.cir` | the same on the `.tran` card, and values that are expressions of `.param` |
| `tests/regression/infotimes/infotimes-words.cir` | the word before, between and behind `uic` and the words of a schedule of the temperature, and with tstart: within each group one run, row by row, with the times as rows |
| `tests/regression/infotimes/infotimes-2000.cir` | 2000 times on a `tran` line, every 50 ps: each is a row |
| `tests/regression/infotimes/infotimes-outside.cir` | lists of which some times are outside the run: the run of the times that are left; of which all are: the run without the word |
| `tests/regression/infotimes/infotimes-exact.cir` | section 4.2: the time of the row is the number of the list, with scale factors, in another order and twice (4.1), with tstart, tmax and `uic`, with 0 and tstop in the list, and for two times within the first step, of which the second is one digit off the sum, with at most one row more for each. Section 4.4: for a time a hundredth into the first step, the step from its row is as long as the first step of the run without the word, and the run has at most one row more |
| `tests/regression/infotimes/infotimes-count.cir` | section 4.5: 20 times cost less than 41 rows; the same 20 as breakpoints cost more than 40. In its run with a step of 5 ns one of the 20, 374.8 ns, is a row of the run without the word too; the deck says so and holds that the 19 others are none |
| `tests/regression/infotimes/infotimes-accuracy.cir` | section 4.6: the error against cos(w t) and the sum v^2 + (L/C) i^2 at the end, with the word, without it and with the times as breakpoints |
| `tests/regression/infotimes/infotimes-break.cir` | section 4.3: a time on a breakpoint of a pulse, 0.5 fs before it, 0.5 fs behind it, 0.5 fs before the end of the run: the run without the word; 10 ps before and behind: rows of their own, at most 4 more; two times 0.5 fs apart: one row. Section 4.5, near a breakpoint: 10 ps before the breakpoint of 5 ns, where a time costs most: a row, at most 4 more |
| `tests/regression/infotimes/infotimes-resume.cir` | section 4.8: two cards, run twice; a run stopped twice and resumed has the rows of the run that was not; a run stopped on the row of a time 1 ps before a breakpoint and resumed; a line behind another; a line without the word behind them |
| `tests/regression/infotimes/infotimes-temp.cir` | section 4.9 |
| `tests/regression/infotimes/infotimes-klu.cir` | a diode rectifier with Sparse and with KLU: the times are rows of both, and the runs agree |
| `tests/regression/infotimes/infotimes-event.cir` | a circuit with event nodes (`adc_bridge`, `d_inverter`, `dac_bridge`): the times are rows, and the output falls and rises within 0.2 ns of where it does without the word. Only in a build with XSPICE |
| `tests/regression/infotimes/infotimes-snload.cir` | a stopped run saved, the circuit removed, loaded (`infotimes-snload.sp`), resumed: it ends at tstop with the waveform of the run without the word, and the time that was left is no row |
| `tests/regression/exitstatus/tran-infotimes-refused-line.cir` | every reason of section 2 on `tran` lines, and which reason is given where several apply. Its `.err` is the whole standard error: `Error:` with the one reason of each line and the line behind it, in the order of the lines |
| `tests/regression/exitstatus/tran-infotimes-refused-*.cir`, the five others | a reason each on the `.tran` card of a batch run: status 1, no rawfile |
| `tests/regression/exitstatus/tran-infotimes-outside.cir`, `-outside-card.cir` | the warning of section 3 with its numbers, once for a line, on `tran` lines and on the card; the lines that get none, one of them with tstop in other spellings than that of the line; a time just behind tstop beside one that is tstop |

Where a deck says that the run without the word has no row at the
times of its list, it counts the times that no row is nearer to than
1 ps and holds that they are all of them. A sum of the distances would
be met by one time alone.

What each part of section 4 rests on was tried in a build with a switch
for it (2026-12-17): without the order of 4.1 `infotimes-line`, `-card`
and `-exact` fail; without 4.3 `-break`; with the order cut at a time
`-count` and `-accuracy`; without the step behind the point `-break`
and `-resume`; without `TRANinfoAt` `-break` and `-resume`; without the
number of the list as the time of the point `-exact`; with the second
step of a run left as short as a first step that was shortened
`-exact`.

Not held by a test:

- That a time which stands twice in the list is taken once (4.1). With
  the times in rising order and the equal ones left in the list, all
  tests pass: one point reaches both, so the rows are the same. It is
  to be held where the plot of the values is made, which has one row
  for each time of the job: `infotimes=[80n 10n 25n 10n]` gives three.
  Until then the tests hold the order only.
- That a step which had been cut to end on a breakpoint and is
  shortened for a time is no longer marked as ending on one (4.4). With
  the mark left on, all tests pass.
- What a time near a breakpoint costs, but for the one case of
  `infotimes-break.cir` (4.5).

In one `run` of a deck with several `.tran` cards the transient that
runs first has other rows than those behind it, with the word and
without it (137 and 108 rows in `infotimes-card.cir`; so it was before
this work). The decks with cards therefore hold a card with the word
against a second card without it.
