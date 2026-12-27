# Issue: `sens ... ac` Has Every Non-Linear Device as It Is With No Voltage Across It

## Status

Resolved on 2026-12-16 on branch `ver_55`, on top of commit
`ece567972`, in `src/spicelib/analysis/cktsens.c` alone (one comment
is brought up to date in `src/osdi/osdisetup.c`). Measured that day on
the build of `ece567972` and on `/usr/bin/ngspice`, upstream ngspice
45.2, which prints the same wrong numbers, to the last digit on the
diode deck below: the defect is upstream's and old. Nothing was sent
upstream.

A review of the same day found six things in the first form of the
change, one of them a regression: with a numerical device of CIDER in
the circuit the analysis was wrong behind its first frequency. They
are done, see "The review of this step" at the end.

Not in the result, by the design of the analysis, before and now: what
a parameter does to the operating point. It can be most of what two ac
analyses show for a parameter that carries direct current; the sizes
on the decks of the tests stand under "What is not in the result".

Found on the way and not changed, each older than this change and
each with a cause of its own; they stand at the end, under "Found on
the way":

- a first `sens ... ac` of a circuit with an XSPICE code model that is
  not linear had the wrong sign, where it had the wrong size, and was
  right behind an `ac` analysis. Cured on 2026-12-17, issue `0125`:
  the analysis did not tell the code models which analysis runs;
- a parameter of a model whose effect is in the setup of the device,
  the junction capacitance and the series resistance of a diode model,
  has 0, in the DC form as well;
- with a numerical device of CIDER, the temperature of the device has
  a wrong value, and an analysis that is asked for no parameter of the
  device is right at its first frequency only.

## Summary

`sens <output> ac ...` solves the small-signal circuit at each
frequency and gives, for each parameter, the derivative of the output
in that circuit. The small-signal circuit is the one of the operating
point. The analysis worked on another one: every diode, transistor
and Verilog-A module in it was the device that has no voltage at its
terminals, at every frequency, and for a parameter of such a device it
gave 0, or a part of the value. There was no message.

The deck of `tests/regression/pipe/sens-ac-bias-diode.cir`: 3 V, rs =
1 kOhm, a diode d1 from a to b (`is=1e-14 cjo=20n`), rb = 1 kOhm and
cb = 1 uF from b to the reference node. The diode carries 1.17 mA and
has 45.3 mS and 32.8 nF at the operating point; with no voltage across
it, it has 1.4 pS and 20 nF. `sens v(b) ac lin 3 159.15494309189535
1591.5494309189535`, at the first frequency, 1e3 rad/s:

| parameter | before, and upstream 45.2 | now | right |
| --- | --- | --- | --- |
| `rs` | (-9.61362228214e-22, 9.613622255480e-22) | (-2.72373880042e-04, 4.132960238945e-05) | -zb / zz^2 over 1 + 1e-6, to 5.5e-11 of it |
| `rb` | (9.613623019905e-22, -6.93311349788e-13) | (1.180689296606e-04, -1.60314925789e-04) | (rs + 1 / yd) (zb / rb)^2 / zz^2 over 1 + 1e-6, to 5.5e-11 |
| `cb` | (-6.93312042997e-04, -9.61363288067e-13) | (-1.60315086080e+05, -1.18069047712e+05) | -j w zb^2 (rs + 1 / yd) / zz^2, to 1.0e-10; two ac analyses to 9.6e-9 |
| `d1:is` | (0, 0) | (6.009315214366e+11, -9.20742686915e+10) | zb / (zz^2 yd^2) * gd / is, to 2.6e-11 |

with yd = gd + j w cd of the diode as `@d1[gd]` and `@d1[cd]` have
them behind an operating point, zb = rb / (1 + j w rb cb) and zz = rs
+ 1 / yd + zb. The 1 + 1e-6 is the step of the analysis: it moves a
resistance by a millionth and divides what that does to the
conductance by the step.

The other decks of the tests, at their first frequency:

| deck | parameter | before | now | reference |
| --- | --- | --- | --- | --- |
| `sens-ac-bias-bjt.cir`, a common-emitter stage, `sens v(out)`, 20 Hz | `rl`, behind a capacitor | (6.774764999207e-14, 4.299978209716e-14) | (-7.89505095924e-05, -3.54635500688e-04) | two ac analyses: (-7.89505871877e-05, -3.54635856250e-04) |
| `sens-ac-bias-mos.cir`, a level 1 MOSFET fed through an inductor, `sens v(out)`, 10 kHz | `rl`, behind a capacitor | (-1.85656191619e-09, -2.74727979020e-09) | (8.260012722582e-05, -5.75881569596e-05) | two ac analyses, to 9.0e-9 |
| the same | `m1_w` | (-1.08286959609e-01, 3.315924320578e-02) | (-1.05398839391e+03, -3.27357175263e+03) | two ac analyses, to 5.7e-10 |
| the same | `m1:kp` | (0, 0) | (-2.10767109441e+03, -6.54708411257e+03) | two ac analyses, to 4.2e-10 |
| `tests/osdi/sens-ac-bias.cir`, the Verilog-A module `ap_eval` with r = 1k, `sens v(b)`, 1e3 rad/s | `rs` | (-4.95999504028e-05, 2.719997280153e-05) | (-6.94889609593e-05, 3.384626633305e-05) | -zb / zz^2 over 1 + 1e-6, to 5.5e-11 |
| the same | `nq_r`, the r of the module | (0, 0) | (-3.35635871720e-05, 1.634795073686e-05) | -zb / zz^2 / (1 + 2 V(a, n)) over 1 + 1e-6, to 1.4e-10 |
| the same | `nq_m`, its multiplier | (1.711999999841e-01, -1.58399999985e-01) | (1.030526511670e-01, -5.01942672559e-02) | zb (1 / g + 1k) / zz^2, to 8.1e-11 |

