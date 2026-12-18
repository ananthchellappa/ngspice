# Times of a transient analysis at which the values of the devices are kept: `infotimes`

Status: three parts of the work are built and are described here as
they are, 2026-12-17. The word is Spectre's: the user lists times on the
line of a transient analysis, the solver lands on each, and a second
plot of the run, `Infotimes Snapshot`, holds the values of the circuit
and of its devices at those times.

| | |
| --- | --- |
| built | the word `infotimes` on the `.tran` card and on the `tran` line is read, checked and kept in the job of the analysis (sections 1 to 3) |
| built | the run has a time point at each time of the list, at the time to its last digit, and such a point is no breakpoint (section 4) |
| built | the plot `Infotimes Snapshot` of the run: a row for each time point that reached a time of the list, with the nodes and, for every instance of every device, the values that the device only gives; in memory, and in the rawfile of a run that writes one (section 5) |
| built | the line `capability.tran-infotimes=1` of `ngspice --features` (section 5.10) |
| not built | a word that names the devices whose values are kept: the plot has those of every instance |
| not built | a guard on the size of the plot (section 5.9 has what it costs) |
| not built | a line of the run log (`Run: `) for the list or for the plot |
| not built | a text report of the values |
| not built | the word on the periodic steady-state analysis (`pss`) |

Devices of Verilog-A modules (OSDI) and code models of XSPICE are in the
plot by the same rule as the built-in devices, with what their tables
say that they give. One test each holds that such a run ends well and
that the plot is sound; no more is tested for them (section 5.8).

For a program that writes the deck, such as a schematic editor: write
the word when `ngspice --features` of the executable has the line
`capability.tran-infotimes=1` (`features-switch.md`, beside this file).
The plot is then found as section 5.5 says: behind `tran`, `run` or
`resume` the variable `infotimes_plot` is set when the run has such a
plot, `setplot $infotimes_plot` makes it the current plot, and in a
rawfile it is the plot with the line `Plotname: Infotimes Snapshot`,
directly behind the plot of its transient analysis. An executable
without the line may take the word and make no plot (the two parts
before this one: it lands on the times, or does nothing with the word),
or refuse it as it refuses every word it does not know: a batch run of
a deck whose `.tran` card has the word then ends with ` Error: unknown
parameter on .tran - ignored`, status 1 and no rawfile, and a `tran`
line with it is not run (measured 2026-12-17).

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

Every part of the code that touches the run is behind
`TRANinfoCount > 0`. Two calls are made for every transient analysis,
where it begins and where it goes on behind a stop (`OUTinfoBegin()`):
without a list they remove the variable `infotimes_plot`, so that it
never names the plot of an earlier run (section 5.5), and do nothing
else. Such a run makes no second plot.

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

### 4.8 What the job keeps

| field of `TRANan` | what |
| --- | --- |
| `TRANinfoCount`, `TRANinfoTimes` | the list; from the start of the run in rising order, each time once |
| `TRANinfoNext` | the time that is next; the run has reached those before it |
| `TRANinfoAt` | not 0 where the time point that the run stands on is one that a step was shortened for (the last item of section 4.4) |
| `TRANinfoPlot` | the handle of the second plot of the run (section 5): NULL until the first row and behind the end of the run |

So a run that is stopped and resumed goes on with the times that are
left, also when it is stopped on the point of a time, and with its
second plot; two `.tran` cards of one deck each have their own list,
their own place in it and their own plot; an analysis that is run a
second time begins with the first time of its list and a new plot; a
second `tran` line has nothing of the line before it; and `reset` reads
the card again. The step that was shortened is not in the job: it is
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
- For every instance of every device of the circuit, each value that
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
or the width, are not in the plot: they are in the deck.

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
level 54 in a subcircuit, with Sparse and with KLU; for code models and
for a Verilog-A instance; and at an update of a schedule of the
temperature.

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
  that have lists the variable names the plot of the last one, and
  behind a run without the word it is not set, also when the user had
  set it.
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
first of a new plot, which the variable then names.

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
note, no warning. A program that reads what the run prints reads what
it read before.

### 5.8 Verilog-A devices and code models

Both are in the plot by the rule of section 5.3, with no code of their
own.

