# Issue: A Sensitivity Analysis Leaves the Circuit Changed, and Its Linear and Octave Sweeps Are Not the Ones Asked For

## Status

Fixed 2026-12-13 on branch `ver_55`. Old, with Sparse and with KLU
alike; `0102` notes that an ngspice-45.2 of upstream has the dead
source of the transient too. Met on 2026-12-12 while `sens ... ac` with
KLU was fixed (`0102`, "Also Met, Not Changed"), and three of its forms
earlier (`0089`, the list at the end of its resolution).

## Summary

Behind a sensitivity analysis, dc or ac, the circuit was another one,
and inside the analysis a parameter was perturbed on a device that the
parameters before it had already changed. No message, exit status 0.

| what was run | before the change | now |
| --- | --- | --- |
| `tran 1u 2u`, `sens v(3) dc`, `tran 1u 2u` on `sens-klu-diode.cir` | the source has 5 V in the first transient and 0 V in the second | 5 V in both |
| `sens v(4) ac`, `alter r4 = 8k`, `ac` on `sens-klu-resistors.cir` | v(4) = 0.5590682, the value of 4 kOhm; `show r4` has the resistance 8000 and ac 4000 | the v(4) of 8 kOhm |
| `sens v(3) ac dec 1 1k 100k` on `sens-rows-rc.cir` | every resistor has 0 in the rows of 10 kHz and 100 kHz | the values of an analysis at that frequency |
| a second `sens ... ac` on one circuit | 0 for every resistor, in every row | the values of the first |
| `op`, `sens v(c)`, `op` on `sens-keep-bjt.cir` | v(c) = 1.738185 V, then 2 V: the transistor carries no current | 1.738185 V in both |
| the first `sens v(c)` on that circuit | 0 for bf and vaf of the model and for the area | -1.18333e-06, 6.188176e-04 and -2.46175e-01 |
| `sens v(2)`, `option temp=127`, `op`: 1 V over a resistor with tc1=0.01 and a plain one, 1 kOhm each | v(2) = 0.5, the divider of 27 degrees | 0.333333, as without the `sens` |
| `op`, `sens v(out)`, `op` on `sens-keep-dtemp.cir`, a resistor with tc1=0.01 and dtemp=50 | v(out) = 0.4 V, then 0.5 V; `show r1` has the dtemp 0 | 0.4 V in both, and the dtemp 50 |
| `sens` of a level 14 transistor, w=10u: the sensitivity to w | -45586.7, where `alter` of w by 1 nm gives -39783.8 | -39787.9 |
| `sens v(3) ac lin 3 1k 3k` | 1 kHz, 666.7 kHz and 444.4 MHz | 1 kHz, 2 kHz and 3 kHz |
| `sens v(3) ac oct 1 1k 8k` | two rows, 1 kHz and 2 kHz | four rows, 1, 2, 4 and 8 kHz |
| `sens v(4) r1 r2 r3 r4 r5 r6 v1 r1_m r2_m dc`, nine filter words | a write behind the list of the words; on one machine r4 was missing from the plot and ngspice ended with "double free or corruption" | the nine vectors |

## Impact

A silent wrong answer in whatever is run behind a sensitivity analysis
in one session or one deck: a transient with its voltage sources at
0 V, an ac analysis that does not follow `alter` of a resistor, a
transistor without current, devices that do not follow the temperature
of the circuit or have lost their dtemp. Inside the analysis: 0 for
every resistor from the
second frequency on, and a wrong number, often 0, for a parameter that
stands behind one whose setting changes the device. And a linear sweep
that is not the sweep that was asked for, and a sweep by octaves that
ends early.

## Root Cause

One cause for all but the last three rows of the table. `sens_sens()`
(`src/spicelib/analysis/cktsens.c`) perturbs one parameter of one
device after the other: every parameter of the instance and of its
model that can be set and asked and is a real number, whether the deck
gives it or not. It set the parameter through the routine of the device
(`sens_setp()`, `cktsens.c:632` before the change), loaded the device,
and set the old value through the same routine (`:683`). That routine
does more than store a number, and setting the old value undoes none of
it. For a parameter that the deck does not give, the old value is what
the device answers when it is asked, often 0.

What was found, by a run where it says so and by reading elsewhere:

- `VSRCparam()`, `vsrcpar.c:362-379`: `pwr` and `freq` make the source
  a port source (`VSRCfunctionType = PORT`). `VSRCload()`,
  `vsrcload.c:457-460`, takes the amplitude of the port in a transient,
  which is 0 without a power; an operating point and a dc sweep take
  the dc value (`:75`). Run. `z0` and `phase` set what only a port
  reads (`vsrctemp.c`), and the current source has no such parameter.
  Read.
