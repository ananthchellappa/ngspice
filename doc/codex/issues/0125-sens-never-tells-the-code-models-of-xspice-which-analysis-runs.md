# Issue: `sens` Never Tells the Code Models of XSPICE Which Analysis Runs

## Status

Resolved on 2026-12-17 on branch `ver_55`, on top of commit
`dd5e1c9cf`, in `src/spicelib/analysis/cktsens.c` alone. Three defects
of the sensitivity analysis on a circuit with XSPICE code models, each
measured that day on the build of `dd5e1c9cf` and each in upstream
ngspice 45.2 (`/usr/bin/ngspice`) as well: they are upstream's and old.
(One symptom of the first is not that of 45.2: behind a `tran`, with a
transfer function in s, the analysis found no operating point on this
branch, where 45.2 finds one, with the model integrated in it. See
"Behind a tran, with a model that integrates".) Nothing was sent
upstream.

| | defect | state |
| --- | --- | --- |
| 1 | The analysis does not say which analysis runs. A code model is loaded as the analysis before has left it: as a DC analysis in the frequency pass of a first `sens ... ac`, as an ac analysis at the operating point behind an `ac` or a `noise`, as a transient analysis at the operating point behind a `tran` | fixed |
| 2 | With event-driven instances the event-driven part is not solved: an analog node behind a bridge has the voltage of a 0, and `eprint` behind the analysis ends in a segmentation fault | fixed |
| 3 | Without words that name parameters the analysis sets a code model up a second time: an internal error and status 1, or a segmentation fault, or the inputs of the model written over what another device keeps | the parameters of code models are left out, with one warning |

The first was recorded in issue `0123`, "Found on the way", as "a first
`sens ... ac` of a circuit with an XSPICE code model that is not linear
has the wrong sign". It is not a matter of the sign, nor of a model
that is not linear, nor of the ac form alone: see the tables below.

Not in the result, as shown under "Not Changed": the sensitivity to a
parameter of a code model, which the analysis no longer gives for any
code model. **That takes away values that were right**: for a model
without a branch equation and without states of its own the analysis
gave a number that two operating points confirm, at the cost named
there. Whether that class is to be kept in the analysis is a decision
that this change does not take. And `tf`, which does not tell the code
models either.

## Summary

One routine loads a code model in every analysis (`MIFload()` in
`src/xspice/mif/mifload.c`, which is the `DEVload` and the `DEVacLoad`
of every code model). It reads in `g_mif_info.circuit.anal_type` what
it is to load:

- `MIF_DC`, `MIF_TRAN`: it reads the inputs of the model from the
  solution, calls the model for its outputs and partial derivatives,
  loads the derivatives into the matrix and the constant part of the
  linearised model, the output less each derivative times its input,
  into the right-hand side;