The value that the unchanged program has for `rs` on the Verilog-A
deck is -zb / zz^2 with 1 mS for the module, which is what it has with
no voltage across its conductance of (1 + 2 V(a, n)) / r; at the
operating point it has 0.535 V there and 2.07 mS. Upstream 45.2 has
the numbers of the "before" column on the three decks of built-in
devices: the diode deck and the MOSFET deck to every digit printed,
the bipolar deck to eight digits. The Verilog-A deck was not run on
it.

The DC form of the analysis is right and is not changed: `sens v(b)`
of the diode deck has -5.78815928223068e-04 for rs, and two operating
points 0.01 Ohm apart give -5.78843e-04.

## Impact

- Every `sens ... ac` and `.sens ... ac` of a circuit with a diode, a
  transistor or a Verilog-A module that is biased: all the numbers of
  the plot are those of another circuit, also the ones for resistors
  and capacitors. In an amplifier the transistor is off in that
  circuit, and the sensitivities of the output are smaller by ten
  orders of magnitude. There was no message.
- A parameter of a device whose effect is in the evaluation of the
  device had 0: the saturation current of a diode, `kp` or `vto` of a
  MOSFET, the r of a Verilog-A module that works its conductance out
  in the evaluation. The multiplier of such a module had a wrong
  number.
- A circuit of resistors, capacitors, inductors, sources and
  Verilog-A modules whose entries the setup code writes was right, and
  prints what it printed, to the last bit.
- A numerical device of CIDER was the one of the operating point
  before: it keeps the solution of that point inside itself, and no
  vector of the circuit holds it. It is as it was (with Sparse; with
  KLU the analysis of such a circuit is refused).
- A Verilog-A module is told the small-signal analysis in the loads of
  an ac pass, which it was not: see "What a Verilog-A module is told".
- `op`, `dc`, `ac`, `noise`, `tran`, `pz` and the DC form of `sens`
  are not touched.

## Root Cause

In `sens_sens()` of `src/spicelib/analysis/cktsens.c`, in three
places. Each was proven with a build that printed the vectors at those
places when an environment variable was set; the lines were taken out
again, and the program built from the restored file had the checksum
of the one before (`862d1f47...`).

1. *The devices are loaded from vectors that are 0.* For each
   frequency the analysis calls `CKTunsetup()`, `CKTsetup()`,
   `CKTtemp()`, `CKTload()` and `NIacIter()`. `CKTunsetup()` frees the
   solution vectors and the state vectors (`NIdestroy()`), and
   `CKTsetup()` allocates new ones, cleared (`NIreinit()`). The
   operating point that `CKTop()` had left in `CKTrhsOld` and in
   `CKTstate0` is gone, and `CKTload()` evaluates every device from 0.
   On the diode deck, behind `CKTop()`: `CKTrhsOld` = 3.0, 1.8296,
   1.1704, `CKTstate0[2]` = 6.592246475e-01 (the voltage of the diode)
   and `CKTstate0[4]` = 4.531529916e-02 (its conductance). Behind
   `CKTsetup()`, at the first frequency and at the second: other
   pointers, and every entry 0. Behind `CKTload()`: `CKTstate0[4]` =
   1.386624090e-12, which is is / vt + gmin. This is the cause at
   every frequency, the first as the later ones. What was thought
   likely before the runs, that a later frequency reads the ac
   solution of the one before as its bias, is not so: that solution
   is in `CKTrhsOld` ahead of `CKTunsetup()` and is freed there.
2. *The load is not the one of the small-signal mode.* `CKTop()`
   leaves `CKTmode` at `MODEDCOP | MODEINITFLOAT` (0x110), and the
   lines that would set `MODEINITSMSIG` stand between `#ifdef notdef`
   and `#endif`. A diode or a bipolar transistor works out the
   capacitance of its junctions in a load of the small-signal mode
   alone, which is the load that `ACan()` makes behind its operating
   point. With the operating point put back and the mode left as it
   was, a diode with `cjo=100p tt=10n` at 1 MHz gave (-2.44572838419e-04,
   0) for the resistor ahead of it, with no imaginary part; in the
   small-signal mode it gives (-2.44611009490e-04, -4.53541907468e-07).
3. *A device is not evaluated with the moved value.* For each
   parameter the analysis loads the one device twice, with the value
   of the deck and with the moved one, and takes the difference. In
   the ac form the load is `DEVacLoad`, which fills the matrix from
   what the last evaluation of the device left: in its states (a
   diode, a bipolar transistor), in the instance (a MOSFET), in the
   entries of a Verilog-A module. Nothing evaluated the device between
   the two loads. A parameter whose effect is in the evaluation had no
   difference: with the first two causes cured, the is of the diode
   and the r of `ap_eval` still had a largest |delta_Y E| of 0. In the
   DC form the load is `DEVload`, which evaluates, and those
   parameters are right there.

