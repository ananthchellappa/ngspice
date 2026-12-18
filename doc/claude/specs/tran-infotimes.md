# Times of a transient analysis at which the values of the devices are kept: `infotimes`

Status: the five parts of the work are built and are described here as
they are, 2026-12-18. The word is Spectre's: the user lists times on the
line of a transient analysis, the solver lands on each, and a second
plot of the run, `Infotimes Snapshot`, holds the values of the circuit
and of its devices at those times.

| | | commit |
| --- | --- | --- |
| built | the word `infotimes` on the `.tran` card and on the `tran` line is read, checked and kept in the job of the analysis (sections 1 to 3) | 7036158ed |
| built | the run has a time point at each time of the list, at the time to its last digit, and such a point is no breakpoint (section 4) | 8515c0caa |
| built | the plot `Infotimes Snapshot` of the run: a row for each time point that reached a time of the list, with the nodes and, for every instance of every device, the values that the device only gives; in memory, and in the rawfile of a run that writes one (section 5); the line `capability.tran-infotimes=1` of `ngspice --features` (section 5.10) | 44563495b |
| built | the word `infodevices` beside the list, which names the devices whose values the plot has, and the line `capability.tran-infodevices=1` (section 5.12); a warning for a plot whose size is estimated above 256 MB, never a refusal (section 5.9); a line of the run log for the plot, `Run: infotimes ...` (section 5.13) | a61755e16 |
| built | what the plot holds for instances of Verilog-A modules (OSDI), with the tests that hold it (section 5.15), and the section for a program complete (section 5.14). No source file of the simulator is changed | this commit |
| not built | a text report of the values | |
| not built | the word on the periodic steady-state analysis (`pss`) | |

The fourth part changed nothing of what the three parts before it
made: a line without `infodevices` gives the plot, the rawfile and the
standard output that it gave, but for the line of the run log (section
5.13). The fifth part changed no source file: the executable of its
build is that of the fourth, byte for byte.

Devices of Verilog-A modules (OSDI) and code models of XSPICE are in the
plot by the same rule as the built-in devices, with what their tables
say that they give. For Verilog-A modules section 5.15 says what that
is, and five tests hold it. For code models one test holds that such a
run ends well and that the plot is sound; no more is tested for them
(section 5.8).

For a program that writes the deck and reads the plot, such as a
schematic editor: section 5.14 has what it has to know, with every
string as the executable prints it, and stands alone.

## 1. What the user writes

```
.tran 1n 100n infotimes=[10n 25n 80n]
tran 1n 100n uic infotimes=[10n 25n 80n]
```

```
.tran tstep tstop [tstart [tmax]] [uic] [param=temp param_vec=[...] [param_step=h]] [infotimes=[t1 t2 ...] [infodevices=[name ...]]]
```

- The `.tran` card and the `tran` command are read by the same code and
  take the same words. `infotimes` stands behind the positional values,
  with or without the words of a schedule of the temperature
  (`tran-temperature.md`), before, between or behind them, and before or
  behind `uic`.
- `infodevices=[name ...]` names the devices whose values are kept at
  those times. It stands on a line that has `infotimes`, before or
  behind it, and is section 5.12.
- The list is read as the list of `param_vec` is (`tran-temperature.md`,
  sections 1.1 and 4.1). The square brackets are accepted and not
  required: they are read as blanks, and the list ends at the next word
  of the card (`uic`, `param`, `param_vec`, `param_step`, `infotimes`,
  `infodevices`) or at its end. A list of `param_vec` without brackets
  ends at `infotimes` and at `infodevices` too. Blanks or commas
  separate the values. One comma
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
   that is named;
4. then the two reasons of `infodevices` (section 5.12), in their
   order.

`infotimes=[1e999 4k7]` is refused for `4k7`, and `infotimes=[]
param=temp` with `param=temp needs param_vec, ...`.

On the card:

- `infotimes=` with no value reaches the card reader and has the reason
  of the table, at the end of the card, before the next word that has an
  `=` (`infotimes= param=temp ...`) and before `uic`. The reader of a
  deck puts braces around what stands behind an `=` for numparam; on a
  `.tran` card it leaves such an `=` alone (`inp_fix_param_values()`),
  and `uic` behind the `=` of `infotimes`, of `param_vec` and of
  `param_step` too: each of the three is refused with its own reason
  there (`tran-temperature.md`, section 4, for the two of a schedule).
  What stands behind `infodevices=` is left alone altogether (section
  5.12).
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
without the word, row by row, with no second plot.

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

The tests hold the order through the rows of the run, and the second
plot shows what the user gets: `infotimes=[80n 10n 25n 10n]` gives
three rows, in rising order (`infotimes-plot.cir`). That the list of
the job has a time once which stands in it twice is told by no test,
and the plot does not tell it either: one point reaches both, and a
point is one row (section 5.2), so a run that kept the time twice would
have the same rows in both plots (section 8).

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
- A time before tstart is landed on as every other. The plot of the run
  begins at tstart and does not have it; the second plot has its row
  (section 5.2).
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

"Reached" here means: the run goes on to the time behind it. The row of
the second plot for such a time is the row of that point, with the time
of the point (section 5.2); the point is at most `CKTminBreak` away
from the time.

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

Of these numbers near a breakpoint the tests hold one: `infotimes-break.cir`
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

Every part of the code that touches the run is behind
`TRANinfoCount > 0`. Two calls are made for every transient analysis,
where it begins and where it goes on behind a stop (`OUTinfoBegin()`):
without a list they remove the variable `infotimes_plot`, so that it
never names the plot of an earlier run (section 5.5), and do nothing
else. Such a run makes no second plot. Where a transient begins, the
three fields of the job for the run log (section 4.8) are set to
nothing, with a list or without.

Compared 2026-12-17 with the third part built: the rawfiles of
`ngspice -b -r` of seven decks without the word, each with Sparse and
with KLU, written by this build and by the build before the word
existed, are the same byte for byte but for the two lines of each
header that name the day and the build (`Date:`, `Command:`): a pulse
on an RC with `.op` and `.ac` beside the `.tran` (three plots), the
devices of `infotimes-plot-devices.cir` (R, C, L, V and I sources, a
diode, a bipolar transistor, MOS transistors of level 54 in a
subcircuit and of level 10), a schedule of the temperature, code models
of XSPICE with an event node, an LC tank with `uic`, a Verilog-A
instance, and a chain of 1000 MOS transistors. What the runs print
differs in the name of the file, the memory that is free and the lines
of the progress, and in nothing else.

Compared again 2026-12-18 with the fourth part built, against the
build of the commit before it, for lines with `infotimes` and without
`infodevices` too: the rawfiles of `ngspice -b -r` of
`features/tran-infotimes-raw.cir`, `infotimes/infotimes-plot-rawfile.sp`,
`runlog/rc-tran.cir`, `features/tran-cards-raw.cir` and
`features/tran-infotimes-guard-raw.cir` are the same but for the lines
`Date:` and `Command:`. The standard output of the decks that have the
word has the one line `Run: infotimes ...` more (section 5.13) and
differs in nothing else but the times and the memory of the run; the
standard error has the warning of section 5.9 for the deck with 600
times and is the same for the others.

The fifth part (2026-12-18) has no such comparison to make: it changed
no source file, and the executable that its tests ran is the one of the
fourth part, the same bytes.

### 4.8 What the job keeps

| field of `TRANan` | what |
| --- | --- |
| `TRANinfoCount`, `TRANinfoTimes` | the list; from the start of the run in rising order, each time once |
| `TRANinfoNext` | the time that is next; the run has reached those before it |
| `TRANinfoAt` | not 0 where the time point that the run stands on is one that a step was shortened for (the last item of section 4.4) |
| `TRANinfoPlot` | the handle of the second plot of the run (section 5): NULL until the first row and behind the end of the run |
| `TRANinfoDevCount`, `TRANinfoDevs` | the names of `infodevices` as the line has them (section 5.12); 0 and NULL without the word. The job owns the names and their vector |
| `TRANinfoVecs`, `TRANinfoInsts`, `TRANinfoName` | what the second plot of this run has, for the line of the run log (section 5.13): its vectors, the instances whose values are among them, and its name where it is in memory. Set to nothing where a run begins, in front of everything that can end it, and until its plot is begun; the name is empty again where a run has gone on behind a stop without the plot that it had (section 5.13) |

So a run that is stopped and resumed goes on with the times that are
left, also when it is stopped on the point of a time, and with its
second plot and its names; two `.tran` cards of one deck each have
their own list, their own names, their own place in the list and their
own plot; an analysis that is run a second time begins with the first
time of its list and a new plot; a second `tran` line has nothing of
the line before it; and `reset` reads the card again. The step that was shortened is not in the job: it is
chosen and used within one step, and the run cannot be stopped between.

### 4.9 With a schedule of the temperature

An update of the schedule is a breakpoint and stays one. A time of the
list that is the time of an update is reached by the point of the
update (section 4.3), and the run is the one of the line without that
time. A time beside the updates is a point of its own, and the
temperature of that point is the one the schedule has there.

The row of the second plot at the time of an update has the values that
the row of the run has there: those of the temperature before the
update, which is made behind the point (`tran-temperature.md`).

## 5. The plot `Infotimes Snapshot`

A transient analysis whose job has a list, and whose run reaches at
least one time of it, has a second plot beside the plot of the run. It
holds the values of the circuit and of its devices at the time points
that reached the times of the list. What follows is agreed with the
maintainer of a schematic editor that reads the plot, and a program may
rely on it.

### 5.1 One plot for a run

- The name of the plot (`pl_name`, `$curplotname`, the line `Plotname:`
  of a rawfile) is `Infotimes Snapshot`, with these capitals and
  nothing else. Programs tell plots apart by words of that name: it has
  no word of the name of an analysis (`Transient`, `Operating Point`,
  `AC`, `DC`, ...), and none is to be added to it.
- The name by which `setplot` takes the plot is `info` and a number,
  `info2`. Plots are numbered by one counter that goes on where a name
  is taken, so the number cannot be guessed, and is not always that of
  the plot of the run: the variable of section 5.5 has the name.
- The title and the date of the plot are those of the circuit and of
  the day, as in every plot.
- The plot is made with its first row. A run that reaches no time of
  its list has none: a list of which every time is outside the run
  (section 3), a run that ends or is stopped for good before the first
  time, a run with `uic` whose list has only times that the instant 0
  reaches (section 5.2).
- Each run has its own: two `.tran` cards with lists make two plots in
  one `run`, an analysis that is run again makes a new one and leaves
  the old one as it is, and so does a second `tran` line.

### 5.2 Its scale and its rows

The scale of the plot is `time`, of the type time. The plot has one row
for each time point of the run that reached a time of the list
(sections 4.2 and 4.3), in rising order.

- The time of a row is the time of its point: the number of the list,
  to the last digit, where the run made the point for the time; and the
  time of the other point where a point that the run has for another
  reason reached the time, a breakpoint no further than `CKTminBreak`
  from it.
- Two times of the list that one point reached are one row. A time that
  stands twice in the list is one row.
- A time before tstart has its row. The plot of the run has no row
  there.
- The time 0 of a run without `uic` is a row with the operating point
  of the run, the first row of the plot of the run.
- With `uic` the instant 0 is not solved, and 0 in the list is dropped
  with the warning of section 3. A time that the instant 0 reaches all
  the same, one within `CKTminBreak` of 0 such as `0.5f`, has no row:
  the run has no values there, and the plot of the run has no row at 0
  either.
- A run that is stopped has the rows of the times that it reached, and
  the rows behind a `resume` are added to the same plot.

The rows are those of the time points of the run. With the variable
`interp`, where the plot of the run has the rows of the grid of tstep,
the second plot is not interpolated: it has the rows of the points that
were computed, the same as without the variable.

### 5.3 Its vectors

The plot has the same vectors whatever is saved: `save`, `.save`,
`.probe`, `save none` and `.options savecurrents` change nothing in it.

- The node voltages and the branch currents that the plot of the run
  has when nothing is saved, under the same names (`out`, `x1.mid`,
  `v1#branch`; in a rawfile `v(out)`, `i(v1)`). The nodes that such a
  plot leaves out are left out here: the inner nodes of devices
  (`#internal`, `#drain`, `#source`, `#collector`, `#base`, ...), the
  nodes that `.probe` makes, and a node whose name is that of the
  scale, `time` in these letters. So the plot has one vector `time`,
  its scale, also when it is written into a file and loaded again.
- For every instance of every device of the circuit, or with the word
  `infodevices` for every instance that the word names (section 5.12),
  each value that
  the command `show` prints for it and that the device only gives: in
  the table of the device type it can be asked for and cannot be set,
  and it is neither redundant nor marked as uninteresting (`IF_ASK`
  without `IF_SET`, `IF_REDUNDANT` and `IF_UNINTERESTING`; the rule of
  `param_forall()` in `frontend/device.c` with "cannot be set" added).
  Only a value that is one real or one integer number: no flag, no
  string, no complex number, no array. An integer is kept as a real
  number, as in every plot.
- The name of such a vector is the name that `save` takes for the
  value: `@` and the name of the instance as the circuit has it, then
  the word of the table in brackets. `@r1[i]`, `@m1[gm]`, and in a
  subcircuit `@m.x1.m1[gm]`, `@r.xa.x2.x3.r1[i]`. `print
  @m.x1.m1[gm]` finds the vector in the plot, and `save @m.x1.m1[gm]`
  gives a vector of the same name in the plot of the run. In a rawfile
  the names are written as the batch writer writes those of the plot of
  the run: `i(@r1[i])` for a current, `v(@m1[vth])` for a voltage,
  `@m1[gm]` as it is.
