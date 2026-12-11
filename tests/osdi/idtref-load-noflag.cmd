* Without MODULEFLAG_REACT_REF the member react_ref_off is not read,
* whatever it holds
*
* The flag says that a module has references of its stored quantities, and
* the member says where they are (src/osdi/osdi.h, "Reference of a stored
* quantity"). "Without the flag no node has a reference: the member is
* NULL, or missing in a module compiled before it existed, and a simulator
* reads it only if the flag is set and the descriptor is long enough
* (OSDI_DESCRIPTOR_SIZE)."
* The flag alone decides: a loader that takes a member that is not NULL
* for one that counts has read past the end of every descriptor that is
* followed by something else.
*
* idtref_noflag.osdi is idtref_hs.osdi with the flag cleared in the
* module_flags of leakyr, and with the entry of its unknown overwritten
* from 176 to 228, as in idtref_outside.osdi: that entry points outside
* the instance data, and idtref-load-outside.cmd holds that a file with it
* and with the flag is refused (README has the bytes). Here nothing looks
* at it. The file is loaded, and leakyr is solved as a module without a
* reference is: with the tolerance taken from the unknown. So
* idtref-late.cir has the numbers that it had before the loader knew the
* reference, which are the ones that idtref-lte-late.cmd fails on:
*   658 timepoints in 12.1 us
*   371 of them in the 4.5 us behind the first reset and 18 in the 4.5 us
*   behind the second one
*   the time, the output and the unknown at the timepoint 300, which is
*   in the first of these windows, and at the timepoint 650, which is in
*   the second, and the mean of the output over all timepoints
* The numbers of timepoints are held as they are, the others to 1e-9 (of
* the value, but for the output, which passes through 0: 1e-9 V); they
* were measured with 17 digits.
*
* The numbers are those of this .osdi file in an ngspice built with gcc for
* x86-64, see idtref-lte-twin.cmd. Why 1e-9: the arithmetic of another
* build moves them. A build with fused multiply-add (-march=x86-64-v3)
* failed this test while it allowed 1e-12. With the other linear solver
* of the same build ('.options klu' in the circuit), which rounds
* differently as well, the numbers of timepoints are these and the
* largest difference is 1.8e-11 V, of the output at the timepoint 650. A
* loader whose tolerance of the truncation error is larger by 1e-6 of
* itself keeps the numbers of timepoints too, and moves the timepoint
* 300 by 5.3e-7 of its time. README, "The numbers that two tests hold".
*
* What this file does not show is a loader that uses the member while it
* runs and does not look at it when the file is loaded. The double at
* offset 228 has the lower half of the instance's dt, which is 0, for its
* upper half: the reference that such a loader reads is 0, or below
* 1e-313, and the tolerance it takes from the result is the one of the
* unknown. README, "The numbers that two tests hold". That loader fails
* idtref-load-flagoff.cmd, which has these checks on a library whose
* entry is the one of a reference.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_noflag.osdi
source idtref-late.cir
* Defined before the analysis, so that they are not vectors of its plot,
* and each with a value that fails: a 'let' whose right side cannot be
* evaluated leaves its vector as it was, and a check on a vector that does
* not exist would pass.
let ran = 0
let np1 = -1
let np2 = -1
let dt300 = 1
let dt650 = 1
let dv300 = 1
let dv650 = 1
let du300 = 1
let du650 = 1
let dmean = 1
tran 10u 12.1u 0 10u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run; idtref_noflag.osdi was not loaded, or its module does not run"
  quit 1
end
let n = length(time)
let tend = time[n - 1]
if tend < 12.0999e-6
  echo "ERROR: the transient ended at $&tend s, not at 12.1 us"
  quit 1
end
let ix = vector(n)
let unk = v(n1#implicit_equation_0)

* --- the timepoints, and those of the two windows --------------------------
let ia = vecmax(ix * ((v(rst) gt 0.5) and (time lt 3u)))
let ta = time[ia]
let np1 = n * mean((time gt ta) and (time le ta + 4.5u))
let ia = vecmax(ix * ((v(rst) gt 0.5) and (time lt 9u)))
let ta = time[ia]
let np2 = n * mean((time gt ta) and (time le ta + 4.5u))
echo "INFO: $&ran timepoints in 12.1 us, $&np1 in the 4.5 us behind the first reset and $&np2 behind the second one (before the loader knew the reference: 658, 371 and 18)"
if ran ne 658 or np1 ne 371 or np2 ne 18
  echo "ERROR: $&ran timepoints, $&np1 behind the first reset and $&np2 behind the second one; 658, 371 and 18 before the loader knew the reference: a module without the flag is not solved as it was"
  quit 1
end

* --- the timepoints 300 and 650, the output and the unknown at them --------
let dt300 = time[300] / 3.16547885640751599e-06 - 1
let dt650 = time[650] / 7.57360999999998355e-06 - 1
echo "INFO: the timepoints 300 and 650 are off by $&dt300 and $&dt650 of their times (allowed: 1e-9)"
if abs(dt300) > 1e-9 or abs(dt650) > 1e-9
  echo "ERROR: the timepoints 300 and 650 are not where they were: off by $&dt300 and $&dt650 of their times"
  quit 1
end
let dv300 = v(out)[300] - 1.28752212895756224e+00
let dv650 = v(out)[650] - 6.38272297319442461e-01
let du300 = unk[300] / 2.02714750960336243e+00 - 1
let du650 = unk[650] / 1.60025889388222968e+04 - 1
echo "INFO: at the timepoints 300 and 650 the output is off by $&dv300 V and $&dv650 V (allowed: 1e-9 V), the unknown by $&du300 and $&du650 of its value (allowed: 1e-9)"
if abs(dv300) > 1e-9 or abs(dv650) > 1e-9 or abs(du300) > 1e-9 or abs(du650) > 1e-9
  echo "ERROR: the output is off by $&dv300 V and $&dv650 V at the timepoints 300 and 650, the unknown by $&du300 and $&du650 of its value"
  quit 1
end
let dmean = mean(v(out)) / 9.17907179907088675e+02 - 1
echo "INFO: the mean of the output over the timepoints is off by $&dmean of its value (allowed: 1e-9)"
if abs(dmean) > 1e-9
  echo "ERROR: the mean of the output over the timepoints is off by $&dmean of what it was"
  quit 1
end

echo "INFO: a module without the flag was solved as before, whatever its react_ref_off holds"
quit 0