For the three things that were measured first: the diode deck is wrong
by 1 and 2 at every frequency; the Verilog-A deck has its `rs` wrong
by 1 (the module evaluates all of it in one call, and has no
capacitance here) and its r at (0, 0) by 3; the DC form reads the
operating point from the vectors of `CKTop()`, which are in place, and
evaluates in its load.

## Acceptance Criteria

1. In `sens ... ac` every device is the one of the operating point, at
   each frequency: on the diode deck rs, rb, cb and the is of the
   diode have the values worked out by hand from `@d1[gd]` and
   `@d1[cd]`, to 1e-8 of them, at three frequencies.
2. The value for a parameter is what its moved value changes in the
   small-signal matrix with the voltages of the operating point held.
   For a parameter that does not move the operating point this is what
   two ac analyses a small step apart show: a resistor and a capacitor
   behind a coupling capacitor, and the w, kp, vto and lambda of a
   MOSFET whose terminals are held by sources and an inductor, to 1e-7
   and 1e-6 of the difference of two ac analyses.
3. A Verilog-A module is the one of the operating point, and a
   parameter whose effect is in its evaluation has its value: rs, the
   r and the multiplier of `ap_eval` with r = 1k, to 1e-8 of the
   values by hand.
4. With KLU and with Sparse; on one thread and on three, with the same
   numbers.
5. Nothing else changes. The DC form of `sens` prints what it printed,
   to the last digit, and so do `op` and `ac`, also behind a
   `sens ... ac`. A second `sens ... ac` has the numbers of the first,
   and so has one behind `reset`; behind `alter` the numbers are those
   of the altered circuit. A device is left as its operating point
   evaluated it: `@d1[gd]` behind the analysis is the one before it.
6. A circuit of linear elements prints the same numbers as before.
7. The tests that were there pass, with what they print unchanged.
8. A numerical device of CIDER is the one of the operating point at
   every frequency, as it was: the resistor ahead of a numerical diode
   and the area of the diode have the values by hand from the
   admittance that the diode has in an ac analysis, to 1e-8 of them,
   at three frequencies.

## Resolution

Built in `sens_sens()` and in two small functions beside it,
`sens_eval()` and `sens_evaluates()`; about 190 lines with their
comments.

**What is built.**

- Ahead of the loop over the frequencies of an ac analysis, the
  solution of the operating point (`CKTrhsOld`) and the states that
  the devices keep of it (`CKTstate0`) are copied. Behind
  `CKTsetup()` and `CKTtemp()` of each frequency they are put back
  into the new vectors, and `CKTload()` runs with `CKTmode` at
  `MODEDCOP | MODEINITSMSIG` (and `MODEUIC` as it was), which is what
  `ACan()` does behind its operating point. The mode is put back
  behind that load, so that everything behind it finds what it found.
  The states are copied to the smaller of the two counts; the count
  was the same in every run.
- For each parameter of an ac pass, between the two loads: the one
  device, with the moved value, is evaluated at the operating point
  (`sens_eval()`). A built-in device gets the load of an iteration
  (`MODEINITFLOAT`) and then the load of the small-signal mode, as the
  operating point analysis and the `CKTload()` above have evaluated it
  between them: a diode or a bipolar transistor keeps its conductances
  from the first and its capacitances from the second. The voltages
  are those that the device keeps from the operating point, so no
  junction is limited. A Verilog-A module works all of it out in the
  load of the small-signal mode, where it loads nothing, and gets that
  one alone. `CKTrhsOld` is the copy of the operating point for that
  call and `CKTrhs` a vector of its own, since the two hold the ac
  solution and the right-hand side of the parameter at that place.
- Behind the result of the parameter the device is evaluated once
  more, with the value of the deck: the next parameter of the same
  device, and whoever asks the device behind the analysis, finds it as
  it was.
- A numerical device of CIDER (`NUMD`, `NBJT`, `NUMD2`, `NBJT2`,
  `NUMOS`) is not evaluated, and the matrix of its parameter is not
  scaled (`sens_evaluates()`): see "A numerical device of CIDER".
- Nothing is evaluated in the DC form, nor at a frequency of 0 in an
  ac sweep, where the analysis solves no small-signal circuit and
  works with the solution of the operating point, as before: that row
  is as it was, see "Found on the way".

**The matrix while the device is evaluated.** The load of an
iteration writes into the matrix, and the matrix of the parameter
holds the first of the two loads at that place, which has to stay as
it is to the last bit: the two loads differ by a millionth. The matrix
is multiplied by 2^700 ahead of the evaluation and by 2^-700 behind
it, with `SMPconstMult()`, which the analysis already uses to negate
it. A power of two changes no digit of a number, and what the
evaluation adds to a number that large is less than half its last
digit. An entry that was 0 holds what was added, over 2^700; two more
multiplications, by 2^-600 and by 2^600, make it 0 again and leave the
other entries as they were. That holds for entries between 1e-127 and
1e97 and for less than 5e67 added. The other way, a copy of the values
of the matrix, needs a function in `src/maths/sparse` and in
`src/maths/KLU`, which was not to be touched. That the first load
stays as it is, is shown by the linear decks below, which print the
same bits.

**What is not in the result.** The value for a parameter is the
derivative in the small-signal circuit with the voltages of the
operating point held, as the analysis of SPICE3 has it. A parameter
that carries direct current also moves the operating point, and the
small-signal values of the non-linear devices with it. That part is
not in the result, and it was not built. Measured on the decks of the
tests, against the difference of two ac analyses 1e-4 of the parameter
above and below (the value of the analysis less that difference, over
the difference):

