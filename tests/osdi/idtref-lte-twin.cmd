* idt(expr, ic) without a reset is solved as it was before a loader knew
* the reference of a stored quantity
*
* The unknown of a plain idt(expr, ic) is its result. The node has no
* reference, the module (leakyp of idtref.va) has no MODULEFLAG_REACT_REF,
* and its member react_ref_off is NULL: nothing in it is for a loader that
* uses the reference of a stored quantity (src/osdi/osdi.h, "Reference of
* a stored quantity") to act on. idtref-twin.cir is the leaky integrator
* of idtref-late.cir in that form, with the same input and the same
* analysis.
*
* This test is the control beside idtref-lte-late.cmd. A simulator can pass
* that one by shortening every step, of every module: the long-run suite
* of the compiler found that a ceiling of 10 ns on every step passes all of
* its checks of a late window against an early one, and only the numbers
* of the form without a reset show it. So those numbers are held here, as
* the loader gave them before it knew the reference:
*   1163 timepoints in 12.1 us (303 more were rejected)
*   the time and the output at the timepoints 100, 500 and 1000, the
*   output at the last one, and the mean of the output over all of them
* The number of timepoints is held as it is. The others were measured with
* 17 digits and are held the closer the earlier they are in the run: the
* timepoints 100, 500 and 1000 to 1e-9, 1e-6 and 1e-4 of their times, the
* output at them to 1e-9 V, 1e-5 V and 1e-3 V, the output at the last
* timepoint to 1e-5 V and its mean to 1e-4 V. The rms error against the
* closed form is printed for the reader and not judged: 2.2e-4 V.
*
* The numbers are those of this .osdi file in an ngspice built with gcc for
* x86-64. They do not depend on the reference, so they change only with
* the step control of the transient or the arithmetic of the build; a
* change that is meant to move them has to say so.
*
* Why a bound for each. The arithmetic of a build moves the numbers, and
* a difference of the step sequence is not forgotten in this run, it
* grows from timepoint to timepoint. With the other linear solver of the
* same build ('.options klu' in the circuit), which rounds differently,
* there are 1163 timepoints, the timepoints 100, 500 and 1000 are
* 1.6e-13, 4.4e-10 and 7.7e-7 of their times away, the output at them
* 2.0e-13 V, 4.1e-9 V and 1.5e-5 V, the last output 9.5e-7 V and the mean
* 8.3e-6 V. README, "The numbers that two tests hold".
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-twin.cir
* Defined before the analysis, so that they are not vectors of its plot,
* and each with a value that fails: a 'let' whose right side cannot be
* evaluated leaves its vector as it was, and a check on a vector that does
* not exist would pass.
let ran = 0
let tend = 0
let dt100 = 1
let dt500 = 1
let dt1000 = 1
let dv100 = 1
let dv500 = 1
let dv1000 = 1
let dvend = 1
let dmean = 1
tran 10u 12.1u 0 10u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let n = length(time)
let tend = time[n - 1]
if tend < 12.0999e-6
  echo "ERROR: the transient ended at $&tend s, not at 12.1 us"
  quit 1
end

* --- for the reader: the error against the closed form ---------------------
let tau = 1e-7
let w0 = 2 * pi * 2e6
let phi = atan(w0 * tau)
let amp = 0.5 * cos(phi)
let want = 1 - exp(-time / tau) + amp * sin(w0 * time - phi) + amp * sin(phi) * exp(-time / tau)
let dv = v(out) - want
let err = sqrt(mean(dv * dv))
echo "INFO: $&ran timepoints in 12.1 us, rms error against the closed form $&err V"

* --- the number of timepoints ----------------------------------------------
if ran ne 1163
  echo "ERROR: $&ran timepoints, and 1163 before the loader knew the reference: a module without a reference is not solved as it was"
  quit 1
end

* --- the timepoints and the output at them ---------------------------------
let dt100 = time[100] / 9.73507047561494880e-07 - 1
let dt500 = time[500] / 5.15772804873710572e-06 - 1
let dt1000 = time[1000] / 1.04062252791455426e-05 - 1
echo "INFO: the timepoints 100, 500 and 1000 are off by $&dt100, $&dt500 and $&dt1000 of their times (allowed: 1e-9, 1e-6 and 1e-4)"
if abs(dt100) > 1e-9 or abs(dt500) > 1e-6 or abs(dt1000) > 1e-4
  echo "ERROR: the timepoints 100, 500 and 1000 are not where they were: off by $&dt100, $&dt500 and $&dt1000 of their times"
  quit 1
end
let dv100 = v(out)[100] - 7.06505104123503647e-01
let dv500 = v(out)[500] - 1.27476821264030260e+00
let dv1000 = v(out)[1000] - 7.28005333145408273e-01
let dvend = v(out)[n - 1] - 1.10887484915263368e+00
echo "INFO: the output at the timepoints 100, 500, 1000 and at the last one is off by $&dv100 V, $&dv500 V, $&dv1000 V and $&dvend V (allowed: 1e-9 V, 1e-5 V, 1e-3 V and 1e-5 V)"
if abs(dv100) > 1e-9 or abs(dv500) > 1e-5 or abs(dv1000) > 1e-3 or abs(dvend) > 1e-5
  echo "ERROR: the output is not what it was: off by $&dv100 V, $&dv500 V, $&dv1000 V at the timepoints 100, 500 and 1000 and by $&dvend V at the last one"
  quit 1
end
let dmean = mean(v(out)) - 9.72137041464697815e-01
echo "INFO: the mean of the output over the timepoints is off by $&dmean V (allowed: 1e-4 V)"
if abs(dmean) > 1e-4
  echo "ERROR: the mean of the output over the timepoints is off by $&dmean V from what it was"
  quit 1
end

echo "INFO: the integral without a reset has the timepoints and the waveform it had before"
quit 0
