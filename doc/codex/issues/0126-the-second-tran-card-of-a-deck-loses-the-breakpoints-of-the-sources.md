# Issue: The Second `.tran` Card of a Deck Loses the Breakpoints of the Sources

## Status

Resolved for the two independent sources on 2026-12-18 on branch
`ver_55`, on top of commit `48641db58`. Found by a measurement on the
build of `44563495b`: a deck with several `.tran` cards gave another
result for the second and every later card than for the first, although
the cards were the same.

Two defects with one cause, a time that an instance keeps from one
transient analysis to the next:

| | defect | since | state |
| --- | --- | --- | --- |
| 1 | A voltage source with corners (PULSE, PWL) or samples (TRNOISE, TRRANDOM) has no breakpoints in the second and every later `.tran` card of a run | upstream commit `ad5bb9eb8` of 2023-04-03, in ngspice-41 and later; `/usr/bin/ngspice`, upstream 45.2, has it (measured 2026-12-18) | fixed |
| 2 | A PWL current source has no breakpoints in any transient analysis but the first one of the circuit, card or `tran` line | upstream commit `2a246632b` of 2026-04-29, younger than 45.2, which does not have it | fixed |

Found by the sweep that this issue asked for, with the same pattern, and
not cured here; each is under "Not Changed" with its deck:

| | what | state |
| --- | --- | --- |
| 3 | The lines `txl` and `cpl` have an output of 0 in the second and every later card (upstream 45.2 too) | resolved later, by issue 0128 |
| 4 | The code models `square` and `triangle` go on with the phase of the card before; `pwlts` has the breakpoints of its corners in the first card only | open |
| 5 | A `.pss` card behind a `.tran` card has another result than the `.pss` card alone, and the cure of this issue does not reach it (`dcpss.c` was not to be changed) | open |
| 6 | A lossless line and a second `tran` line: one invalid read under valgrind | resolved later, by issue 0128 |

Points 3 and 6 are resolved by
`doc/codex/issues/0128-txl-and-cpl-give-0-in-a-later-tran-card.md`.
What this file says of them below is as it was written, before that.

Nothing was sent upstream.

## Summary

```
v1 in 0 pulse(0 1 10n 1n 1n 20n 50n)
r1 in out 1k
c1 out 0 10p
.tran 1n 100n
.tran 1n 100n
.tran 1n 100n
.control
run
tran 1n 100n
.endc
```

`run` makes the plots `tran1`, `tran2` and `tran3` of the three cards,
the line makes `tran4`. Rows, and the largest value of `v(out)`:

| | card 1 | card 2 | card 3 | the `tran` line |
| --- | --- | --- | --- | --- |
| build of `44563495b` | 136, 0.877879 | 108, 0.868241 | 108, 0.868241 | 136, 0.877879 |
| upstream 45.2 | 135, 0.877875 | 108, 0.868241 | 108, 0.868241 | 135, 0.877875 |
| with the fix | 136, 0.877879 | 136, 0.877879 | 136, 0.877879 | 136, 0.877879 |

In the first plot the corners of the pulse at 10, 11, 31 and 60 ns are
rows. In the second and third the nearest row to a corner is as far as
0.28 ns away: the run stepped over the corners with the step it had,
and the source was read where the rows happened to stand. No message.

The same deck with other sources, on the build of `44563495b`. "Equal"
is: as many rows as the first card, at the same instants, with the same
`v(out)`, bit for bit.

| source | cards 2 and 3 | the `tran` line |
| --- | --- | --- |
| V PULSE | 108 rows for 136 | equal |
| V PWL, with and without `r=` | no row at a corner | equal |
| V TRNOISE with a sample time (`trnoise(0.1 5n 0 0)`) | 110 and 109 rows for 171; the nearest row to a sample is 0.17 to 0.28 ns away | 170 rows, samples are rows |
| V TRRANDOM without a delay (`trrandom(1 5n 0 1 0)`) | 108 rows for 179, and the source stands at the last value of the card before for the whole analysis | 185 rows, samples are rows |
| I PWL | 108 rows for 124 | 108 rows for 124 |
| I PWL with `r=0` | 108 rows for 139 | 108 rows for 139 |
| I PULSE, I TRNOISE, I TRRANDOM, V TRRANDOM with a delay | equal, or samples are rows | the same |