| deck | parameter | off, at the three frequencies |
| --- | --- | --- |
| diode | `rs` | 1.07 per cent |
| diode | `rb` | 1.5, 6.0 and 10.7 per cent |
| diode | `d1:is` | 91 times: the analysis has 92 times the difference |
| bipolar stage | `rl`, `rsig`, behind capacitors | 1.0e-6, the step of the analysis |
| bipolar stage | `rc` | 0.86, 0.82 and 0.79 per cent |
| bipolar stage | `re`, bypassed by 100 uF | 1.39, 1.01, 1.00: two ac analyses have 2.4, 99 and 330 times the size |
| bipolar stage | `r1`, `r2`, the divider of the base | 1.00, 1.01, 1.01 and 0.93, 0.97, 0.97 |
| bipolar stage | `q1:bf` | 22.8, 2.0 and 1.1 |
| Verilog-A | `rs` | 5.05 per cent |
| Verilog-A | `rb` | 3.1, 12.1 and 21.5 per cent |
| Verilog-A | `nq_r` | 49 per cent: the analysis has 1.49 times the difference |

So the value for a load, a coupling capacitor or a source resistor of
an amplifier is what two ac analyses give, and the value for a
resistor that sets the bias is not: the emitter resistor of the stage
is hardly in the small-signal circuit, where a capacitor is across
it, and sets the current of the transistor. The saturation current of
the diode is the plainest case: at the voltage of the operating point
a higher is has a higher gd, and with the operating point free the
current, and so gd, stays nearly where it was. For such a parameter
two ac analyses are the way.

**The Verilog-A limit of issue 0118.** `sens ... ac` of `ap_eval` with
r = 0, where the two nets of its conductance are one node, had (0, 0)
for r. It has the values now that issue `0118` gives as right, on the
deck `tests/osdi/sens-apart-eval.cir`, with KLU and with Sparse:
(-1.0059171597633136e-04, 4.14201183431952693e-05) at 1e3 rad/s and
(-4.8361738631404619e-06, 2.40911998373993345e-05) at 1e4. Nothing
more was needed for it: `OSDIsensLoad()` reads what the module has
between the two nets with the moved value, and the module has that
from the evaluation which the analysis now makes ahead of the call.
The multiplier of that instance, `nq_m` and `nq__mfactor`, had
(2.30769230747844278e-01, -1.5384615383189618e-01) at 1e3 rad/s and
has (1.00591715967009027e-01, -4.1420118339356660e-02), which is
zb 1k / (zb + 2k)^2 to 9.3e-11 and what two ac analyses with m 1e-4
above and below give, (1.005917163116e-01, -4.14201185921e-02), on
both programs. No test held the old number. Which line made it was not
traced: the value for the multiplier of `ap_rev` in the same deck,
whose entries the setup code writes, was right before and is the same.

**A numerical device of CIDER.** Such a device was the one of the
operating point before the change, and it is not evaluated with the
moved value. Its load does not work the device out from the voltages
that it is given. It solves the equations of the device anew, to a
tolerance, from the solution that the device keeps inside itself
(`ONEbiasSolve()` in `NUMDload()`), in the matrix that the device has
for it, and the ac load of the device works in that same matrix. The
first form of this change evaluated a numerical device as any other,
and the review found what that did. The deck
`tests/regression/pipe/rawfile-ac-device-cider.cir`, a numerical diode
d1 in one dimension with area = 100 behind rs = 10 Ohm at 0.7 V,
`option sparse`, `sens v(a) ac dec 1 1meg 100meg`, the value for rs:

| | 1 MHz | 10 MHz | 100 MHz |
| --- | --- | --- | --- |
| before the change | (-2.056122921e-04, -1.118932916e-05) | (-2.065897779e-04, -1.118839804e-04) | (-3.034537614e-04, -1.109613113e-03) |
| with the diode evaluated | (-2.056122921e-04, -1.118932916e-05) | (-1.887649368e-04, -5.399908876e-04) | (-5.136040926e-03, -1.218903766e-02) |
| now | (-2.056122921e-04, -1.118932916e-05) | (-2.065897779e-04, -1.118839804e-04) | (-3.034537614e-04, -1.109613113e-03) |
| two ac analyses, rs 1e-5 of it above and below | (-2.051896436e-04, -1.117511872e-05) | (-2.061657878e-04, -1.117418889e-04) | (-3.028963680e-04, -1.108205036e-03) |

The value before and now is -y / (1 + rs y)^2 over 1 + 1e-6, with y
the admittance `@d1[y11]` that the diode has in an ac analysis, to
5.6e-12 of it; it is 0.21, 0.19 and 0.13 per cent off the difference
of two ac analyses, which is what rs does to the operating point. With
the diode evaluated the value was 1.8 and 10.5 times its size off at
the second and the third frequency, and the temperature of the diode,
`d1_temp`, had (-2.237547396e+01, -2.024539941e+01) at the first. The
numbers now are those of the unchanged program to 12 digits for rs
and to 9 for the area of the diode (the load of each frequency is the
one of the small-signal mode now, in which the device sets the voltage
at its contact anew from the state of the operating point and solves
from there). The DC form, `op` and `ac` of that deck print the same
digits, 16 of them.