- Where the table of a device type has a word twice, `save` asks for
  the first value of that word that can be asked for. The plot has that
  value under the name, or none where that one is not of the kind
  above.
- A value that a device cannot give in this run is not in the plot, and
  no message says so: the device is asked for each value once, at the
  first row, and a value for which it has no answer gets no vector. The
  MOS model of level 10 has the gate charge `qg` in its table and gives
  no answer for it; `show` prints `<<NAN, error = 7>>` there. A value
  that a device gave at the first row and does not give at a later one
  is 0 in that row (no device is known that does so).
- Nodes of the event simulator of XSPICE (digital nodes) are not in the
  plot. The plot of the run does not hold them either: they are kept
  with the circuit, for the plot of the run.

What a device type gives is what its table says. As the plot has them
(2026-12-17): a resistor, a capacitor and a voltage source `i` and `p`;
an inductor `flux`, `v`, `i` and `p`; a current source `current`, `v`
and `p`; a diode `vd`, `id`, `gd`, `cd` and `cdsw`; a bipolar
transistor `vbe`, `vbc`, `ic`, `ib`, `ie`, `gm`, `go`, `gpi`, `gmu`,
`gx`, `cpi`, `cmu`, `cbx` and `csub`; a MOS transistor of level 54
gives 55 values (`id`, `vth`, `vdsat`, `gm`, `gds`, `gmbs`, the
voltages, the capacitances `cgg` ... `css`, the charges, the gate and
junction currents, ...). Values that can be set, such as the resistance
or the width, are not in the plot: they are in the deck. An instance of
a Verilog-A module gives its output variables (section 5.15).

### 5.4 Its values

The values of a row are those of the accepted time point. They are
taken where the plot of the run takes its row (`CKTdump()` in
`DCtran()`), directly behind it and from the same places: the time of
the point, the solution of the point for the nodes, and the devices,
which are asked as they are asked for a saved `@device[value]`. So a
vector that the plot of the run has too (a node, a branch, a saved
`@device[value]`) has the same number in the row as in the row of the
run at that time, bit for bit. The tests hold this for the nodes and
for a value of a resistor, a capacitor, an inductor, a voltage source,
a current source, a diode, a bipolar transistor and a MOS transistor of
level 54 in a subcircuit, with Sparse and with KLU; for code models;
for the output variables and the inner nets of Verilog-A instances
(section 5.15); and at an update of a schedule of the temperature.

### 5.5 The current plot and the variable `infotimes_plot`

The current plot when `tran`, `run` or `resume` returns is the plot of
the run, as without the word, also while the run is stopped: `.meas`,
`print`, `write`, `plot` and `let` behind the analysis work on the plot
of the run. The second plot is in the list of plots and is never made
the current one by the simulator.

`quit` in a session that has set `askquit` names the plots that were
not written into a file and asks whether to quit. It does not count the
second plot, which is marked as written when it is made: the session
is asked what it is asked behind a run without the word, and one that
has written the plot of its run quits at once.

The variable `infotimes_plot` is a string, the name by which `setplot`
takes the plot (`info2`): `echo $infotimes_plot`, `setplot
$infotimes_plot`, `if $?infotimes_plot`.

- When `tran`, `run` or `resume` returns, the variable is set if the
  transient analysis that ran last in the command has a second plot in
  memory, and it is removed if that analysis has none: its line has no
  list, the run has reached no time of it yet, the job was loaded by
  `snload` (which has no list), or the run writes into a file.
- Every transient analysis that begins removes the variable, with a
  list or without, and the first row sets it. So with two `.tran` cards
  that have lists the variable names the plot of the one that ran
  last, which is the card that stands first in the deck (`run` makes
  the cards from the last to the first), and behind a run without the
  word it is not set, also when the user had set it.
- A run that goes on behind a stop sets it again for its plot.
- `destroy` of the plot that the variable names removes the variable,
  and so does `removecirc`, which takes the plots of the circuit that
  it removes out of the list of plots. These two are the ways in which
  a plot leaves the list, so the variable names a plot of the list as
  long as the user does not set it by hand. (`remcirc` leaves the
  plots, and the variable.)
- A command that runs no transient analysis leaves the variable as it
  is: behind `op` or `ac` it still names the plot of the transient
  before, if that plot is still there.

### 5.6 A run that ends early

The plot holds the rows of the times that the run reached, and it is a
plot as any other, whatever ends the run: an error (`Timestep too
small`), a `stop` that is never resumed, the circuit removed
(`remcirc`, a new `source`), `reset`, `quit`. With no time reached
there is no plot. The handle by which the run adds its rows belongs to
the job of the analysis and is freed with it; the plot stays in the
list of plots.

While a run is stopped the plot can be used, and it can be changed or
destroyed. A run that goes on looks whether the plot is still what it
made: in the list of plots, each vector in it, real, with the rows of
the run. If so, the rows behind the stop are added to it. If not, the
plot is left as the user has it, and the rows behind the stop are the
first of a new plot, which the variable then names. The plot and its
vectors are known by where they are and by the number that each plot
and each vector gets once (`pl_serial`, `v_serial`): a plot that is
made in the memory of one that was destroyed, by `load` for one, is
not taken for it (`doc/codex/issues/0127`, where the plot of the run
itself is told the same way).

Tried with valgrind (2026-12-17, a copy of the executable linked with
its symbols): the decks `infotimes-plot-ends.cir` (two cards, `reset`,
stop and `resume`, the plot destroyed during a stop, a stop that is
never resumed, an error end, the circuit removed during a stop),
`infotimes-plot-rawfile.cir`, `infotimes-plot-devices.cir`,
`infotimes-plot.cir`, `infotimes-plot-temp.cir`,
`infotimes-plot-xspice.cir` and the commands of
`tests/osdi/infotimes-plot.cmd`. No invalid read or write and no use of
a value that was not set. No block that the code of the plot has
allocated is lost; what is left of it at the end of the process are the
vectors of the plots, which are still in the list of plots, and no
handle. The blocks that are lost in these runs are those of the
executable without the word: the handle of the plot of a run that is
stopped and never ended (`beginPlot()`, three in the first deck), and
blocks of the deck reader, of `load`, of the transfer function analysis
and of the temperature set-up of two MOS models.

### 5.7 The rawfile

A run that writes its plots into a file (`ngspice -b -r file deck`,
`run file`) writes one plot at a time, row by row. The rows of the
second plot are kept in memory while the plot of the run is open, and
are written when that one is complete: the plot of the run first, whole,
and the plot `Infotimes Snapshot` directly behind it, whole, with the
header of every plot. In a binary file (the default) and in an ASCII
file (`set filetype=ascii`). `load file` reads both plots, the second
with its rows and values.

- With other analyses in the deck the plots keep the order of the
  analyses, and the second plot stands directly behind its transient:
  `.ac`, `.op`, `.tran`, `.tf` give the plots AC Analysis, Operating
  Point, Transient Analysis, Infotimes Snapshot, Transfer Function.
- A run that reaches no time of its list writes the file of the line
  without the word.
- The header of the second plot has the number of its rows when it is
  written (`No. Points: 3`, in the eight places that the writer fills
  in for the other plots when they are complete). Where the file is the
  standard output (`ngspice -s`), the other plots have 0 there and a
  line `@@@ <place> <rows>` on the standard error; the second plot has
  its number and no such line.
- No plot is made in memory for such a run, and the variable
  `infotimes_plot` is not set.
- If the plot of the run has no row (a run that fails before its first
  row) nothing is written for the second plot: the header of the plot
  of the run is then without its variables, as without the word, and a
  plot behind it would not be read.

Nothing else is printed for the second plot, in memory or in a file: no
second line `No. of Data Columns`, no second `No. of Data Rows`, no
note. A program that reads what the run prints reads what
it read before, with two exceptions that the fourth part added: where
the run log is on, the standard output has one line `Run: infotimes
...` for the plot (section 5.13), and the standard error has a warning
for a plot that is estimated to be large (section 5.9) and one for
names of `infodevices` that name nothing (section 5.12).

### 5.8 Verilog-A devices and code models

Both are in the plot by the rule of section 5.3, with no code of their
own.

- An instance of a Verilog-A module (OSDI) has its output variables
  (opvars) in the plot: in the table of the instance they are the
  values that can be asked for and not set. Its parameters are not in
  the plot. What the plot holds for such an instance, what it does not,
  and the tests that hold it are section 5.15.
- A code model of XSPICE has its instance variables of the kind real or
  integer in the plot (`MIFask()`). The code models of the build have
  few such values; the analog nodes around them are in the plot as
  every node, the event nodes are not (section 5.3). Held by one test,
  `infotimes-plot-xspice.cir`, with an analog code model (`gain`) and
  three with an event node between them (`adc_bridge`, `d_inverter`,
  `dac_bridge`): the run ends at tstop, the plot has its four rows, and
  the analog nodes have in each row the number of the row of the run.
- Numerical devices of CIDER are in the plot by the same rule. Tried
  once by hand, 2026-12-17, and held by no test: the one-dimensional
  diode of `examples/cider/diode/diotran.cir` with three times gave a
  plot with `@d1[vd]`, `@d1[id]`, `@d1[g11]` and `@d1[c11]`, and the
  current and the node of the diode had in each row the number of the
  row of the run.

### 5.9 What it costs

Measured 2026-12-17 on a chain of 500 inverters, 1000 MOS transistors
of level 54, 502 nodes, with Sparse and one thread, one run each
(`tran 10p 10n`, ten times, one each nanosecond):

| | without the word | with ten times |
| --- | --- | --- |
| rows of the plot of the run | 1038 | 1044 |
| vectors of the second plot | | 55511: the time, 504 nodes and branches, 55 values of each transistor, 6 of the two sources and the capacitor |
| largest size of the process | 25.8 MB | 47.1 MB |
| time of the analysis | 10.2 s | 8.8 s |

So the plot takes 21 MB there: about 300 bytes for a vector, with its
name and what the run keeps to ask for it, and 8 bytes for each of its
rows. The time of ten rows is below what one run differs from the next
on the machine these were made on (the run with the word was the
faster one).

What a row costs was measured with 200 times on the same circuit
(`tran 10p 2n`, a time every 10 ps): 2.39 s for 0.92 s without the
word, 253 rows of the run for 214, and 125 MB for 23 MB. Of the 1.47 s
about 0.17 s are the 39 time points more; the rest is 6 to 7 ms for a
row, where a time point of this circuit takes 4.3 ms. A row costs that
because each of its 55511 values is asked of its device by one call and
is stored in a vector of its own, each a block of memory elsewhere. The
number of values grows with the devices, not with what the user looks
at. The word `infodevices` names the devices whose values are kept
(section 5.12). Measured 2026-12-18 on the chain of
`tests/regression/features/tran-infotimes-guard.inc`, the same 500
inverters, `tran 10p 2n` with the 200 times, one run each:

| | without the word | 200 times | 200 times and `infodevices=[m.x1.x1.x1.x1.*]` |
| --- | --- | --- | --- |
| vectors of the second plot | | 55511 | 615: the time, 504 nodes and branches, 110 values of the two transistors of one inverter |
| largest size of the process | 21.4 MB | 124.0 MB | 22.2 MB |
| time of the analysis | 0.41 s | 0.66 s | 0.48 s |

(The machine was less loaded than on the day before; the rows are 217
without the word and 256 with the times.)

A circuit of Verilog-A modules. Measured 2026-12-18 on the largest one
that the tree has, `tests/osdi/threads-1500.cir`: 1500 instances of a
threshold detector with crossing events (`crossdet` of `cross_hs.osdi`),
12002 unknowns, with Sparse and one thread, four runs each (`tran 1n
100n`, ten times, one every 10 ns):

| | without the word | ten times | ten times and `infodevices=[n.xa.x0.x0.n0]` |
| --- | --- | --- | --- |
| rows of the plot of the run | 162 | 168 | 168 |
| vectors of the second plot | | 12005: the time, 12002 nodes and branches, 2 values of the voltage source | 12003: the time and the 12002 nodes and branches |
| largest size of the process | 43.5 to 43.6 MB | 48.1 to 48.6 MB | 48.1 to 48.8 MB |
| time of the analysis | 0.113 to 0.121 s | 0.120 to 0.128 s | 0.125 to 0.129 s |

The module has no output variable, so the plot has no value of its 1500
instances. What it holds are the unknowns of the circuit: the input,
the branch of the source, and for each instance its four output nodes
and the four currents of these outputs, which are unknowns that the
module has (`n.xa.x0.x0.n0#flow(out)`, 6000 of them; section 5.15).
These are nodes and branches of the plot, and `infodevices` does not
leave them out: naming one instance takes the two values of the voltage
source out and nothing else. The plot takes 4.5 to 5.1 MB, where the
estimate below has 4.8 MB for 12005 vectors at ten times. In the mean
of the four runs the analysis takes 6 ms more with the ten times (5 %)
and 10 ms more with the name beside them; the run has six time points
more with the times (4 %).

A warning for a plot that is estimated to be large. Before the first
row of the plot is made, where its vectors are known, the size that the
plot can come to is estimated:

```
vectors x (bytes of a vector + 8 x times)
```

- `vectors` is the number of vectors of the plot: the time, the nodes
  and branches, and the values of the devices that are in it.
- `times` is the number of times of the list of the run (section 4.1:
  those inside the run, each once) that the run had not reached before
  the time point of the first row. Each can add a row, and a row is 8
  bytes in every vector. Two times that one point reaches are one row,
  so the plot can stay smaller than the estimate, and never gets
  larger.
- `bytes of a vector` is 340 for a plot in memory and 120 for a run
  that writes into a file (section 5.7), which makes no plot and keeps
  the rows, the names and what it needs to ask for each value until the
  plot of the run is complete in the file. Both numbers were measured,
  2026-12-18, on the chain above with its 55511 vectors, Sparse and one
  thread, as the largest size of the process (`/usr/bin/time`, the
  resident set) with the plot less that of the run without the word,
  by the number of vectors. The runs were made with the build of the
  commit before the fourth part, which makes a vector as that part
  does; the run of 200 rows in memory was made again with the build of
  the fourth part, 124.0 MB:

  | rows of the plot | in memory, MB | less 21.6 MB, bytes for a vector | into a file, MB | less 20.1 MB, bytes for a vector |
  | --- | --- | --- | --- | --- |
  | 1 | 40.1 | 349 = 341 + 8 | 26.9 | 128 = 120 + 8 |
  | 10 | 43.6 | 415 = 335 + 80 | 30.3 | 193 = 113 + 80 |
  | 200 | 124.1 | 1936 = 336 + 1600 | 111.2 | 1721 = 121 + 1600 |

  A MB here is 2^20 bytes. The numbers are those of one build on one
  machine: a vector of a plot with its name, the entry of the run that
  asks for its value, and what the allocator adds to each block.

When the estimate is above 256 MB (2^28 bytes), the analysis gets one
line on the standard error, where the other warnings of the word are:

```
Warning: infotimes: 55511 vectors at 600 times take about 272 MB; infodevices=[name ...] names fewer devices
```

the number of vectors, the number of times, and the estimate in MB
without a fraction. Nothing else is done: the run goes on, the plot is
made whole, and no variable and no option changes the limit. The line
is printed once for a plot that is begun, so once for an analysis, and
a second time only where a run goes on behind a stop with a new plot
because the user has changed or destroyed the first (section 5.6).

The tests show the warning without holding the memory that it names:
their 600 times lie within 1 fs of the instant 0, so the first time
point reaches them all and the plot has one row (section 4.3). 55511
vectors at 600 times are 272 MB in memory and 260 MB for a file, and
warn; at 500 times they are 230 MB, and with `infodevices` naming two
transistors 615 vectors are 3 MB, and neither warns. No run was made
that holds 256 MB in such a plot: that the estimate is near the truth
for a large plot rests on the row of 200 times above (estimated 103 MB
in memory, measured 102.5 MB more than without the word; 91 MB and
91.1 MB for a file).

### 5.10 The lines of `ngspice --features`

`capability.tran-infotimes=1` (`features-switch.md`). The line means:
this executable makes the plot of this section for a transient analysis
whose line has the word. The number goes up when something of this
section that a program relies on changes.

`capability.tran-infodevices=1`, directly behind it. The line means:
this executable takes the word `infodevices` beside `infotimes` as
section 5.12 says. The warning for a large plot (section 5.9) and the
line of the run log (section 5.13) came with the word and have no line
of their own: an executable that has this line has both. The number
goes up when something of section 5.12 that a program relies on
changes. The first line stays 1: nothing of what it stands for was
changed.

### 5.11 The shared library

Not built and not run here; read in the code. The second plot never
becomes the current plot and no row of it passes `OUTpData()`. So the
callbacks of the library that announce a plot and hand over its rows
(`sh_vecinit()` in `beginPlot()`, `sh_ExecutePerLoop()` in
`OUTpData()`, which reads the current plot) see the plot of the run and
nothing of the second plot: a caller gets no callback for it. It is in
the list of plots, so `ngSpice_AllPlots()`, `ngSpice_AllVecs()` and
`ngGet_Vec_Info()` give it and its vectors, and the command `setplot`
reaches it. The plot is made and grows in the thread of the simulation,
as the plot of the run does; its vectors grow through `dvec_extend()`,
which takes the lock that the library has for that. Nothing of the plot
is static: the handle is in the job, so a reset of the library frees it
with the task.

The names of `infodevices` and the numbers for the run log are fields
of the job too (section 4.8), and the fourth part added no static
variable: the names are matched with a function that keeps nothing
(`ng_idmatch()`), and the marks of the entries that name something
live within `info_begin()`. Read 2026-12-18, not run: `ngSpice_Reset()`
is `totalreset()`, which calls `com_remcirc()` for every circuit;
that deletes the two tasks of the circuit (`CKTdelTask()`), and
`job_free()` there frees each name and their vector with the job. So a
reset neither loses the names nor keeps them for the circuit that is
loaded next. The two warnings go where every warning of the simulator
goes, to the caller's function for what is printed.

One thing a caller of the library must not do, read in the code and not
run: make the second plot the current plot while its run is on or
halted (`setplot` between `bg_halt` and `bg_resume`, or from another
thread). `sh_ExecutePerLoop()` hands over the last row of every vector
of the current plot into an array that has the size of the plot of the
run, and the second plot has many more vectors than that one. The
weakness is older than this plot: any `setplot` to a larger plot during
a run does the same. A caller reads the second plot by its name
(`info2.@m1[gm]`, `ngGet_Vec_Info()`), or makes it the current plot
when the run has ended.

### 5.12 The word `infodevices`: the devices whose values are kept

```
tran 1n 100n infotimes=[10n 25n 80n] infodevices=[m1 r1 m.x1.*]
.tran 1n 100n infodevices=[r?, m.x1.m1] infotimes=[10n 25n 80n]
```

Without the word the plot has the values of every instance of every
device (section 5.3). With it the plot has

- its scale, `time`, and every node voltage and branch current, as
  without the word: the word names devices, and leaves the nodes alone;
- the values of the instances that at least one entry of the list
  names, each instance once, however many entries name it, under the
  names and in the order that they have in the plot of the line without
  the word.

Nothing else of the plot changes: its name, its rows, the variable, the
rawfile. `infodevices=[*]` gives the plot of the line without the word,
vector for vector and bit for bit: the files that `write` and `run
<file>` make of the two are the same but for the line `Date:`.

Where it stands and how it is read:

- On a line that has `infotimes`, on the card and on the `tran` line,
  before or behind `infotimes`, before, between or behind the words of
  a schedule of the temperature, before or behind `uic`. The word is
  read in any case.
- The list is read by the reader of the list of `infotimes`
  (`sched_list()`), in the same manner: the square brackets around the
  list are accepted and not required and are read as blanks; blanks or
  commas separate the entries; one comma behind the last entry is
  passed over; the list ends at the next word of the card (`uic`,
  `param`, `param_vec`, `param_step`, `infotimes`, `infodevices`) or at
  its end.
- Commas. On a `tran` line the command reader comes first, and the
  table of section 2 ("Commas") holds for this list as it stands:
  `infodevices=r1,,c1` runs with the two names, `infodevices=[r1,,c1]`
  is the error of two commas, and a comma before the first name is
  passed over. On the card the table does not hold: the reader of the
  deck leaves what stands behind `infodevices=` as it is (the last item
  of this list), so every comma reaches the reader of the card. Two
  commas with no name between them are the error there with brackets
  and without (`infodevices=[r1,,c1]`, `infodevices=r1,,c1`; a card
  with `infotimes=[10n,,25n]` runs), and a comma before the first name
  is passed over (`infodevices=,r1` runs; a card with `infotimes=,10n`
  ends with an error of the deck reader). Measured 2026-12-18.
- An entry ends at a blank, a comma, a parenthesis or `=`, and at
  nothing else: a sign, a dot, `*` and `?` are part of it, and so is a
  square bracket inside a name ("Square brackets in a name", below). (A
  value of the other lists is taken apart at a sign.)
- The word given twice counts once, the last time, as every list of
  the line does (section 1); the names of the first are forgotten.
- On the card the reader of the deck leaves everything between
  `infodevices=` and the next `=` of the card as it is
  (`inp_fix_param_values()`): a name is no expression, and is not put
  into braces for numparam, which would look for a parameter of that
  name and end the run (`Undefined parameter [r1]`). A bare name of a
  `.param` is therefore not replaced by its value there.

An entry is

- the name of an instance as the circuit has it, which is the name that
  `show` prints and that `save @name[...]` takes: `r1`, `m1`, in a
  subcircuit `m.x1.m1`, three subcircuits deep `r.xa.x2.x3.r1`, a
  Verilog-A instance `n1`, a code model `adac`;
- or a pattern for such names: `*` stands for any run of characters,
  also for none, and `?` for one character. A pattern is held against
  the whole name: `r?` names `r1` and `rc` and not `r.xa.x2.x3.r1`,
  `*1` names every instance whose name ends in 1, `m.x1.*` the MOS
  transistors of the subcircuit `x1`, `*.xa.*` every device in the
  subcircuit `xa` and in those inside it. No other character is
  special, and none takes the meaning of `*` or `?` away.

Square brackets in a name. An instance can have square brackets in its
name: a schematic editor names the instances of an array `r1[0]`,
`r1[1]`, and what is in an array of subcircuits `r.x1[0].r9`. Such a
name is written as it is:

```
tran 1n 100n infotimes=[10n] infodevices=[r1[0] r.x1[0].r9]
```

- In the list of `infodevices`, from that word to the next word of the
  line, a `[` that stands directly behind a character of a name belongs
  to the name, and so does the `]` that closes it. Every other bracket
  of the line is read as a blank, as the brackets around a list are
  (`tran_words()`). So the brackets around the list are told from those
  of a name by what stands in front of them: `infodevices=[r1[0]]`,
  `infodevices=[ r1[0] ]` and `infodevices=r1[0],c[1]` name what they
  say.
- `r1` names the instance `r1` and neither `r1[0]` nor `r1[1]`: the
  name is held against the whole name of an instance. A pattern takes a
  bracket as any other character: `r1[*]` names `r1[0]` and `r1[1]`,
  `*[0]` every instance whose name ends in `[0]`.
- A `[` that is not closed stays in its entry: `infodevices=[r1[ c1]`
  has the entries `r1[` and `c1]`, which name nothing and are in the
  warning below.
- A name with a parenthesis, a comma or `=` in it cannot be written as
  it is, because an entry ends there. `?` stands for such a character.
- A name that begins with a word of the line directly in front of a
  bracket (`uic[0]`) is taken for that word, as a name that is such a
  word is (section 5.14, item 3): the list ends there, and the line is
  refused for what stands in the brackets (` Error: unknown parameter
  on .tran - ignored`).

Names are compared by the rule that the deck has for its names
(`ng_idmatch()`, which is `ng_ideq()` for a pattern): under the case
modes `fold` (the default) and `preserve`, `R1`, `r1`, `M.X1.M1` and
`m.x1.m1` are one name; under `distinguish` they are two, and an entry
names an instance only in the letters of the circuit. Under `fold` an
entry is kept in small letters, as the deck is read, and is printed so
in the warning below. The reader of the line does that itself
(`sched_list()`): a line of a deck, of its control section too, has
been made lower case by the reader of the deck before, but a line that
is typed, or sent to a ngspice that is kept running, has not, and
`infodevices=[R1]` on it names `r1` all the same.

An instance of a subcircuit (`x1`) is no device: it has no values and
no name in the circuit, and an entry `x1` names nothing. A pattern
names what is in it (`*.x1.*`).

An instance whose device type has no value in the plot (a code model
without instance variables, section 5.8) can be named: the entry names
something and gets no warning, and adds no vector.

An entry that names no instance of the circuit is no error. The run
goes on, the plot has the values of what the other entries name, and
the analysis gets one warning on the standard error, whatever the
number of such entries:

```
Warning: infodevices: 1 of 2 names match no device: zz9
Warning: infodevices: 5 of 7 names match no device: q*, x1, m? and 2 more
```

how many of how many, and the first three of them in the order
written, with the number of the others where there are more. Where no
entry names anything the plot has its scale and the nodes and
branches, and no value of a device.

The names are held against the circuit where the plot is begun, at the
first row (`info_begin()`), and not where the line is read: the warning
comes during the run, behind the warning of section 3 where the line
has both. A run that reaches no time of its list makes no plot, looks
at no name and prints no such warning. A run that goes on behind a stop
with a new plot (section 5.6) holds the names against the circuit
again, and warns again.

A list that cannot be used is an error of the line, in the manner of
section 2: `Error: <reason>` with the line behind it, the analysis is
not run, and a batch run with such a card ends with status 1 and no
rawfile.

| what | the reason |
| --- | --- |
| `infodevices=` with no name: nothing behind the `=`, `infodevices=[]`, or the next word of the card directly behind it (`infodevices= uic`, `infodevices=infotimes=[...]`) | `infodevices has no names: it takes the names of the devices whose values are kept` |
| the word on a line that has no `infotimes` | `infodevices without infotimes: infotimes=[t1 t2 ...] has the times at which the values of the devices are kept` |
| two commas with no name between them, where the reader of the card gets them | `infodevices has an empty value between two commas: value <n>` |