- `MIF_AC`: it does not read the inputs ("the input values should stay
  the same as they were at the last iteration of the operating point
  analysis"), calls the model for its ac gains, loads those into the
  matrix and nothing into the right-hand side.

`CKTinit()` sets the variable to `MIF_DC` for a new circuit. `DCop()`,
`DCtrCurv()`, `DCtran()`, `ACan()`, `NOISEan()`, the stability, the
S-parameter and the periodic steady state analysis set it for their
operating point and again for their sweep. `sens_sens()` did not.

**The deck** (`tests/regression/pipe/sens-xspice-mult.cir`): a
multiplier (`mult` of the analog code-model library) with 2 V and 3 V
at its inputs and an ac source of 1 V at the first, v(m) = 6 V and
3 v(a) in the small-signal circuit; behind it rs = 1 kOhm, co = 1 uF
and rl = 1 kOhm, a high-pass with the output `out`; beside it rd =
1 kOhm and re = 3 kOhm, a divider with the output `d`.

`sens v(out) rl rs co ac lin 3 100 1000`, the value for rl at 100 Hz.
Two ac analyses with rl 0.1 Ohm above and below give
(8.152970601571e-04, 2.833690414139e-04), and the derivative by hand,
3 (rs + zc) / (rs + rl + zc)^2 with zc = 1 / (j w co), is
(8.152970603e-04, 2.833690401e-04). The analysis moves a resistance by
1e-6 of it to one side, so what it has is that over 1 + 1e-6.

| the analysis runs | before | now |
| --- | --- | --- |
| right behind `source` | (-8.152962450474e-04, -2.833687567468e-04) | (8.1529624504745e-04, 2.8336875674682e-04) |
| behind `op` | (-8.152962450474e-04, -2.833687567468e-04) | (8.1529624504745e-04, 2.8336875674682e-04) |
| behind `ac lin 3 100 1000` | (8.1529624504745e-04, 2.8336875674682e-04) | the same |
| behind `tran 1u 10u` | (-8.152962450474e-04, -2.833687567468e-04) | (8.1529624504745e-04, 2.8336875674682e-04) |
| behind `noise v(out) v1 lin 3 100 1000` | (8.1529624504745e-04, 2.8336875674682e-04) | the same |

`sens v(d) rd re`, the DC form. Two operating points with the
resistance 1e-4 of it above and below give -1.125000000703e-03 for rd
and 3.7500000210855e-04 for re.

| the analysis runs | before, rd and re | now |
| --- | --- | --- |
| right behind `source` | -1.124998875063e-03, 3.7499962498037e-04 | the same |
| behind `op` | -1.124998875063e-03, 3.7499962498037e-04 | the same |
| behind `ac lin 3 100 1000` | -2.249997750126e-03, 7.4999924996075e-04 | -1.124998875063e-03, 3.7499962498037e-04 |
| behind `tran 1u 10u` | -1.124998875063e-03, 3.7499962498037e-04 | the same |
| behind `noise v(out) v1 lin 3 100 1000` | -2.249997750126e-03, 7.4999924996075e-04 | -1.124998875063e-03, 3.7499962498037e-04 |

So the DC form is wrong behind an `ac` and behind a `noise`, by a
factor of 2 on this deck, and right behind a `tran` on this deck: a
multiplier loads in a transient analysis what it loads in a DC
analysis. With a transfer function in s neither form ran behind a
`tran`: see "Behind a tran, with a model that integrates" below. With
KLU the numbers of both tables are the
same, before and now. Upstream 45.2 has -2.249997750126e-03 for rd
behind an ac analysis too; in a first `sens ... ac` it has
(-5.732551722990e-05, -1.992436570876e-05) for rl, the defect of issue
`0123` on top of this one.

**It is not the sign.** In the frequency pass of a first `sens ... ac`
the multiplier is loaded as in a DC analysis: 6 - 3 * 2 - 2 * 3 = -6 V,
the constant part of its linearised model, stand in the right-hand
side as a source of the small-signal circuit, beside the 3 V that the
ac source makes. -3 V where 3 V is right: every value of the plot with
the wrong sign, on this deck. Three more decks, the value for rl at
100 Hz in a first analysis:

| deck | before | now, and before behind an `ac` | two ac analyses |
| --- | --- | --- | --- |
| the multiplier with 5 V at its first input | (-3.261184980190e-03, -1.133475026987e-03), -4 times the value | (8.1529624504745e-04, 2.8336875674682e-04) | (8.152970601571e-04, 2.833690414139e-04) |
| a `gain` block, gain = 3 and out_offset = 0.5, in the place of the multiplier: a linear model | (9.5117895255535e-04, 3.3059688287130e-04), 3.5 / 3 times the value | (8.1529624504745e-04, 2.8336875674682e-04) | the same as above |
| an integrator, `int` with gain = 1000 and out_ic = 2 | (5.4353083003163e-04, 1.8891250449788e-04), the 2 V of out_ic as a source | (1.5033179451354e-04, -4.325280916119e-04) | (1.5033194553371e-04, -4.325285240409e-04) |

And the DC form behind an ac analysis, the value for rd: the gain block
with the offset had -1.124998875063e-03, the value without its offset,
where -1.218748781318e-03 is right; the integrator had 0 where
-3.749996250210e-04 is right. Behind an `ac`, the operating point of
the analysis was the solution of a circuit with the ac gains of the
code models and none of their outputs.

**Behind a tran, with a model that integrates**
(`tests/regression/pipe/sens-xspice-sxfer.cir`): a transfer function
in s (`s_xfer`, 1 / (1 + 1e-4 s), int_ic = 2) in the place of the
multiplier, with 2 V at its input and, in every analysis, at its
output. Behind a transient analysis the variable says a transient
analysis, and the operating point of the sensitivity analysis was
solved with that: the model integrated there. The "before" of this
table is the build of `098f048a1`, whose analyses are the code of
`dd5e1c9cf` (the two differ in `src/frontend` and in `inp2dot.c`).

| | before | now | two analyses |
| --- | --- | --- | --- |
| `sens v(d) rd re` behind `tran 1u 20u` | "Error: Transient op failed, timestep too small", "doAnalyses: SENS:  Timestep too small; frequency = 0: trouble with node "m"", "sens simulation(s) aborted", no plot | rd -3.749996250210e-04, re 1.2499987499346e-04, the digits of a first analysis | -3.750000002345e-04 for rd |
| `sens v(out) rl ac lin 3 100 1000` behind `tran 1u 20u`, rl at 100 Hz | the same lines, no plot | (2.7660827069650e-04, 7.7076442026096e-05) | (2.7660854726969e-04, 7.7076519537506e-05) |
| the same as the first analysis | (5.4353083003163e-04, 1.8891250449788e-04), the 2 V of int_ic as a source | (2.7660827069650e-04, 7.7076442026096e-05) | the same |
| `sens v(d) rd re` behind `ac lin 3 100 1000` | rd -2.688585312781e-04, re 8.9619510416322e-05 | -3.749996250210e-04, 1.2499987499346e-04 | -3.750000002345e-04 for rd |

With KLU the second row is the same, before and now. It is this model
that shows it: an integrator (`int`, gain = 1000 and out_ic = 2, with
2 V at its input) had -3.749996250210e-04 for rd in a first analysis
and behind a `tran`, before and now. Upstream 45.2 finds an operating
point behind the `tran` on this deck, and the right one, since the
integrator of the model rests at its 2 V: rd -3.749996250210e-04. With
int_ic = 0, where the output is 0 V at an operating point and the
transient moves it towards 2 V, upstream has -2.879288717270e-07 for
rd behind the `tran` where a first analysis and two operating points
have 0: an operating point with the model integrated, the same cause.
This branch found none on that deck either, and has 0 now.

**With an event-driven part**
(`tests/regression/pipe/sens-xspice-event.cir`): v(b) = 3 V is a 0 for
an `adc_bridge`, a `d_inverter` makes a 1 of it and a `dac_bridge` has
5 V at q. Behind q a divider of two 1 kOhm with the output q3, and,
through an ac source of 1 V, 1 kOhm to a diode with cq = 1 uF beside
it, output q2. The analysis ran, and had every event-driven node at
the 0 that the setup of the analysis gives it, so 0 V at q.

| | before | now | two analyses |
| --- | --- | --- | --- |
| `sens v(q3) rq3 rq4` | 0 and 0 | -1.24999875007e-03, 1.249998750070e-03 | -1.25000000313e-03 for rq3 |
| `sens v(q2) cq ac lin 3 100 1000`, at 100 Hz | (4.058594925721e+05, 1.954682028173e+05), with a diode that carries no current | (1.679389891348e-01, 2.238777263763e+01) | (1.679389917061e-01, 2.238777263552e+01) |
| `eprint nbd bd` behind either | Segmentation fault, status 139 | `DCOP 1s 0s` | an `op` prints the same |

The analog path beside the event-driven part, the multiplier and the
divider, was as on the deck without it: right in a first DC form,
wrong sign in a first ac form.

**Without words that name parameters**, `sens v(d)` or
`sens v(out) ac lin 3 100 1000`, and a `.sens` card of a batch run:

| the circuit has | before | now |
| --- | --- | --- |
| a code model with a voltage output (the multiplier deck) | "Internal Error: node allocation in DEVsetup() during sensitivity analysis, this will cause serious troubles !, please report this issue !", "ERROR: fatal error in ngspice, exit(1)", status 1 | a plot: rd -1.124998875063e-03, re 3.7499962498037e-04, and one warning |
| a code model without such a port that keeps states (an `int` with a current output) | Segmentation fault, status 139 | a plot, and one warning |
| a code model with neither (a `gain` with a current output and a diode behind it, `tests/regression/pipe/sens-xspice-states.cir`) | a plot with a value for the gain, and a right one (see "Not Changed"); behind it `@d1[vd]` is 2.00000000000e+00, the voltage at the input of the code model, where the operating point has 6.68790518781e-01 (measured without the offset of that deck) | a plot without the gain, one warning, and `@d1[vd]` is 6.68790518781e-01 |

The warning: "Warning: sens: no sensitivity is worked out for the
parameters of XSPICE code models; they are left out of the result (the
first of them is a1:out_gain)."

## Impact

A user of a circuit with code models who asks for sensitivities.

- `sens ... ac` as the first analysis of a circuit, or behind an
  operating point or a transient analysis, had every value of the plot
  wrong wherever a code model with a constant part stands in the signal
  path: a multiplier, a limiter, a table, any model with an output
  offset, any model whose ac gain is not its DC derivative (an
  integrator, a transfer function in s). There was no message, and the
  same command behind an `ac` analysis was right.
- `sens`, the DC form, behind an `ac` or a `noise` analysis had the
  values of another operating point, without a message.
- `sens`, in either form, behind a transient analysis of a circuit
  with a transfer function in s (`s_xfer`) did not run: no operating
  point was found, and the analysis ended with "Timestep too small"
  and no plot.
- With an event-driven part, everything that hangs on a bridge from
  the event-driven side was that of a circuit with all digital nodes
  at 0.
- `sens` without words was unusable on nearly every circuit with a
  code model: the analog code models have voltage outputs unless the
  instance line says otherwise, and the program ended.

## Root Cause

`src/spicelib/analysis/cktsens.c`, `sens_sens()`.

1. **`g_mif_info.circuit.anal_type` is never set.** The analysis
   solves its operating point with `CKTop()`, and in an ac pass, for
   each frequency, loads the devices with `CKTload()` in the
   small-signal mode and the ac matrix with `NIacIter()`
   (`CKTacLoad()`). `MIFload()` is called in all three with the value
   that the last analysis of the process has left: `MIF_DC` behind
   `source`, an operating point and a DC sweep, `MIF_TRAN` behind a
   transient, `MIF_AC` behind an ac or a noise analysis. With `MIF_DC`
   or `MIF_TRAN` the load of the ac matrix is a DC load, which puts
   the constant part of the linearised model into the right-hand side
   of the small-signal circuit and the DC derivative in the place of
   the ac gain. With `MIF_AC` the loads of `CKTop()` are ac loads: no
   output of a code model is in the equations of the operating point.
   With `MIF_TRAN` the loads of `CKTop()` are those of a transient
   analysis: `cm_analog_integrate()` (`src/xspice/cm/cm.c`), which
   leaves the integral of a model as it is in every other analysis,
   integrates, with the coefficients of the integration method as the
   transient has left them (by reading). A model that calls it at an
   operating point, `s_xfer`, has an output there that is not the one
   of a DC analysis, or none that the iteration reaches.
2. **`CKTop()` where `EVTop()` is needed.** `DCop()` and `ACan()` call
   `EVTop()` if `ckt->evt->counts.num_insts` is not 0, which takes the
   event-driven and the analog solution in turn, and `EVTop_save()`
   behind it, which puts the node values where `eprint` reads them.
   `CKTdoJob()` runs `EVTsetup()` ahead of every analysis, so a
   sensitivity analysis began with every event-driven node at its
   first value and nothing saved, and left it so.
3. **`DEVsetup` for each parameter.** For each parameter the analysis
   calls the setup of the one device with the matrix of the parameter
   (`fn(delta_Y, sg->model, ckt, &ckt->CKTnumStates)`), and ends the
   program if the list of nodes has grown ("node allocation in
   DEVsetup()"). `MIFsetup()` cannot be called twice for an instance:
   - it calls `CKTmkCur()` for each voltage output, each current input
     and each port of the resistance types, without asking whether the
     instance has the equation, as the setup of every other device
     does (`if (here->VSRCbranch == 0)`);
   - it sets `here->num_state = 0; here->state = NULL` (and the same
     for the integrals and the convergence entries), while the instance
     stays initialized: the model is not called with INIT again, and
     `cm_analog_get_ptr()` gives it NULL;
   - it numbers the states of the input ports from `*states`, which
     the analysis sets to `sg->instance->GENstate`, and a code model
     never writes that word: it is 0, the place of the first state of
     the circuit, and the DC load of the model writes its inputs there
     (`ckt->CKTstate0[fast->old_input] = fast->input.rvalue`).

## Acceptance Criteria

1. `sens ... ac` has the same values as the first analysis of a
   circuit, behind an op, an ac, a tran and a noise analysis, and they
   are what two ac analyses give for a parameter that carries no
   direct current, with the sign held explicitly.
2. `sens`, the DC form, has the same values in each of these orders,
   and they are what two operating points give.
3. With an event-driven part both forms have the values of the circuit
   as its operating point has it, and `eprint` behind the analysis
   prints the nodes.
4. `sens` without words runs to its end on a circuit with a code
   model, in both forms and in a batch run. A parameter of a code model
   either has a value that two analyses confirm or is left out, and
   the analysis says so in one line. No device of the circuit is left
   with a number of a code model.
5. What the analysis leaves the variable as is stated, and held.
6. Unchanged: every existing test of the analysis, the exclusion of
   the numerical devices of CIDER, the values behind an ac analysis,
   and the resistor of the `gain` deck of issue `0123`.
7. With KLU and with Sparse.

## Resolution

All in `src/spicelib/analysis/cktsens.c`.

**The operating point.** Ahead of it, under `#ifdef XSPICE` as in
`ACan()`: `g_mif_info.circuit.anal_type = MIF_DC` and
`g_mif_info.circuit.anal_init = MIF_TRUE`. With event-driven instances
the operating point is `EVTop()` with the modes and the iteration
limit that `CKTop()` gets, and `EVTop_save(ckt, MIF_TRUE, 0.0)` behind
it, as in `DCop()`.

**The frequency pass.** The load in the small-signal mode, behind the
setup of each frequency, stays a DC load for a code model, as the load
of `ACan()` behind its operating point is: the instance is new there
(`CKTunsetup()` has taken it down), the model is called with INIT and
reads its inputs from the solution of the operating point, which the
analysis has put back. Ahead of `NIacIter()`:
`anal_init = MIF_TRUE; anal_type = MIF_AC`. Behind it, before its
status is looked at: `anal_type = MIF_DC`.

**What the variable is left as: `MIF_DC`, by every way out of the
analysis from its operating point on.** It is `MIF_AC` only inside
`NIacIter()`. Why: the load of the next frequency is a DC load; and an
analysis behind this one that does not set the variable solves its
operating point first, which is right with `MIF_DC`, the value behind
`source` and behind an operating point. `ACan()` leaves `MIF_AC`, and
`tf` behind it has the operating point of another circuit (see "Not
Changed"); `tf` behind `sens ... ac` has not. Nothing between
`NIacIter()` and the next frequency loads a code model, since no
parameter of one is perturbed.

An analysis that is refused ahead of its operating point leaves the
variable as it finds it. There are two such ways out, both above the
line that sets it: an output that is no node of the circuit
(`CKTnamedNode()`), and the ac form with `option klu` on a circuit
with a numerical device of CIDER (the second by reading). Measured on
`sens-xspice-states.cir`, the transfer function of `tf v(y) v1`:

| the tf runs | transfer function |
| --- | --- |
| as the first analysis | 4.5372593806681e-01 |
| behind `ac lin 3 1k 10k` | 4.5328919643935e-01 |
| behind that and `sens v(y) r1 ac lin 3 1k 10k` | 4.5372593806681e-01 |
| behind that ac and `sens v(nosuch) r1`, which is refused ("sens: no node named 'nosuch': ...") | 4.5328919643935e-01 |
| behind that ac and `sens v(y) a1:gain`, whose words name a parameter of a code model alone | 4.5372593806681e-01 |
| behind that ac and `sens v(y) nosuchparam`, whose words name nothing | 4.5372593806681e-01 |

The last two solve their operating point and end behind it without a
plot. The refused one is the case "`tf` behind an ac analysis" of "Not
Changed", no more: a command that is refused changes nothing, this
variable included.

**The parameters of code models are left out** (`sens_perturbs()`,
beside `sens_evaluates()`): a device type with a code-model routine
(`DEVpublic.cm_func`) gets no name in the list of the results, as a
parameter that the words of the command do not name gets none, and the
loop over the parameters passes it by. The first one that the words
let through is named in one warning, through `SPfrontEnd->IFerrorf()`,
so that `sens ... >& file` catches it. A command that names parameters
of other devices alone prints nothing. A command that names a
parameter of a code model alone prints the warning and leaves no plot.

**What `ACan()` and `DCop()` do for XSPICE, and what the analysis
takes of it.**

| | in `ACan()` / `DCop()` | in `sens_sens()` |
| --- | --- | --- |
| `anal_type = MIF_DC`, `anal_init = MIF_TRUE` ahead of the operating point | both | added: the DC form behind an ac analysis was wrong, and behind a tran no operating point was found with a transfer function in s |
| `EVTop()` in the place of `CKTop()` | both | added: 0 where -1.25e-3 is right |
| `EVTop_save()` | both | added: `eprint` behind the analysis ended in a segmentation fault |
| `EVTdump(ckt, IPC_ANAL_DCOP, 0.0)` | both | not added. It sends the event-driven nodes to a client of the interprocess interface, or to a caller of the shared library that has asked for them. Neither can be measured in this tree, and a sensitivity analysis has never sent them |
| `anal_init = MIF_TRUE`, `anal_type = MIF_AC` ahead of the sweep | `ACan()` | added, around the solution of each frequency |
| the flags `init` and `anal_init` put back to false | `CKTload()` and `CKTacLoad()` do it | nothing to add: the analysis calls both |
| the resistors of `option rshunt` | `CKTload()` and `CKTacLoad()` load them | nothing to add; not measured |
| a new operating point for each frequency with the variable `hertz` | `ACan()` | not added: not a matter of code models, and not this issue |
| what is put back at the end | `ACan()` binds the devices to the real matrix of KLU again and leaves `MIF_AC` | the analysis sets the circuit up anew at each frequency; from its operating point on it leaves `MIF_DC` |

### Tests

Three command files in `tests/regression/pipe`, in the `TESTS` of a
build with XSPICE (`XSPICE_WANTED` in the `Makefile.am`, as the CIDER
tests are under `CIDER_WANTED`). Each loads `analog.cm`, the third
`digital.cm` too, from the build tree, as `accuracy-xspice.cmd` does,
and runs every part with KLU and with Sparse. Each was written first
and seen to fail on the build of `dd5e1c9cf`; a copy that goes on
behind a failed check listed the others.

- `sens-xspice-order.cmd` (`sens-xspice-mult.cir`,
  `sens-xspice-gain.cir`, `sens-xspice-states.cir`,
  `sens-xspice-sxfer.cir`). A: a first
  `sens ... ac`, the real part of rl positive at each frequency, rl and
  co to 1e-5 of two ac analyses. B: the same behind a tran. C: the same
  with 5 V at the first input. D: `sens v(d) rd re` behind an ac
  analysis, to 1e-5 of two operating points. E: the DC form in a first
  analysis and the ac form behind an ac analysis, which were right. F:
  the linear `gain` deck of issue `0123`, r1 in a first analysis and
  behind an ac analysis, to 1e-3 of two ac analyses. G: `tf v(y) v1`
  behind an ac analysis and `sens ... ac` has the transfer function of
  a first `tf`, to 1e-9. Before: "ERROR: A, klu: in a first sens ... ac
  the value for rl has a real part that is not positive at each of the
  three frequencies (the least is -0.000815296)"; and in the copy that
  goes on, B and C the same way (C: -0.00326118), "ERROR: D, klu:
  behind an ac analysis sens v(d) has not what two operating points
  give for rd and re, -0.001125 and 0.000375, to 1e-5 of it (off by
  2)" and "ERROR: G, klu: behind an ac analysis and sens ... ac a tf
  has the transfer function 0.453289, not the 0.453726 of a first tf".
  E and F pass before and now. H, added behind the review: the
  transfer function in s, `sens v(d) rd re` and
  `sens v(out) rl ac lin 3 100 1000`, each behind a tran in a circuit
  that is read anew, leave a plot, rd to 1e-5 of two operating points
  and rl, with a positive real part, to 1e-5 of two ac analyses.
  Before, in a copy that has H alone, run on the build of `098f048a1`:
  "Error: Transient op failed, timestep too small", "sens
  simulation(s) aborted" and "ERROR: H, klu: behind a tran the
  sensitivity analysis of a circuit with a transfer function in s left
  no plot: its operating point was not found", status 1; with the DC
  form cut out, the same for the ac form. The line that cures it is
  the one that D holds.
- `sens-xspice-params.cmd` (`sens-xspice-mult.cir`,
  `sens-xspice-states.cir`). A: `sens v(d)`, a plot, rd and re to 1e-5
  of two operating points, no vector of a1 in the list that `display`
  prints, the warning once. B: `sens v(out) ac lin 3 100 1000`, the
  same with rl against two ac analyses, the warning once and not once
  for each frequency. C: `sens v(d) rd re` prints no warning;
  `sens v(d) a1:out_gain` prints it and leaves no plot. D: the `gain`
  with a current output, `sens v(y)`: behind it the diode has the
  voltage of the operating point to 1e-4. Before: "Internal Error:
  node allocation in DEVsetup() during sensitivity analysis", status
  1; with A to C cut out, "ERROR: D, klu: behind sens v(y) the diode
  has 2 V, not the 0.679869 V of the operating point", and in a copy
  that goes on "sxs_states_vec.txt: the plot of the analysis has 7
  vectors of the code model a1, expected none" and "sxs_states.txt:
  the analysis says 0 times that the parameters of code models are
  left out, expected 1".
- `sens-xspice-event.cmd` (`sens-xspice-event.cir`). A:
  `sens v(q3) rq3 rq4` to 1e-5 of two operating points. E:
  `eprint nbd` behind it prints the 1 of the node. B:
  `sens v(q2) cq ac lin 3 100 1000` to 1e-5 of two ac analyses. C: rl
  of the multiplier beside it, sign and value. D: an operating point
  behind them has the 5 V and the 2.5 V of the one before. Before:
  "ERROR: A, klu: the value of a first sens v(q3) for rq3 is not
  negative (it is 0): the bridge adac has not the 5 V of its 1 at q";
  in the copy that goes on, "ERROR: B, klu: ... (off by 20120.6)", C as
  in the first test, and the process ends at E with "Segmentation
  fault", status 139.

What limits the numbers: two analyses 1e-4 of the parameter above and
below are good to the square of that step, 1e-8; the analysis moves a
parameter by 1e-6 to one side, which shows as 1e-6 for a resistance and
not for a capacitance. The checks allow 1e-5.

### What does not change, as shown

- The values behind an ac analysis: (8.1529624504745e-04,
  2.8336875674682e-04) for rl on the multiplier deck, the digits of
  before.
- The `gain` deck of issue `0123` (a gain block with a current output,
  1 mA/V, that feeds a diode, 500 Ohm and 100 nF behind it and 5 kOhm
  beside it), `sens v(y) ac lin 2 1k 10k` at 1 kHz. The 500 Ohm in a
  first analysis: (6.47165251000e-04, -4.0262083158e-04), before and
  now, where two ac analyses give (6.46952694324e-04,
  -4.0256630807e-04), 0.03 per cent off, which is what the resistor
  does to the operating point. Behind an ac analysis it had
  (6.47165522953e-04, -4.0262097982e-04), 4.2e-7 of it away, and has
  the digits of the first analysis now: the operating point was solved
  with the code model as in an ac analysis, within the tolerance of
  the iteration. **The gain of the model, which that issue gives as
  (4.1908647755e+02, -1.197239012e+02), is no longer in the plot**: it
  is a parameter of a code model. See "Not Changed".
- The numerical devices of CIDER are left out of the evaluation as
  before: `sens-klu-cider.cmd`, `sens-ac-bias-cider.cmd` and
  `rawfile-ac-device-cider.cmd` pass.
- A circuit without a code model: `tests/sensitivity/diffpair.cir`
  prints the same lines from the program before and now, but for the
  lines of the run log.
- A second analysis in the same circuit and one behind `reset` have
  the digits of the first.
- A batch run with `.sens v(out) ac lin 3 100 1000` on the multiplier
  deck, code models loaded by an init file: status 0, the warning, and
  the values above; the program before ended with the internal error
  and status 1.

Run on the program as it is now: `make -k check` in
`tests/regression/pipe` (108 pass and `resource-keyword-case.cmd`
fails, as before the change; 105 and the same one before), `tests/osdi`
(137 pass), `tests/regression/sens` (4 pass), `tests/regression/model`
(14 pass) and `tests/lint` (2 pass). The whole suite was not run.

## Not Changed

- **The sensitivity to a parameter of a code model.** The analysis
  gave one where the second setup did no visible harm: a model without
  a branch equation and without states. **Those values were right, and
  the change takes them away.** On `sens-xspice-states.cir`, `sens
  v(y)` on the build of `098f048a1`, beside two operating points with
  the parameter of the model 1e-4 of it above and below (the input
  offset 1e-4 V above and below 0):

  | | the analysis, before | two operating points |
  | --- | --- | --- |
  | a1:gain | 9.0745187604952e+02 | 9.0745187611541e+02 |
  | a1:out_offset | 4.5372593802476e+02 | 4.5372593813653e+02 |
  | a1:in_offset | 4.5372593822153e-01 | 4.5372593813653e-01 |

  Now: the warning, and none of the 7 vectors of a1; the 117 other
  vectors of that plot have the digits of before. On the `gain`
  deck above the ac form had (4.19086477067e+02, -1.1972390301e+02)
  for the gain, 0.3 per cent off two ac analyses, (4.2034314305189e+02,
  -1.200476445953e+02), which is what the gain does to the operating
  point. The values were got by a setup that wrote the input of the
  model over the first state of the circuit: behind `sens v(y)` on
  `sens-xspice-states.cir` the voltage of the diode, `@d1[vd]`, read
  2.0000000000000e+00, where the operating point has, and the program
  now reads, 6.7986850681146e-01. So for this one class of code models
  the program before had right numbers and a wrong reading of another
  device behind the analysis; for the others it ended. Whether the
  class is to be kept is a decision that is open. A rule that
  keeps such a model in the analysis would have to read the ports and
  the states of each instance in `cktsens.c`, about 30 lines that
  repeat the conditions of `MIFsetup()`, and would still write over
  that state. A cure belongs to `src/xspice/mif/mifsetup.c`: a setup
  that keeps the equations and the states an instance has, and a
  state number that the instance keeps (`GENstate`); with it the
  parameters of every code model could be worked out as those of any
  device. Not built: outside the file of this issue. Until then two
  analyses give the value.
- **`tf` does not tell the code models either**, nor do `pz` and
  `disto` by reading (`tfanal.c`, `pzan.c`, `distoan.c` do not name
  the variable). On `sens-xspice-states.cir` `tf v(y) v1` has
  4.537259380668e-01 as the first analysis and 4.532891964393e-01
  behind an ac analysis, the value of the circuit without the offset
  of the gain block, before and now. `pz` and `disto` were not
  measured. Another analysis: not this issue.
- **`ACan()` does not look at the status of its `EVTop()`**: the next
  line that assigns `error` is the load. Read, not measured.
- **A command whose words name no parameter** leaves no plot and
  prints nothing, and does not free the matrix it has made, as before.
  A command that names parameters of code models alone now is such a
  command, with the warning.
- **Not measured.** The shared library (the variable is set at the
  start of every analysis, and nothing new is kept between two); a
  build without XSPICE, which this tree cannot make without a second
  build tree; code models other than `mult`, `gain`, `int`,
  `adc_bridge`, `d_inverter` and `dac_bridge`; `option rshunt`.
- `tests/general` and `tests/sensitivity` are not entered by
  `make check` (they are in `DIST_SUBDIRS` alone) and their references
  are old: 8 and 1 tests fail there, with and without this change.
