* Without MODULEFLAG_REACT_REF the member react_ref_off is not used,
* even where it has the entry of a reference
*
* idtref-load-noflag.cmd holds that a module without the flag is solved
* as a module without a reference is, with a library whose entry points
* outside the instance data. A loader that refuses nothing and uses the
* member while the circuit runs passes it: the double that it reads
* there for the reference is 0 (see the header of that file).
*
* idtref_flagoff.osdi is idtref_hs.osdi with the flag cleared in the
* module_flags of leakyr and nothing else changed (README has the byte).
* The member is not NULL, and the entry of the unknown is 176, the place
* in the instance data where the module writes its reference. The flag
* alone decides (src/osdi/osdi.h, "Reference of a stored quantity"), so
* leakyr is solved with the tolerance taken from the unknown, and
* idtref-late.cir has the numbers of idtref-load-noflag.cmd:
*   658 timepoints in 12.1 us, 371 of them in the 4.5 us behind the
*   first reset and 18 in the 4.5 us behind the second one
*   the time, the output and the unknown at the timepoints 300 and 650,
*   and the mean of the output over all timepoints, to 1e-9 as there
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_flagoff.osdi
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
  echo "ERROR: the transient did not run; idtref_flagoff.osdi was not loaded, or its module does not run"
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

echo "INFO: a module without the flag was solved as before, although its react_ref_off has the entry of a reference"
quit 0