Why one evaluation leaves the device another one, read and not
traced: the direct method of the small-signal code loads the Jacobian
of the device into its matrix while that is a real one, makes it a
complex one and adds the terms of the frequency to the imaginary parts
(`NUMDadmittance()` in `src/ciderlib/oned/oneadmit.c`), and
`spClear()` clears the imaginary parts of a real matrix only where
the clear before it was of a complex one. A solve of the device that
has one ac load behind it, and not two in a row, leaves the imaginary
parts of the factors of that load where the next ac load adds to
them. Without an evaluation the two ac loads of a parameter of the
device follow each other, and the solve of the next frequency finds
the matrix cleared; an evaluation between the two is such a solve.
What fits it, measured: with the diode evaluated for its area alone,
rs had (-2.071761457e-04, -1.422872842e-04) at 10 MHz, which is to
the ten digits printed the value that the unchanged program has there
when it is asked for rs alone, where the device has one ac load
between two solves as well (see "Found on the way").

`sens_evaluates()` asks for the five types by their names, the list
that the refusal of such a circuit with KLU uses. With that line
switched off in a build for the check, the test of it fails with the
number of the first form, "off by 10.5076 of it".

**What a Verilog-A module is told.** In an ac pass the devices are
loaded in the mode `MODEDCOP | MODEINITSMSIG`: once at each frequency
by `CKTload()`, and by the two evaluations of each parameter. A module
that waits for `@(initial_step)` with a list of analyses (compiled
with `-s`) is told, in a `sens` job, the analyses of the flags of
that mode (issue `0087`, "Still open"), and the flag of the
small-signal load is "ac". So in those loads analysis("ac") is 1 and
a statement under `@(initial_step("ac"))` runs. Before the change it
ran in no load of `sens ... ac`. Measured on
`tests/osdi/initstep-list.cir` with `isteplist_hs.osdi`, whose output
c1 is 2 V(in) where that statement ran and V(in) where it did not, at
1, 2 and 3 kHz, with KLU and with Sparse:

| | `ac`, v of the output | `sens ... ac`, the value for `vin_acmag`, before | now |
| --- | --- | --- | --- |
| a1, `@(initial_step)` | 2 | 2 | 2 |
| c1, `("ac")` | 2 | 1 | 2 |
| d1, `("dc")` | 1 | 2 | 2 |
| t1, `("tran")`, and s1, `("noise")` | 1 | 1 | 1 |

The outputs of the twin with hidden state, a2, c2 and d2, have the
numbers of a1, c1 and d1. So for c1 the small-signal circuit of the
analysis is now the one of the ac analysis. For d1 it is not, before
and now: the load is told "dc" as well, which an ac analysis does not
tell such a module; that is the open point of `0087` and is not
changed. And a module prints more: `sens v(a1) ac lin 2 1k 2k` on that
deck printed 12 lines "any t=0 ...", 12 "dc t=0 ..." and none for
"ac", and prints 28, 28 and 20 "ac t=0 in=0.1". Two evaluations for
each parameter of the module at each frequency are new, one with the
moved value and one with the value of the deck. Part D of
`tests/osdi/sens-ac-bias.cmd` holds the 2 for c1 and c2.

**What does not change, as shown.**

- The DC form of `sens`, `op` and `ac` on the four decks of the new
  tests, 17 digits, both solvers, on the unchanged program and on this
  one: the same 1816 lines.
- 23 decks of linear Verilog-A modules, those of `sens-collapse.cmd`,
  `sens-apart.cmd`, `sens-terminal.cmd` and `sens-lean.cmd`, each with
  KLU and with Sparse, `sens v(b)`, `sens v(b) ac` and `sens v(a) ac`
  at two frequencies, 17 digits, every vector printed: 14944 rows of
  ac values, the same on both programs but for 24 rows of one deck,
  `sens-apart-eval.cir`, whose module is `ap_eval`: its r and its
  multiplier, see above.
- Each test of `tests/regression/pipe`, `tests/osdi`,
  `tests/regression/sens` and `tests/regression/model` that runs a
  `sens ... ac` was run with both programs and what it prints was
  compared: 34 tests, the same lines but for the run log (the path of
  the program, times) and the lines of the progress display,
  "Reference value : 1.00000e+03", which come when a time has passed
  (one stood at another place in `klu-complex-cards.cmd` in the first
  of two such comparisons). `optran-smallsignal-itself.cmd` ends with
  exit status 1 on both programs when it is run by hand outside the
  build directory, where it looks for `analog.cm`, and prints the same
  there. No expectation was changed, and no `.out` file.
- The decks of the new tests but the one with BSIM4, under a memory
  checker, both solvers, on both programs: the same five places where
  memory is lost, 514 bytes in 55 blocks, and no read or write out of
  place.

**What it costs.** In an ac pass, for each parameter: two evaluations
of the one device (four loads for a built-in device) and four passes
over the matrix of the parameter. A ladder of 100 sections, a
resistor, a diode with a resistor and a capacitor in each, 14108
parameters at three frequencies, on one thread: 0.51 s before and
0.80 s now with KLU, 0.33 s and 0.63 s with Sparse. The DC form of the
same deck takes what it took, 0.16 s and 0.09 s.

**Tests.** Written before the change, and each of the first three
seen to fail on the unchanged program for the reason it names:

- `tests/regression/pipe/sens-ac-bias-diode.cmd`: the diode deck. The
  four values by hand to 1e-8, at three frequencies; cb against two ac
  analyses to 1e-7; `@d1[gd]` behind the analysis of all parameters
  and behind one that is asked for the is of d1 alone; the DC
  sensitivities to 1e-9 of what the unchanged program has; an `op`, an
  `ac` and a second `sens ... ac` behind the first, to 1e-12; behind
  `alter rs = 2k` the value by hand with the gd and cd of that
  operating point; behind `reset` the first numbers. Fails with "A,
  klu: expected a sensitivity of v(b) to rs of -zb / zz^2 over
  1 + 1e-6 ... (off by 1 of it)".
- `tests/regression/pipe/sens-ac-bias-amp.cmd`: a common-emitter stage
  whose transistor has three nodes of its own (rl, cout and cin
  against two ac analyses, to 1e-7); a level 1 MOSFET fed through an
  inductor (rl, w and kp to 1e-7, vto and lambda to 1e-6); two BSIM4
  transistors fed the same way, on one thread and on three (the w of
  the first to 3e-6, and the same numbers on three threads to 1e-12).
  Fails with "A, klu: expected a sensitivity of v(out) to rl that is
  the difference of two ac analyses over 1 + 1e-6 ... (off by 1 of
  it)".
- `tests/osdi/sens-ac-bias.cmd`: `ap_eval` with r = 1k (rs, the r and
  the multiplier of the module and cb by hand to 1e-8; cb against two
  ac analyses), with r = 0 (the r and the multiplier to 1e-9), and on
  three threads. Fails with "A, klu: expected a sensitivity of v(b) to
  rs of -zb / zz^2 over 1 + 1e-6 ... (off by 0.313889 of it)". Its
  part D, added with the review: the modules of `initstep-list.cir`
  are told the small-signal analysis, the value for the amplitude of
  the source is 2 for v(c1) and v(c2), as the ac analysis has them.
  The lines of that part alone fail on the unchanged program with "D,
  klu: expected a sensitivity of v(c1) to the amplitude of vin of 2
  ... (off by 1)".
- `tests/regression/pipe/sens-ac-bias-cider.cmd`, in a build with
  CIDER, added with the review: the numerical diode behind 10 Ohm,
  with Sparse. rs and the area of the diode by hand from `@d1[y11]`
  of an ac analysis, to 1e-8 at three frequencies (met to 5.6e-12 and
  6.2e-11); a second analysis with the numbers of the first; rs
  against two ac analyses to 5e-3, which is wide enough for the 0.21
  per cent that rs does to the operating point. It passes on the
  unchanged program, which had the device right, and fails on the
  first form of this change with "A: expected a sensitivity of v(a)
  to rs of -y / (1 + rs y)^2 over 1 + 1e-6 ... (off by 10.5076 of
  it)".

Each but the last runs with KLU and with Sparse. What limits the numbers: a value
by hand is met to 1e-10, the rounding of a difference of two loads a
millionth apart; the difference of two ac analyses is good to the
square of its step, 1e-8; where the matrix is not linear in the
parameter, vto and lambda of the MOSFET and the w of BSIM4, the step
of the analysis to one side shows, 3.4e-8 and 5.5e-7 measured. The DC
values are held to 1e-9 and not to the last digit, since KLU and
Sparse differ from the 14th digit on there; the last digit is shown by
the comparison of the two programs above.

From 2026-12-27 three of these DC checks hold 1e-7 and not 1e-9: part D
of `sens-ac-bias-diode.cmd`, part B of `sens-ac-bias-amp.cmd` and part A
of `tests/osdi/sens-ac-bias.cmd`. The held numbers are those of one
machine. On a second one, with the build of `af315a946`, the three sums
were 9.4e-10, 8.4e-9 and 1.1e-9 (the last with KLU; 2.5e-14 with
Sparse), and the last two tests failed with nothing wrong in the
analysis: in the MOSFET deck the values for w, kp and lambda are
-1.4375, -2.875 and -7.5e-4, and both machines are within 3.5e-9 of
them, on opposite sides. The analysis divides what a step of 1e-6 of a
value does to the output by that step, which makes the rounding of the
output a million times as large in the result. With a step that is
twice as long the sums are 2.0e-6, 7.0e-7 and 3.0e-6, and each of the
three tests fails on it. Part A of `sens-ac-bias-amp.cmd` stays at
1e-9; it was 3.2e-13 on the second machine.

Run, on the program as it is behind the review: `make -k check` in
`tests/regression/sens` (4 pass), `tests/regression/model` (14 pass),
`tests/lint` (2 pass), `tests/regression/pipe` (104 pass and
`resource-keyword-case.cmd` fails, as before the change) and
`tests/osdi` (137 pass). The whole suite was not run.

**Found on the way, not changed.**