An `.op` card in front of ONE `.tran` card has the defect too where the
operating point is found by the transient of `optran` (here made the
only method, `optran 0 0 0 1n 100n 0`):

| | rows | nearest row to 10, 11 and 31 ns |
| --- | --- | --- |
| build of `44563495b` | 129 | 0.28 ns, 0, 0 |
| upstream 45.2 | 129 | 0.28 ns, 0, 0 |
| with the fix | 136 | 0, 0, 0 |

## Impact

A wrong waveform without a message. In the deck above the peak is 1.1 %
off; with a load that is faster than the step the error is the height
of whatever happens between two rows.

Who meets it:

- a deck with more than one `.tran` card, run by `run` or by
  `ngspice -b`: every card but the first;
- a deck with an `.op` card and a `.tran` card whose operating point
  needs `optran`: the first corner of every voltage source;
- every circuit with a PWL current source, from the second transient
  analysis on, in whatever way it is started: a loop of `alter` and
  `tran` in a control script has the corners in its first pass only;
- a voltage source `trrandom` without a delay gives a constant in
  every card but the first.

## Root Cause

**The voltage source.** `VSRCaccept()` in
`src/spicelib/devices/vsrc/vsrcacct.c` asks for the breakpoints of a
waveform one at a time. The instance keeps the time of the one it has
asked for in `VSRCbreak_time`, and the branches of PULSE, PWL, TRNOISE
and TRRANDOM ask for the next one only when

```c
if (ckt->CKTtime >= here->VSRCbreak_time) {
```

The only place that put the time back was `VSRCsetup()`
(`vsrcset.c`, `here->VSRCbreak_time = -1.0; // To set initial
breakpoint`). At the end of a transient analysis the time is that of a
breakpoint at the end of the analysis or behind it. An analysis that
starts at time 0 without a setup in between finds it there, and the
condition is false until the run comes to that time, which is its end.
The breakpoint table itself is new in every analysis (`DCtran()`), so
nothing of the first run is left in it either.

For TRRANDOM the same condition also draws the next number
(`trrandom_state_get()`), so the source does not move at all.