The last is a word that cannot be read, and comes first (section 2,
item 1). The two others come behind every reason of a schedule of the
temperature and of `infotimes`, the list with no name before the list
of times that is missing: `infodevices=[] infotimes=[]` is refused for
the times, `infodevices=[]` alone for the names.

A line whose list of times is given and of which no time is inside the
run (section 3) is no error: the job has no list and no names, and the
run is the one of the line with neither word.

The word given twice is no error: it is what the reader does for
`infotimes` and for `param_vec`.

The job keeps the names (section 4.8), so each `.tran` card and each
`tran` line has its own, a run that is stopped goes on with them, an
analysis that is run again has them again, `reset` reads the card
again, and the job is freed with them (`job_free()`). A job that
`snload` reads has none: the snapshot holds addresses of the run that
wrote it.

Verilog-A instances and code models are named as every instance is.
For Verilog-A instances the tests of section 5.15 hold it:
`tests/osdi/infotimes-plot.cmd` (`infodevices=[n1]`, the two output
variables of the instance and no value of the resistor) and
`tests/osdi/infotimes-values.cmd` (an instance in a subcircuit by the
name that the circuit gives it, `n.x1.nx`, and by a pattern in
capitals, `N.X1.*`; two instances without an output variable, which
are named without a warning and add no vector). For code models
`infotimes-plot-xspice.cir` holds that the plot is sound
(`infodevices=[again adac r1]`, with the two values of the resistor),
and `tests/regression/features/tran-infodevices-codemodel.cli`, which
reads the standard error, that an entry which names a code model
without a value in the plot gets no warning.

### 5.13 The line of the run log

Where the run log is on (`run-log.md`: a batch run without the variable
`norunlog`, a session that has set `runlog`), a transient analysis
whose run has begun a second plot prints one line when it returns,
directly before its line `Run: end tran`:

```
Run: infotimes 3 of 3 times, vectors 10, devices 3, plot info1
Run: end tran, accepted 62, rejected 0, iterations 125, elapsed 0.000 s, cpu 0.000 s
```

| item | what |
| --- | --- |
| `infotimes R of L times` | L, the times of the list of the run (section 4.1: those inside the run, each once), and R, how many of them the run has reached when the analysis returns |
| `vectors V` | the vectors of the plot, the scale among them: the number of the line `No. Variables:` of the plot in a rawfile |
| `devices D` | the instances of which the plot has at least one value |
| `plot infoN` | the name by which `setplot` takes the plot, the value of the variable `infotimes_plot`. Not on the line of a run that has no such plot in memory when the analysis returns: the line ends behind `devices D` there. That is a run that writes into a file (section 5.7), and a run that has gone on behind a stop without the plot that it had and has begun no other (below) |

- One line for each return of the analysis. An analysis that ends
  early, for an error or for a stop, has the line with the times that
  it has reached, and the line stands with the line `Run: end tran`,
  directly before it, where the run log puts that one for such an end
  (behind the message of the front end). A run that is stopped and
  resumed has the line twice: at the stop, `2 of 3 times`, and when
  `resume` returns, `3 of 3 times`, both with the same plot.
- A plot that was destroyed or changed while its run was stopped is not
  gone on with (section 5.6), and the line of the run that goes on does
  not name it: until a time that is left begins a new plot, the line
  has the times that the run has reached and the vectors and devices of
  the plot that the run had, and no name, and the variable
  `infotimes_plot` is not set. A run that is stopped behind its last
  time and resumed without its plot ends with `Run: infotimes 3 of 3
  times, vectors 8, devices 2`. Where the run begins a new plot, the
  line names that one, and its times are still those of the whole run.
- No line for an analysis without the word, for one that has reached
  no time of its list when it returns (it has no plot), and where the
  run log is off. What an earlier run of the same card has made does
  not count: the card run again and stopped before its first time, or
  refused before its first row (`Error: no data saved for Transient
  analysis; analysis not run`), has no line.
- Where the analysis is stopped, the line can stand behind a progress
  line of the run on the same line of the standard output. A run that
  takes more than a quarter of a second of processor time prints
  ` Reference value :  8.30000e-10` with a carriage return and no line
  end behind it, again and again (not with `-o`, with the variable
  `norefvalue` or in the background). A stop prints nothing else on
  the standard output before the two lines of the run log, so the
  first of them stands behind that carriage return: ` Reference value
  :  8.30000e-10<CR>Run: infotimes 2 of 3 times, vectors 615, devices
  2, plot info1` (measured 2026-12-18 with `ngspice -p`). A program
  finds the line behind the last carriage return of its line, and not
  with `^Run: infotimes`; or it sets the variable `norefvalue` (`set
  norefvalue`), with which the run prints no progress line and the
  line stands at the start of its line (measured the same day).
  Without the word the line `Run: end tran` of a run that is stopped
  stands there, as it did before the fourth part. Not changed here: it is
  the run log's (`run-log.md`, section 4).
- R is counted in times, not in rows: two times that one point reaches
  are two times and one row.
- The line is the only thing that the fourth part adds to the standard
  output of a run. The filter of `tests/bin/check.sh` drops every line
  that begins with `Run: `, so no reference of the suite has it.

### 5.14 For a program that writes the line and reads the plot

This section stands alone. A string in `code` is what the executable
prints or takes, letter for letter; `<...>` stands for a value.

1. **Is the feature there.** `ngspice --features`, with `/dev/null` as
   the standard input, prints `capability.tran-infotimes=1` where
   `infotimes` makes the plot, and `capability.tran-infodevices=1`
   where `infodevices` is taken too. An executable without the switch
   prints `unrecognized option '--features'` on the standard error and
   no such line, reads its standard input and ends with status 1. With
   a word on its `.tran` card a batch run ends with ` Error: unknown
   parameter on .tran - ignored`, status 1 and no rawfile, and a `tran`
   line with one is not run. One with the first line alone refuses
   `infodevices` (a card: `Undefined parameter [r1]`, status 1).
2. **The words** stand behind the positional values of the line, in any
   order and case, before or behind `uic` and a temperature schedule:
   `.tran 1n 100n infotimes=[10n 25n 80n] infodevices=[m1 r? m.x1.*]`
   `tran 1n 100n uic infotimes=10n,25n,80n infodevices=m1,r1`
   The brackets may be left out; blanks or commas separate. A time is a
   number as a card has one (`10n`, `1e-8`, `25ns`), on the card also an
   `{expression}`, in seconds, in any order. `infodevices` needs
   `infotimes` on its line. A word given twice counts the last time.
3. **A name** of `infodevices` is the name that `show` prints for an
   instance: `r1`, in a subcircuit `m.x1.m1`, a Verilog-A instance
   `n1`. Or a pattern, held against the whole name: `*` is any run of
   characters, `?` one (`m.x1.*`, `r?`). `R1` is `r1`, but not under
   the case mode `distinguish` (`set casemode=distinguish` before the
   deck is read, or `-D casemode=distinguish`). Square brackets in a
   name are written as they are (`r1[0]`, `r.x1[0].r9`), inside the
   brackets of the list or without them. A subcircuit instance (`x1`)
   is no device; `*.x1.*` names what is in it. A word of the line
   (`uic`, `param`, `param_vec`, `param_step`, `infotimes`,
   `infodevices`) in the list ends it and is read as the word:
   `[r1 uic]` is a run with `uic`, `[r1 infotimes]` is refused. Name a
   device of that name by a pattern (`infotime?`).
4. **The plot.** Only a run that reaches a time of its list has one, in
   memory, beside the plot of the run, which stays the current plot.
   - Its name (`$curplotname`, `Plotname:`) is `Infotimes Snapshot`.
     `setplot` takes it as `info<n>`; the variable `infotimes_plot` has
     that name when `tran`, `run` or `resume` returns (`if
     $?infotimes_plot`, `setplot $infotimes_plot`) and is removed where
     the transient that ran last has no such plot.
   - Its vectors, in the order of a file of the run: the scale `time`;
     the nodes and branches of a plot in which nothing is saved (`out`,
     `x1.mid`, `v1#branch`, in a Verilog-A instance `n1#n`); then for
     each instance, or with `infodevices` for each one that is named,
     `@<instance>[<value>]` for each value that `show` prints, that
     cannot be set and that is one real or integer number: `@r1[i]`,
     `@m.x1.m1[gm]`, of a Verilog-A instance its output variables
     that are numbers. What is saved changes nothing in it.
   - One row for each time point that reached a time, in rising order,
     at the number of the list. Two times less than the smallest
     distance of two breakpoints apart (1 fs for `tran 1n 100n`), or
     the same time twice, are one row. Without `uic` the time 0 is the
     row of the operating point; with `uic` it is outside the run.
   - A number is what `save` of that name has in the plot of the run at
     that time point, bit for bit. The row at an update of a schedule
     of the temperature has the values from before the update.
5. **In a rawfile** (`-r <file>`, `run <file>`; binary or
   `filetype=ascii`) the plot stands directly behind the plot of its
   transient, with its own header: `Plotname: Infotimes Snapshot`,
   `Flags: real`, `No. Variables: <v>`, `No. Points: <p>` (blanks
   behind the number), `Variables:`, and `Binary:` with p times v
   numbers of 8 bytes or `Values:` in letters. Names there: `v(out)`,
   `i(v1)`, `v(n1#n)`, and of a value `i(@r1[i])` where it begins with
   `i`, `@m1[gm]` as it is where it begins with `g`, `c` or `q` or is
   `p`, `v(@m1[vth])` for every other, but `i(@i1[current])` where the
   instance begins with a small `i`. No plot is made in memory and no
   variable is set; nothing is printed for the plot but items 7 and 8.
   `write` of a plot in memory has its vectors by name behind the scale.
6. **Errors.** The analysis is not run. A `tran` line: on the standard
   error `Error: <reason>`, `in   .tran <the line>`, an empty line and
   `tran simulation(s) aborted`; `$sim_status` is 1 and the commands
   behind it run. A card in a batch run: `Error on line <n> or its
   substitute:`, the card, the reason on a line of its own; status 1,
   no rawfile. The reasons:
   `infotimes has a value that is no number: <value>, value <n>`
   `infotimes has an empty value between two commas: value <n>`
   `infotimes has no values: it takes the times at which the values of the devices are kept`
   `infotimes has a time that is not finite: <t> s`
   `infodevices has no names: it takes the names of the devices whose values are kept`
   `infodevices without infotimes: infotimes=[t1 t2 ...] has the times at which the values of the devices are kept`
   `infodevices has an empty value between two commas: value <n>`
7. **Warnings**, one line each on the standard error. The run goes on
   (status 0 in batch). When the line is read, and at each `reset`:
   `Warning: infotimes: 3 of 5 times are outside the run and are dropped, the first of them 2e-07 s`
   (below 0, later than tstop, or 0 with `uic`). With the first row:
   `Warning: infodevices: 5 of 7 names match no device: q*, x1, m? and 2 more`
   (the first three; with no name left the plot has nodes only), and
   `Warning: infotimes: 55511 vectors at 600 times take about 272 MB; infodevices=[name ...] names fewer devices`
   for a plot that is estimated above 256 MB. Nothing is refused.
8. **The run log** (a batch run, or `set runlog`), on the standard
   output directly before `Run: end tran`:
   `Run: infotimes 3 of 3 times, vectors 10, devices 3, plot info1`
   the times reached, of those inside the run; the vectors with the
   scale; the instances with a value; the name of the plot, left out
   for a run into a file and where the plot was destroyed during a
   stop. A run that is stopped has the line at the stop (`2 of 3
   times`) and again when `resume` returns (`3 of 3 times`, the same
   plot). At a stop it can stand behind a progress line and a carriage
   return on one line: `set norefvalue` prevents that.
9. **Cost.** A vector takes about 340 bytes and 8 for each row; 55511
   vectors (1000 MOS transistors of level 54) cost 6 to 7 ms a row.
   `infodevices` leaves devices out, never nodes or branches.
10. **Limits.** A text or an array is no vector (section 5.15).
    - A vector of an instance with square brackets in its name, and a
      current inside a Verilog-A instance (`n1#flow(a,b)`), is in the
      plot, in `display` and in a rawfile, and cannot be named in
      `print`, `plot` or `let`: `print @r2[0][i]` answers `Error: no
      such device or model name r2`.
    - `destroy` of the plot of the run while it is stopped (`destroy
      all`), and `resume`: the run goes on, and the rows behind the
      stop are the first rows of a new plot of the run, which is the
      plot in use, with the word and without it
      (`doc/codex/issues/0127`; before that, ngspice could end there
      with a segmentation fault). The rows before the stop went with
      the plot. `destroy` of the second plot alone: its rows behind
      the stop are a new second plot.
    - `ngSpice_AllPlots()` lists the plot, and the shared library gives
      no callback for it. Do not make it the current plot while its run
      is on or halted: each step's data callback writes past its array.

### 5.15 Instances of Verilog-A modules (OSDI)

No code of the plot is written for them. An instance of a module of a
library that `osdi` or `pre_osdi` has loaded is asked as every device
is, by the rule of section 5.3, and the nets that it has inside are
nodes of the circuit. The fifth part of the work tried what that gives
and holds it by four tests in `tests/osdi`, beside the one of the
third part. It found no defect of the plot and changed no source file.
What follows is what the build does (2026-12-18); "by hand" marks what
was tried once and is held by no test.

**What the plot has** of an instance `nm` of a module:

| of the module | in the plot | name | held by |
| --- | --- | --- | --- |
| an output variable that is a real number: a variable of the module that has a description or a unit, which `show` prints | yes | `@nm[vab]`, `@nm[gt]` | `infotimes-values.cmd` |
| an output variable that is an integer | yes, kept as a real number | `@nm[bin]`, `@nm[tk]` | `infotimes-values.cmd`, `infotimes-temp.cmd` |
| an output variable that is a text | no; `show` prints it | | `infotimes-values.cmd` |
| a parameter of the instance, a real number, an integer or an array, and the words that the loader adds for every instance (`m`, `dt`, `temp`) | no: it can be set | | `infotimes-values.cmd` |
| a parameter of the model | no: it is no value of an instance | | `infotimes-values.cmd` |
| a net inside the module | a node, as in the plot of a run in which nothing is saved | `nm#n`; in a rawfile `v(nm#n)` | `infotimes-values.cmd`, `infotimes-temp.cmd`, `infotimes-runs.cmd` |
| a net inside the module whose name begins as the inner node of a built-in device does: `base`, and by `info_node()` also `internal`, `source`, `drain`, `collector`, `emitter` | no, and not in the plot of a run in which nothing is saved either | (`nb#base`) | `infotimes-values.cmd`, for `base` |
| a current that the module has as an unknown: that of a branch whose voltage it sets or whose current it reads | a node of the type voltage | `nh#flow(a,b)`; in a rawfile `v(nh#flow(a,b))` | `infotimes-temp.cmd` |
| the current of a wire by which the loader joins two nodes of an instance | a branch | `nh#tie:a:b#branch`; in a rawfile `i(nh#tie:a:b)` | `infotimes-temp.cmd` |

A module without an output variable has no value in the plot: its
instances add their nets and nothing else. No module of the tree has an
array as an output variable; the rule of section 5.3 leaves one out
(read in `info_values()`, not run).

**The name of an instance** is the one that `show` prints: `n1`, in a
subcircuit `n.x1.nx`, two subcircuits deep `n.x1.x2.nm` with the net
`n.x1.x2.nm#n` (the last by hand). `infodevices` takes that name or a
pattern (`N.X1.*`), by the case mode of the deck. An instance without
an output variable can be named: it gets no warning and adds no vector
(`infotimes-values.cmd`, `infotimes-temp.cmd`, `infotimes-kinds.cmd`).
`infodevices` leaves no net, no current and no branch of a module out
(section 5.9, the table of the 1500 instances).

**In a rawfile** the name of an output variable gets its wrapper
(section 5.14, item 5; the batch writer of section 5.3) by its first
letter and not by what it is: `v(@n1[vab])`, `@n1[gt]` as it is, and
the integers `v(@n1[bin])` and `v(@n1[tk])`, of the type voltage. The
plot of the run writes a saved `@n1[bin]` in the same way
(`infotimes-runs.cmd`).

**The numbers.** Each value of a row is the number that `save
@nm[<variable>]` has in the row of the run at that time, bit for bit,
and so is each net. Held for a value that follows the nodes (`vab`),
an integer that follows them (`bin`: 0, 1 and 2 in three rows), values
of several instances of one module with other parameters, of two
modules of one library and of three libraries in one circuit, with
KLU and with Sparse (`infotimes-values.cmd`); for modules with hidden
state, whose output variables differ between the operating point and
the time points behind it (`isteplist_hs.osdi`: 2 in the row of the
time 0, 1 in the rows behind it), for a module with a delay
(`absdelay_compact.osdi`) and one with noise sources
(`negnoise_compact.osdi`), each with both solvers
(`infotimes-kinds.cmd`). With two threads, every module divided among
them, the plot has the numbers of the run with one thread, bit for bit
(`infotimes-values.cmd`). More than two threads were not tried.

**A schedule of the temperature** (`param=temp param_vec=[...]`). A
row has the values of the temperature that is in force at its time
point. An update is made behind its time point, so the row at the time
of an update has the values from before it, and the row behind it the
new ones. `infotimes-temp.cmd` holds this for an output variable that
reads `$temperature` (`gt`), an integer that does (`tk`), and one that
follows a parameter of the instance that is an expression of `temper`
(`fv`): with a step to 77 degrees at 40 ns the rows at 10, 25 and 40 ns
have 1 mS, 300 and 0.02, those at 50 and 80 ns 1.5 mS, 350 and 0.03;
with a ramp that is updated every 10 ns (`param_step=10n`) the rows at
5, 10, 25, 40, 50 and 80 ns have the values of 27, 27, 47, 57, 67 and
97 degrees, those of the last update before each. Every row is the row
of the run bit for bit.

An output variable does not tell where the row is taken: the
evaluation of the module writes it, and the first evaluation at the
new temperature is that of the next step. In a build that took the
row behind the update, the output variables of the row at 40 ns kept
their numbers. The deck therefore has a resistor with a temperature
coefficient beside the modules, whose current the simulator works out
when it is asked: 1 mA in the row at 40 ns, and that test fails on such
a build.

**A module that joins two of its nodes by the temperature.** For
`tie_hot` (`tieres_cur.osdi`, a wire between two terminals up to 350 K)
and `col_temp` (`coltemp_up.osdi`, a net inside the module at a
terminal up to 350 K) a schedule that crosses 350 K has the circuit set
up for both sides before the first row (`tran-temperature.md`), so the
plot has the same vectors in every row: the net `nc#n`, the branches
`nh#tie:a:b#branch` and `nc#tie:a:n#branch`, and `nh#flow(a,b)`. Up,
from 27 to 127 degrees at 1 ms with rows at 0.5, 1 and 1.5 ms: the
wires carry 2 mA and 1.5 mA in the first two rows and 0 in the third,
and `nc#n` goes from 3 V to 2 V. Down, from 127 to 27 degrees, with
both instances named: the values of 127 degrees and then those of 27,
no value of a device and no warning. Each row is the row of the run
(`infotimes-temp.cmd`).

**From one run to the next** (`infotimes-runs.cmd`, one instance of
`iv_meter` and a capacitor, both named in `infodevices`):

- a run that is stopped behind 30 ns has the rows of 10 and 25 ns with
  the numbers of the run that is not stopped; resumed, the same plot
  has its third row, each row with the numbers of its own run. A run
  that was stopped takes other steps, so the third row is within 1e-4
  of that of the run that was not, and not the same bit for bit;
- a second line with another list has a plot of its own, and the plot
  before keeps its rows; `reset` and the line again give the same
  numbers;
- `alter n1 w = 2` and `altermod mm g = 3m`, `altermod mm bins = 10`:
  the next run has the output variables that the new parameters make
  (`gt` 2 mS, then 6 mS; `bin` in steps of 0.1 V);
- `run <file>`, binary and in letters: the second plot stands behind
  the transient with 11 variables and 3 points in its header, 264 bytes
  of numbers in the binary file, 11 lines of variables and 33 of values
  in the other; loaded again its rows are those of the run in memory
  and of the transient of the same file.

By hand, each once on 2026-12-18:

- `alter n1 w = 3` while the run is stopped, and `resume`: the two
  rows before the stop have 1 mS and the two behind it 3 mS, in one
  plot. `alter` of a parameter by which a module joins other nodes
  than it did when the circuit was set up, while the run is stopped:
  `resume` ends with the error of the loader (`Error: nc: module
  col_res: does not join a and n now, and did in the setup.`), the plot
  keeps the rows that it had and the variable stays set. `$sim_status`
  is 1 behind that `resume` and `endreply` counts it; it was 0 and not
  counted before issue `0129`.
- Two `.tran` cards with lists in one deck with a Verilog-A instance: a
  plot each.
- `ngspice -b -r` of a deck that loads its library with `pre_osdi` in a
  `.control` section: two plots in the file, the second with 9
  variables and 3 points and 216 bytes of numbers, and the line `Run:
  infotimes 3 of 3 times, vectors 9, devices 1`.
- The pipe server (`ngspice -n --pipe-server`), with `osdi`, a deck
  sent by `circbyline` and `infodevices=[N1]`: the answers of a line
  without the word, the variable set, and `setplot $infotimes_plot`
  reaches the plot with its three rows. No test holds it: the driver of
  `tests/regression/pipeserver` does not tell ngspice where the
  libraries of `tests/osdi` are and does not skip on a machine for
  which they are not built.
- A module with crossing events (`cross-sine.cir`) with eight times,
  three of them within 1 ps of the first crossing: as many events as
  without the word, the last at the same time, one row more.
- valgrind on the deck of `infotimes-temp.cmd` with two modules, names
  of which one names nothing, and both schedules: no error and no
  block lost; 727,917 bytes are still reachable at the end, 12,391 more
  than without the words, the vectors of the two plots that the session
  still has.

**What it costs** is section 5.9: on 1500 instances of a module without
an output variable the plot has 12005 vectors, of which 6000 are
currents that the module has as unknowns, and ten rows cost 5 MB.

**The libraries** of the five tests are committed in `tests/osdi` with
their sources; `tests/osdi/README` says how each was built.
`infovals_compact.osdi` (`infovals.va`) is new with the fifth part: no
other library of the directory has an output variable that is an
integer, one that follows a node, or one that reads `$temperature`. The
others are `pkept_compact.osdi`, `vecparam_hs.osdi`,
`isteplist_hs.osdi`, `absdelay_compact.osdi`, `negnoise_compact.osdi`,
`tieres_cur.osdi` and `coltemp_up.osdi`.

**Not tried:** a compact model of a process, with hundreds of output
variables for each instance (each is a vector, section 5.9); a module
whose output variable is an array; more than two threads; the shared
library.

## 6. Limits

- Without `infodevices` the plot has the values of every instance of
  every device. Its size is estimated and warned of, never refused
  (section 5.9): a long list of times on a large circuit takes the
  memory that the warning names, and no variable or option changes the
  limit of 256 MB.
- The estimate rests on two numbers that were measured on one circuit,
  one build and one machine, and counts a row for each time that is
  left, which is an upper bound (section 5.9). No run was made that
  holds 256 MB in such a plot.
- `infodevices` names instances, not values and not nodes: the plot has
  every value of a named instance (55 of a MOS transistor of level 54)
  and every node and branch of the circuit, whatever is named.
- A name of `infodevices` is held against the circuit when the plot is
  begun, not when the line is read: a name that no device has is told
  during the run, and not at all by a run that reaches no time of its
  list (section 5.12).
- An instance of a subcircuit is named by a pattern only, and so is a
  device whose name is a word of the line or begins with one in front
  of a bracket; no character takes the meaning of `*` or `?` away
  (section 5.12).
- A name of a device that has a parenthesis, a comma or `=` in it
  cannot be written as it is in the list of `infodevices`: an entry
  ends there. `?` stands for such a character. A square bracket can be
  written (section 5.12).
- On the card the commas of the list of `infodevices` are not treated
  as those of the list of `infotimes` are: two commas with no name
  between them are an error there with brackets too, and a comma
  before the first name is passed over (section 5.12).
- The line of the run log is printed at every return of the analysis,
  so twice for a run that is stopped and resumed (section 5.13).
- The line of the run log of a run that is stopped can stand behind a
  progress line, on the same line of the standard output behind a
  carriage return (section 5.13). Not changed here.
- The line of the run log of a run that has gone on without the plot
  that it had, which was destroyed or changed during a stop, has the
  vectors and devices of that plot and no name, until the run begins
  another plot (section 5.13). Not tried: a run whose plot was
  destroyed during a stop and that ends with an error where it is
  resumed, before it goes on (the error of a temperature that was set
  during the stop, `tran-temperature.md`). Read in the code, its line
  still names the plot.
- No text report of the values is written.
- Code models are in the plot and are held by one test; a CIDER device
  was tried once by hand (section 5.8).
- Of a Verilog-A instance the plot has the output variables that are
  one real or integer number. One that is a text is not in it, and no
  message says so; one that is an array would not be (section 5.15).
- An integer of a device is kept as a real number, and the type of a
  value is guessed from its name, as in every plot: the integer
  `@n1[bin]` of a Verilog-A instance is a voltage for the plot, and
  `v(@n1[bin])` in a rawfile (section 5.15). The value `current` of a
  current source is a current, `i(@i1[current])` in a rawfile, where
  the name of the instance begins with a small `i`; a source `I1` under
  the case modes `preserve` and `distinguish` has `@I1[current]`, a
  capacitance by its first letter and written as it is (by hand).
- A net inside a Verilog-A module whose name begins with `base`,
  `internal`, `source`, `drain`, `collector` or `emitter` is not in the
  plot, as it is not in the plot of a run in which nothing is saved:
  the nodes are told apart by their names (sections 5.3 and 5.15). The
  plot of the run has such a net where it is saved by its name without
  `all` (`save a nb#base`; by hand); the second plot has no such word.
- A current that a Verilog-A module has as an unknown is in the plot as
  `<instance>#flow(<nets>)`, of the type voltage, and such a name cannot
  be written in an expression: `print nh#flow(a,b)` answers `Error: no
  function as nh#flow with that arity.` The vector is in `display` and
  in a rawfile, `v(nh#flow(a,b))`. Not cured here.
- A vector of an instance with square brackets in its name (`r2[0]`)
  cannot be written in an expression either: `print @r2[0][i]` answers
  `Error: no such device or model name r2`. It is in `display` and in a
  rawfile, `i(@r2[0][i])`. Not cured here.