- *An XSPICE code model that is not linear, in a first
  `sens ... ac`.* The analysis never tells
  the code models which analysis runs (`g_mif_info.circuit.anal_type`,
  which `ACan()` sets to `MIF_AC` ahead of its sweep). A code model is
  loaded as in a DC analysis in the ac pass, unless an `ac` analysis
  ran in the same circuit before. A multiplier (`mult` of the analog
  library) with 2 V and 3 V at its inputs, 1 kOhm, 1 uF and 1 kOhm
  behind it: `sens v(out) rl rs co ac lin 3 100 1000` right behind
  `source` had (-5.73255172299e-05, -1.99243657088e-05) for rl at
  100 Hz before this change and has (-8.15296245047e-04,
  -2.83368756747e-04) now, where two ac analyses give
  (8.152970601571e-04, 2.833690414139e-04): the size is right now and
  the sign is not, since the load of a DC analysis also puts the
  constant part of the linearised model into the right-hand side.
  Behind an `ac` analysis both programs have (8.152962450474e-04,
  2.833687567468e-04), which is right. A code model that is linear is
  right in a first analysis as well, now: a `gain` with a current
  output (gain = 1m) that feeds a diode, with 500 Ohm and 100 nF behind
  the diode and 5 kOhm beside it, `sens v(y) ac lin 2 1k 10k` right
  behind `source`, at 1 kHz. The 500 Ohm have (6.4716525246e-04,
  -4.026208289e-04) where two ac analyses give (6.4695269596e-04,
  -4.025663047e-04), and the gain of the model has (4.1908647755e+02,
  -1.197239012e+02) where they give (4.2034314252e+02,
  -1.200476467e+02): 0.03 and 0.3 per cent off, which is what the two
  do to the operating point. The unchanged program has 5.2e-12 and
  3.2e-06 for them, with the diode that has no voltage. And without the three words
  that cut the analysis down to the resistors and the capacitor, both
  programs end with "Internal Error: node allocation in DEVsetup()
  during sensitivity analysis" and exit status 1: the code model makes
  a branch in its setup. No test holds any of it. It is a defect of
  its own, older than this change, with a cause of its own.

  *Cured on 2026-12-17*, on top of `dd5e1c9cf`: issue `0125`
  (`doc/codex/issues/0125-sens-never-tells-the-code-models-of-xspice-which-analysis-runs.md`),
  which has the numbers of every order of the analyses. What this
  bullet says is as it was measured then; three things in it read
  otherwise now.
  - The multiplier has (8.1529624504745e-04, 2.8336875674682e-04) for
    rl in a first `sens ... ac` too, the digits that it had behind an
    `ac` analysis. The wrong sign was that of this one deck: the
    constant part of the linearised multiplier, -6 V, stood beside the
    3 V of the ac source. With 5 V at the first input the value was -4
    times the right one, and a linear `gain` with an offset at its
    output was wrong as well. And behind an `ac` analysis the DC form
    of the analysis was wrong, by a factor of 2 on that deck.
  - On the `gain` deck the 500 Ohm have (6.47165251000e-04,
    -4.0262083158e-04) in a first analysis, as then, and the same
    digits behind an `ac` analysis, where they had (6.47165522953e-04,
    -4.0262097982e-04). The gain of the model is no longer in the
    plot: the parameters of code models are left out of the analysis,
    which says so in a warning. Its value was got by a second setup of
    the code model that wrote the input of the model over a state of
    another device.
  - Without the words that name parameters the analysis runs to its
    end, with that warning, in the DC and in the ac form.

  Three tests hold it: `sens-xspice-order.cmd`,
  `sens-xspice-params.cmd` and `sens-xspice-event.cmd` in
  `tests/regression/pipe`.
- *A parameter of a model whose effect is in the setup of the device
  has 0.* For each parameter the analysis calls `DEVsetup` once, ahead
  of the first of its two loads; behind the moved value it calls
  `DEVtemperature` and the load, and now the evaluation. What a device
  works out of a parameter in its setup stays as it was. The diode
  does that with the `cjo` of its model (`here->DIOjunctionCap =
  model->DIOjunctionCap * here->DIOarea * here->DIOm` in `DIOsetup()`)
  and with its `rs` (`model->DIOconductance = 1 / model->DIOresist`),
  HICUM with what it scales by the area in `HICUMsetup()`, `cbepar`
  among it. On the diode deck of the test, `d1:cjo` has (0, 0) at each
  of the three frequencies, where two ac analyses with cjo 1e-4 of it
  above and below give (3.331003528562e+01, 2.174016730527e+02),
  (6.025859013159e+02, 3.315049901254e+02) and (7.109357859358e+02,
  2.019754294369e+02); the unchanged program and upstream 45.2 have
  (0, 0) in each row as well. In the DC form, with `rs=5` on the model
  card of the diode, `sens v(b)` has 0 for `d1:rs` where two operating
  points give -5.423398113e-04, on both programs. A HICUM transistor
  fed through an inductor, with the model of
  `tests/hicum2/npn/parameters/npn_full`: `q1:cbepar` has
  (4.27e+08, 2.59e+07) at 1 MHz, which is rounding over the step,
  where two ac analyses give (-1.24e+08, 4.10e+09). The review
  measured what is right now against two ac analyses, to about 1e-6:
  vj, m and tt of the diode, cje, cjc and tf of the bipolar model,
  cgso, cgdo and cbd of the MOSFET levels 1 to 3, cgs and cgd of JFET
  and MESFET, cgdo and w of BSIM3 and BSIM4. A cure would set the one
  device up again behind the moved value; that was not tried. Older
  than this change and in the DC form as well: a defect of its own.