- `RESparam()`, `resparam.c:54-57`: `ac` is given from then on, and
  `RESupdate_conduct()`, `restemp.c:113-118`, takes the conductance of
  the ac analyses from it and no longer from the resistance. Run.
- `resparam.c:30-35`: `temp` is given, and the resistor keeps that
  temperature whatever the circuit is set to (`restemp.c:35`). Run.
  The bipolar transistor notes its `temp` the same way
  (`bjtparam.c`). Read; the other devices were not looked at.
- `resparam.c:77-88`: `tc1`, `tc2` and `tce` of the instance are given
  with 0 and stand in front of those of the model (`restemp.c:87-100`):
  at 127 degrees a divider of a resistor whose model has tc1=0.01 and
  a plain one had 0.333333 before the analysis and 0.5 behind it. Run.
  `resparam.c:51-52`: the resistance is given, so a resistor that has
  its value from the sheet resistance of its model keeps the value of
  that moment (`restemp.c:67-82`). Read.
- `BJTmParam()`, `bjtmpar.c:49-56`: `ibe` and `ibc` are given with 0,
  and `BJTtemp()`, `bjttemp.c:181-191`, takes them for the saturation
  currents when both are given. Run.
- The diode model: `ikf`, `ikr` and `ikp` are given with 0, and
  `diosetup.c:113` switches each off again with a warning, "IKF too
  small - model effect disabled!" and two like it for each model. Run;
  no value moved.
- A level 14 (BSIM4) transistor: the sensitivity to w, which stands
  behind the parameters of the model, was 15 % off. A level 8 (BSIM3)
  transistor with a model of defaults: the sensitivity to w was not a
  number, and an operating point behind the analysis ended with
  "Timestep too small". Run; not traced to a parameter.

The list is not complete, and no device was changed in what it
computes.

A second way to the same end, which the routine that sets a parameter
has no part in. `DEVtemperature` runs on the device while a parameter
is perturbed, which then is given, and it fills in what the deck leaves
out by what is given. That is a write into another parameter than the
one that was set, and with the perturbed one no longer given nothing
writes the old value again:

- `REStemp()`, `restemp.c:35-40`: a resistor with a temperature of its
  own gets the dtemp 0. With `temp` perturbed, the dtemp of the deck was
  gone for good. Run: the row of `sens-keep-dtemp.cir` in the table.
  The capacitor, the inductor and others have the same lines (25 hits
  of a search for `dtemp = 0` in `src/spicelib/devices`). Read.
- `VSRCtemp()`, `vsrctemp.c:36-41`, and `ISRCtemp()`, `isrctemp.c:30-35`:
  a source that has an ac phase and no amplitude gets the amplitude 1.
  As long as the amplitude stayed given with 0 from the parameter before
  it, this did not show. With the given flags put back and nothing more
  (the first form of this change, never committed) a supply was an ac
  source of 1 V from the phase of its first frequency on: v(dd) = 1 V
  in an ac analysis behind `sens ... ac`, and wrong values for every
  parameter in the rows behind the first. Run.
- `BSIM4temp()`, `b4temp.c:129-140`: toxp is taken from toxe while only
  toxe is given, and toxe and toxm from toxp while only toxp is given;
  cgso, cgdo and cf follow toxe. Run: these six were set again on a
  level 14 transistor.

The linear sweep: `inc_freq()`, `cktsens.c:881`, asked for `LINEAR`,
which is 3 and the name of a step of other analyses. The steps of this
analysis are `SENS_DECADE`, `SENS_OCTAVE` and `SENS_LINEAR`
(`sensdefs.h`), so it multiplied always. `count_steps()`, `:929`, had
divided the range by the number of points, not by one less.

The sweep by octaves: `count_steps()` took for the number of rows the
natural logarithm of the range divided by `M_LOG2E`, the logarithm of
e to the base 2, where the logarithm to the base 2 is the product of
the two. It counted 0.48 of the octaves.

The filter words: `dot_sens()`, `src/spicelib/parser/inp2dot.c:721-723`,
made the list for seven pointers and added 8 to its count of them at
every word, not only where it makes the list longer. The list never
grew: the null pointer behind seven words, and the eighth word, were
written behind it.

## Acceptance Criteria

1. A transient behind `sens ... dc` and behind `sens ... ac` has the
   values of the transient before it, with Sparse and with KLU.
2. Behind `sens ... ac`, `alter` of a resistor moves an ac analysis as
   it does on a circuit that is read anew.