- An instance of a Verilog-A module (OSDI) has its output variables
  (opvars) in the plot: in the table of the instance they are the
  values that can be asked for and not set. Its parameters are not in
  the plot, and of a value with several names only the first. An output
  variable that is an array or a string is left out. Held by one test,
  `tests/osdi/infotimes-plot.cmd`, with a library that is committed
  (`pkept_compact.osdi`): the run ends at tstop, the plot has its
  three rows, and the two output variables of the instance have in each
  row the number of the row of the run, bit for bit. Not tested beyond
  that: modules with hidden state, with events, with nodes that are
  joined, or the large models of a process.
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
at: a word that names the devices whose values are kept, and a guard on
the size, are not built.

### 5.10 The line of `ngspice --features`

`capability.tran-infotimes=1` (`features-switch.md`). The line means:
this executable makes the plot of this section for a transient analysis
whose line has the word. The number goes up when something of this
section that a program relies on changes.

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

## 6. Limits

- The plot has the values of every instance of every device, and no
  word of the line names fewer. Its size is not guarded (section 5.9).
- No line of the run log names the list or the plot, and no text report
  of the values is written.
- Verilog-A devices and code models are in the plot and are held by one
  test each; a CIDER device was tried once by hand (section 5.8).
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
  and `resume` behind it can end ngspice with a segmentation fault,
  with the word and without it: the plot of the run itself is gone.
  Measured on the executable before this part, on this one and on
  ngspice 45.2; whether it crashes depends on what the memory holds
  (the same deck ended well when its output was not buffered). Not
  cured here.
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
- Not run: the shared library (no tree is configured for it). The job
  owns the vector of its times, the state of section 4.8 and the handle
  of the second plot, and nothing of the word is static, so a reset of
  the library frees it with the task. The call by which a caller of the
  library sets the step (`sharedsync()`) stands before the place where
  the step is shortened for a time; a step that the caller has redone
  after it was accepted is tried again as every other step. What the
  second plot does to the callbacks of the library is section 5.11.
- `param_vec=` and `param_step=` with `uic` behind them on the card are
  as they were: numparam ends the run with `Undefined parameter [uic]`
  (measured 2026-12-17). Only the `=` of `infotimes` is left alone
  before `uic`.
- An `Error:` of a `tran` line that is refused is not freed, as the
  error of any line that `if_run()` refuses (`tran-temperature.md`,
  section 5).

## 7. Where the code is

