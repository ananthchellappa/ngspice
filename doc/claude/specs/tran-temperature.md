# Temperature changes during a transient analysis

Status: both parts are built and are described here as they are,
2026-12-15. Part 1 is the built-in devices, sections 1 to 7; section 7
says where it was built otherwise than the plan had it. Part 2 is the
Verilog-A modules that join nodes by `$temperature`, the section of that
name, which ends with what was built otherwise than planned.

For a program that writes the deck, such as a schematic editor: sections
1 to 5 are what it needs, and "What the user gets" of part 2 where a deck
has such a module. Whether an executable takes a schedule is one line of
`ngspice --features` (`features-switch.md`, beside this file):
`capability.tran-temp=1`. An executable without the line must not be
given the words: ngspice 45.2 ends a batch run of a deck whose `.tran`
card has them with `Undefined parameter [temp]`, status 1 and no rawfile
(measured 2026-12-15). How long a `tran` line may be is another line of
that list, `limit.tran-words=none`: no bound. An executable that has a
schedule and not that line takes 1000 words behind `tran`, 498 pairs,
and drops a longer line (section 1.1); its `.tran` card has no bound.
Decks to copy from are `tests/regression/temper/tran-temp-*.cir`.

Changed on 2026-12-17 (issue `0124`): what a value of a schedule may be,
section 4.1, and the length of a `tran` line, the last point of 1.1.

## 1. What the user gets

A transient analysis whose temperature is not one number. Two ways to say
so, both in degrees C and seconds.

### 1.1 A schedule on the analysis

Known before the run. The words are those of Spectre's dynamic parameters,
so a deck moves over with little change:

```
.tran 1u 2m param=temp param_vec=[0 27 1m 27 1.2m 125] param_step=20u
tran 1u 2m uic param=temp param_vec=[1m 85]
```

```
.tran tstep tstop [tstart [tmax]] [uic] [param=temp param_vec=[t1 v1 t2 v2 ...] [param_step=h]]
```

- The words `uic`, `param`, `param_vec` and `param_step` stand behind the
  positional values, in any order. The `.tran` card and the `tran` command
  are read by the same code and take the same words.
- `param=temp` names what changes. Only `temp` is accepted; the word is
  kept so that other parameters can follow with the same syntax.
- `param_vec` is a list of pairs *time value*: a time in seconds, 0 or
  later, the times rising, and a temperature in degrees C above -273.15,
  both finite. The square brackets are accepted and not required: they
  are read as blanks, and the list ends at the next word of the card
  (`uic`, `param`, `param_vec`, `param_step`, and `infotimes`, the word
  of `tran-infotimes.md`) or at its end. Whatever
  else stands in it has to be a number, section 4.1: a number as a card
  has one, with the scale factors of the card (`1m`, `20u`) and with
  letters behind it as a unit (`1ms`). Blanks or commas separate the
  values. On the card a value may be an `{expression}` of `.param`, as
  anywhere on it.
- A `tran` line is as long as its pairs make it, and so is the card:
  neither has a bound on its words or its characters. Tested with 2000
  pairs on a `tran` line of 18909 characters, 4003 words behind `tran`,
  at the prompt of `ngspice -p`, and with 600 pairs, 1203 words, in
  `ngspice --pipe-server`; measured with 20000 and with 200000 pairs on
  the line and with 20000 on the card (section 5, which also says what
  the prompt of `ngspice -p` costs). The words of a line are those
  behind the name of its command, here and in `limit.tran-words`: the
  command reader counts them so. Two bounds were in the way of the
  line. `if_run()` had a buffer of 512 characters, and a longer line of
  any analysis ended ngspice. And the command reader took 1000 words
  behind the name of a command: a `tran` line with 499 pairs, 1001
  words, was answered with `tran: too many args.` and dropped, no
  transient ran, `$sim_status` stayed what the analysis before had left
  and a batch run ended with status 0 (issue `0124`). `tran` has no such
  bound now, which `ngspice --features` says in the line
  `limit.tran-words=none`; the other analyses keep 1000 words, and a
  line of theirs that has more is an error that fails a batch run
  (`features-switch.md`, section 4.5).
- `param_step` is optional. Without it, or with 0, the temperature
  **steps** to the value of each pair at its time and holds it. With a
  step *h* > 0 the temperature **follows the straight line** between the
  pairs as a stair: it is updated at the time of each pair and every *h*
  behind it, to the value that the line has at that instant, and holds
  that value to the next update. Behind the last pair the last value is
  held.
- Before the first pair the circuit has its own temperature (`.option
  temp`, `.temp`), also with a step: no line leads from it to the first
  pair. A first pair at time 0 is the temperature of the operating point
  too, and with `uic` that of the initial conditions.
- A word that is given twice counts once, the last time.

### 1.2 By hand in a run that is stopped

`stop when time > 1m`, `tran ...`, `option temp = 85`, `resume`. Before
this work that changed nothing, without a message (measured on the build
of 7f964eb40 and on ngspice 45.2): the transient went on at its old
temperature, and only an analysis behind it had the new one. Now it is a
step of the temperature at the time of the stop, and one line says so.

If the analysis has a schedule, the schedule decides: `option temp` in the
stopped run changes no row, and sets what the circuit returns to when the
analysis has ended.

`altermod` in a transient that is stopped makes the temperature update of
every device (`if_setparam()`); in a run with a schedule that update is
made at the temperature the run has (probe of 2026-12-15, not a test).

A circuit with a numerical device of CIDER takes neither (section 5): a
schedule is refused, and `option temp` in its stopped transient changes
nothing in that run.

