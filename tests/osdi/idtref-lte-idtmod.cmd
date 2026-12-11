* idtmod(): a late cycle is resolved like an early one
*
* The unknown of idtmod(expr, ic, modulus) is not wrapped. It grows by the
* modulus with every period, and the result is the unknown minus a whole
* number of moduli. A simulator that takes the tolerance of its truncation
* error from the size of what the module stores for the node takes it from
* that unknown, and loosens the time step as the cycles go by. The module
* names a reference r for the node (MODULEFLAG_REACT_REF, react_ref_off;
* src/osdi/osdi.h, "Reference of a stored quantity"): q - r is the result,
* a sawtooth between 0 and the modulus, and that is the size the tolerance
* is for.
*
* idtref-idtmod.cir is a phase accumulator, 1e6 V(in) cycles per second
* with V(in) = 1 + 0.5 sin(2 pi 100 kHz t), so 10 cycles in a period of
* the modulation. Two windows of two such periods: the first 20 cycles,
* where the unknown is 0 to 20, and the 20 cycles behind 1 ms, where it is
* 1000 to 1020. The phase is measured against the closed form
*   f0 t + f0 0.5 / (2 pi fm) (1 - cos(2 pi fm t))
* in cycles, to within half a cycle. The check is the one of the long-run
* suite of the compiler. A phase is never set back: an offset that it has
* gathered stays in it with any step control, and that offset is the mean
* of the error in a window. So what is compared is the rms error about
* that mean: in the late window at most 2 times that of the early one,
* with at least half as many timepoints. A window with fewer than 3
* timepoints has no error about a mean and fails on the timepoints.
*
* A loader that takes the tolerance from the unknown has 75 timepoints and
* 1.6e-3 cycles in the first 20 cycles, 15 timepoints and 3.7e-2 cycles
* behind 1 ms. That suite measured 86 and 80 timepoints per 10 cycles and
* 2.6e-4 and 2.5e-4 cycles with a prototype that takes it from q - r.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-idtmod.cir
* Defined before the analysis, so that they are not vectors of its plot,
* and each with a value that fails: a 'let' whose right side cannot be
* evaluated leaves its vector as it was, and a check on a vector that does
* not exist would pass.
let ran = 0
let tend = 0
let np1 = 0
let np2 = 0
let dev1 = 1e30
let dev2 = 1e30
let uhi1 = 1e30
let ulo2 = 0
tran 10u 1020.5u 0 10u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let n = length(time)
let tend = time[n - 1]
if tend < 1020.49e-6
  echo "ERROR: the transient ended at $&tend s, not at 1020.5 us"
  quit 1
end
let ix = vector(n)
let unk = v(n1#implicit_equation_0)
let f0 = 1e6
let fm = 1e5
* the phase in cycles, and what the accumulator is off by
let want = f0 * time + f0 * 0.5 / (2 * pi * fm) * (1 - cos(2 * pi * fm * time))
let off = v(ph) - want

* --- the first 20 cycles ----------------------------------------------------
let win = (time gt 0) and (time le 20u)
let np1 = n * mean(win)
* to within half a cycle of the first timepoint of the window
let i0 = vecmin(ix + n * (1 - win))
let d = off - off[i0]
let d = d - floor(d + 0.5)
let m1 = n * mean(d * win) / np1
let dev1 = sqrt(n * mean((d - m1) * (d - m1) * win) / np1)
let uhi1 = vecmax(abs(unk) * win)
echo "INFO: the first 20 cycles: $&np1 timepoints, rms error about its mean $&dev1 cycles; the unknown is up to $&uhi1"

* --- the 20 cycles behind 1 ms ----------------------------------------------
let win = (time gt 1000u) and (time le 1020u)
let np2 = n * mean(win)
if np2 < 3
  echo "ERROR: $&np2 timepoints in the 20 cycles behind 1 ms ($&np1 in the first 20): the late window is not resolved"
  quit 1
end
let i0 = vecmin(ix + n * (1 - win))
let d = off - off[i0]
let d = d - floor(d + 0.5)
let m2 = n * mean(d * win) / np2
let dev2 = sqrt(n * mean((d - m2) * (d - m2) * win) / np2)
let ulo2 = vecmin(abs(unk) + 1e30 * (1 - win))
echo "INFO: the 20 cycles behind 1 ms: $&np2 timepoints, rms error about its mean $&dev2 cycles; the unknown is at least $&ulo2"

* --- the circuit is what this test assumes ---------------------------------
if uhi1 > 21 or ulo2 < 999
  echo "ERROR: the unknown is up to $&uhi1 in the first window and at least $&ulo2 in the late one, expected up to 20 and at least 1000; the circuit is not what this test assumes"
  quit 1
end
if np1 < 40 or dev1 > 5e-3
  echo "ERROR: the first 20 cycles have $&np1 timepoints and an rms error of $&dev1 cycles about its mean, expected more than 40 and less than 5e-3: they are no measure for the late ones"
  quit 1
end

* --- late against early ----------------------------------------------------
let rdev = dev2 / dev1
let rnp = np2 / np1
echo "INFO: late against early: $&rdev times the rms error about the mean with $&rnp of the timepoints (allowed: at most 2 times, at least half)"
if dev2 > 2 * dev1
  echo "ERROR: the rms error about its mean is $&dev2 cycles behind 1 ms and $&dev1 cycles in the first 20 cycles, $&rdev times; allowed 2 times"
  quit 1
end
if np2 < 0.5 * np1
  echo "ERROR: the 20 cycles behind 1 ms have $&np2 timepoints and the first 20 have $&np1; at least half as many are expected"
  quit 1
end

echo "INFO: the phase behind 1000 cycles was resolved like the first cycles"
quit 0