- *The temperature of a numerical device of CIDER.* On the deck of the
  numerical diode, `d1_temp` has (-1.735605390e-06, -4.304180808e-07)
  at 1 MHz, and had (-1.735781488e-06, -4.304179412e-07) before the
  change, where two ac analyses with the temperature of the diode
  0.05 K above and below give (-1.296434282e-04, -4.865795032e-06).
  The device is not solved with the moved temperature: the two ac
  loads are of the solution of the operating point. The area of the
  diode, which its ac load takes in, has (-2.056124977e-05,
  -1.118934035e-06), the value by hand, -rs y / area / (1 + rs y)^2,
  to 6.2e-11 of it, and 0.21 per cent off the difference of two ac
  analyses, (-2.051896584e-05, -1.117511873e-06), as rs is. Before
  and now, and upstream 45.2 has the numbers of the unchanged program
  for both.
- *An analysis that is asked for no parameter of a numerical device.*
  `sens v(a) rs ac dec 1 1meg 100meg` on that deck: rs is right at
  1 MHz and has (-2.071761457e-04, -1.422872842e-04) and
  (-1.644084319e-04, -1.375521036e-03) at 10 and 100 MHz, where the
  analysis of all parameters has (-2.065897779e-04, -1.118839804e-04)
  and (-3.034537614e-04, -1.109613113e-03), which are right. Both
  programs, the same 12 digits, and upstream 45.2, the ten digits
  printed. It is no matter of the frequency:
  `sens v(a) rs ac lin 4 1meg 1meg` on the unchanged program has
  (-2.056122921e-04, -1.118932916e-05), (-2.056761545e-04,
  -4.160048575e-05), (-2.659066494e-04, -9.581858438e-05) and
  (-1.808160414e-04, -5.321344110e-04) in its four rows at 1 MHz, and
  the analysis of all parameters has the first in each. Asked with a
  parameter of the diode, its area or its temperature, the analysis is
  right in every row. Read, not traced: what "A numerical device of
  CIDER" says of the matrix of the device. Asked for rs alone, the
  device has one ac load at each frequency, and the solve of the next
  frequency behind it. Two plain `ac` analyses of one point each,
  one behind the other, are right, on the unchanged program and on
  upstream 45.2; by reading, each begins with a new solve of the
  device from its equilibrium, which makes its matrix anew. A cure
  belongs to `src/ciderlib`, or to the order in which the analysis
  calls the device, and was not tried.
- *The row at 0 Hz of an ac sweep.* `sens v(b) ac lin 3 0
  318.3098861837907` on the diode deck: at 0 the analysis takes the
  operating point, with its 3 V, for the solution, and makes the loads
  of the ac form. rs has -5.78815928223e-04 in that row, which is the
  DC sensitivity, in a plot whose other rows are for the 1 V of the ac
  source, and the is of the diode has 0. Both programs, the same
  numbers. The rows at 159 Hz and 318 Hz of that sweep are right now,
  the first with the numbers of the table above.
- `ac lin 2 f1 f2` has one row, at f1; `sens ... ac lin 2 f1 f2` has
  two. The tests use `lin 3`, which has three in both.
- Without words that name parameters, `sens` of a BSIM4 transistor
  moves each parameter by a millionth and prints 204 lines "Fatal
  error: BSIM4 ... Effective channel length <= 0" and the like for the
  two transistors of the test deck, before and now. The test names
  three parameters.

**Not measured.** The shared library; a batch run with a `.sens` card
on the new decks (the four decks of `tests/regression/sens` are batch
runs and pass); the numerical devices of CIDER other than the diode in
one dimension (`NBJT`, `NUMD2`, `NBJT2`, `NUMOS`): they are left out
of the evaluation by the names of their types, which were read in the
source, and no deck of them was run; a circuit in which the count of
the states differs between the operating point and a later setup.

**The review of this step.** A review of the same day, of the first
form of the change, found six things. Each was reproduced first.

1. *With a numerical device of CIDER the analysis was wrong behind its
   first frequency* (the build has CIDER, where this file said that it
   has not). Cured: such a device is not evaluated, see "A numerical
   device of CIDER"; `sens-ac-bias-cider.cmd` was written first and
   failed on the first form.
2. *A parameter whose effect is in the setup of the device still has
   0.* Not this issue: recorded under "Found on the way" and in NEWS.
3. *A Verilog-A module is told the small-signal analysis, and nothing
   said so.* Said, see "What a Verilog-A module is told", in NEWS and
   in issue `0087`; part D of `tests/osdi/sens-ac-bias.cmd` holds it.
4. *Three older texts still said that the analysis takes a diode at
   0 V.* Brought up to date: issue `0102`, and the comments of
   `tests/regression/pipe/sens-klu.cmd` and `sens-klu-diode.cir`.
5. *Check C of the diode test passed with the evaluation behind each
   parameter switched off.* The check now also reads the conductance
   behind an analysis for the is of d1 alone. With that evaluation
   switched off in a build for the check, the test fails with "C, klu:
   behind sens ... ac for the is of d1 alone the diode has not the
   conductance of the operating point (off by 1E-06 of it)".
6. *The sentence of NEWS on XSPICE said more than is so.* Reworded
   there and under "Found on the way": a code model that is linear is
   right now, and one that is not has the wrong sign in a first
   analysis, where it had the wrong size.

What "What does not change, as shown" and "What it costs" report was
measured on the first form. The program as it is now differs from it
in one thing, that a numerical device is not evaluated, and on it the
tests named above and the five directories of "Run" were run again.
The build for the two checks had its switches read from an environment
variable; the file was put back, and the program built from it has
the checksum of the one before the switches.