- `infodevices` leaves no net of a Verilog-A module out: a circuit of
  1500 instances of a module without an output variable has 12003
  vectors whatever is named (section 5.9).
- The row at the time of an update of a schedule of the temperature has
  the values from before the update (sections 5.4 and 5.15). A program
  that wants the values of the new temperature takes a time behind the
  update.
- For Verilog-A instances no test holds the pipe server, the plot
  beside monitored events, an `alter` during a stop, more than two
  threads, or a compact model of a process; the first three were tried
  by hand (section 5.15).
- Event nodes of XSPICE are not in the plot (section 5.3).
- A node whose name is `time` is not in the plot, as it is not in the
  plot of the run when nothing is saved (section 5.3).
- `quit` with `askquit` does not ask for a second plot that was not
  written into a file (section 5.5): its rows are lost with the
  session without a question.
- Behind `removecirc` the second plot is out of the list of plots and
  the variable is removed (section 5.5). `$curplot` then still names
  the plot of the run, which is out of the list too, as it did before
  this work. Not cured here.
- A value that a device gave at the first row and does not give later
  is 0 in the later rows, without a message (section 5.3).
- The variable `infotimes_plot` is not set for a run that writes into a
  file, and a command without a transient analysis leaves it as it is
  (section 5.5).
- A plot that the user has changed during a stop is not gone on with:
  the rows behind the stop are a second plot of the same name (section
  5.6). A plot of which a vector was only read is gone on with.
- `destroy all` during a stop, or `destroy` of the plot of the run,
  and `resume` behind it could end ngspice with a segmentation fault,
  with the word and without it: the plot of the run itself is gone.
  Measured on the executable before the third part, on that of the
  third part and on ngspice 45.2; whether it crashed depended on what
  the memory held (the same deck ended well when its output was not
  buffered). Not cured with this feature, and cured since: the run
  goes on, and its rows behind the stop are the first rows of a new
  plot (`doc/codex/issues/0127`,
  `tests/regression/exitstatus/resume-destroyed-infotimes.cir`).
- The handle of the plot of a run that is stopped and never ended is
  lost, with the word and without it (`beginPlot()`, section 5.6). The
  handle of the second plot is not: the job frees it. Not cured here.
- A run into a file that is stopped cannot be seen to stop by a
  `stop when` (the stop reads a plot in memory, and there is none), so
  rows that are kept across a stop for a file were not tried; the code
  keeps them in the job and writes them when the plot of the run is
  complete.
- The shared library is not built here (section 5.11). A caller of it
  that makes the second plot the current one while the run is on or
  halted lets the data callback write past its array; read, not run.
- A snapshot (`snsave`) does not hold the list, and `snload` clears the
  list of the job it reads. A run that `snload` brings back goes on to
  its end without an error, without a point at the times that were
  left, and without a second plot; a second plot that the run had
  before stays as it is.
- An interpolated plot (the variable `interp`) has the rows of the grid
  of tstep. The run has its points at the times; the plot of the run
  has a row at one only where it is on the grid (measured 2026-12-17:
  101 rows, and 138 accepted points for 137 without the word). The
  second plot has the rows of the points (section 5.2).
- The periodic steady-state analysis (`pss`) has its own choice of the
  step (`dcpss.c`) and no such word. It is not touched.
- From the second `.tran` card of a deck on, some devices are not what
  they are in the first, with a list of times and without one: the
  lines `txl` and `cpl`, the code models `square`, `triangle` and
  `pwlts`, a `.pss` card behind a `.tran` card, and a lossless line
  behind a second `tran` line (the open points 3 to 6 of
  `doc/codex/issues/0126-the-second-tran-card-of-a-deck-loses-the-breakpoints-of-the-sources.md`).
  A row of the second plot has what such a run has. Not cured here.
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
  the runs of section 5.6 (valgrind), which show no block of it lost.
- That the names of `infodevices` are freed, with the job or where a
  line is refused, rests on reading the code and on runs with valgrind
  (2026-12-18, the executable of the build, which has no symbols):
  `infodevices.cir`, `infodevices-card.cir`, `infodevices-runs.cir`,
  `tran-infodevices-refused-line.cir`, `tran-infodevices-nomatch.cir`,
  `tran-infodevices-nomatch-card.cir` and `rc-tran-infotimes.cir`. No
  invalid read or write and no use of a value that was not set. The
  blocks that are lost are of two kinds, both older than the word: one
  text for each of the ten lines that are refused (the last item of
  this list), and blocks of 1800 bytes in the three decks that have MOS
  transistors of level 54, which the build before the fourth part loses
  through the same calls in `infotimes-plot-devices.cir` (the
  temperature set-up of that model, section 5.6). Without symbols the
  blocks were told apart by their sizes and their callers.
- Not run: the shared library (no tree is configured for it). The job
  owns the vector of its times, the names of `infodevices`, the state
  of section 4.8 and the handle
  of the second plot, and nothing of the word is static, so a reset of
  the library frees it with the task. The call by which a caller of the
  library sets the step (`sharedsync()`) stands before the place where
  the step is shortened for a time; a step that the caller has redone
  after it was accepted is tried again as every other step. What the
  second plot does to the callbacks of the library is section 5.11.
- `param=` with `uic` behind it on the card is refused as it was, with
  `param=uic: a schedule of a parameter other than temp is not
  supported`: the reader of the line takes the word behind `param=` for
  the name of the parameter (measured 2026-12-18, on the build before
  the fourth part and on that of the fourth part). `param_vec=` and `param_step=` with `uic`
  behind them, which numparam ended with `Undefined parameter [uic]`,
  are refused with their own reasons now (section 2).
- An `Error:` of a `tran` line that is refused is not freed, as the
  error of any line that `if_run()` refuses (`tran-temperature.md`,
  section 5).

## 7. Where the code is

| file | what |
| --- | --- |
| `src/include/ngspice/trandefs.h` | `TRANan`: the times that are left (`TRANinfoCount`, `TRANinfoTimes`), the time that is next (`TRANinfoNext`), `TRANinfoAt`, the handle of the second plot (`TRANinfoPlot`), and at its end the names of `infodevices` (`TRANinfoDevCount`, `TRANinfoDevs`) and what the plot of the run has, for the run log (`TRANinfoVecs`, `TRANinfoInsts`, `TRANinfoName`); `TRAN_INFOTIMES`, `TRAN_INFODEVICES` |
| `src/spicelib/analysis/transetp.c` | `TRANsetParm()` takes `infotimes` (the job keeps the vector) and `infodevices` (the job keeps the names and their vector, and frees those it had); `TRANparms[]` |
| `src/spicelib/parser/inp2dot.c` | `tran_words()`, called by `dot_tran()` with tstop: the word, the checks of section 2, tstop in another spelling, the times outside the run and their warning; `sched_list()`, the values of a list, which reads the list of `param_vec` and this one, and with `names` the list of `infodevices`, whose entries it keeps as they are written, in small letters under the case mode `fold`; `sched_value()` ends a list at a word of the card (`tran_word()`, the one list of those words), `infotimes` and `infodevices` among them, and takes a name apart at a blank, a comma, a parenthesis and `=` only; `sched_names_free()`. In `tran_words()` the brackets of the line read as blanks, but for those inside a name of the list of `infodevices` (section 5.12, "Square brackets in a name"); the word `infodevices`, its two reasons of section 5.12 behind those of `infotimes`, and the names handed to the job with the times, or freed |
| `src/frontend/inpcom.c` | `inp_fix_param_values()` on a `.tran` card: leaves `uic` behind the `=` of `infotimes`, of `param_vec` and of `param_step` as it is, and everything behind `infodevices=`. `ng_idmatch()`, beside `ng_ideq()`: an identifier against a pattern with `*` and `?`, by the rule of the case mode |
| `src/spicelib/analysis/cktdelt.c` | `job_free()`: `CKTdelTask()` frees the times and the names of `infodevices` with the job, and the handle of a second plot whose run was not ended (`OUTinfoFree()`) |
| `src/frontend/spiceif.c` | `com_snload()` clears the list of the job it reads, the handle of the second plot, the names of `infodevices` and the numbers for the run log: the snapshot has the addresses of the run that wrote it |
| `src/spicelib/analysis/dctran.c` | section 4. `info_start()`: the list in rising order, each time once, when the run begins. `info_reached()`: at every accepted point (`nextTime:`), before the run can be stopped there, the times that the point reaches. `info_step()`: the step that ends on the time that is next, the two equal steps in front of it, the breakpoints that come first; called once in `DCtran()` behind the breakpoints and `sharedsync()` of both builds, before the events of XSPICE. In `DCtran()`: the time of the point is the number of the list (top of the loop of a step), the step behind the point (where a point is accepted, and for the first step), in the locals `info_save`, `info_delta`, `info_land`. Section 5: `OUTinfoBegin()` where a transient begins and where it goes on behind a stop; for the run log (section 5.13), the three fields of the job set to nothing at the top of the branch of a run that begins, in front of its first return, and the name emptied where a run goes on and `OUTinfoBegin()` has given its plot up; `OUTinfoRow()` directly behind `CKTdump()` for a point that reached a time (the block of `info_reached()` was moved up to there, in front of the events of XSPICE, which do not touch what it reads) |
| `src/frontend/outitf.c` | section 5, the block "infotimes: the second plot of a transient analysis". `info_begin()`: the handle with the time, the nodes (`info_node()`; not a node with the name of the scale) and the values of the devices, of every instance or of those that `infodevices` names (`info_named()`, which marks the entries that name something; `info_unnamed()`, the warning for the others); the estimate of the size and its warning (`INFO_VEC_BYTES`, `INFO_VEC_BYTES_FILE`, `INFO_PLOT_LARGE`); and what the plot has, into the job for the run log. The values of one device type are those of `info_values()` (the rule of section 5.3 for one device type; `info_ask()`, one value of one instance, asked of the device itself and not through `CKTask()`, which ends ngspice for a value that cannot be given when strict errors are set). `info_plot()`: the plot in memory, linked by hand so that it does not become the current plot, marked as written for `quit`, the variable, and the name of the plot into the job for the run log. `OUTinfoRow()`: one row. `info_room()`: room for the rows, doubled and never more than the times that are left. `OUTinfoBegin()`, `info_sound()`: a run that begins or goes on. `OUTinfoFree()`: the handle of a job that is deleted. `OUTinfoGone()`: the variable when a plot is destroyed or taken out of the list. `info_end()`, called by `OUTendPlot()`: the rows into the file of a run that writes one, and the handle freed. `fileInit()` writes the number of rows of this plot at once and prints nothing for it. `freeRun()` frees the rows that were kept |
| `src/frontend/outitf.h` | `runDesc`: `infoRoom`, `infoRows`; `dataDesc`: `specId` |
| `src/include/ngspice/fteext.h` | the four functions `OUTinfo...()`; `ng_idmatch()` |
| `src/frontend/runlog.c` | `runlog_end()`: the line `Run: infotimes ...` of a transient whose job has a list and a plot, printed or held directly before the line `Run: end tran` (section 5.13) |
| `src/frontend/postcoms.c` | `killplot()` calls `OUTinfoGone()` |
| `src/frontend/mw_coms.c` | `com_removecirc()` calls `OUTinfoGone()` for each plot that it takes out of the list |
| `src/frontend/typesdef.c` | `plotabs[]`: the short name `info` for a plot whose name has `infotimes snapshot` |
| `src/frontend/features.c`, `src/include/ngspice/features.h` | `capability.tran-infotimes`, `CAPABILITY_TRAN_INFOTIMES`; `capability.tran-infodevices`, `CAPABILITY_TRAN_INFODEVICES` |

The list, the time that is next and the handle of the second plot are
in the job, as the schedule of the temperature is, because a run that
is stopped goes on with its job and two `.tran` cards of one deck each
have their own. The names of `infodevices` are there for the same
reason. The fields of the fourth part stand at the end of `TRANan`, so
that every field before them is where it was; `cktdefs.h` is not
touched.

The names are held against the circuit in `info_begin()` and not by the
reader of the line: a `.tran` card is read in its place in the deck,
where the devices on the cards behind it are not known yet, and the
plot is begun where each instance is looked at in any case.

`ng_idmatch()` stands beside `ng_ideq()` because the lint of `make
check` (`tests/lint`) wants every comparison of a name that a deck
wrote to go through such a helper: `info_named()` has no comparison of
its own.

The second plot is not made by `beginPlot()` and its rows do not pass
`OUTpData()`. Those two serve the plot that is the current one, with
the save list, the interpolation, the breakpoints of `stop`, `iplot`
and the callbacks of the shared library, each of which is kept in
statics of `outitf.c` for one plot at a time. The second plot needs
none of them, and a row of it is written while the plot of the run is
open.

The fifth part changed none of these files and no other source file:
it added tests, a Verilog-A source with its library and what
`tests/osdi` needs for them (`Makefile.am`, `README`), and wrote this
document and the entry of `NEWS`. Nothing of the plot is written for a
Verilog-A instance: `info_values()` reads the table that `osdiinit.c`
makes for the module, and `info_ask()` calls `OSDIask()` as `save`
does.

In `DCtran()` the call of `sharedsync()` of the build without XSPICE
was moved up, to directly behind the breakpoints of that build, so that
the code of both builds meets in one place before the events of XSPICE
are worked off. Nothing lies between the old place and the new one in
that build.

## 8. Tests