| file | what |
| --- | --- |
| `src/include/ngspice/trandefs.h` | `TRANan`: the times that are left (`TRANinfoCount`, `TRANinfoTimes`), the time that is next (`TRANinfoNext`), `TRANinfoAt`, the handle of the second plot (`TRANinfoPlot`); `TRAN_INFOTIMES` |
| `src/spicelib/analysis/transetp.c` | `TRANsetParm()` takes `infotimes` (the job keeps the vector); `TRANparms[]` |
| `src/spicelib/parser/inp2dot.c` | `tran_words()`, called by `dot_tran()` with tstop: the word, the checks of section 2, tstop in another spelling, the times outside the run and their warning; `sched_list()`, the values of a list, which reads the list of `param_vec` and this one; `sched_value()` ends a list at `infotimes` |
| `src/frontend/inpcom.c` | `inp_fix_param_values()` leaves `uic` behind `infotimes=` on a `.tran` card as it is |
| `src/spicelib/analysis/cktdelt.c` | `job_free()`: `CKTdelTask()` frees the times with the job, and the handle of a second plot whose run was not ended (`OUTinfoFree()`) |
| `src/frontend/spiceif.c` | `com_snload()` clears the list of the job it reads, and the handle of the second plot: the snapshot has the addresses of the run that wrote it |
| `src/spicelib/analysis/dctran.c` | section 4. `info_start()`: the list in rising order, each time once, when the run begins. `info_reached()`: at every accepted point (`nextTime:`), before the run can be stopped there, the times that the point reaches. `info_step()`: the step that ends on the time that is next, the two equal steps in front of it, the breakpoints that come first; called once in `DCtran()` behind the breakpoints and `sharedsync()` of both builds, before the events of XSPICE. In `DCtran()`: the time of the point is the number of the list (top of the loop of a step), the step behind the point (where a point is accepted, and for the first step), in the locals `info_save`, `info_delta`, `info_land`. Section 5: `OUTinfoBegin()` where a transient begins and where it goes on behind a stop; `OUTinfoRow()` directly behind `CKTdump()` for a point that reached a time (the block of `info_reached()` was moved up to there, in front of the events of XSPICE, which do not touch what it reads) |
| `src/frontend/outitf.c` | section 5, the block "infotimes: the second plot of a transient analysis". `info_begin()`: the handle with the time, the nodes (`info_node()`; not a node with the name of the scale) and the values of the devices (`info_values()`, the rule of section 5.3 for one device type; `info_ask()`, one value of one instance, asked of the device itself and not through `CKTask()`, which ends ngspice for a value that cannot be given when strict errors are set). `info_plot()`: the plot in memory, linked by hand so that it does not become the current plot, marked as written for `quit`, and the variable. `OUTinfoRow()`: one row. `info_room()`: room for the rows, doubled and never more than the times that are left. `OUTinfoBegin()`, `info_sound()`: a run that begins or goes on. `OUTinfoFree()`: the handle of a job that is deleted. `OUTinfoGone()`: the variable when a plot is destroyed or taken out of the list. `info_end()`, called by `OUTendPlot()`: the rows into the file of a run that writes one, and the handle freed. `fileInit()` writes the number of rows of this plot at once and prints nothing for it. `freeRun()` frees the rows that were kept |
| `src/frontend/outitf.h` | `runDesc`: `infoRoom`, `infoRows`; `dataDesc`: `specId` |
| `src/include/ngspice/fteext.h` | the four functions `OUTinfo...()` |
| `src/frontend/postcoms.c` | `killplot()` calls `OUTinfoGone()` |
| `src/frontend/mw_coms.c` | `com_removecirc()` calls `OUTinfoGone()` for each plot that it takes out of the list |
| `src/frontend/typesdef.c` | `plotabs[]`: the short name `info` for a plot whose name has `infotimes snapshot` |
| `src/frontend/features.c`, `src/include/ngspice/features.h` | `capability.tran-infotimes`, `CAPABILITY_TRAN_INFOTIMES` |

The list, the time that is next and the handle of the second plot are
in the job, as the schedule of the temperature is, because a run that
is stopped goes on with its job and two `.tran` cards of one deck each
have their own.

The second plot is not made by `beginPlot()` and its rows do not pass
`OUTpData()`. Those two serve the plot that is the current one, with
the save list, the interpolation, the breakpoints of `stop`, `iplot`
and the callbacks of the shared library, each of which is kept in
statics of `outitf.c` for one plot at a time. The second plot needs
none of them, and a row of it is written while the plot of the run is
open.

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
| `tests/regression/infotimes/infotimes-plot-xspice.cir` | section 5.8: code models, analog and with an event node. Only in a build with XSPICE |
| `tests/regression/infotimes/infotimes-2000.cir`, its last check | 2000 times: 2000 rows in the second plot, each on its multiple of 50 ps |
| `tests/osdi/infotimes-plot.cmd` | section 5.8: a Verilog-A instance, with the library `pkept_compact.osdi` that is committed |
| `tests/regression/features/tran-infotimes-raw.cli` | section 5.7 for `ngspice -b -r`: two plots in the file, the second with three rows and the values of the devices, and the run prints one line `No. of Data Rows`, one `No. of Data Columns` and nothing with the name of the plot |
| `tests/regression/features/tran-infotimes-quiet.cli` | section 5.3: a value that a device does not give is left out of the plot and nothing is printed for it, on either stream |
| `tests/regression/features/tran-infotimes-askquit.cli` | section 5.5: with `askquit`, `quit` behind a run with a list whose plot was written asks nothing and names no plot |
| `tests/regression/features/format.cli` | the line `capability.tran-infotimes=1`, one of fourteen capabilities |
| `tests/regression/pipeserver/serve-infotimes.srv` | the pipe server: a `tran` line with a list answers as one without, line for line; the variable is set, `setplot $infotimes_plot` reaches the plot with its three rows; a line without the word removes the variable |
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
test had failed before on the build without this part, for the reason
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

Not held by a test:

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
