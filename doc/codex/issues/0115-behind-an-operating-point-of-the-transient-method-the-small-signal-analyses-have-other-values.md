# Issue: Behind an Operating Point That the Transient Method Found, the Small-Signal Analyses Have Other Values

## Status

One defect that `0113` met and left under "Also Met, Not Changed". It
is old: the build of the commit before this one has it, and so has an
ngspice-45.2 of upstream, with the same digits.

| | defect | state on branch `ver_55`, 2026-12-13 |
| --- | --- | --- |
| 1 | Behind an operating point that the transient method found, an ac, noise, distortion, pole-zero, S-parameter and stability analysis have other values than behind one that the iteration found, in a circuit with a diode, a bipolar transistor (Gummel-Poon, VBIC or HICUM level 2), a JFET, a MESFET or a VDMOS whose body diode conducts; a transfer function and a dc sensitivity analysis have other values in every circuit with a capacitor; and `op` prints conductances of these devices that are not those of the operating point. No message | Fixed: the devices are loaded once more where that transient ends, and the matrix is factored. The analyses have the values they have behind an operating point that the iteration found |

The transient method is the last of the four by which an operating
point is sought: the iteration, gmin stepping, source stepping, and a
transient over a given time, 10 us by default, at whose end the
circuit is taken to have settled ("Note: Transient op started", "Note:
Transient op finished successfully"). `optran 0 0 0 100n 10u 0` goes
to it without the three others.

Upstream 45.2, on the stage of the summary with 100 kOhm from the
collector back to the base (the stage of the table by device below),
with `-n` and a home directory of its own, Sparse:

- directly: `@q1[gpi]` 4.406041e-04, the collector in the first row
  of `ac dec 2 2k 2meg` 2.459413e+01, `onoise_total` 1.570160e-04,
  the transfer function -2.45941e+01, the sensitivity to the source
  -2.45941e+01.
- behind `optran 0 0 0 100n 10u 0`: 6.178607e-04, 1.899100e+01,
  1.219267e-04, -1.63703e+01, -1.63703e+01. The numbers are those of
  this branch before the change.
- A divider of two resistors of 1 kOhm with 10 pF at its tap and two
  capacitors of 1 pF in series from the tap to ground, no transistor
  and no `optran` command: the node between the two capacitors has no
  dc path, the transient method is come to by itself, and
  `tf v(out) vin` as the first analysis has 4.065322e-01 where the
  divider has 0.5.

## Summary

```
* stage
vcc vcc 0 dc 5
vin in 0 dc 0.7 ac 1
rb in b 1k
rc vcc c 1k
cl c 0 10p
q1 c b 0 qmod
.model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
.end
```

Through `ngspice -p -n` with `set num_threads = 1`, each analysis by
its command, directly and behind `optran 0 0 0 100n 10u 0`. Sparse and
KLU have the same digits in every cell.

| | directly | behind the transient method, before | now |
| --- | --- | --- | --- |
| `op`: v(b), v(c) | 6.952762e-01, 4.439191e+00 | the same | the same |
| `op`: `@q1[gpi]` | 1.826340e-04 | 2.775411e-04 | 1.826340e-04 |
| `op`: `@q1[gmu]` | 1.000000e-12 | 6.954031e-06 | 1.000000e-12 |
| `op`: `@q1[gm]` | 2.165861e-02 | the same | the same |
| `ac dec 2 2k 2meg`, first row: v(b), v(c) | 8.455701e-01, 1.789130e+01 | 6.990100e-01, 1.468574e+01 | 8.455701e-01, 1.789130e+01 |
| `noise v(c) vin dec 2 2k 2meg`: `onoise_total` | 1.082766e-04 | 8.936253e-05 | 1.082766e-04 |
| `tf v(c) vin`: transfer function | -1.78913e+01 | -1.20587e+01 | -1.78913e+01 |
| `tf`: output impedance, input impedance | 9.769259e+02, 6.475431e+03 | 7.153556e+02, 3.494329e+03 | 9.769259e+02, 6.475431e+03 |
| `sens v(c)`: `vin`, `rc` | -1.78913e+01, -5.47868e-04 | -1.20587e+01, -4.01178e-04 | -1.78913e+01, -5.47868e-04 |
| `pz in 0 c 0 vol pz`, Sparse: the two poles | -4.73560e+08, -6.14682e+07 | -4.88164e+08, -7.26218e+07 | -4.73560e+08, -6.14682e+07 |

The node voltages are those of the operating point in all three
columns. What differs is what the devices keep of it, and the matrix.

A circuit comes to the transient method without the command when the
three other methods fail:

- The stage with `cf mid 0 1p`, a node that only a capacitor holds,
  with Sparse: "Warning: singular matrix: check node mid" from the
  iteration, from gmin stepping and from source stepping, then "Note:
  Transient op finished successfully". The ac analysis as the first
  analysis had 6.990100e-01 at the base; it has 8.455701e-01.
- The circuit of `0113`, the stage with a `gain` and an `s_xfer` code
  model behind the collector, with KLU: source stepping fails and the
  transient finds the operating point. The base in the first row of
  the ac analysis was 2.224691e-02 with KLU and 8.455701e-01 with
  Sparse, which finds the operating point by source stepping. Now KLU
  is within 2e-8 of Sparse.

By device, on a stage with 1 kOhm at the input node, the device, a
load of 1 kOhm, 10 pF, and a feedback of 100 kOhm through a probe
source (the loop of the stability analysis). Each cell is the
difference between the analysis behind `optran 0 0 0 100n 10u 0` and
the analysis that was done directly, as a part of the value: before
the change, then now. Sparse and KLU have the same figures; a
pole-zero analysis is refused with KLU.

| device | `op`, a conductance | `ac` | `noise` | `tf` | `disto` | `stb` | `sens`, dc | `pz` | `sp` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| diode | gd 4.6e-1, 3.6e-5 | 1.4e-2, 1.6e-6 | 5.7e-3, 3.9e-7 | 3.0e-1, 1.6e-6 | 8.8e-1, 9.8e-5 | 1.4e-2, 1.6e-6 | 3.0e-1, 1.6e-6 | 4.6e-1, 3.7e-6 | 1.4e-2, 1.3e-6 |
| bipolar transistor | gpi 4.0e-1, 9.6e-9 | 2.3e-1, 4.8e-9 | 2.2e-1, 5.6e-9 | 3.3e-1, 4.8e-9 | 5.2e-1, 4.5e-9 | 2.8e-1, 6.3e-9 | 3.3e-1, 4.8e-9 | 2.7e-1, 1.0e-8 | 2.8e-1, 8.7e-9 |
| VBIC | gpi 2.3e-2, 2.6e-5 | 2.9e-2, 9.7e-5 | 1.6e-2, 9.7e-5 | 1.3e-1, 9.7e-5 | 0 in both | 3.3e-2, 1.1e-4 | 1.3e-1, 9.7e-5 | 1.9e-2, 1.1e-4 | 4.0e-2, 1.1e-4 |
| JFET | ggs 6.2e+7, 2.7e-13 | 1.2e-1, 7.0e-8 | 9.6e-2, 5.2e-8 | 3.7e-1, 7.0e-8 | 1.6e-3, 3.5e-8 | 1.3e-1, 7.1e-8 | 3.7e-1, 7.0e-8 | 6.5e-2, 6.9e-8 | 1.4e-1, 4.6e-8 |
| MESFET | ggs 3.0e+7, 6.2e-13 | 1.0e-1, 1.0e-7 | 7.5e-2, 6.5e-8 | 3.6e-1, 1.0e-7 | 2.0e-1, 1.5e-7 | 1.2e-1, 1.1e-7 | 3.6e-1, 1.0e-7 | 5.6e-2, 1.1e-7 | 1.1e-1, 2.8e-8 |
| MOS level 1 | gds 2.5e-4 in both | 1.2e-4 in both | 8.1e-5 in both | 1.7e-1, 1.2e-4 | 6.9e-5 in both | 1.2e-4 in both | 1.7e-1, 1.2e-4 | 1.2e-4 in both | 1.3e-4 in both |
| BSIM3 | gds 1.4e-5 in both | 4.5e-6 in both | 2.4e-6 in both | 3.2e-1, 4.5e-6 | 0 in both | 4.5e-6 in both | 3.2e-1, 4.5e-6 | 5.5e-6 in both | 3.7e-6 in both |
| BSIM4 | gds 1.0e-6 in both | 1.8e-7 in both | 1.0e-6 in both | 2.1e-1, 1.8e-7 | 0 in both | 1.9e-7 in both | 2.1e-1, 1.8e-7 | 4.3e-7 in both | 3.6e-7 in both |
| code models `limit`, `s_xfer`, `capacitoric` | | 4e-13 in both | 1e-13 in both | 1e-11 in both | 0 in both | 4e-13 in both | not run | 0 in both | 0 in both, KLU |
| Verilog-A modules of `tests/osdi` (a conductance, a capacitance) | | 0 in both | 0 in both | 1.3e-1, 0 | 0 in both | 0 in both | 1.3e-1, 0 | 0 in both | 0 in both |

What is left now is what the two operating points differ by. The
iteration ends when two successive solutions are within `reltol` of
each other and keeps the first of the two; the transient has passed
some hundred time steps at rest. With the default `reltol` the diode
stage has 0.28865048 V at its output directly and 0.28865094 V behind
the transient, 1.6e-6 apart: the conductance of the diode follows
with 3.6e-5 and the distortion analysis with 9.8e-5. The one of the
transient is the nearer one: the same stage with a diode without
series resistance has 0.28878540 V directly, 0.28878585 V behind the
transient and 0.28878585 V directly with `reltol=1e-9`. With `option
reltol=1e-6` in both arms every cell of the table is below 1e-8 now
(VBIC, `sp`: 1.7e-7), and the cells that were wrong are between 1e-2
and 1 before, as above.

The code models: the sensitivity analysis ends ngspice on a port of
the kind `hd`, and the S-parameter analysis did not end within 30 s
with Sparse, in either arm of either build. An ac sensitivity analysis
has the same digits in both arms now, and was within 5e-11 before: it
does not look at the operating point (`0114`, "Also Met").

Three more devices, each on a stage of its own with 100 pF at the
input node and at the output and `option reltol=1e-6`, with Sparse:
the output in the first row of `ac dec 1 10k 100k` and `onoise_total`
of `noise v(out) vin dec 1 10k 100k`, directly, then behind `optran 0
0 0 100n 10u 0` before the change and now.

| device | `ac`, directly | before | now | `onoise_total`, directly | before | now |
| --- | --- | --- | --- | --- | --- | --- |
| HICUM level 2 (the model card of `tests/hicum2/npn/parameters/npn_full`) | 3.990335e+01 | 2.890478e+01 | 3.990335e+01 | 5.380837e-05 | 3.901483e-05 | 5.380837e-05 |
| VDMOS whose body diode conducts | 9.519927e-05 | 6.396977e-05 | 9.516548e-05 | 7.042516e-09 | 4.734409e-09 | 7.042792e-09 |
| JFET of level 2 | 1.997868e+00 | 1.730977e+00 | 1.997868e+00 | 3.064044e-06 | 2.731995e-06 | 3.064044e-06 |

The VDMOS stage has not settled in the 10 us of the transient method:
3.5e-4 of the value are left (see "Also Met").

## Impact

1. **A wrong result without a message.** The gain, the noise, the
   distortion, the poles, the S-parameters and the loop gain of a
   circuit whose operating point the transient method has found were
   those of other conductances than the devices have at that operating
   point. On the stage the gain of the ac analysis was 18 % too small.
   The circuits that come there are the ones that are hard to bias: a
   user who had just got an operating point at all read the analyses
   behind it.
2. **`tf` and `sens` were wrong with every device, and with none.**
   They solve with the matrix that the operating point left, and that
   was the matrix of a time step, with the companion conductance of
   every capacitance in it. A divider of two resistors with capacitors
   had a transfer function of 0.4065 where it is 0.5. The MOS and the
   Verilog-A stages of the table differ in these two analyses only.
3. **`op` printed conductances that no other operating point of the
   same circuit has**: `@q1[gpi]` 2.775411e-04 where a second `op` of
   the same circuit, found by the iteration, prints 1.826340e-04, and
   the gate conductance of a JFET 2.96e-04 where it is gmin. The first
   row of such a value that is saved with a transient analysis had
   them too.
4. **The same circuit had two results in one session.** Source
   stepping leaves gmin on the diagonal of the matrix
   (`gillespie_src()`), so in the circuits met here the second
   analysis of a circuit whose first one needed the transient method
   is found by the iteration, and has the right values. The first ac
   analysis and the second differed.
5. **With either solver.** `0113` met it with KLU, on a circuit that
   Sparse biases by source stepping. It is not a matter of the solver.

## Root Cause

`OPtran()` (`src/spicelib/analysis/optran.c`) is a transient analysis
without output. Where it ends with success (`:517-524`) it sets
`CKTag[]` to 0 and returns; the circuit is as the last time step left
it, and `CKTmode` is `MODETRAN | MODEINITPRED`.

- **The devices.** A device stores the conductances of its last load
  in its state vector, and in a transient load a conductance that has
  a charge beside it is stored with the companion conductance of that
  charge, `ag[0]` times the capacitance: `gpi = gpi + geq` in the
  bipolar transistor (`bjtload.c:826`, stored at `:889`), `gd = gd +
  geq` in the diode (`dioload.c:726`, `:790`). The load that an ac,
  noise, distortion or pole-zero analysis makes behind its operating
  point, in `MODEINITSMSIG`, stores the capacitances and leaves the
  load before it has come to those lines (`bjtload.c:763-797`,
  `dioload.c:671-695`), so the conductances are those of the load
  before. Behind an operating point that the iteration found that is
  its last iteration, a dc load; behind `OPtran()` it was the last
  time step. The MOS models compute their conductances anew in the
  small-signal load and keep no companion, and the code models and
  the compiled Verilog-A modules keep the two parts apart: these were
  right in those analyses.
- **The matrix.** `TFanal()` solves twice with the matrix as
  `CKTop()` left it (`tfanal.c:156`, `:219`), and a dc sensitivity
  analysis solves with it and takes `CKTrhs` for the solution
  (`cktsens.c:431-433`). Behind `OPtran()` these were the factors of
  the last time step. A sensitivity analysis also loads the devices
  it perturbs in the mode that the operating point left (`:1263`),
  which was that of a transient.

So the defect is in one place: the transient method returned success
with a circuit that was not in the state of an operating point.

## Acceptance Criteria

- Behind an operating point that the transient method found, `op`,
  `ac`, `noise`, `tf`, `sens`, `disto`, `stb` and `sp` have the values
  they have behind one that the iteration found, with Sparse and with
  KLU, for a diode, a bipolar transistor, a JFET and a MOS transistor.
- The same for a circuit that comes to the transient method by
  itself, for one whose matrix is singular at the operating point,
  with `option bypass=1`, and for the sensitivity to a source that has
  a pulse beside its dc value.
- The node voltages of the operating point are bit for bit what they
  were, and a transient analysis behind it starts from them as it
  did. (Its later rows are not the same in every circuit: see the
  measurements under "Resolution".)
- An operating point that the transient method found stands, as it
  stood before, also where the matrix of the circuit is singular at
  it and `option gmin=0` leaves nothing for its diagonal: `op`, `ac`
  and `tran` run, and `tf` and `sens` have the values of the circuit
  without the node that floats.
- An interrupt and `option opvmax` end the transient method as before
  (commit `47d3a5a9a`).
- No file under `src/osdi`, `src/maths` or `dctran.c` is changed, and
  no reference output of a test moves.

## Resolution

### Fixed: the devices are loaded once more, and the matrix is factored

`op_reload()` in `src/spicelib/analysis/cktop.c`, called in
`op_search()` where `OPtran()` has returned 0. Nothing is solved and
nothing is iterated: the solution of the transient method is kept as
it is.

- **Where.** In `cktop.c` behind the call and not at the end of
  `OPtran()`: `op_search()` has the mode of the operating point that
  was asked for (`continuemode`), which `OPtran()` is not given, and
  it is the place where the result of each method is judged. The
  exits of `OPtran()` for an interrupt, for `opvmax` and for a step
  that became too small return another value and do not come here.
- **The mode** is `continuemode`: `MODEDCOP | MODEINITFLOAT` for the
  analyses over the frequencies, a transfer function and a
  sensitivity analysis, `MODETRANOP | MODEINITFLOAT` for a transient
  analysis. It stays, as behind an operating point of the iteration:
  a sensitivity analysis loads in it.
- **Bypass** is off for the load and put back. With `option bypass=1`
  a device whose voltages have not changed since its last load, which
  is the case here, loads what it kept.
- **The solution** is not touched: `CKTrhsOld` is read only, and
  `CKTrhs`, into which a load writes the right-hand side, is saved and
  put back.
- **The matrix** is factored as an iteration factors it: with Sparse
  in the pivot order it has (`SMPluFac()`), and in a new one
  (`SMPreorder()`) where that is singular. With KLU it is factored
  anew at once, because `klu_refactor()` does not see a singular block
  of one equation (see below). A matrix that is singular in every
  order, as with a node that only capacitors hold, is factored with
  gmin on its diagonal; that is what the same circuit has there in
  the default flow, where source stepping has left it. A quantity
  that is infinite in the circuit is then the reciprocal of what is
  on the diagonal, and the two solvers do not agree in it. A MOS
  level 1 stage with a node between two capacitors, `tf v(c) vin`
  behind `optran 0 0 0 100n 10u 0`: the input impedance, that of a
  gate, is 1.000000e+12 with Sparse and 5.000000e+11 with KLU, where
  it was 9.537984e+05 with both; the transfer function and the output
  impedance are -1.71389e+00 and 9.873901e+02 with both, where they
  were -1.67204e+00 and 9.639864e+02. Not traced.
- **Where gmin has no conductance to give**, as with `option gmin=0`,
  the matrix is factored with 1e-12 S, the default of gmin, on its
  diagonal, and one line says so, once for each such operating point:
  "Warning: Transient op: the matrix of the operating point is
  singular, and gmin is 0; it is factored with 1e-12 S on its
  diagonal". The operating point stands. `op`, `ac`, `noise` and
  `tran` make their own matrix and do not read these factors: they
  ran on such a circuit before the change and run now. `tf` and
  `sens` solve with them and have no others: they have the values of
  the circuit without the node that floats, where they had those of
  the last time step. The conductance is in these factors only;
  `CKTdiagGmin` is not changed, and no iteration has it. It is tried
  wherever the matrix is singular with less than 1e-12 S on its
  diagonal.
- **Where it cannot be done.** If a device returns an error from that
  load, or the matrix is singular with a conductance on its diagonal
  too, the operating point has failed: "Error: Transient op: the
  circuit cannot be loaded and factored at the solution it found",
  and behind it the lines of every operating point that was not
  found. A transfer function has no result without factors
  (`tfanal.c`, behind its operating point). No circuit is known that
  comes there, and no test does.
- **A code model** is called as in an iteration of an operating
  point: the analysis type it is told has been `MIF_DC` since the
  analysis began, through the transient method as well.
- **A compiled Verilog-A module** is evaluated as in the last
  iteration of an operating point (`ANALYSIS_DC | ANALYSIS_STATIC`,
  for a transient analysis `ANALYSIS_IC | ANALYSIS_STATIC`), where the
  transient method has evaluated it with `ANALYSIS_TRAN`. A module
  that is compiled with hidden state is told `INITIAL_STEP` in it, as
  in every iteration of an operating point. With `initstep_hs.osdi` of
  `tests/osdi`, whose statement under `@(initial_step)` doubles the
  gain and prints a line: behind `optran 0 0 0 100n 10u 0` the line is
  printed once more in `op`, `tf`, `ac` and `tran`, and the transfer
  function is 2, as it is directly, where it was 1. The node voltages
  are the same (see "Also Met"). No file under `src/osdi` is changed,
  and the 110 tests of `tests/osdi` pass as they are.

Measured against the build before the change, on ten stages (diode,
bipolar transistor, MOS level 1, BSIM3, BSIM4, JFET, MESFET, VBIC,
three code models, two Verilog-A modules), with Sparse and with KLU,
behind `optran 0 0 0 100n 10u 0`, from binary raw files:

- `op`: every node voltage and branch current is the same bit for bit
  in all twenty.
- `tran 10n 1u` with a pulse at the input: as many rows, and the same
  bit for bit in eighteen. (The stage with code models over 20 ns: its
  analysis over 1 us does not end within 30 s, before or now.) The
  MOS level 1 stage has its 120 rows, and 18 of its 1080 values with
  Sparse and 191 with KLU differ, by at most 2.4e-14 of the value: the
  model keeps its gate charges as a sum over the time steps in a
  transient and as voltage times capacitance in an operating point,
  and has the second now, as behind an operating point of the
  iteration.
- Where a circuit with MOS level 1 starts from an unstable point,
  that last digit grows. Two cross-coupled inverters and a ring of
  three inverters, `tran 0.1n 20n`: 226 rows before and now, and the
  first row the same bit for bit, the ring at its balance. Behind it
  1359 of the 1808 values differ with Sparse, 127 of them time
  points, by up to 0.43 of the value, and 1424 with KLU, by up to
  6.9e-3. The same circuit with BSIM3 has its 208 rows bit for bit,
  with both solvers.
- `option bypass=1`, the stage with a pulse at the input, `tran 10n
  1u`: 120 rows and the same time points before and now, the first
  row the same bit for bit, and 474 of the 840 values differ, by at
  most 9.0e-4 of the value (the current of the input source). Without
  the option the 840 values are the same bit for bit. By reading: the
  last load of the transient method was one with bypass and kept
  voltages within the tolerances of the solution; the load here, with
  bypass off, stores those of the solution, and the analysis starts
  from them.
- A stage with an inverter of the event-driven part between an
  `adc_bridge` and a `dac_bridge`: `op`, `ac` and `tran` are the same
  bit for bit. The ac analysis was right there before: the loop that
  alternates between the two parts iterates once more behind the
  operating point.
- An interrupt while the transient method runs: "operating point
  given up on an interrupt", `$sim_status` 1, and the next `op` of the
  same circuit is found, before and now.
- `option gmin=0`, behind the command, with Sparse and with KLU. The
  stage of the summary with `cf mid 0 1p`, against the stage alone
  found directly: `ac` was 1.8e-1 apart, `tf` 3.3e-1 and 4.6e-1 (the
  input impedance), `sens` 3.3e-1 and 2.7e-1; now all are within
  6.2e-8. `tran 10n 1u` has its 108 rows and is within 2.7e-9, before
  and now. A divider of two resistors of 1 kOhm with 10 pF at its tap
  and two capacitors of 1 pF in series from the tap to ground: `op`
  0.5 V, the first row of `ac` 4.9999999973e-01 and the 59 rows of
  `tran 10n 100n` before and now; the transfer function was
  4.0653221176e-01 and is 4.9999999975e-01, as with the default of
  gmin.

### Tests

`tests/regression/pipe/`, each arm on a circuit that is built anew,
"Transient op finished successfully" counted in what the analysis
wrote: once where the transient method is to be used, not at all in
the arm it is compared with. Two arms are compared vector by vector
and row by row, within 1e-4.

- `optran-smallsignal.cmd`: a diode, a bipolar transistor, a JFET and
  a MOS transistor; Sparse and KLU; `op`, `ac`, `noise`, `tf`, `sens`,
  `disto`, `stb`; directly and behind `optran 0 0 0 100n 10u 0`. 112
  analyses, 56 comparisons. With `option reltol=1e-6` the two arms are
  within 3e-11; before the change they were 2e-2 to 1 apart in all but
  the five analyses of the MOS transistor that were right.
- `optran-smallsignal-itself.cmd`: the two circuits that come to the
  transient method by themselves; the stage with the node that only a
  capacitor holds behind the command (`tf`, `sens`, `ac`); the same
  with `option gmin=0` (`tf`, `sens`, `ac`, `tran`); `option
  bypass=1`; the sensitivity to a source with a pulse; a transient
  analysis with `@q1[gpi]` saved, whose first row is what the
  operating point left in the device. Within 8e-8 now, 0.18 to 1
  apart before.
- The warning of a matrix that is factored with 1e-12 S is counted
  in what each analysis of the three tests wrote: once behind each
  operating point of the part with `option gmin=0`, and not at all
  anywhere else.
- `optran-smallsignal-sp.cmd`: an S-parameter analysis of the stage
  with two ports. Not run in a build without `sp`.
- No test asserts the pole-zero analysis. It reads the conductances
  that the ac analysis reads, and KLU refuses it; the two poles of
  the summary were measured by hand.

## Also Met, Not Changed

- **A ramp time on the `optran` command leaves every later operating
  point of the circuit with scaled sources.** The sixth number of the
  command is a time over which the sources are to be ramped.
  `OPtran()` sets `CKTsrcFact` to `0.5 * (1 - cos(pi * t / ramp))` at
  every time step (`optran.c:707-708`), also when `t` has passed the
  ramp time, and does not set it back to 1 at its end. The sources do
  not read the factor in a transient load, so the ramp has no effect
  on the transient method itself. But the factor stays: on the stage
  with 100 pF and a feedback resistor, `optran 0 0 0 100n 10u 3u`,
  `op`, then `optran 1 1 1 100n 10u 3u` and `op` again has 5.25e-01 V
  at the source that is 0.7 V, and so has `dc vin 0.7 0.7 1`. No
  message. Before the change and now; not tried upstream. It needs an
  issue of its own.
- **`klu_refactor()` does not see a singular block of one equation.**
  KLU orders the matrix into blocks; `klu_factor()` tests the pivot of
  a block of one equation for 0 (`klu_factor.c:207`), and
  `klu_refactor()` copies it (`klu_refactor.c:169-190`). So
  `SMPluFac()` returns 0 for a matrix with an equation that has
  nothing on its diagonal, such as that of a node that only a
  capacitor holds in a dc load, and a solution behind it divides by
  0. `NIiter()` uses `SMPluFac()` in every iteration but the first. In
  this change it showed as a dc sensitivity analysis with 0 for the
  sensitivity to the source, which is why the load here does not use
  it with KLU.
- **A dc sensitivity analysis with KLU does not read what its
  factorization returns** (`cktsens.c:446`). With a matrix that is
  singular it goes on without factors and prints 0 for a sensitivity,
  and with `set ngdebug` "Warning (Factor Complex): KLU Matrix is
  SINGULAR". Met on the way, with a variant of this change that left
  such a matrix; no deck was found that comes there now.
- **Source stepping leaves gmin on the diagonal of the matrix.**
  `gillespie_src()` ends with `CKTdiagGmin = CKTgmin`
  (`cktop.c`, behind the loop), where gmin stepping ends with
  `CKTgshunt`. Every iteration of the circuit behind it has 1e-12 S
  from every node to ground. That is why the second analysis of a
  circuit with a node without a dc path is found by the iteration when
  the first needed the transient method.
- **With KLU the transient method fails on the stage with a node that
  only a capacitor holds, when it is come to by itself.** "Error:
  Transient op failed, timestep too small", and the node is no number.
  With Sparse it finds the operating point, and behind `optran 0 0 0
  100n 10u 0` it does with both. Seen on the build before the change;
  not traced.
- **The transient method ends at its final time, settled or not.** A
  source of 1 V across an inductor of 1 mH: the "operating point" has
  10 mA in the inductor, the current after the 10 us of the default
  final time.
- **A code model with a state is at its initial condition in every
  operating point, and the transient method does not move it.**
  `OPtran()` does not set the time, and the code models are told a dc
  analysis at time 0 at each of its steps. An `s_xfer` with a pole at
  1 us has 0 V at its output in the operating point, whichever method
  found it, and rises from there in a transient analysis.
- **A transient analysis of a stage with the code models `limit`,
  `s_xfer` and `capacitoric` (a port of the kind `hd`) takes 68571
  steps over 20 ns with Sparse and 70 with KLU**, behind `optran 0 0 0
  100n 10u 0`, before the change and now.
- **`@(initial_step)` of a Verilog-A module with hidden state does not
  run while the transient method solves.** The module is told a
  transient there. With `initstep_hs.osdi` the output is 0.5 V behind
  `optran 0 0 0 100n 10u 0` and 1 V directly, in `op` and in the first
  row of `tran`. Before the change and now: the solution of the
  transient method is not changed here.
- **Behind an ac analysis, the operating point of a transfer function
  is not found by the iteration on the stage with the three code
  models, with Sparse.** `tf`, then `ac`, then `tf`: the second `tf`
  has "Warning: singular matrix: check node a3#branch_0_0" from the
  iteration, from gmin stepping and from source stepping, and comes to
  the transient method. With an `op` between the two it does not. By
  reading, not traced: `TFanal()` does not tell the code models which
  analysis runs, so they are still told an ac analysis.
- **With KLU, `tf`, `ac`, `tf`, `op` on that stage ends ngspice**:
  "corrupted size vs. prev_size", exit status 134. `tf` and then `op`
  does not. Before the change and now; not traced.
- **A conductance that is saved with a transient analysis has the
  companion conductance in every row but the first**: `@q1[gpi]` of
  the stage is 1.826340e-04 at time 0 and 3.797780e-02 in the rows
  behind it. In both arms, before and now.
- A dc sensitivity analysis on a circuit with an RF port is the fatal
  error that `0114` has for the ac one.
- **After an `op` that the transient method found, a capacitor has
  the current of the last time step.** `@cl[i]` of the stage is
  -2.43400e-06 A and `@cl[p]` -1.08050e-05 W, where a direct `op` has
  0 for both. A load of an operating point does not come to the lines
  of a capacitor (`capload.c:30`), so the load here leaves what was
  there. Before the change and now; no analysis reads it.
- **With `option gmin=0` the default flow does not end on a circuit
  whose dc matrix is singular.** The stage with `cf mid 0 1p`, `op`,
  Sparse: "Note: Starting dynamic gmin stepping", five times "Warning:
  singular matrix: check node mid", and no further line within 25 s,
  nor within 120 s in the independent check of this change. Before the
  change and now. By reading `dynamic_gmin()`: the conductance it
  steps is divided by a factor until it is at or below `MAX(gmin,
  gshunt)`, which is 0. So with `option gmin=0` such a circuit comes
  to the transient method only behind `optran 0 0 0 ...`, which is
  the case the test has.
- **With a numerical diode of CIDER the transient method ends
  ngspice.** `optran 0 0 0 100n 10u 0`, `op`: "Note: Transient op
  started", "Segmentation fault", exit status 139. The direct `op` of
  the same deck runs. Before the change and now.
- **With a lossless line the transient method ends with the line at
  rest.** The stage with `t1 c 0 o 0 z0=50 td=1n` behind the collector
  and 10 kOhm at the far end: "Transient op finished successfully"
  with 0 V at the far end and 2.1623494526e-01 V at the collector,
  where the direct operating point has 3.4340781678e+00 V at both.
  Both solvers, before the change and now.
- **With a lossy line (`LTRA`) or a simple lossy line (`TXL`) behind
  the collector the transient method fails**: "Error: Transient op
  failed, timestep too small", with KLU behind six "Warning: singular
  matrix: check node o1#i2". The direct operating point is found.
  Before the change and now.
- **`.ic` is not honoured where the transient method finds the
  operating point of a transient analysis.** The stage with a diode
  from the collector to a node k and `.ic v(k)=1`: the first row of
  `tran 1n 100n` has 1 V at k directly and 3.649792e+00 V behind
  `optran 0 0 0 100n 10u 0`. Before the change and now.
- **`examples/optran/HiPass3opamps_optran.cir` cannot be loaded on a
  file system that keeps case**: "Error: Could not find include file
  opa1611.lib". `models/opa1612c-dual.lib` includes `opa1611.lib`, and
  the file is `models/OPA1611.LIB`.