3. Every row of `sens ... ac` over several frequencies has, for the
   resistors, the capacitors and the source, the values of the analysis
   at that one frequency on a circuit read anew.
4. An operating point behind `sens` of a circuit with a transistor is
   the one before it, and a second `sens` has the values of the first.
5. `sens ... ac lin 3 1k 3k` is at 1 kHz, 2 kHz and 3 kHz.
6. Nine filter words give nine vectors, and a memory checker has
   nothing to say at seven.
7. No reference output of the suite moves.
8. An ac analysis behind `sens ... ac`, and a second `sens ... ac`, of
   a circuit with a supply and a current source that have no ac value
   have the values they had before it; criterion 3 holds for such a
   circuit.
9. An operating point behind `sens`, dc and ac, of a circuit with a
   resistor that has a dtemp is the one before it.
10. The note on a source without a value comes not more than once for
    each source in a sensitivity analysis.
11. The ac phase of a source without an ac value has the sensitivity 0
    in every row, as before the change.
12. `sens ... ac oct 1 1k 8k` has four rows, each with the values of
    the analysis at that frequency.
13. A memory checker has nothing to say on a transient followed by an
    operating point, on a circuit with sources without a value and a
    parameter that follows the temperature.

## Resolution

A rule in the analysis; no device was changed in what it computes.
Before a parameter is set, `sens_sens()` copies the instance and its
model. Behind the load it sets the old value as before, for a device
that keeps the value elsewhere, and then puts back every bit that the
two calls of the device's routine changed in the instance and in the
model: the value as it was to the last bit, the flags, the kind of the
source, and what the routine derives. `DEVtemperature` then runs as
before.

For what `DEVtemperature` wrote into another parameter in between, the
parameters answer. Before the first parameter of an instance is set,
every parameter of the instance and of its model that the analysis
perturbs is asked. Behind the `DEVtemperature` that follows the
put-back, the instance and the model are looked through for a word that
is still what it was behind `DEVtemperature` with the new value and not
what it was before the parameter was set. If there is one, the
parameters are asked once more: one that answers another value is set
to what it answered, through the routine of the device, the bits that
this call changed are put back from the same copy, and
`DEVtemperature` runs once more. A value that `DEVtemperature` derives
from the parameters is what it was by then, and a pointer that it makes
anew at each call is yet another one, so most perturbations ask
nothing: 9 of the 1337 of a deck with a level 14 transistor do, and 6
parameters are set again.

So each parameter is perturbed on the device as it was read, and behind
the analysis every parameter that the analysis perturbs answers what it
answered before it. Not covered:

- A parameter that is an integer or a flag is not asked.
- A parameter that is set again gets what it answered. Where what a
  device answers is not what it stores (tnom and temp, in degrees
  Celsius against Kelvin; the capacitance of a capacitor with m or a
  temperature factor), bits of two numbers would be mixed. None of
  the parameters that `DEVtemperature` filled in on the decks that
  were run is of that kind: dtemp, and toxe, toxp, toxm, cgso, cgdo
  and cf of a level 14 model.
- What `DEVtemperature` derives only while a parameter is given, and
  leaves alone otherwise, stays in the device: the critical voltage of
  the substrate junction of a bipolar transistor behind `iss`
  (`bjttemp.c:340`), the breakdown voltage of a diode at temperature
  behind `bv` (`diotemp.c:214`), two values of a level 14 transistor
  behind `jsws`, `jswd`, `dmcg`, `ad` and `as`. The diode reads its
  value only while `bv` is given; the bipolar transistor reads its one
  where it limits a step of the iteration, not in what it loads. No
  result moved: operating point, ac analysis, transient, `show all` and
  `showmod all` of two circuits with about 25 kinds of devices between
  them are the same before the analysis, behind `sens ... dc` and
  behind `sens ... ac`, with Sparse and with KLU. Putting such a word
  back is not safe, for it may be a pointer.
- What the load writes is not looked at.

Decided against:

- A change in one device after the other. The list above is the start
  of a long one, and the next model has the next such parameter.
- Copying the whole instance and model back. Between the two calls the
  analysis runs `DEVtemperature` and the load. `BSIM3temp()`
  (`b3temp.c:65`) and its relatives free the size-dependent parameters
  of the model there and make them again, and the instance holds the
  pointers into the matrix of this pass: a copy of all of it brings
  back pointers to memory that was freed. Only what the routine that
  sets a parameter changed is put back. No such routine of
  `src/spicelib/devices` or of `src/osdi` allocates for a parameter
  that is a single real number, which is all the analysis perturbs.