A Verilog-A module that joins two of its nodes under a condition on
`$temperature` follows a schedule, and does not follow a step by hand
that changes what it joins: the transient ends where it was stopped, with
the error of the module (part 2). A pair of nodes that a parameter
switches which is an expression of `temper` is not followed by a schedule
either: the transient ends at that update with the error (part 2, "Not
covered").

## 2. What a change is

- An update that changes the temperature is a **breakpoint**: a timepoint
  stands exactly there (within 1e-15 s in the tests), its solution still
  belongs to the old temperature, and the first step behind it starts at
  order 1 with a cut step, as behind any breakpoint.
- At that timepoint, after it is accepted and written and before the run
  can be stopped there, the circuit takes the new temperature exactly as a
  point of a `dc temp` sweep does: `ckt->CKTtemp`, then
  `inp_evaluate_temper()` for what depends on `temper`, then `CKTtemp()`
  for every device. A run that is stopped at an update has made it.
- An update that leaves the temperature as it is is no change: it gets no
  breakpoint and no timepoint. Between two pairs of one value nothing is
  updated. So a schedule that only repeats the circuit's temperature takes
  the timepoints of a run without one (tested with `[0 27]`: the same
  number of rows, the values within 1e-9).
- **Nothing of the history is recomputed.** The charges and fluxes of the
  last timepoint stay as they are, so charge is conserved across the
  change: a capacitor whose capacitance has a temperature coefficient
  keeps its charge and its voltage moves. This is the physical answer and
  it is tested.
- **The two steps behind a change are of order 1.** Where something
  holds the voltage of a capacitor whose capacitance has changed, a
  source or a second capacitor, and where a Verilog-A module joins two
  charged nodes at the new temperature (part 2), the first step moves
  charge at once, with a current of that charge over the step. A step of
  order 2 right behind it takes that current for the slope of the
  charge. Measured 2026-12-15 on the build without the second step of
  order 1, default options: 1 nF with `tc1 = 1m` and 1 kOhm at a source
  of 1 V, a step from 27 to 127 degrees. With the trapezoidal rule the
  source had -2 mA and 0 in turn from the change to the last row, where
  -1 mA is right, and with Gear the second row was off (-0.333 mA). No
  message. So the order is not raised behind the first step
  (`TRANtempHold`), for an update of a schedule and for the step by hand
  alike: the one row behind the change carries the charge, 0.1 nC in
  that circuit, and every row behind it has -1 mA within 1 nA, with both
  methods (tested, `temper/tran-temp-current.cir`). A first pair at
  time 0 has no charge to move and holds nothing. A switch of the
  simulator that closes is not changed by this, see "Not covered" in
  part 2.
- What follows: every device through its own temperature function, but
  for the numerical devices of CIDER, which are refused (section 5);
  `temper` in behavioural sources (read at each load) and in `.param` and
  model expressions. By the temperature functions of the devices, and not
  tested here: an instance with `dtemp` follows, and an instance that was
  given its own `temp=` does not, as in every other analysis.
- A lossy line (LTRA) does not depend on the temperature and computes
  from the voltages and currents of all the timepoints of the run. It
  keeps them across an update, so a run with a change has the rows of the
  run without one (tested). Its temperature function cleared the pointers
  to them, also for `altermod` in a stopped run before this work, and the
  next timepoint ended ngspice with a segmentation fault.
- At the **end** of the analysis, also when it ends in an error or with
  a resume that is refused (part 2), the circuit is back at the
  temperature of its task and the devices are updated, so a second
  `.tran` card of the same `run`, an analysis behind it and what is read
  from a device see the deck's temperature. The plot of a run that ended
  in an error is kept, with its last rows at the temperature the schedule
  gave them.
- A **stopped** analysis keeps the temperature it has, and `resume` goes
  on with the schedule; after a resume `temper` expressions and devices
  are at the run's temperature, never half and half. The rows of a run
  that was stopped and resumed, before and behind a change, are those of
  the run that was not stopped (tested within 1e-9). An analysis card
  that stands behind the transient in the deck is begun when the
  transient has ended and has given the temperature back, not in the
  stopped part at the temperature of the schedule (issue `0135`,
  `tests/regression/temper/tran-temp-stop-card.cir`).

## 3. What is printed

All on the standard output, each beginning with `Note:`, so the filter of
`tests/bin/check.sh` takes them out.

When an analysis with a schedule begins, once, and not again on a resume:

```
Note: schedule of the temperature: 3 pairs, lowest 27 and highest 125 degrees C, on the line between them, updated every 2e-05 s
Note: schedule of the temperature: 2 pairs, lowest 50 and highest 85 degrees C, a step at the time of each
```

No line per update. When a transient without a schedule is resumed at
another temperature than it had, once:

```
Note: the temperature is 77.5 degrees C from 0.001001 s on, set while the transient was stopped
```

The line `Doing analysis at TEMP = ...` that every analysis prints has, on
the resume of a run with a schedule, the temperature the run goes on with.

On the standard error, for a circuit with a numerical device of CIDER
(section 5): the error of a `tran` line or card with a schedule, and, at
each `resume` of a transient that `option temp` has given another
temperature than it has, a warning:

```
Error: the schedule of the temperature is refused: the numerical device d1 (CIDER) cannot follow a change of the temperature during a transient analysis
Warning: the transient goes on at 27 degrees C, not at 85: the numerical device d1 (CIDER) cannot follow a change of the temperature during a transient analysis
```

The run log (`doc/claude/specs/run-log.md`) has a third settings line for a
transient with a schedule, and prints the settings again on such a resume:

```
Run: + schedule temp, pairs 3, lowest 27, highest 125, step 2e-05
```

## 4. A schedule that cannot be read

It is an error of the card that names what is wrong, and the analysis is
not run without it. On a `tran` line the message is printed as `Error:
<reason>` with the line behind it, no plot is made, and the commands behind
it run. A batch run with such a `.tran` card ends with status 1 and writes
no rawfile. One reason is given: that of the first word that cannot be
read, where there is one (the first two rows), otherwise the first that
applies in the order of the rows, the four checks of a pair taken pair by
pair:

| what | the reason |
| --- | --- |
| `param_step=` with no number behind it | `param_step has no value` |
| a word the card does not know, also behind `uic` | ` Error: unknown parameter on .tran - ignored` (the text the card had before) |
| `param=` other than `temp` | `param=<word>: a schedule of a parameter other than temp is not supported` |
| `param_vec` and no `param` | `param_vec without param: param=temp names what the values are for` |
| `param=temp` or `param_step` and no `param_vec` | `param=temp needs param_vec, the pairs of a time and a temperature`, `param_step needs param_vec, ...` |
| `param_vec` with no number | `param_vec has no values: it takes pairs of a time and a temperature` |
| a value of `param_vec` that is no number (section 4.1) | `param_vec has a value that is no number: <value>, value <n>, the time of pair <k>`, or `the temperature of pair <k>`: the value as it is written, its place in the list counted from 1, and its pair (of `1d-3` the value is `1d`, section 4.1) |
| two commas of `param_vec` with no value between them | `param_vec has an empty value between two commas: value <n>, the time of pair <k>`, or `the temperature of pair <k>` |
| a value of `param_step` that is no number | `param_step has a value that is no number: <value>` |
| an odd number of values | `param_vec has an odd number of values, <n>: it takes pairs of a time and a temperature` |
| a time or a temperature that is not finite (`1e999` is read as infinity) | `param_vec has a value that is not finite: <t> s, <v> degrees C` |
| a first time below 0 | `param_vec has a time below 0, <t> s` |
| a time that is not later than the one before it | `param_vec has times that are not rising: <t> s stands behind <t> s` |
| a temperature at or below -273.15 | `param_vec has a temperature of <v> degrees C, which is not above -273.15` |
| a negative `param_step` | `param_step is a negative step, <h> s` |
| a `param_step` that is not finite | `param_step is not finite, <h> s` |

What stands behind `uic` is read like what stands before it. Before this
work one word was read behind the positional values and the rest of the
card was passed over without a message, so `.tran 1n 10n uic sweep` ran;
it is an error now.

On the card a word with its `=` and no value, at the end of the card
(`param_step=`), before the next word that has an `=` (`param_vec=
param=temp`) or before `uic` (`param=temp param_vec= uic`, `param_step=
uic`), has the reason of the table too. The reader of a deck puts braces
around what stands behind an `=` for numparam; for a `.tran` card it
leaves such an `=` alone (`inp_fix_param_values()`), and `uic` behind
the `=` of `param_vec` and of `param_step`, which is a word of the card
and no value. Without that numparam ended the run
with `Expression err`, and a `source` of such a deck in `ngspice -p`
asked `Run Spice anyway? y/n ?` and took the command lines behind it for
the answer; with `uic` behind the `=` it ended the run with `Undefined
parameter [uic]`, until 2026-12-18. `param= uic` reaches the reader of
the card as it did, and is refused with `param=uic: a schedule of a
parameter other than temp is not supported`.

A schedule that can be read and that the circuit cannot take, in a
circuit with a numerical device of CIDER, is section 5.

### 4.1 What a number is

A value of `param_vec`, a time or a temperature alike, and the value of
`param_step` are numbers as a card of the deck has them:

- an optional sign;
- digits, with at most one point among them, before, between or behind
  them;
- an optional exponent: `e`, an optional sign, digits; or `d` and
  digits. A sign belongs to an exponent only behind `e`. Behind `d` it
  begins the next value, as on every card (below), so `1d-3` is not
  0.001: it is `1d` and `-3`, and is refused as `1d`. Write `1e-3`;
- then a scale factor and a unit: any characters but a digit, a point
  and a sign. Of these the scale factor is read as on every card (`t`,
  `g`, `meg`, `k`, `mil`, `m`, `u`, `n`, `p`, `f`, `a`, in any case), and
  the rest is passed over: `1ms` is 0.001 and `27degC` is 27.

The word has to be a number as a whole. What cannot stand in a unit
makes it none: a digit, a point or a sign behind the number. So does the
letter of an exponent with a sign and no digit behind it, and with
nothing behind it. An `e` or `d` with letters behind it begins a unit.

| written | read as | |
| --- | --- | --- |
| `-40`, `+85` | -40, 85 | a sign |
| `1e3` | 1000 | an exponent |
| `1e-3` | 0.001 | an exponent with a sign, behind `e` |
| `1d3` | 1000 | an exponent written with `d` |
| `2.5k` | 2500 | a scale factor |
| `1ms` | 0.001 | a scale factor and a unit |
| `1x` | 1 | `x` is no scale factor of ngspice: a unit |
| `27degC` | 27 | a unit that begins with the letter of an exponent |
| `1e` | error | an exponent with nothing behind it; was 1 |
| `1e+` | error | an exponent with a sign and no digit; was 1 |
| `1d-3` | error | a sign behind `d` begins the next value: the list has `1d` there, an exponent with nothing behind it, and `1d` is the value that the error names, at the place where `1d-3` is written; was two values, 1 and -3 |
| `0x55` | error | digits behind the letter; was 0, where 85 was meant |
| `1..2` | error | two points; was 1 |
| `abc` | error | a word; was the error `unknown parameter on .tran`, which named neither the word nor its place |

Also errors, and read before as the number at their front: `4k7`
(4000), `1e5.2` (100000), a point alone (0).

The value of a word that is a number is the one that `INPevaluate()`
reads from it, as from a value of any card. Before issue `0124` the
list was read by that function alone, which takes the number at the
front of any word that begins with a digit, a sign or a point and
passes over whatever follows: the words of the table that are errors
now ran with the values named there, without a message, on the line
and on the card. The other lists of numbers of a deck are still read
so (measured 2026-12-17: the value of a source and the list of a `pwl`
source take `0x55` as 0 and `1e+`, `1..2` as 1). A schedule is stricter
because nothing in the plot shows a temperature that was misread.

The list is taken apart into its values as every card is
(`INPgetUTok()`), before and now: at a blank, a comma, an `=` and a
parenthesis, and a sign behind a number begins the next value, so
`5u-40` is `5u` and `-40`. In one place a sign behind a number stays
in its word: behind the `e` of an exponent, so `1e-3` is one value.
Behind `d` it begins the next value like any other sign, on every card:
a source with `dc 1d-3` is refused with `unknown parameter (-3)`, a
`pwl` list takes `1d-3` as two values, 1 and -3, and so did this list
(measured 2026-12-17 on the build of `098f048a1`). Here `1d` is no
number now, as `1e` is none, so the error names `1d`, with the place
of `1d-3`.

A comma before the first value or behind the last is passed over. Two
commas with no value between them are a value that is missing, and an
error: read as blanks they moved every value behind them to the place
before, and an even number of them left a schedule of other pairs.

On the card a word in the list is an error of the deck reader before
this one is reached: `Undefined parameter [abc]` and the end of the run
with status 1 (measured 2026-12-17, as before). The other rows of the
table reach the card as they are written and have the reason of this
section.

A number that has the form and not the size is the row of section 4
for its size: `-40` as a time is `param_vec has a time below 0, -40 s`,
`1e999` is not finite.

## 5. Limits

- Only the temperature, and only the transient analysis (`.tran`, `tran`).
  PSS has no schedule.
- The temperature is that of the circuit. Self-heating is another matter.
- Every update that changes the temperature is a timepoint, and at each
  one the temperature function of every device runs and every `temper`
  expression is evaluated and given to its device or model (`alter`,
  `altermod`). A small `param_step` on a large circuit costs that many
  temperature updates; a `param_step` below the time step makes the
  timepoints.
- An update whose time is within `CKTminBreak` of a timepoint is made at
  that timepoint (the breakpoint code keeps no two breakpoints closer than
  that). `CKTminBreak` is 10 times the smallest step, 1e-15 s at least,
  and, as before this work, 5e-5 of the largest step once a run has been
  resumed.
- A value that an expression of `temper` gives a device or a model passes
  through six digits (`%g` in `inp_evaluate_temper()`), as in every
  analysis.
- The length of a schedule, measured 2026-12-17 with pair *k* at *k*
  us, a step at each: 20000 pairs on the `.tran` card, 40003 words
  behind `.tran` and 208726 characters, run in 0.27 s; on the `tran`
  line, which has the same words behind `tran`, they run in 0.45
  s in the control section of a batch run and in 0.27 s in
  `ngspice --pipe-server`; 200000 pairs, 2.3 MB, in 2.7 s and 2.0 s,
  with the million rows of that transient and 150 MB at the most. At
  the prompt of `ngspice -p` in an executable built with readline a
  line is read by that library, which echoes it, in a time that goes
  with the square of the length: 2000 pairs take 2.5 s, 5000 take 17 s,
  and 20000 were not read in 300 s. That is the prompt's, for any
  command, and as it was.
- The value of a word that is a number is the one of `INPevaluate()`
  (section 4.1), which reads a scale factor behind the letter of an
  exponent that has no digits: `1em` is 0.001 and `27dk` is 27000, on
  every card and here.
- A snapshot (`snsave`) does not hold the schedule. A run that `snload`
  brings back goes on without one, at the temperature of the circuit, and
  the line of section 3 says so (probe, not a test).
- Read in the code and not run: a run that is stopped at time 0 and
  resumed starts over, as before, and prints the line of its schedule
  again; and `resume` of a `run` whose task has several analyses was not
  right before this work (every job is entered again) and is not made
  right here.
- The words are read in any case, on the card and on the line (probe, not
  a test).
- A numerical device of CIDER (`numd`, `nbjt`, `numd2`, `nbjt2`, `numos`)
  keeps the solution of the last timepoint inside itself, in units that
  its temperature function sets anew, so its history cannot be carried
  across a change: a diode under 1 mA had 0.973 V behind a step from 27
  to 85 degrees, without a message, and has 0.761 V in a transient
  entirely at 85. A circuit with such a device takes no change during a
  transient. A `tran` line with a schedule, whatever its pairs, is
  refused with the error of section 3 before anything runs: no plot, and
  the commands behind it run (`doAnalyses: operation not supported`
  follows the error). A batch run with such a `.tran` card ends with
  status 1 and writes no rawfile (probe, not a test). `option temp` in a
  transient of that circuit that is stopped is no step: each `resume`
  prints the warning of section 3, the run goes on at its temperature
  with the rows of the run that was not stopped, and when it has ended
  the circuit has the temperature of the option, as with a schedule.
  Carrying the state of such a device across a change is not built.
- A Verilog-A module that joins two of its nodes under a condition on
  `$temperature` is part 2: a schedule is followed across such a
  temperature, and a step by hand across it ends the run with an error. A
  module without such a pair follows through its temperature update as
  every device does.
- An update of the schedule whose time is behind the final time is not
  made (part 2, "Built otherwise than planned"). One at the final time
  is made at the last timepoint, where no row has its temperature.
- Not run: the shared library (no tree is configured for it). The job owns
  the vector of its pairs and nothing of the schedule is static, so a
  reset of the library frees it with the task.
- An `Error:` of a `tran` line that is refused is not freed (86 bytes in
  the valgrind run), as the error of any line that `if_run()` refuses.

## 6. Where the code is

| file | what |
| --- | --- |
| `src/include/ngspice/trandefs.h` | `TRANan`: the pairs (`TRANtempPairs`, `TRANtempVec`), `TRANtempStep`, and the state of the run, `TRANtemp` (the temperature it has, in K), `TRANtempSeg`, `TRANtempNext` (the update that is next); `TRAN_PARAM_VEC`, `TRAN_PARAM_STEP` |
| `src/spicelib/analysis/transetp.c` | `TRANsetParm()` takes `param_vec` (the job keeps the vector) and `param_step`; `TRANparms[]` |
| `src/spicelib/parser/inp2dot.c` | `tran_words()`, called by `dot_tran()` for what stands behind the positional values: the words, the checks of section 4; `sched_list()`, the values of a list, `sched_value()`, the next value of a list as it is written, and `sched_number()`, the rule of section 4.1 |
| `src/frontend/commands.c`, `src/include/ngspice/cpdefs.h` | the entry of `tran` in the command table takes `NOLIMIT` words |
| `src/frontend/control.c`, `src/frontend/runcoms.c` | `refuse()`: a line with more or fewer words than its command takes is an error; `sim_refused()` sets `sim_status` to 1 where the command starts an analysis (since issue `0129` also where it goes on with one, `resume` and `step`) |
| `src/frontend/inpcom.c` | `inp_fix_param_values()` leaves the word behind `param=` of a `.tran` card as it is; it put braces around it, and numparam looked for a parameter `temp`. It also leaves an `=` of that card alone that has no value behind it, and `uic` behind the `=` of `param_vec` and of `param_step` |
| `src/spicelib/analysis/dctran.c` | `sched_temp()`, `sched_advance()`: the value and the time of the next update; `sched_update()`: the updates that are due at a timepoint and the breakpoint of the next; `tran_temp()`: the change of section 2; `sched_note()`. In `DCtran()`: the start of the schedule ahead of the operating point; `sched_update()` behind the output of an accepted timepoint and ahead of the checks that stop the run; at the top, the step of a run without a schedule that is resumed at another temperature |
| `src/spicelib/analysis/cktdojob.c` | `CKTdoJob()`: a run with a schedule that is resumed gets the temperature of the run, not of the task, ahead of `inp_evaluate_temper()`; `tran_temp_take_off()` gives the circuit the temperature of the task again when a transient has returned and is not stopped; `numerical_device()` and the two refusals of section 5 |
| `src/spicelib/devices/ltra/ltratemp.c` | `LTRAtemp()` leaves the lists of the run alone (section 2) |
| `src/spicelib/analysis/cktdelt.c` | `job_free()`: `CKTdelTask()` frees the pairs with the job |
| `src/frontend/spiceif.c` | `if_run()`, `resume`: the task of a transient takes the temperature of the default task, where `option temp` puts it; `if_run()` makes the card of a command line as long as the line; `com_snload()` clears the schedule of the job it reads |
| `src/frontend/runlog.c` | `runlog_begin()`: the third line |
| `src/include/ngspice/features.h`, `src/frontend/features.c` | `capability.tran-temp=1`; `limits()`: `limit.command-words`, `limit.tran-words` |

The state of a run is in its job, because a run that is stopped goes on
with it and two `.tran` cards of one deck each have their own.

## 7. Built otherwise than planned

- `uic` may stand anywhere among the words; the plan had the schedule
  behind it. What stands behind `uic` is read now, and an unknown word
  there is an error (section 4): otherwise a misspelled word of a schedule
  behind `uic` would give a run at one temperature without a message,
  which is what the plan rules out.
- More is refused than the plan lists: `param=temp` or `param_step`
  without `param_vec`, a `param_vec` without a number, a `param_step`
  without a number. A word given twice is not refused; the last counts.
- An update that leaves the temperature as it is has no breakpoint, and a
  segment between two pairs of one value has no updates. The plan had a
  breakpoint at every instant of the schedule; the acceptance asks that a
  schedule which repeats the circuit's temperature gives the values of a
  run without one, and this gives its timepoints too.
- The circuit is given its own temperature again in `CKTdoJob()`, behind
  the analysis, not in `DCtran()`: `DCtran()` has many ways out, and the
  jobs of a task share the circuit there.
- The step by `option temp` has no breakpoint to stand on: the run is
  stopped at a timepoint, the step is made when it is resumed, the first
  time step behind it is a tenth of the one that was next, and it starts
  at order 1.
- The run log names a schedule (section 3); the plan had no word on the
  log.
- `com_snload()` was touched (section 5); the plan had no word on
  snapshots.
- The capability has no variable of its own beside it.
- Not every device follows: the numerical devices of CIDER are refused
  (section 5). The plan had no word on them; the review of part 1 found
  the wrong voltage.

## Part 2: Verilog-A modules that change what they join

A module can join two of its nodes under a condition on `$temperature`.
The circuit's nodes are those of one setup. Since 846e4bd6a a `dc temp`
sweep asks the modules ahead of the sweep what they join at each of its
temperatures (`OSDItempSweep()`), and a pair that differs gets a branch
that is a wire where the module joins and nothing where it does not
(`make_switches()`). Since 7f964eb40 a change that nothing announced ends
the analysis with an error.

A schedule is known before the run as the points of a sweep are, and the
same look ahead serves it. What follows is what was built, 2026-12-15, on
top of issue 0118
(`doc/codex/issues/0118-a-sweep-of-the-temperature-switches-a-tie-and-the-circuit-stays-as-it-was-set-up.md`),
which has the branch, the look ahead of the sweep and the error.

### What the user gets

- **A schedule is followed.** Where it takes the circuit across a
  temperature at which a module joins or parts two of its nodes, nothing
  is printed, the row at the time of the change has the values of the old
  temperature, and the rows behind it have those of a transient that runs
  at the new temperature throughout. Tested within 1e-9 for a wire
  between two terminals (`tie_hot`) and for a net inside the module at a
  terminal (`col_temp`), up and down: at a step, at an update of a ramp
  that lies between two pairs, and for a first pair at time 0, where the
  operating point is that of the new temperature.
- **Up to the first pair** the modules are at the temperature of the
  circuit, as section 1.1 has it, also where the schedule switches
  nothing or the pairs were found by a job that ran before: a module
  whose table is made of the temperature has the current of 27 degrees
  up to a step to 50; the second of two `.tran` cards with one schedule
  in one `run` has the rows of the first; and so has a `.tran` card
  behind a `.dc temp` card that switches the same pairs. Tested within
  1e-9.
- The plot of such a run has what the plot of such a sweep has: for each
  pair that is switched one more vector, the current of its branch
  (`nh#tie:a:b#branch`, 2 mA in the test while the wire is there and 0
  while it is not), and a net inside the module that the setup would have
  made one node with a terminal is a vector of its own (`nc#n`).
- Of two instances between the same two nodes one has the current in its
  wire and the other none, as in a sweep (`close_switches()`); tested with
  five instances on three threads.
- **Charge is kept.** Where the change makes a module join two nodes that
  are at different voltages, the wire moves charge from the one to the
  other in the step behind the change, which is of order 1 as behind any
  breakpoint, and takes none away. Tested with 1 nF and 3 nF that are
  8.9325 V apart when the wire closes, and 10 uA into the first: the
  charge of the two is 2 nC + 10 uA * time in every row within 1e-6 nC,
  and behind the closing both are at that charge on 4 nF within 1 uV.
  The step behind that one is of order 1 too (section 2), so the wire
  has the current that the two nodes exchange, -0.9925 mA within 1 nA,
  in every row behind the first one behind the change, with the default
  method and with Gear.
- **Stopped and resumed** before a change, at it, between two and behind
  the last, the run has the rows of the run that was not stopped: as
  many, with the time, the voltage and the temperature within 1e-9. A
  resume tells the modules nothing that the schedule has not said.
- **A schedule that switches nothing adds nothing.** The circuit has the
  unknowns of a run without a schedule (11 in the deck of the test, and
  13 where the schedule switches its two modules) and no vector more: for
  a schedule that stays on the side of that temperature on which the
  circuit's own temperature is, and for a part of the schedule behind
  the final time, which the run does not come to. What counts is the
  temperature of the circuit, at which it is set up: a schedule whose
  first pair at time 0 puts every row on the other side has switched the
  pairs once, and the circuit has the 13 unknowns (probe of 2026-12-15:
  `param_vec=[0 127]` with `uic` on the circuit at 27 degrees).
- **By hand it is an error.** `option temp` in a stopped run is not known
  ahead. Where it changes what a module joins, the resume ends the
  transient where it was stopped: the error below, the plot with the rows
  it had (`No. of Data Rows`), `doAnalyses: operation not supported` and
  `simulation aborted`. The line of section 3 for a step by hand is not
  printed, and the step control is not reached; a transient that is run
  anew is set up at the new temperature. A temperature by hand that
  switches nothing is the step of part 1.

The error, on the standard error, once for a module in a setup:

```
Error: nh: module tie_hot: does not join a and b at 127 degrees C, and did in the setup, at 27.
    The circuit is as it was set up, with the two joined, and the analysis
    cannot go on in it. Run the analysis again: that sets the circuit up for
    what the module is now.
    A change of the temperature that the line of a transient analysis says
    ahead is followed: tran ... param=temp param_vec=[<time> <degrees C> ...]
```

The last two lines are new. They are printed for this step by hand and
nowhere else: `DCtran()` says, where it asks the modules behind the
step, that `option temp` in a stopped run is the cause. The error of a
`dc temp` sweep, of an update of a schedule and of a resume behind
`alter` (the `alter nh temp = 127` of issue 0118, or a parameter) is
the first four lines: there a schedule is not the answer, or the line
already has one. Tested: `sched-switch-param.absent` and
`collapse-temp.absent` allow no such line.

### How it is built

1. **Ahead of the run.** `CKTdoJob()` calls `sched_setup()` for a
   transient job with a schedule that starts: behind the refusal for a
   numerical device, and ahead of `an_init`, the initial conditions, the
   event setup, the hidden state and the plot. `sched_setup()` walks a
   copy of the job through the updates of the schedule, with the
   functions of the run (`TRANtempStart()`, and `TRANtempAhead()`, which
   is `sched_temp()` and `sched_advance()` while `sched_left()`), so the
   temperatures are those that the run will set, to the last bit, and it
   hands them to `OSDItempAhead()` one by one. That asks every module
   that has pairs what it joins at each, as `OSDItempSweep()` does at
   the points of a sweep: the two share `look_ahead()`, one temperature,
   and `look_ahead_end()`. In a circuit without such a module nothing is
   asked behind the first temperature. Where a pair was put down, the
   circuit is set up once more (`setup_once_more()`, which the sweep
   uses too), and that setup makes the branches. Where none was, the
   modules that were asked are told the temperature of the circuit
   again, as a temperature update tells them. Asking is a call of the
   setup code of the module, which leaves the instance with what that
   code computes of the temperature it was asked about last and with
   its switched branches as the module has them there. A sweep makes a
   temperature update for its first point; a transient makes none
   before the first update of its schedule.
2. **In the run** nothing is new for a pair that is followed. An update
   is `tran_temp()`, `CKTtemp()`, `OSDItemp()`: `setup_again()` says of
   each switched branch whether the module joins its nodes now,
   `close_switches()` which of them is the wire, and the loads of the
   transient load it as a wire or as "the current is 0"
   (`osdi_load_ties()`). The first step behind the change is solved with
   Sparse and with KLU without a message.
3. **Behind every change of the temperature in a transient**, of a
   schedule and by hand, `temp_devices()` asks whether an instance is
   off its setup (`OSDIoffSetup()`, which asks every module and is told
   whether the change is one by hand: the two lines) and the run ends
   with that error. By hand, at the top of `DCtran()`, the plot is
   linked again as on any resume, so that a rawfile is the one of this
   command, and ended. For a schedule it happens where something
   switches a pair that the look ahead has not seen, which asks at the
   temperature alone: a parameter that is an expression of `temper`,
   which the run evaluates at each update ("Not covered"). The update
   returns the error and `DCtran()` ends the plot there: the error of
   the module, `doAnalyses: operation not supported`, `tran
   simulation(s) aborted`, and the plot with its rows up to and at the
   update.
4. `OSDIresume()` and the test of `OSDIload()` are as they were. A
   transient that `OSDIresume()` refuses has ended: `CKTdoJob()` gives
   the circuit the temperature of its task again there as well
   (`tran_temp_take_off()`). In a run with a schedule the devices were
   left at the temperature of the run before: a resistor of 1 kOhm with
   `tc1=0.01`, stopped at 50 degrees under 1 mA, reported 1 mA behind
   the refusal, its 1.23 V over 1.23 kOhm, and reports 1.23 mA now.

| file | what |
| --- | --- |
| `src/spicelib/analysis/cktdojob.c` | `sched_setup()`, called by `CKTdoJob()`; `setup_once_more()`, which `sweep_setup()` uses as well; `tran_temp_take_off()` where `OSDIresume()` refuses a transient |
| `src/spicelib/analysis/dctran.c` | `TRANtempStart()`, `TRANtempAhead()`, `sched_left()`; `temp_devices()`, used by `tran_temp()` and by the step by hand at the top of `DCtran()`, which ends the plot on an error and says that it is a step by hand |
| `src/include/ngspice/trandefs.h` | the two functions of the walk |
| `src/osdi/osdisetup.c` | `OSDItempAhead()`, which tells the modules the temperature of the circuit again where no setup follows; `look_ahead()` and `look_ahead_end()`, taken out of `OSDItempSweep()`; `OSDIoffSetup()`; `say_off_setup()`, which is `osdi_off_setup()` with the two lines of the error for a step by hand |
| `src/include/ngspice/osdiitf.h` | `OSDItempAhead()`, `OSDIoffSetup()` |
| `src/osdi/osdidefs.h`, `src/osdi/osdiload.c` | comments |

`src/osdi/osdi.h` is not touched, an instance's memory is handed out as
before, and in `dctran.c` the restore of `CKTrhsAccepted` is as it was.

### What it costs

The look ahead calls the setup function of every instance of a module
with pairs once for each update of the schedule up to the final time,
and once more where no setup follows, which tells the modules the
temperature of the circuit again (that call was added behind the
measurement). Measured once, with 100 instances of `tie_hot` and a ramp of 10000
updates that switches nothing (`tran 1u 1 param=temp param_vec=[0 27 1
37] param_step=100u`, stopped behind 1 us, so that the run itself is 10
rows): the analysis takes 0.049 s, and 0.003 s with 3 updates
(`param_step=0.6`). That is 4.6 us for an update and 46 ns for an
instance and an update. The run calls the same function once more for
every instance at each update, in its temperature update.

A pair that is switched has a branch, and a net inside the module a node
of its own, whatever the temperature of the setup: up to one unknown
more for a wire between two terminals and up to two for a net inside
the module, 13 unknowns for 11 in the deck of the tests. What that costs
in a large circuit was not measured (issue 0118).

### Not covered

- **A pair that a parameter switches.** The look ahead asks the modules
  at the temperatures of the schedule with the parameters that their
  instances have then. A parameter that is an expression of `temper`
  (`r={temper > 76 ? 1k : 0}` on an instance of `col_res`) is evaluated
  at each update of the run, as at each point of a sweep, and a pair
  that it switches is not found ahead: the transient ends at that
  update with the error of the module, without the two lines, as a `dc
  temp` sweep ends at such a point (the sweep with the lines of its
  search for an operating point behind the error, `DC: Timestep too
  small`, as before). An operating point at each
  temperature alone is right. `alter` of such a parameter in a run with
  a schedule that is stopped is the refused resume of issue 0118.
  Tested: `sched-switch-param.cmd`. Evaluating what reads `temper` in
  the look ahead is not built.
- **The currents behind a switch of the simulator that closes between
  charged nodes** are as they were: the second step of order 1 (section
  2) is behind a change of the temperature alone. Measured 2026-12-15
  in the work on part 2: a switch with 1 mOhm that closes between a
  source of 3 V and 100 nF has -2.03 A and 2.02 A in the source in turn
  to the end of its run, with the trapezoidal rule, without a Verilog-A
  module; on the build with the second step a switch whose control
  rises in 1 ns, between such a source and 100 nF beside 1 kOhm, has
  -4.31 mA and -1.69 mA in turn to the last row, where -3 mA is right.
  Before the second step was built the wire of
  `sched-switch-charge.cir` had 0.904 A and -0.906 A in turn from the
  closing to the last row, where -0.9925 mA is right, and with Gear its
  second row behind the change was off; the voltages and the charge
  were right. Parts A and G of `sched-switch-charge.cmd` hold the
  current now.
- **`tie_hot` of the library of the release compiler, down across
  350 K.** In `tieres_up.osdi` that module says of the current of its
  source what a module says of the current of a tie (issue 0117). Set
  up above 350 K, without the tie, the pair is taken for a branch of
  the module's own where the temperature brings the tie on, is followed
  and not switched (criterion 7 of issue 0118), and the first load says
  that its equation is that of no branch of 0 V. `tran 10u 1m
  param=temp param_vec=[0.5m 27]` at 127 degrees ends at 0.5 ms with
  that error and then `Timestep too small`, as the sweep down ends in
  the search for an operating point: the question behind the update
  sees nothing, since the error is that of a load, and a load's error
  ends a transient in the step control. `tie_temp` of that library
  follows a schedule down and up (1.5, 3, 1.5 V). Measured 2026-12-15,
  held by no test. With the library of the fork's compiler
  (`tieres_cur.osdi`), which the tests use, the pair gets its branch.
- Read in the code and not run: `altermod` in a stopped run with a
  schedule, a snapshot, the shared library, more than three threads, a
  build without KLU or without OpenMP.
- Not tried: an instance with more than one pair that is switched, and
  a module with charges of its own at the two nodes.
- Tried by hand and held by no test: `alter` of the `temp` of an
  instance in a stopped run with a schedule. Where the circuit has the
  branch of the pair the run follows it from the stop on, and where it
  has none the resume is refused with the error of issue 0118.
- Tried by hand and held by no test: a `.dc temp` card that switches
  nothing and a `.tran` card with a schedule that does, in one `run`,
  with KLU and with Sparse: 3 V at every point of the sweep, and the
  transient with 3 V before the change and 1.2 V at its end. And an
  update that switches at the final time itself: the run has all its
  rows with the values of the old temperature and no message, and the
  circuit has the branch.

### Built otherwise than planned

- The plan asked the modules at every temperature of the schedule. Asked
  are the temperatures of the updates up to the final time, and the run
  makes no update behind the final time (`sched_left()` in
  `sched_update()`); before, one within `CKTminBreak` behind it was made
  at the last timepoint, where no row could have it. So a schedule that
  reaches beyond the run costs and adds nothing for that part, and what
  the run makes is exactly what was asked.
- The plan had the cost of a schedule that switches nothing as nothing.
  It is the look ahead, see above; the circuit is not set up again and
  has nothing more.
- The error by hand was planned as the error of 7f964eb40 with a text
  that names the schedule. Part 1 had left its end to the step control:
  the error, then `Timestep too small`. The run is now ended at the
  resume, ahead of its first load, and its plot is ended, which the
  refusal of `OSDIresume()` does not do.
- The two lines that name the schedule were planned as part of the
  error wherever a temperature is the cause. They are printed for the
  step by hand alone, see above.
- Not planned: the modules are told the temperature of the circuit
  again behind a look ahead that no setup follows (1. above), and a
  transient whose resume is refused gives the circuit the temperature
  of its task again (4. above). A review found both: without the first
  a run had the values of the last temperature of its schedule from the
  operating point on, without a message.
- Not planned: the question behind every scheduled change (3. above),
  so that a change the look ahead has not seen is an error and not a
  circuit that is another one than its modules.
- The look ahead takes a function that hands out the temperatures, not a
  list: a schedule can have any number of updates, and nothing is kept.

## Acceptance

Part 1, built. Each point and the test that holds it; Sparse and KLU in
every test of `tests/regression/temper/` and `pipe/`:

| point | test |
| --- | --- |
| 1. Resistor divider with `tc1`: the closed-form value of the old temperature up to and at the time of the change, of the new one behind it; a timepoint exactly at the change | `temper/tran-temp-step.cir`, `tran-temp-card.cir` |
| 2. A behavioural source `v = temper` reads the schedule: steps, and a ramp with `param_step` whose values are those of the line at the update instants and whose last value is held | `temper/tran-temp-step.cir`, `tran-temp-ramp.cir`, `tran-temp-card.cir` |
| 3. A resistance given by a `.param` expression of `temper` follows | `temper/tran-temp-step.cir` |
| 4. Diode at a fixed current: the forward voltage behind the change is that of a transient entirely at the new temperature | `temper/tran-temp-diode.cir` (0.65 mV, the tolerance of the run) |
| 5. Capacitor with a temperature coefficient on a node that nothing else charges: the charge is conserved across the change | `temper/tran-temp-charge.cir` (1e-7) |
| 5a. Such a capacitor at a source: the charge that it takes is in the one row behind the change, and every row behind that one has the current of the resistor beside it; a step, a ramp of 20 updates and `option temp` with `resume`; the trapezoidal rule and Gear | `temper/tran-temp-current.cir` (1 nA) |
| 6. A schedule of one pair `0 T` gives the values of a run with `option temp = T`; one that only repeats the circuit's temperature gives the values of a run without one | `temper/tran-temp-diode.cir`, `tran-temp-charge.cir` |
| 7. A scheduled run that is stopped and resumed, before the first change, between two, exactly at one and behind the last, ends with the values of the run that was not stopped, with a `temper` expression in the circuit; where it is stopped at a change the row has the old temperature and the device the new one | `pipe/tran-temp-resume.cmd` |
| 8. Behind the analysis an operating point has the values of the deck's temperature, and `temper` reads it; also behind a run that ended in an error, where a device that is read with no analysis in between has them; and for the second `.tran` card of one `run`, also behind a card that ended in an error, with a model parameter from `temper` | `temper/tran-temp-step.cir`, `tran-temp-card.cir`, `tran-temp-diode.cir`, `tran-temp-fails.cir` |
| 9. `option temp = T` in a stopped run without a schedule, then `resume`: old values before the stop, values of *T* behind it, one line said, also in a circuit that has no expression of `temper` in a model; with a schedule the schedule decides | `features/tran-temp-option.cli` |
| 10. Each unreadable schedule is refused with its reason, the analysis does not run, and a batch run ends with a status that is not 0 and writes no rawfile; a word with `=` and no value on the card; a value that is not finite | `exitstatus/tran-temp-refused-card.cir`, `-uic.cir`, `-line.cir`, `-more.cir`, `-empty.cir`, `-empty-vec.cir`, and for `uic` behind the empty value `-vec-uic.cir`, `-step-uic.cir` |
| 10a. Section 4.1, every row of its table as a time and as a temperature on the `tran` line: a value that is a number runs with it, a value that is none is refused with the value and its place; an empty value between two commas; a list with commas; a `param_step` that is no number. `0x55` on the card: status 1, the reason, no rawfile | `exitstatus/tran-temp-number-line.cir`, `tran-temp-number-card.cir` |
| 11. Sparse and KLU alike; the `tran` line and the `.tran` card alike; a run with `uic` and one with a start time | the tests of `temper/`; `tran-temp-card.cir`; `tran-temp-charge.cir`; `tran-temp-step.cir` |
| 12. The `features` query names the capability | `features/format.cli` |
| One line for a schedule and none for an update | `features/tran-temp-said.cli` |
| The line of the run log | `runlog/batch-tran-temp.cli` |
| The job of a `.tran` card that runs a second time, without a `reset`, starts its schedule again | `temper/tran-temp-card.cir` |
| A change within `CKTminBreak` of a breakpoint is made at the timepoint of the breakpoint | `temper/tran-temp-step.cir` |
| A lossy line keeps its history across a schedule, `option temp` and `altermod` in a stopped run | `pipe/tran-temp-ltra.cmd` |
| A `tran` line of more than 512 characters, 80 pairs | `pipe/tran-temp-longline.cmd` |
| A `tran` line of more than 1000 words: 2000 pairs, with the temperature worked out by hand behind eight of them, among them the pairs 499 and 500, and every row at the value of the pair before it; 600 pairs in the pipe server; `tran` with 1003 words against the line of `--features` | `pipe/tran-temp-2000.cmd`, `pipeserver/serve-longline.srv`, `features/limit-words.cli` |
| A circuit with a numerical device of CIDER: the schedule is refused, `option temp` in the stopped run changes nothing in it, the two messages | `exitstatus/tran-temp-refused-cider.cir` (a build with CIDER) |

`run` makes the analyses of the cards of one kind from the last card to
the first, so in `tran-temp-card.cir` the plot `tran1` is the card that
stands second in the deck.

Part 2, built. The tests are in `tests/osdi/`, with `tie_hot` of
`tieres.va` (`tieres_cur.osdi`) and `col_temp` of `coltemp.va`
(`coltemp_up.osdi`), which join two nodes below 350 K; `col_res` of
`coltemp.va`, whose pair a parameter switches, and `sw_ttab` of
`swtable.va` (`swtable_cur.osdi`), whose table is made of the
temperature, in the last two tests of the table; KLU and Sparse in
every test:

| point | test |
| --- | --- |
| 13. A step of the schedule across the temperature at which `tie_hot` joins, and `col_temp`: no error, the values of the old temperature up to and at the change, and behind it those of a transient entirely at the new temperature; both directions; a first pair at time 0 | `sched-switch-step.cmd` |
| 14. A ramp with `param_step` across it, up and down, switched at updates between the pairs; and a ramp that the final time cuts short, whose pairs before it are all below the switch | `sched-switch-ramp.cmd` |
| 15. A module that joins a charged node to another: the charge is conserved, and the wire has the current that the two nodes exchange in every row behind the first one behind the change, with the trapezoidal rule and with Gear | `sched-switch-charge.cmd` |
| 16. Stopped and resumed before, at, between and behind the changes: as not stopped; also with `col_temp`, stopped between two changes | `sched-switch-resume.cmd` |
| 17. A schedule that switches nothing leaves the circuit's unknowns as they are, no branch added: below the switch for a circuit below it, above it for one above, and with its step across the switch just behind the final time; a schedule that does switch has more | `sched-switch-none.cmd` |
| 18. `option temp` by hand across the join: the error once, with the text that names the schedule, the plot as it was stopped and ended, and no word of the step control; a temperature by hand that switches nothing is a step | `sched-switch-hand.cmd` |
| 19. Sparse and KLU alike; three threads, with two instances between the same two nodes | every test; `sched-switch-threads.cmd` |
| Up to the first pair the modules are at the temperature of the circuit where the look ahead is followed by no setup: a schedule that switches nothing with a module whose table is made of the temperature, the second of two `.tran` cards of one `run`, a `.tran` card behind a `.dc temp` card | `sched-switch-ahead.cmd` |
| A pair that a parameter switches, an expression of `temper` or `alter` in a stopped run with a schedule: the transient ends at the update or at the resume with the error once, without the two lines and without a word of the step control, and the devices are at the circuit's temperature behind it; no two lines in a `dc temp` sweep either | `sched-switch-param.cmd` |
| The error behind `alter` of issue 0118 has no line that names a schedule | `collapse-temp.cmd` (`collapse-temp.absent`) |

For both parts: valgrind on one test of each without invalid access, the
whole suite as before, and deliberate faults in the new code that the new
tests catch.

For part 2 (2026-12-15): on the build before it, of 4aee45c10, all seven
tests fail. Five end at the change with the error of the module and
`Timestep too small`; `sched-switch-none.cmd` fails in its last part, 11
unknowns with a schedule that switches, as without one;
`sched-switch-hand.cmd` fails for the line with `param_vec`, and without
that expectation for `Timestep too small`. Two deliberate faults in the
new code, each built, run against `sched-switch-none.cmd` and taken
back: a look ahead that walks the schedule behind the final time (13
unknowns for 11), and a run that makes an update just behind the final
time, which was not asked ahead (the error of the module, which
`sched-switch-none.absent` forbids). The binary built behind the two is
the one built ahead of them. With the seven, `tests/osdi` had 123 PASS,
and has 125 with the two of the review below; `tests/regression/temper`
has 14, `pipe` 99 and its one known FAIL, `exitstatus` 36, `features`
20, `runlog` 18, `sens` 4 and `opserver` 9, behind the review as before
it.
Under valgrind 3.26 `sched-switch-hand.cmd` and `sched-switch-step.cmd`
have no invalid read or write and no use of a value that is not set. The
first loses nothing. The second has one record of lost memory, 8 blocks
of 171 bytes: the size of the loss of `i(...)` in a `let` that issue 0118
describes, and as many as the test has such terms; the stack of the
record has no names in this build.

The whole suite was run once on part 2 with the second step of order 1
(section 2): 776 PASS and 2 FAIL. One is `pipe/resource-keyword-case.cmd`,
which fails without this work too. The other was
`temper/tran-temp-diode.cir` of part 1: it held every row behind the
change to 0.1 mV of the forward voltage, where the tolerance of its run
is 0.65 mV, and the second row behind the change is now 0.39 mV off,
between two rows that are 0.01 and 0.02 mV off (default options; with
`reltol = 1e-6` the run takes steps of the order of 1e-10 s there and
its rows fall towards the voltage of 85 degrees one after the other).
Its bound is the tolerance of the run now, and the directory `temper`
has 15 PASS. The whole suite was then run a second time, on commit
29122eb21: 777 PASS and the one known FAIL.

A review of part 2 (2026-12-15) found two defects and the checks that
were missing. On the build that was reviewed `sched-switch-ahead.cmd`
fails in each of its three parts, each tried alone: the module with the
table is off by 0.115 A up to 1 ms, and the card that runs second and
the card behind a sweep are off by 1 V before the change.
`sched-switch-param.cmd` fails there for the current of the resistor
behind the resume that is refused, off by 0.23 mA, and its log has the
two lines at the sweep, at the update and at the resume. The parts that
were added to the other tests pass on that build: they are checks that
were missing. Six deliberate faults, each built, run against the test
named and taken back; the binary built behind them is the one built
ahead of them. In the code as it was reviewed: a look ahead that is
made again at every resume (`sched-switch-resume.cmd`, the part with
`col_temp`: the run that was stopped is off by 1 in the sum of the
test over times, voltages and temperature), and the two lines also for an
instance with a `temp` of its own (`collapse-temp.absent`). In the code
as it is now: a look ahead that asks at the pairs and not at the
updates between them (`sched-switch-ramp.cmd`, part E: the run ends at
0.9 ms), no question behind an update of a schedule
(`sched-switch-param.absent`: `Timestep too small`), a plot that is not
ended where the step by hand is refused (`sched-switch-hand.once`: no
`No. of Data Rows : 37`), and the two lines wherever the temperature is
not that of the setup (`collapse-temp.absent` and
`sched-switch-param.absent`). A look ahead that is made again at a
resume changes no value any more, now that the modules are told the
temperature of the circuit behind it: built once in the code as it is
now, `sched-switch-resume.cmd` passes. Under valgrind 3.26
`sched-switch-ahead.cmd` has no error and loses nothing.
`sched-switch-param.cmd` has no invalid read or write and no use of a
value that is not set, and loses three descriptions of a run, 176 bytes
each and 2753 bytes with what hangs on them: two are those of the
transients of part H, the loss of a resume that is refused, which issue
0118 describes, and one is that of a `dc temp` sweep that ends at a
point with the error of the module (a deck with the two sweeps of part B
alone loses that one). The code of the sweep is not changed here.

For part 1 (2026-12-15): `temper/tran-temp-step.cir` under valgrind has no
error and no loss; a scratch deck with a card, three `tran` lines, one of
them refused, and `remcirc` has no invalid access and the one loss of
section 5. Seven deliberate faults, each caught: no return to the task's
temperature at the end (`tran-temp-card.cir`), no temperature of the run
on a resume (`pipe/tran-temp-resume.cmd`), no temperature of the default
task on a resume (`features/tran-temp-option.cli`), no check of rising
times (`exitstatus/tran-temp-refused-line.cir`), no breakpoint for an
update, no evaluation of `temper` expressions at a change
(`tran-temp-step.cir` for both), no line between the pairs
(`tran-temp-ramp.cir`).

Seven more, which a review found that no test caught; each is caught
since by the check that was added for it, and by nothing before: the
schedule not started again for a job that runs a second time
(`tran-temp-card.cir`, the second `run`); the temperature the run starts
with not recorded (`pipe/tran-temp-resume.cmd`, the stop before the first
change: the run is resumed at 0 K); no return to the task's temperature
behind an error (`tran-temp-fails.cir`: the device read and the second
card); no evaluation of `temper` expressions at that return
(`tran-temp-card.cir`, the model resistor in the card that runs second);
no temperature update of the devices in the step by `option temp`
(`features/tran-temp-option.cli`, part C); the update moved behind the
checks that stop the run (`pipe/tran-temp-resume.cmd`, the stop at 1 ms);
no `CKTminBreak` in the test for a due update (`tran-temp-step.cir`, the
change next to a breakpoint).

Not shown to be caught by a test: the rule that an update which changes
nothing has no timepoint behind time 0, the order 1 and the cut step
behind the step by `option temp`, and the paths on which `CKTtemp()`
fails.

## Not in this work

- Parameters other than the temperature in a schedule.
- A vector of the temperature in the plot: `B1 t 0 v = temper` gives one.
- A change by hand that switches a Verilog-A tie (stays an error).
- Self-heating: the temperature here is the ambient one, given by the user.