**Why a second card has no setup and a `tran` line has one.**
`CKTdoJob()` in `src/spicelib/analysis/cktdojob.c` runs, for a call with
`reset`, `CKTunsetup()`, `CKTsetup()` and `CKTtemp()` once ("normal
reset"), and then every job of the task, in the order of the analysis
kinds. `if_run()` in `src/frontend/spiceif.c` calls it through
`doAnalyses(ckt, 1, task)`:

- for `run` with the task of the deck (`ci_defTask`), which holds all
  cards: one setup, then card after card;
- for a `tran` line with a task of its own (`ci_specTask`) that holds
  the one job of the line: a setup for each line.

**The current source.** `ISRCaccept()` has the same condition for PWL
with `ISRCbreak_time`. No line outside `isrcacct.c` names that field:
the device has no setup function (`.DEVsetup = NULL` in `isrcinit.c`).
The instance is made by `CKTcrtElt()` with `tmalloc()`, which hands out
zeroed memory, so the first transient analysis of a circuit starts with
0 and `0 >= 0` asks for the first corner: right by the zero of the
allocation, not by design. Every later analysis, with or without a
setup, starts with the time that the one before has left. PULSE,
TRNOISE and TRRANDOM of the current source keep no time: they compare
the time of the point with the waveform at every accepted point.

**The operating point by `optran`.** `OPtran()` in
`src/spicelib/analysis/optran.c` is a transient with the sources held:
it sets `MODEINITTRAN`, calls `CKTaccept()`, and `CKTtime` stays where
it was (it steps a time of its own). At its first accept a voltage
source asks for its first corner and keeps that time. Where the
operating point is that of an `.op` card, the `.tran` card behind it
starts with that time kept, and the first corner is in no table.

## Where Else: the Sweep

Asked for: every place where an instance or a static says where the
next breakpoint of a waveform is, is set at setup or never, and is not
put back where a transient analysis begins. Read: the callers of
`CKTsetBreak()`, which are `vsrcacct.c`, `isrcacct.c`, `traacct.c`,
`ltraacct.c`, `dctran.c`, `dcpss.c`, `src/frontend/breakp.c`,
`src/sharedspice.c`, `src/xspice/cm/cm.c` (the breakpoints of the code
models) and `osdiaccept.c` with `osdievent.c`. Measured: three equal
cards and a `tran` line behind them on the build of `44563495b`, each
plot against the first, also for devices that keep a history and ask
for no breakpoint.

| what | result | why, or the measurement |
| --- | --- | --- |
| V PULSE, PWL, PWL with `r=`, TRNOISE with a sample time, TRRANDOM without a delay | **affected**, cured | see above |
| V TRRANDOM with a delay | not affected | at time 0 the branch sets `VSRCbreak_time = TD` itself |
| V TRNOISE with a telegraph signal only (`trnoise(0 0 0 0 0.5 5n 5n)`) | not affected | the capture and emission times are drawn anew at time 0 |
| V and I SINE, EXP, SFFM, AM | not affected | no breakpoints; four equal plots |
| V and I EXTERNAL | not examined by a run | shared library only; the branch is empty ("no breakpoints (yet)") |
| I PWL, with and without `r=` | **affected**, cured | see above |
| I PULSE, TRNOISE, TRRANDOM | not affected | no time kept; four equal plots, samples are rows |
| behavioural source (`v = v(in) > 0.5 ? 1 : 0` on a pulse) | not affected | asks for no breakpoint; four equal plots, 136 rows |
| switches `sw` and `csw` on a pulse | not affected | ask for no breakpoint; four equal plots, 149 and 135 rows |
| lossless line `tra` | not affected in the rows (four equal plots, 239 rows) | but see "Not Changed", 6 |
| lossy line `ltra` | not affected | `LTRAaccept()` starts anew at `MODEINITTRAN`; four equal plots, 251 rows |
| lines `txl` and `cpl` | **affected**, not cured | "Not Changed", 3 |
| event-driven and hybrid code models (`d_osc` with `dac_bridge`, `d_source`) | not affected | `EVTsetup()` is called for each job of a run (`CKTdoJob()`) and initialises the instances and the event queue; four equal plots |
| analog code models `sine`, `oneshot`, `int`, `seegen` | not affected | four equal plots |
| analog code models `square`, `triangle`, `pwlts` | **affected**, not cured | "Not Changed", 4 |
| Verilog-A, a timer (`tests/osdi/timer_hs.osdi`) | not affected | `OSDIanalysisStart()` is called for each job of a run, and the timer is armed at the first accept; four equal plots, 5 events in each, rows at 100 and 900 ns |
| Verilog-A, `$bound_step` | not affected (read, no run) | `OSDItrunc()` reads the bound that the last evaluation wrote; the loader keeps nothing |
| `stop when time ...` (`src/frontend/breakp.c`), the schedule of the temperature, `infotimes`, the ramp of `ramptime` | not affected | each is put into the new table where `DCtran()` starts |
| breakpoints of a caller of the shared library (`ngSpice_SetBkpt()`, `add_bkpt()`) | not examined by a run | no tree is configured for the shared library. Read: the list is put into the table where a transient starts and is empty then |

**Other analyses that step in time.** `DCpss()` in
`src/spicelib/analysis/dcpss.c` starts as `DCtran()` does, with a new
table and `MODEINITTRAN` at its first accept, and has the defect for a
`.pss` card behind a `.tran` card: "Not Changed", 5. The reverse order
cannot be written: the jobs of a task run in the order of the kinds,
and the transient is before the steady state.

## Acceptance Criteria

1. Three equal `.tran` cards on a PULSE and on a PWL voltage source and
   on a PULSE and a PWL current source, each into R and C: the three
   plots have as many rows, at the same instants and with the same
   values, bit for bit, and so has a `tran` line with the same values
   behind them. With Sparse and with `option klu`.
2. The same behind a second `run`, behind `reset`, and behind `alter`
   of a source: the new corners are rows and the old ones are not.
3. The same for the forms of the card: with `tmax`, with a start time,
   with `uic`, and with `.op`, `.ac` and `.dc` cards in the deck.
4. TRNOISE and TRRANDOM voltage sources have rows at their samples in
   every card, and TRRANDOM moves.
5. A batch run into a rawfile has three plots `Transient Analysis` with
   the same number of points.
6. A run that is stopped and goes on with `step` and `resume` has the
   rows of the run that was not stopped.
7. With `infotimes` on the cards, the snapshot plot of the second and
   the third card has the rows of the first, bit for bit.
8. With a schedule of the temperature on the cards, the second card has
   the rows of the first, with the changes of the schedule and the
   corners of the pulse among them.
9. With the operating point by `optran`: behind an `.op` card the first
   card has the first corner of each source, and so has the second.
10. A deck with ONE `.tran` card writes the rawfile it wrote.
11. A TRRANDOM voltage source has the same numbers, behind the same
    seed, in a run whose operating point is found by `optran` as in one
    whose operating point is found by iteration: it takes the run to
    begin once.
12. A card of another kind behind the `.tran` cards, whose operating
    point is found by `optran`, runs in a circuit with TRNOISE and
    TRRANDOM voltage sources.

## Resolution

`VSRCaccept()` and `ISRCaccept()` put the time back at the first
accepted point of a transient analysis, before the waveform is looked
at:

```c
if ((ckt->CKTmode & MODEINITTRAN) && ckt->CKTbreak &&
        ckt->CKTtime == 0.0)
    here->VSRCbreak_time = -1.0;
```

and the same with `ISRCbreak_time`. Three lines of code in each of the
two files, no new field, no new entry point, nothing kept from one call
to the next. `LTRAaccept()` and the loader of Verilog-A modules
(`osdiaccept.c`) find the start of an analysis by `MODEINITTRAN` at the
accept in the same way.

Why the condition has three parts:

- `MODEINITTRAN` is set at the first accept of an analysis only.
  `DCtran()` sets it where it starts; where a run goes on behind a stop
  it sets `MODEINITPRED` and makes no accept before the next step. So
  `step` and `resume` do not come here. Nor do the later points of
  `optran`, which all stand at time 0: its last one ends a step that
  was cut to a breakpoint, and `CKTbreak` is set there.
- `CKTtime == 0.0` leaves out the transient of `optran` where it looks
  for the operating point of an analysis of another kind that runs
  behind a transient analysis in the same run (a `.tf` card behind a
  `.tran` card, say): the time is then where the transient ended, and
  a TRNOISE or TRRANDOM source that is put back would ask for a
  breakpoint at its first sample, in the past, which `CKTsetBreak()`
  refuses ("breakpoint in the past"). A first form of the fix had only
  `MODEINITTRAN`. With the third part this one is a second guard for
  the same case: `CKTbreak` is 0 behind a transient analysis that has
  come to its end, or was stopped. By itself it decides only where
  `CKTbreak` is still set at such an accept and the time is not 0,
  which is behind an analysis that ended with an error inside a step
  that had been cut to end on a breakpoint.
- `CKTbreak`: `DCtran()` sets it to 1 where it starts, since time 0 is
  a breakpoint, and it is cleared behind the first accept, by
  `OPtran()` if the operating point comes to it and by `DCtran()`
  otherwise. So the condition holds once in an analysis: at the accept
  of `OPtran()` when the operating point of the analysis is found that
  way, and at the accept of `DCtran()` itself when it is not. Without
  this part it held twice in the first case, and a TRRANDOM voltage
  source without a delay drew one number more: a second form of the fix
  changed the rawfile of a deck with one card (`c_ot_rand` below) and
  was replaced.

What holds each part. A build with a switch that takes one part out
(read from the environment, and out of the tree again) was run against
the seven tests below:

| taken out | tests that fail |
| --- | --- |
| the three lines, in both sources | all seven |
| `MODEINITTRAN` | `tran-cards-random.cir`, part `draw`: the last point of `optran` ends a step that was cut to a breakpoint, with the time at 0, and the source draws once more there |
| `CKTbreak` | `tran-cards-random.cir`, part `draw`: `v2 of tran6, with the operating point by optran, is 2.01081 V off that of tran5` |
| `CKTtime == 0.0` | none |
| `CKTbreak` and `CKTtime == 0.0` | `tran-cards-random.cir`, part `draw` and part `behind`: `left no new plot of the .tf card ... the last plot is tran9` |

So `CKTtime == 0.0` is held together with `CKTbreak`, and by itself by
no test. A deck in which it decides by itself was looked for and not
found: a `.tran` card that ends with `Timestep too small` at 33 ns,
where a behavioural source has no solution from then on
(`b9 x 0 v = (time < 33n - 1e-20) ? 1 : (v(x) > 0.5 ? 0 : 1)`), with a
`.tf` card behind it, a TRRANDOM voltage source and `optran` alone,
gave the same output with the part and without it. The run had come up
to that point in ever smaller steps of its own, and the last of them
was not cut to a breakpoint.

Without the part `CKTbreak` a deck with ONE card changes: a pulse, a
PWL current source, `trnoise(0.1 5n 0 0)` and `trrandom(1 7n 0 1 0)`
with `optran 0 0 0 1n 100n 0` and one `.tran 1n 100n` has 377 points on
the build of `44563495b` and on the new one, and 374 without the part.

A form that put the time back in the load function, at the operating
point of the transient, was not taken: with `optran` as the only method
(`optran 0 0 0 ...`) the first accept of `OPtran()` comes before any
load.

Measured on the new build, the decks of the summary: every card and the
line have 136 rows and the peak 0.877879 with the voltage pulse, 124
rows with the PWL current source, bit for bit; the `.op` card with one
`.tran` card and `optran` has 136 rows with the corner at 10 ns.
valgrind 3.26 on the new build, three cards and a line with the voltage
pulse and with the PWL current source: no error. A `.tran` card and a
`.tf` card with TRNOISE, TRRANDOM and PULSE voltage sources and `optran`
as the only method, and an `op` line between two `tran` lines with
them: the same output on both builds, no error.

### What else changes

- **One card.** Eighteen pairs of rawfiles, the build of `44563495b`
  (staged, sha256 `b6757c18...`) against the new build, without the
  line of the date, byte for byte: nine decks, each with Sparse and with
  KLU, all the same.

  | deck | what it holds |
  | --- | --- |
  | `c_vpulse` | a voltage pulse into R and C |
  | `c_pwl` | PWL voltage and current sources, with and without `r=` |
  | `c_inv` | an inverter of two BSIM3 transistors on a pulse |
  | `c_uic` | `uic`, a start time and `tmax` on the card |
  | `c_rand` | TRNOISE and TRRANDOM, as voltage and as current |
  | `c_ot_pulse` | a pulse, the operating point by `optran` |
  | `c_ot_rand` | TRRANDOM without a delay, the operating point by `optran` |
  | `c_osdi` | a Verilog-A timer (`tests/osdi/timer_hs.osdi`) beside a pulse |
  | `c_xspice` | `d_osc`, `dac_bridge`, `square`, `pwlts` and a pulse |

  And 32 decks of directories that the suite does not run
  (`tests/general`, `hfet`, `mesa`, `mos6`, `resistance`, `transient`,
  `transmission`, `vbic`): the output of each, behind the filter of the
  test driver, is the same on both builds.
- **The exception.** A deck with an `.op` card and one `.tran` card
  whose operating point is found by `optran`: the table of the summary.
  It is the defect itself.
- **A PWL current source in a second `tran` line** has its corners.
- **A random source** draws on from card to card as before: the plots
  of TRNOISE and TRRANDOM differ from card to card, and the cure is
  that each has its samples as rows.
- **A second card whose operating point is found by `optran`** has the
  corners, and is not bit for bit the first: `optran` starts from where
  the circuit stands, which is the end of the card before, and 100 ns
  of it leave microvolts of that. Measured on the new build: as many
  rows, 4.8e-16 s and 6.5e-06 V apart. That was so before.
- **A second card in a circuit with a non-linear behavioural source**
  has the corners, as many rows as the first and at the same instants,
  and is not bit for bit the first either. `ASRCload()` takes the
  values that steer the source from the solution of the iteration
  before in every mode (`asrcload.c`, "Fill the vector of values from
  the previous solution"), so the first iteration of the operating
  point of a second card starts from what the card before left, where
  that of a line starts behind a setup; the two end within the
  tolerance of the iteration and not on the same bits. Measured on the
  new build, three cards and a line, each plot against the first:

  | circuit | rows | cards 2 and 3 | the line |
  | --- | --- | --- | --- |
  | `v1 in 0 pulse(0.5 1 10n 1n 1n 20n 50n)`, 1 kOhm, 10 pF and `b1 out 0 i = 1e-3*tanh(3*v(out)) + 2e-4*v(out)*v(out)` | 132 | 0 s, 7.0e-11 V | 0 s, 0 V |
  | a diode and `b1 out 0 v = 0.3*v(a) + 0.1*v(a)*v(a)` | 132 | 0 s, 2.6e-15 V | 0 s, 0 V |
  | a diode; a bipolar transistor; an inverter of two MOS transistors; none with such a source | 149; 133; 150 | 0 s, 0 V | 0 s, 0 V |

  The tests hold bit for bit what they hold in circuits of resistors
  and capacitors on the sources. The three circuits of the last row
  were measured once; no test holds them.

### Tests

Each failed on the build of `44563495b` for the reason named.

| test | what it holds | on the build before |
| --- | --- | --- |
| `tests/regression/misc/tran-cards.cir` | criteria 1, 2 and 6: five sources with corners of their own, three cards and a line, in the parts `cards`, `again`, `reset`, `alter`, `klu` and `stop` | `ERROR: cards: tran2 has 136 rows and tran1 has 235`, `tran4 has 219 rows and tran1 has 235` (the line: the PWL current source), `ERROR: again: the rows of tran1 are ... 5.9748E-10 s away from two corners of ... i5`, `ERROR: stop: the line that was stopped and resumed has 223 rows and the one that was not has 241`, `17 checks failed` |
| `tests/regression/misc/tran-cards-forms.cir` | criterion 3: `.op`, `.ac` and `.dc` cards and two cards of each of three forms, each followed by a line of that form | `ERROR: limit: tran2 has 406 rows and tran1 has 442`, `ERROR: start: the rows of tran3 are 5.6E-10 and 5E-10 s away from two corners`, `ERROR: uic: tran9 has 135 rows and tran5 has 111`, `6 checks failed` |
| `tests/regression/misc/tran-cards-random.cir` | criterion 4, and criteria 11 and 12 in its parts `draw` and `behind` | `ERROR: tran2: the rows are 4.19088E-10 s away from 5, 55 and 85 ns`, `ERROR: tran2: v2 moves over 0 V, expected more than 1 mV`, `4 checks failed`. The parts `draw` and `behind` pass there: they hold what the build before did and a form of the fix did not, see "What holds each part" |
| `tests/regression/misc/tran-cards-optran.cir` | criterion 9 | `ERROR: first: the rows of tran1 are 2.8E-10 s away from 10 and 31 ns together`, `ERROR: tran2: ... the plot has 108 rows and tran1 has 138` |
| `tests/regression/features/tran-cards-raw.cli` | criterion 5: three plots, each with the number of points that a line `tran 1n 100n` in the control section of the deck has printed for its own plot as `rows=<n>`, a number from 140 to 199. The driver holds no line of a file against another one, and holds each against a value that the run has printed | `count: 0 lines match, not 3 to 3: ^No\. Points: 153 *$` (the line 153, the cards 136, 108 and 108 points: behind the line the first card is not the first transient analysis of the circuit, and has lost the corners of the PWL current source) |
| `tests/regression/infotimes/infotimes-cards.cir` | criterion 7 | `ERROR: tran2 has 109 rows and tran1 has 155`, `ERROR: info2 has 2 rows, expected 2, or they differ from those of info1 by 0 s in where they stand and by 0.00170942` |
| `tests/regression/temper/tran-temp-cards.cir` | criterion 8, with Sparse and with KLU | `ERROR: tran2 sparse: the plot has 114 rows and tran1 has 144` |

Criterion 10 is the table of the eighteen pairs. No test holds it but
for the one case that a form of the fix had changed, the numbers of a
TRRANDOM source where the operating point is found by `optran`: that is
criterion 11.

The stopped run of `tran-cards.cir` is held against a line that has the
breakpoint of the stop and is not stopped (`stop when time > 30n when
v(a) > 5`), since `stop when time > 30n` puts a breakpoint at 30 ns by
itself: a line with it has 140 rows where the line without has 136.

Run on the new build: `tests/regression/misc` 58, `infotimes` 21,
`temper` 16, `features` 25, `case` 130, `casedist` 44, `model` 14,
`probe` 14, `stb` 59, `opserver` 9, `pipeserver` 12, `runlog` 18,
`exitstatus` 48, `tests/xspice` 52, `tests/osdi` 140, `tests/lint` 2,
all PASS; `tests/regression/pipe` 108 PASS and the one FAIL that is
known (`resource-keyword-case.cmd`). The whole suite was not run here.

## Not Changed

3. **`txl` and `cpl`.** Three equal cards and a line: the output is 0
   in the second and third plot (`max 0`), right in the first and in
   the line. Upstream 45.2 the same. Read, not proven: the lines keep
   their history (`vi_head`, `vi_tail`) and the mark that it was started
   from the operating point (`TXLdcGiven`, `CPLdcGiven`), which only
   their setup puts back (`txlsetup.c`, `cplsetup.c`). On the build of
   `44563495b` and on the new one:

   ```
   i1 0 in pulse(0 20m 1n 0.1n 0.1n 3n 10n)
   r1 in 0 50
   y1 in 0 out 0 ymod len=0.2
   .model ymod txl r=12.45 l=8.972e-9 g=0 c=0.468e-12 length=16
   r2 out 0 200
   .tran 0.1n 20n
   .tran 0.1n 20n
   .tran 0.1n 20n
   ```

   `v(out)`: 1744 rows in each plot, largest value 0.805677, 0, 0, and
   0.805677 in a `tran 0.1n 20n` behind them. With
   `p1 in a 0 out b 0 pline`, `.model pline cpl r=1 0 1 l=1e-9 0.2e-9
   1e-9 g=0 0 0 c=1e-12 -0.2e-12 1e-12 length=0.3` and 50 Ohm at `a`
   and `b`: 2419 rows, 0.804166, 0, 0 and 0.804166.

   Resolved since, by issue 0128
   (`doc/codex/issues/0128-txl-and-cpl-give-0-in-a-later-tran-card.md`),
   which has the proof of what is read here.

4. **`square`, `triangle` and `pwlts`.** An analog code model is
   initialised once in a run: `MIFload()` calls it with `INIT` while
   the instance is not `initialized`, and that is put back by
   `MIFsetup()` only. `square` and `triangle` set their phase to 0 at
   the first call of a transient and note that in
   `STATIC_VAR(tran_init)`, which only the call with `INIT` puts back:
   the second card goes on with the phase of the first. `pwlts` asks
   for the breakpoints of all its corners in the call with `INIT`
   (`cm_analog_set_perm_bkpt()`). Three cards `.tran 1n 100n` and a
   line, on the build of `44563495b` and on the new one:

   | model | card 1 | card 2 | card 3 | the line |
   | --- | --- | --- | --- | --- |
   | `square(cntl_array=[0 2] freq_array=[10meg 60meg] out_low=0 out_high=1 duty_cycle=0.4 rise_time=1n fall_time=1n)`, 1 V at the input | 160 rows | 169 rows, another waveform | 160 rows, 1.4e-14 s and 8.7e-07 V off | equal |
   | `triangle(...)` with the same arrays | 124 | 119, another waveform | 124, 2.9e-18 s off | equal |
   | `pwlts(x_array=[0 10n 11n 31n 32n 100n] y_array=[0 0 1 1 0 0] input_domain=0.1 fraction=true)` | 172 | 119 | 119 | equal |

   The cure is in the code models, or in a start of the analysis that
   `MIFload()` could see; the code models are built into libraries
   that an installed ngspice carries, so it was left to its own change.

5. **A `.pss` card behind a `.tran` card.** `DCpss()` does not set
   `CKTbreak` where it starts, so the condition of this fix is false at
   its first accept and a voltage source keeps the time of the
   transient before. And it takes over more than that. The oscillator
   of `examples/pss/colpitt_osc_pss.cir`, with its `vee 6 0 dc -10 pwl
   0 0 1e-9 -10` and a shorter card, `.pss 3.1e6 20e-6 3 64 5 20 5e-3`,
   on the build of `44563495b` and on the new one alike:

   | deck | result |
   | --- | --- |
   | the `.pss` card alone | `Convergence reached. Final circuit time is 2.522808562e-05 seconds (iteration n° 16) and predicted fundamental frequency is 3.250748027e6 Hz` |
   | `.tran 30n 2u` and the `.pss` card | `Final circuit time is 2.479397526e-05 seconds (iteration n° 11) and predicted fundamental frequency is 3.343607876e6 Hz` |
   | the `.pss` card alone, `vee 6 0 dc -10` | `Error: Cannot find a minimum for error vector in estimated period. Try to adjust tstab! PSS analysis aborted` |
   | `.tran 30n 2u` and the `.pss` card, `vee 6 0 dc -10` | `Convergence reached ... (iteration n° 12) and predicted fundamental frequency is 3.343607893e6 Hz` |

   The last two rows have no source with a breakpoint, so the `.pss`
   behind a `.tran` starts from something else that the transient
   leaves, which was not looked for. A line `ckt->CKTbreak = 1` where
   `DCpss()` sets the time to 0, as `DCtran()` has it, would let the
   two sources put their time back there too; that file was not to be
   changed here. Upstream 45.2 differs between the two decks as well
   (3345233.918 Hz and 3370583.158 Hz, neither converged).

   Read, not measured: a `pss` line has a setup of its own, which puts
   the time of a voltage source back; that of a PWL current source it
   does not, so a `pss` line behind any transient analysis runs without
   the corners of such a source, as before this change.

6. **A lossless line and a second `tran` line.** `i1 0 in pulse(0 20m
   1n 0.1n 0.1n 3n 10n)`, `r1 in 0 50`, `t1 in 0 out 0 z0=50 td=2n`,
   `r2 out 0 200`, and two lines `tran 0.1n 20n`: valgrind 3.26 reports
   one `Invalid read of size 8` with two lines and none with one, on
   the build of `44563495b` and on the new one alike (the executables
   are stripped and the frame has no name). Read, not proven:
   `TRAsetup()` makes a new table of 15 numbers at each setup while
   `TRAsizeDelay` still counts the rows of the run before, and
   `TRAaccept()` reads the last row by that count at time 0, before the
   first load of the analysis puts the count back. The two plots are
   equal, 239 rows each.

   Resolved since, by issue 0128
   (`doc/codex/issues/0128-txl-and-cpl-give-0-in-a-later-tran-card.md`),
   which has the proof of what is read here.

Also seen and left as they are:

- The breakpoints of a TRNOISE or TRRANDOM voltage source stand one
  `CKTminBreak` earlier with each sample (`VSRCbreak_time -=
  ckt->CKTminBreak` and then `+= TS`): 6e-15 s at the seventh sample of
  5 ns, 1.8e-14 s at the nineteenth.
- `run` of a deck with two `.tran` cards and `stop when time > 30n`:
  both cards are stopped at 30.1 ns, and `resume` finishes the first
  plot with the circuit of the second and leaves the second plot where
  it stopped; a second `resume` does nothing (`CKTdoJob()` without
  `reset` walks all jobs). Rows of the two plots at the stop and behind
  `resume`: 49 and 39, then 136 and 39 on the build of `44563495b`; 49
  and 49, then 140 and 49 on the new one; 48 and 39, then 135 and 39
  with upstream 45.2. The second card now has its corners up to the
  stop, and the rest is as it was.
- `alter` of a source while a run is stopped was not tried.
- `CKTminBreak`, where no option gives it, is worked out by the first
  analysis of a run that steps in time and kept for the others (read).
- The comment at `CKTbreak` in `src/include/ngspice/cktdefs.h` says
  "only used in isrcacct.c", and `vsrcacct.c` reads it now. The header
  was not touched: every file of the tree includes it, and a change of
  it compiles the whole tree again. It is to read "read by isrcacct.c
  and vsrcacct.c" with the next change that compiles the tree anyway.
- The shared library was not built: no tree is configured for it. The
  fix keeps no state, so `ngSpice_Reset` has nothing to put back.