- Leaving out of the analysis the parameters that the deck does not
  give. It would change what the analysis answers: their vectors would
  be gone.

What the analysis answers is the same where no parameter of the device
before the one in question had such an effect: the values of the
resistors, capacitors and sources of the tests of the suite are as they
were, and no reference output moved. It differs, and was wrong, for a
parameter behind one with such an effect in the order of the analysis
(the model first, then the instance), in the first row too: the rows of
the table above for bf, vaf and the area of a transistor and for w of
a level 14 transistor. The warnings of the diode model are gone. It
differs, and was wrong, for the value of a resistor with a temperature
coefficient at a temperature away from the nominal one, in the first
row too: 1 kOhm with tc1=0.001 in a divider at 85 degrees had
-2.64311e-04 and has -2.49822e-04, where `alter` of the resistance by
1 Ohm gives -2.49701e-04. A capacitor and a source are as they were.

The note of `VSRCtemp()` and `ISRCtemp()` on a source without a dc
value, "has no value, DC 0 assumed", came twice for each source in the
first sensitivity analysis of a session and not again, as long as the
analysis left the dc value given. With the source as it was, it came
at each of the three calls of `DEVtemperature` for each parameter:
on `sens-note.cir`, three such sources, 36 lines in `sens v(out)` and
168 in `sens v(out) ac dec 1 1k 100k`. The two routines keep quiet in
the temperature passes that the analysis makes of its own, the three
for each parameter and the one for each frequency: `sens_temp()` and
`sens_sens()` set `CKTsensTemp` of the circuit around these calls and
nowhere else, so no way out of the analysis leaves it set. The note
comes once for each source at the start of the analysis, as in any
other.

The two routines do not ask for the job of the circuit, as `REStemp()`,
`CAPtemp()`, `INDtemp()` and `ASRCtemp()` do for a note of their own
(`ckt->CKTcurJob->JOBtype`, 9 for this analysis). Behind a transient
the next analysis runs a temperature pass, for the parameters that
follow `temper`, while the circuit still names the job before it, and
that job is freed by then. A form of this change that asked for the
job (never committed) had two invalid reads there under a memory
checker, one in each routine; a source without a value is in every
other deck.

Under the same flag the two routines do not take the amplitude 1 for a
source that has an ac phase and no amplitude. The pass of the analysis
has taken it for a source with the word `ac` alone on its line; in a
pass of the sensitivity analysis a phase may be given only because it
is perturbed, and the source has the amplitude it had. So the ac phase
of a source without an ac value has 0, as before the change, which is
the derivative: the phase of a source without an amplitude moves
nothing. Before the change the 0 came about because the amplitude had
stayed given with 0 from the parameter before it. With the device put
back and the two routines as they were, the phase had the transfer of
that source times a million, for every supply and every source that
measures a current the largest numbers of the plot: `vdd_acphase` =
4.550849e+05,-1.42969e+05 on a divider with a supply, where
`vdd_acmag` is 4.550849e-01,-1.42969e-01. Decided against: leaving
that number as what giving a phase does; holding all other parameters
at what they answer while one is perturbed, which changes what the
analysis answers for parameters that hang on each other by right (toxe
and toxp of a level 14 model); changing what the sources do with a
phase outside the analysis, which changes `alter` of the phase.

These two tests of the flag in `vsrctemp.c` and in `isrctemp.c` are the
only changes in a device.

A device that keeps a parameter outside its instance and its model, a
code model of XSPICE, gets the old value set, as before, and nothing
more: its note that the parameter was given (`is_null`,
`src/xspice/mif/mifmpara.c:148`) stays.

`inc_freq()` asks for `SENS_LINEAR`, and `count_steps()` divides the
range by one less than the number of points; one point is the start
frequency. For a sweep by octaves it multiplies by `M_LOG2E`.

`dot_sens()` counts the room of its list up where it makes the list
longer, and the list has one pointer more than that, for its end.

Tests, all in `tests/regression/pipe`, each with Sparse and with KLU
but `sens-filter-words.cmd` and `sens-note.cmd`. `sens-rows-rc.cir`,
the deck of the three tests of the rows and of `sens-phase.cmd`, has a
supply and a current source without an ac value:

| test | holds | on the binary before the change |
| --- | --- | --- |
| `sens-keep-tran.cmd` | criterion 1 | "behind sens v(3) dc, v(1) of a transient is not within 1e-6 of what it was" |
| `sens-keep-alter.cmd` | 2 | "leaves v(4) of an ac analysis 0.220466 of its value away" |
| `sens-rows-dec.cmd` | 3, a sweep by decades | "r1 in row 1 ... is 1 of its value away" |
| `sens-rows-lin.cmd` | 3 and 5 | "row 1 of sens v(3) ac lin 3 1k 3k is not at 2k Hz" |
| `sens-keep-model.cmd` | 4, and bf, vaf and the area are not 0 | "v(c) of an operating point is 0.150625 of its value away" |
| `sens-filter-words.cmd` | 6 | "r4 was asked for with nine filter words and is not in the plot", then "double free or corruption (!prev)" |
| `sens-keep-ac.cmd` | 8 | "r1 of a second sens v(out) ac is not within 1e-6 of what the first has"; on the first form of this change "behind sens v(out) ac, v(out) of an ac analysis is not within 1e-6 of what it was" |
| `sens-keep-dtemp.cmd` | 9 | "behind sens v(out), v(out) of an operating point is 0.25 of its value away" |
| `sens-note.cmd` | 10 | "sens v(out) has the note on a source without a value 6 times" |
| `sens-phase.cmd` | 11 | passes: the 0 was there. On the form of this change that put the device back and left the two sources as they were: "vdd_acphase of sens v(3) ac dec 1 1k 100k is up to 428887" |
| `sens-rows-oct.cmd` | 12 | "sens v(3) ac oct 1 1k 8k has 2 rows, expected 4" |

On the first form of this change, which put back the bits of the two
set calls and nothing more, `sens-rows-dec.cmd` and `sens-rows-lin.cmd`
failed on the deck as it is now: "r1 in row 1 of sens v(3) ac dec 1 1k
100k is 25.5512 of its value away".

A memory checker (valgrind) on the binary before the change reports an
invalid write behind a block of 56 bytes for seven filter words, and
nothing on the binary after it; a sensitivity analysis, dc and ac, of a
circuit with a diode, a bipolar, a junction field effect and three
kinds of MOS transistors, with Sparse and with KLU, runs without a
report.

Criterion 13 has no test in the suite, which has no memory checker:
what a read of freed memory answers is not defined, and nothing but
the note hung on it. Under valgrind, `tran 1u 3u` and `op` on a deck
with three sources without a value and a model parameter that follows
`temper` had the two invalid reads on the form that asked for the job,
and has none now.

## Also Met, Not Changed

- `sens ... ac dec 1 1k 1k` has two rows, 1 kHz and 10 kHz:
  `count_steps()` takes ten times the start for a stop that is not
  above it, and twice the start in a sweep by octaves.
- A parameter whose value is 0 is perturbed by 1e-6 absolute
  (`Sens_Abs_Delta`). For a length of a MOS model that is a micrometre:
  the analysis prints "Fatal error: BSIM4: ... Effective channel length
  <= 0" for each such parameter and goes on, and the sensitivity to it
  means nothing. Before the change and after it.
- The sensitivity to a parameter that the deck does not give is what
  giving it does, with a value a millionth away from what the device
  answers. Where a given parameter is another device than one that is
  left out, as the `ac` of a resistor is not, that is not a derivative.
  Before the change and after it, for the first such parameter of a
  device.
- A resistor without a value gets 1 mOhm with a warning from
  `RESupdate_conduct()` (`restemp.c:74-77`), which comes at each call
  of `DEVtemperature` like the note of the sources did. Read, not run,
  and not changed: such a resistor is a mistake of the deck.
- `REStemp()`, `CAPtemp()`, `INDtemp()` and `ASRCtemp()` ask for the
  job of the circuit before a note on an instance that has both temp
  and dtemp. Behind a transient that job may be freed, see the
  Resolution. Read, not run; such an instance is rare.
- A sensitivity analysis of a circuit with a port source (`portnum`)
  ends ngspice with "Internal Error: node allocation in DEVsetup()
  during sensitivity analysis", exit status 1. Run. A TXL line, a
  level 10 (B4SOI) transistor and a code model of XSPICE were seen to
  do the same. With a CPL line the analysis behind the sensitivity
  analysis ends ngspice with "Internal Error: incomplete
  CKTunsetup()". Run. Before the change and after it.
- Coupled inductors in a sensitivity analysis: a memory checker has
  two invalid reads and two invalid writes of freed memory. Before the
  change and after it.
- The first-row value of a capacitor with tc1 at 85 degrees is about
  5.5e4 times what `alter` of the capacitance gives:
  -3.72452176e+09,6.207711057e+09 against
  -6.78470555e+04,1.131475139e+05 for 1 uF behind 1 kOhm at 1 kHz.
  Before the change and after it; not traced.
- `0089` lists three of these forms at the end of its resolution as
  they were then; its text was left as it is.