| where | what |
| --- | --- |
| `tests/regression/infotimes/infotimes-plot.cir` | section 5 on a pulse behind an RC: a line without the word makes no second plot and removes a variable that was set by hand; the name of the plot, the variable, the plot in use behind the line; `infotimes=[80n 10n 25n 10n]` gives three rows in rising order, each with the numbers of the row of the run, bit for bit; written with `write`, the plot has `time` as its vector 0, where the scale of a plot stands; a second line makes a new plot and the first stays; a time before tstart has a row; the time 0 is a row with the operating point; two times that one point reaches are one row; a time on a breakpoint is the row of the breakpoint; with `uic` a time that the instant 0 reaches has no row; `destroy` of the plot removes the variable and leaves the plot of the run in use; a line without the word behind them removes the variable; in a second circuit whose capacitor is on a node named `time` (`infotimes-plot-node.sp`) the plot leaves the node out, has as many vectors that are no value of a device as the plot of the run, three, and has its first row at 10 ns when it is written and loaded again; `removecirc` of that circuit takes the plot out of the list and removes the variable |
| `tests/regression/infotimes/infotimes-plot-devices.cir` | sections 5.3 and 5.4 on R, C, L, V and I sources, a diode, a bipolar transistor, an inverter of MOS transistors of level 54 in a subcircuit, a resistor three subcircuits deep and a MOS transistor of level 10, with KLU and with Sparse: behind `save` of one node and a value of each device the plot has every node, and 14 values have in each of the three rows the number of the row of the run, bit for bit, one of them an integer, the `region` of a MOS transistor, which is 1 at 25 ns; a value that can be set is no vector; the value that the device of level 10 does not give is none; the resistor `r1`, the diode and the inductor have 2, 5 and 4 values in the plot, so none that is marked as uninteresting (`sens_dc`, the `p` of the diode) and none under a second word (`c` of the diode, `current` and `volt` of the inductor); `@m.x1.m1[gm]` has the same name in the rawfiles of both plots; the number of vectors is the same with nothing saved and behind `save none`, and the vectors that are no value of a device are as many as the plot of the run has with nothing saved (the diode has a node inside, which both leave out); with `.save`, `.probe` and `.options savecurrents` on cards (`infotimes-plot-devices.sp`) the nodes and values that the cards do not name are there |
| `tests/regression/infotimes/infotimes-plot-ends.cir` | sections 5.5 and 5.6: two `.tran` cards with lists, a plot each, the variable names the last; `reset` and `run`; a run stopped, with the plot of the run in use and the row of the time before the stop, and resumed, with the rows before and behind the stop in one plot; the plot destroyed during the stop; a stop that is never resumed; a stop before the first time; an error end (`Timestep too small`) with the rows of the times before it; the circuit removed during a stop |
| `tests/regression/infotimes/infotimes-plot-rawfile.cir` | section 5.7 with `run <file>`, binary and ASCII: five plots for `.ac`, `.op`, `.tran`, `.tf`, the second plot directly behind the transient; loaded again it has three rows with the numbers of the rows of the transient of the same file; a run that reaches no time of its list (`infotimes-plot-rawfile.sp`) writes four plots |
| `tests/regression/infotimes/infotimes-plot-temp.cir` | a circuit of R and V only, with a schedule of the temperature on the same line: four rows, each with the numbers of the row of the run, and the row at the update has the values from before it; with `set interp` the plot of the run has 101 rows and the second plot the two rows of the run that is not interpolated |
| `tests/regression/infotimes/infotimes-plot-xspice.cir` | section 5.8: code models, analog and with an event node. Section 5.12: with `infodevices=[again adac r1]`, two code models and a resistor, the plot has its four rows, the nodes, and the two values of the resistor. Only in a build with XSPICE |
| `tests/regression/infotimes/infotimes-2000.cir`, its last check | 2000 times: 2000 rows in the second plot, each on its multiple of 50 ps |
| `tests/osdi/infotimes-plot.cmd` | sections 5.8 and 5.15: a Verilog-A instance, with the library `pkept_compact.osdi` that is committed. Section 5.12: with `infodevices=[n1]`, the name of the instance, the plot has its two output variables in three rows with the numbers of the plot before, and no value of the resistor |
| `tests/osdi/infotimes-values.cmd` | section 5.15, which values, on six modules of three libraries (`infotimes-values.cir`), with KLU and with Sparse: three rows and 13 values of Verilog-A instances, the output variables that are real or integer numbers, and no text, no parameter of an instance or of a model, nothing of two instances without an output variable; the net `nm#n` is a vector and `nb#base` is none, as in the plot of the run; `show` prints the output variables and the text; the numbers that the parameters make, another in each instance of one module, the integer `bin` 0, 1 and 2; each row with the numbers of the row of the run for three nodes, the net and the 13 values, bit for bit; with two threads the same numbers bit for bit. Section 5.12: an instance in a subcircuit by its name `n.x1.nx` and by the pattern `N.X1.*`; two instances without an output variable named: no value of a device and no warning; beside a name that no device has, the one warning names that one alone |
| `tests/osdi/infotimes-temp.cmd` | sections 4.9 and 5.15 under a schedule of the temperature, with KLU and with Sparse. `infotimes-temp.cir`: an output variable that reads `$temperature`, an integer that does, and one that follows a parameter which is an expression of `temper`; a step at 40 ns with rows at 10, 25, 40, 50 and 80 ns, of which the row at 40 ns has the values from before the update, told by the current of a resistor with a temperature coefficient; a ramp with `param_step=10n` and six rows, each with the values of the last update before it; every row with the numbers of the row of the run. `sched-switch.cir`: two modules that join two nodes up to 350 K, up and down across it: the same vectors in every row, among them a net inside a module, the branches of the two wires and a current that a module has as an unknown; the values of both sides; with both instances named no value of a device and no warning |
| `tests/osdi/infotimes-kinds.cmd` | section 5.15, with KLU and with Sparse: two modules with hidden state (`initstep-list.cir`), ten output variables in three rows, the first the operating point, where two of them are 2 and 1 behind it; a module with a delay (`absdelay.cir`) and one with noise sources (`infotimes-kinds-noise.cir`), each named in `infodevices`: the rows with the numbers of the rows of the run, no value of a device and no warning |
| `tests/osdi/infotimes-runs.cmd` | sections 5.5 to 5.7 and 5.15 on one Verilog-A instance and a capacitor, both named (`infotimes-runs.cir`): three rows and six values in memory; stopped behind 30 ns, two rows with those numbers, and resumed, three rows of the same plot with the numbers of its run; a second line with a plot of its own; `reset`; `alter` and `altermod` between two runs, with the output variables that the new parameters make; `run <file>`, binary and in letters: two plots, the header of the second with 11 variables and 3 points, 264 bytes of numbers or 11 lines of variables and 33 of values, `v(@n1[vab])` and `v(@n1[bin])` in both plots, and loaded again the rows of the run in memory and of the transient of the same file |
| `tests/regression/features/tran-infotimes-raw.cli` | section 5.7 for `ngspice -b -r`: two plots in the file, the second with three rows and the values of the devices, and the run prints one line `No. of Data Rows`, one `No. of Data Columns` and nothing with the name of the plot |
| `tests/regression/features/tran-infotimes-quiet.cli` | section 5.3: a value that a device does not give is left out of the plot and nothing is printed for it, on either stream |
| `tests/regression/features/tran-infotimes-askquit.cli` | section 5.5: with `askquit`, `quit` behind a run with a list whose plot was written asks nothing and names no plot |
| `tests/regression/features/format.cli` | the lines `capability.tran-infotimes=1` and `capability.tran-infodevices=1`, two of fifteen capabilities |
| `tests/regression/pipeserver/serve-infotimes.srv` | the pipe server: a `tran` line with a list answers as one without, line for line; the variable is set, `setplot $infotimes_plot` reaches the plot with its three rows; a line without the word removes the variable |
| `tests/regression/infotimes/infodevices.cir` | section 5.12 on `tran` lines, on the circuit of `infotimes-plot-devices.cir` without the MOS transistor of level 10: 16 instances with 156 values. Each plot is written with `write` and its vectors are counted in the file. `infodevices=[*]` is the file of the line without the word, byte for byte but for the line of the day. `[r1 m.x1.m1]`: 57 values under the names that the plain plot has, as many vectors that are no value of a device, three rows, a node and a value of each named device with the numbers of the plain plot bit for bit, no value of `c1`. The same names in capitals; the word in front of the list of times, without brackets and with commas; a comma behind the last name; `uic` behind the list; the word twice, of which the last counts. Patterns: `m.x1.*` 110 values, `r?` 8, `*1` 89, three entries that name some instances twice 150, the resistor three subcircuits deep by its name 2, `*.xa.*` 4. Two entries that name nothing: three rows, every node and branch, no value of a device, the node with the numbers of the plain plot. A line without the word behind them: 156 values again |
| `tests/regression/infotimes/infodevices-card.cir` | section 5.12 on `.tran` cards, where the reader of the deck comes first: two cards of one deck, each with its own names (112 values in three rows, 4 in two), the same when `run` is given again and behind `reset`; a card with `infodevices=[*]` and one without the word (`infodevices-card-a.sp`, `-b.sp`), each run into a file: the files are the same byte for byte but for the line of the day; a card with `infodevices=[r1 m.x1.m1]` (`-c.sp`) run into a file in letters: 57 values of devices under the names and in the order of the file of the card without the word, fewer vectors, and both plots of the file have as many lines of vectors and of values as their headers say |
| `tests/regression/infotimes/infodevices-runs.cir` | section 5.12: with KLU and with Sparse, three rows with the 57 values of two named devices, each with the number of the row of the run, bit for bit; a line with `[c1]` and behind it one with `[l1 rl]`: each plot has the values of its own line; a run with `[r1 l1]` stopped behind 30 ns, two rows, and resumed, four rows of the same plot with the same 6 values; beside a schedule of the temperature, the words mixed |
| `tests/regression/infotimes/infodevices-brackets.cir` | section 5.12, "Square brackets in a name", on a circuit with `r1`, `r1[1]`, `r1[0]`, `c1`, `c[1]`, `c[0]` and a subcircuit instance `x1[0]`, 16 values: `infodevices=[r1[0] r.x1[0].r9]` has the 4 values of these two and none of `r1`; the names without brackets around the list, in front of the list of times; `[r1]` names `r1` alone; the patterns `r1[*]` and `c[?]` name the four instances with brackets; the brackets of a list of times behind the names are read as blanks as before; the same names on a `.tran` card (`infodevices-brackets.sp`) |
| `tests/regression/exitstatus/tran-infodevices-refused-line.cir` | the reasons of section 5.12 on ten `tran` lines, and which reason is given where several apply. Its `.err` is the whole standard error |
| `tests/regression/exitstatus/tran-infodevices-refused-alone.cir`, `-refused-empty.cir`, `-refused-empty-uic.cir` | on the `.tran` card of a batch run: the word without `infotimes`, `infodevices=[]`, and `infodevices= uic`: status 1, no rawfile, the reason once |
| `tests/regression/exitstatus/tran-infodevices-nomatch.cir`, `-nomatch-card.cir` | the warning of section 5.12 for names that no device has, once for a line: one of two, five of seven with the first three named and `and 2 more`, an instance of a subcircuit among them, a name in capitals printed as it is held; names with square brackets printed whole, `r1[0], x9[2].r1[0]`, beside a `c1` that names its device; no warning where every entry names a device; on the card of a batch run, with the run made and the rawfile written. Each `.err` is the whole standard error |
| `tests/regression/exitstatus/tran-temp-refused-vec-uic.cir`, `tran-temp-refused-step-uic.cir` | section 2: `param_vec= uic` and `param_step= uic` on the card of a batch run are refused with the reason of the word, status 1 and no rawfile, and no parameter `uic` is looked for |
| `tests/regression/features/tran-infodevices-raw.cli` | section 5.12 for `ngspice -b -r`: the second plot of the file has six vectors in three rows, as its header says, the two values of the resistor that is named and none of the capacitor and the source; nothing is printed with the name of the plot and no warning |
| `tests/regression/features/tran-infodevices-case-fold.cli`, `-case-preserve.cli`, `-case-distinguish.cli` | section 5.12, the rule of the case mode, on a deck with `R1` and `C1` and lines that name `r1 C?` and `R1 c1` (`tran-infodevices-case.cir`): under `fold` and `preserve` both lines name both devices and nothing is warned; under `distinguish` each names one, and each gets the warning for the other name |
| `tests/regression/features/tran-infodevices-case-typed.cli` | section 5.12: a line that is sent to `ngspice -p`, which the reader of the deck has not made lower case, `infodevices=[R1 ZZ9]` without a case mode: `R1` names `r1`, the plot has its current in two rows, six vectors with the values of one device, and the one warning names `zz9` |
| `tests/regression/features/tran-infodevices-codemodel.cli` | section 5.12: a code model that has no value in the plot can be named. `infodevices=[a1 r1]` gets no warning; `infodevices=[a1 zz9]` gets the one warning, which names `zz9` alone. The standard error has nothing else of the word. Only in a build with XSPICE |
| `tests/regression/features/tran-infotimes-guard.cli` | section 5.9: on the chain of 500 inverters (`tran-infotimes-guard.inc`) 600 times get the warning, with 55511 vectors, 600 times and 272 MB; 500 times get none; 600 times with `infodevices` naming the two transistors of one inverter get none. Each plot has one row, so no run holds that memory |
| `tests/regression/features/tran-infotimes-guard-raw.cli` | section 5.9 for `ngspice -b -r`: the same 600 times get the warning with 260 MB, and the second plot of the file has 55511 vectors and one row |
| `tests/regression/runlog/batch-tran-infotimes.cli` | section 5.13 (`rc-tran-infotimes.cir`): the line directly before the end line of its transient, with ten vectors and three devices; with `infodevices=[r1]` six and one; none for a line without the word and for a list whose only time is outside the run; for a run that is stopped and resumed `2 of 3 times` and then `3 of 3 times` |
| `tests/regression/runlog/batch-raw-infotimes.cli`, `batch-norunlog-infotimes.cli` | section 5.13 (`rc-infotimes-card.cir`): `ngspice -b -r` has the line without the name of a plot; with `norunlog` no line |
| `tests/regression/runlog/batch-again-infotimes.cli` | section 5.13 (`rc-infotimes-again.cir`): a card that is run four times has the line twice, for the two runs that made a plot, and none for the run that is refused before its first row behind `save` of a vector that the circuit does not have, nor for the run that is stopped before its first time |
| `tests/regression/runlog/batch-gone-infotimes.cli` | section 5.13 (`rc-infotimes-gone.cir`): the plot destroyed while the run is stopped. The line of the run that goes on has no name of a plot, behind the last time (`3 of 3 times`) and where the run is stopped again before the next time (`1 of 3 times`), and the variable is not set; where the run goes on to a time that is left, the line names the new plot |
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
| `tests/regression/infotimes/infotimes-snload.cir` | a stopped run saved, the circuit removed, loaded (`infotimes-snload.sp`), resumed: it ends at tstop with the waveform of the run without the word, and the time that was left is no row; the run that was loaded has no second plot, the variable is gone, and the second plot of the run before the snapshot keeps its row |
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

What section 5 rests on was tried in the same way (2026-12-17), each
line a build with one switch and the tests that fail with it. Each new
test had failed before on the build without the third part, for the reason
that it names (no variable, no second plot, no line of `--features`).

| with the switch | fail |
| --- | --- |
| no row for a time before tstart | `infotimes-plot` (start) |
| a row for the instant 0 of a run with `uic` | `infotimes-plot` (uic), `infotimes-plot-rawfile` (none) |
| the variable not removed where a transient begins or goes on | `infotimes-plot` (none), `infotimes-plot-ends` (early), `infotimes-snload` |
| the variable left when its plot is destroyed | `infotimes-plot` (drop) |
| a vector for a value that the device does not give | `infotimes-plot-devices` |
| a line printed for a value that the device does not give | `tran-infotimes-quiet.cli` |
| the values that can be set in the plot too | `infotimes-plot-devices` |
| the inner nodes of devices in the plot | `infotimes-plot-devices` (all) |
| the second plot made the current one | `infotimes-plot`, `infotimes-plot-ends`, `infotimes-plot-temp`, `infotimes-plot-xspice`, `infotimes-2000`, `serve-infotimes.srv`, `tests/osdi/infotimes-plot.cmd` |
| the short name of the plot not `info` | `serve-infotimes.srv` |
| the nodes taken from the solution that is being made, not from the one of the point | `infotimes-plot`, `infotimes-plot-devices`, `infotimes-plot-xspice`, `tests/osdi/infotimes-plot.cmd` |
| nothing written into the file | `infotimes-plot-rawfile`, `tran-infotimes-raw.cli` |
| a line `No. of Data Columns` for the second plot | `tran-infotimes-raw.cli` |
| a run that goes on always begins a new plot | `infotimes-plot-ends` (stop) |
| a run that goes on does not look whether its plot is still there | `infotimes-plot-ends` |
| an integer value read as a real number | `infotimes-plot-devices` |
| the values that are marked as uninteresting in the plot too | `infotimes-plot-devices`, `infotimes-plot` (node: what `load` lists) |
| the second words of a value (redundant) in the plot too | `infotimes-plot-devices` |
| another vector than the time as the scale of the plot in memory | `infotimes-plot` (word) |

The last four lines were tried on 2026-12-18. On the build of that day
before the three following were cured, the test named fails: a node
named `time` as a second vector `time` of the plot, `infotimes-plot`
(node); the plot not marked as written, `tran-infotimes-askquit.cli`;
the variable left behind `removecirc`, `infotimes-plot` (removed).

The tests of the fourth part (2026-12-18) failed before on the build
without it, each for the reason that it names: a line with
`infodevices` was refused there (`infotimes has a value that is no
number: infodevices, value 4` on a `tran` line, `Undefined parameter
[r1]` for a card), `--features` had fourteen capabilities, the 600
times got no warning, no line `Run: infotimes` was printed, and
`param_vec= uic` and `param_step= uic` ended with `Undefined parameter
[uic]`.

What the fourth part rests on was tried in builds with a switch too
(2026-12-18), each line one switch and the tests that fail with it. The
first nine lines were tried in the review of the part; the last three
passed every test then, and were tried again when the tests that they
name had been added.

| with the switch | fail |
| --- | --- |
| every instance taken for a named one | `infodevices`, `infodevices-card`, `infodevices-runs`, `infotimes-plot-xspice`, `tran-infodevices-raw.cli`, the three `tran-infodevices-case-*.cli` of a deck, `tran-infotimes-guard.cli`, `batch-tran-infotimes.cli`, `batch-raw-infotimes.cli` |
| no warning for names that no device has | `tran-infodevices-nomatch`, `-nomatch-card`, `tran-infodevices-case-distinguish.cli` |
| the two reasons of `infodevices` not given | the four `tran-infodevices-refused-*` |
| no warning for a large plot | `tran-infotimes-guard.cli`, `tran-infotimes-guard-raw.cli` |
| no line of the run log | `batch-tran-infotimes.cli`, `batch-raw-infotimes.cli`, the three `tran-infodevices-case-*.cli` of a deck |
| `uic` behind `param_vec=` and `param_step=` put into braces | `tran-temp-refused-vec-uic`, `-step-uic` |
| the line of `--features` left out | `format.cli` |
| a name held against a pattern letter for letter in every case mode | `tran-infodevices-case-preserve.cli` |
| what stands behind `infodevices=` on a card not left alone | `infodevices-card`, `tran-infodevices-refused-alone`, `-refused-empty-uic`, `-nomatch-card`, `tran-infodevices-raw.cli`, `batch-raw-infotimes.cli`, `batch-norunlog-infotimes.cli` |
| a name of a typed line not made lower case without a case mode | `tran-infodevices-case-typed.cli` |
| a device type without a value in the plot not looked at for the names | `tran-infodevices-codemodel.cli` |
| the fields for the run log not set to nothing where a run begins | `batch-again-infotimes.cli` |

Four tests failed on the build of the fourth part before what they hold was
cured: `infodevices-brackets.cir` and the fifth line of
`tran-infodevices-nomatch.cir`, with every bracket of the line read as
a blank (`infodevices=[r1[0]]` kept the values of `r1` and warned of
`0`); `batch-gone-infotimes.cli`, with the name of a destroyed plot on
the line; and `batch-again-infotimes.cli`, with the line of the run
before on the end of a run that was refused before its first row.

The four tests of the fifth part (2026-12-18) did not fail before it:
they hold what the build of the fourth part does for Verilog-A
instances, and no defect was found. What each rests on was tried in a
build with a switch for it, each line one switch and the tests of
`tests/osdi` that fail with it. The switches were taken out again, and
the executable that was built behind them is that of the fourth part,
byte for byte.

| with the switch | fail |
| --- | --- |
| no value of a Verilog-A instance in the plot | `infotimes-plot`, `infotimes-values`, `infotimes-temp`, `infotimes-kinds`, `infotimes-runs` |
| the values that can be set in the plot too | `infotimes-values`, `infotimes-temp`, `infotimes-kinds`, `infotimes-runs` |
| an integer value read as a real number | `infotimes-values`, `infotimes-temp`, `infotimes-runs` |
| a value that is a text in the plot, as a number | `infotimes-values`, `infotimes-runs` |
| the values of the first row kept for the rows behind it | `infotimes-values`, `infotimes-temp`, `infotimes-kinds`, `infotimes-runs` |
| a device type without a value in the plot not looked at for the names | `infotimes-values`, `infotimes-temp`, `infotimes-kinds` |
| the nets inside a module left out of the plot | `infotimes-values`, `infotimes-temp`, `infotimes-runs` |
| a net inside a module that is named `base` in the plot | `infotimes-values` |
| the nodes taken from the solution that is being made, not from the one of the point | `infotimes-plot`, `infotimes-values`, `infotimes-temp` |
| the row taken behind the update of the temperature | `infotimes-temp` |
| a run that goes on always begins a new plot | `infotimes-runs` |
| one row fewer in the file than its header says | `infotimes-runs` |

With the switch of the tenth line every test passed at first: an
output variable of a module does not tell where the row is taken
(section 5.15). `infotimes-temp.cir` got its resistor with a
temperature coefficient for it. No switch was made for the two threads
and for the solver: there the tests hold one run against another.

Not held by a test:

- Of the fifth part, each tried once by hand on 2026-12-18 (section
  5.15): the pipe server with a Verilog-A instance; `ngspice -b -r` of
  a deck that loads its library with `pre_osdi`; an instance two
  subcircuits deep; `alter` of a Verilog-A instance while the run is
  stopped; two `.tran` cards with a Verilog-A instance; a module with
  crossing events; `save` of a net that both plots leave out (section
  6). The runs with valgrind and the measurement of section 5.9 are
  no tests either. Of section 5.14: what an executable without the
  switch `--features` and one of the upstream version 45.2 answer was
  run by hand on `/usr/bin/ngspice` (45.2); what a build with the
  first line of `--features` and not the second answers is carried
  from the measurement of the fourth part and was not run again; the
  two lines of its last item that `print` answers were run by hand.
  So were, of its item 3, what a word of the line does in the list of
  `infodevices` (`[r1 uic]`, on a line and on a card, is a run with
  `uic`; `[r1 infotimes 20n]` is a run with the row of 20 ns; a word
  with nothing behind it that it can take is refused for that, as
  `param_step has no value`) and `set casemode=distinguish` before the
  deck is read, and of its item 5 the name `i(@i1[current])` in a file.
  That a run into a file prints the line of the run log and the
  warnings (item 5) is held by `batch-raw-infotimes.cli`,
  `tran-infodevices-nomatch-card`, `tran-infotimes-outside-card` and
  `tran-infotimes-guard-raw.cli`.
- Of the fourth part, each tried once by hand on 2026-12-18: that a
  run which goes on behind a stop with a new plot warns again for a
  name that no device has (section 5.12); what the commas of the list
  of `infodevices` do on the card, and two commas on a `tran` line
  (5.12, "Commas"); a `[` that is not closed, brackets twice around the
  list (`[[r1]]`), two lists in brackets side by side (`[r1][c1]`), the
  word directly in front of a bracket (`infodevices[r1]`,
  `infotimes[10n]` behind the names), and `uic[0]` in the list, which
  ends the line with `unknown parameter on .tran` (5.12, "Square
  brackets in a name"); the line of the run log behind a progress line
  (5.13); that a device whose name is a
  word of the line ends the list and is named by a pattern (5.14); the
  line of the run log of a run that ends with an error
  (`infotimes-plot-ends.cir` as a batch run: `Run: infotimes 2 of 3
  times, vectors 22, devices 6, plot info10` before the end line of the
  run that failed); that a line of which no time is inside the run
  gets no warning for its names. That the names are freed rests on
  valgrind (section 6), and that the estimate of section 5.9 is near
  the truth above 256 MB on the measurement there.
- That the list of the job has a time once which stands in it twice
  (4.1). With the times in rising order and the equal ones left in the
  list, the rows of the run are the same, because one point reaches
  both, and so are the rows of the second plot, which has a row for a
  point and not for a time of the list (5.2). What the user sees is
  held: `infotimes=[80n 10n 25n 10n]` gives three rows in rising order
  (`infotimes-plot.cir`).
- That the handle of the second plot is freed with a job whose run was
  not ended (5.6): it rests on the runs with valgrind, not on a test.
- A value that a device gives at the first row and not at a later one
  (5.3), rows that are kept for a file across a stop (5.7), and the
  header of the second plot on the standard output of `ngspice -s`
  (tried once by hand: the plot is there with its number of rows, and
  the standard error has the one line `@@@` of the transient).
- That a step which had been cut to end on a breakpoint and is
  shortened for a time is no longer marked as ending on one (4.4). With
  the mark left on, all tests pass.
- What a time near a breakpoint costs, but for the one case of
  `infotimes-break.cir` (4.5).

When these decks were written, the transient that ran first in one
`run` of a deck with several `.tran` cards had other rows than those
behind it, with the word and without it (137 and 108 rows in
`infotimes-card.cir`; so it was before this work): from the second card
on the sources set no breakpoint at their corners. The decks with cards
therefore hold a card with the word against a second card without it.
That defect is cured
(`doc/codex/issues/0126-the-second-tran-card-of-a-deck-loses-the-breakpoints-of-the-sources.md`):
the two cards without the word are the same run now, 137 rows each, and
holding a card with the word against the second of them is as right as
it was. `infotimes-cards.cir` holds three cards with a list against
each other.
