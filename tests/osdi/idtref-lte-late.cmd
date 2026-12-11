* idt(expr, ic, assert): a late reset is resolved like an early one
*
* The module keeps the reset out of what the simulator integrates. The
* unknown of the call is a running integral that a reset does not set back,
* and the result is the unknown minus an offset (idtref.va). A simulator
* that takes the tolerance of its truncation error from the size of what a
* module stores for a node takes it from the unknown: when that has grown
* far above the result, the time step loosens and the result is lost. The
* module therefore names a reference r for the node (MODULEFLAG_REACT_REF,
* react_ref_off; src/osdi/osdi.h, "Reference of a stored quantity"): q - r
* is the result of the call, and that is the size the tolerance is for.
*
* idtref-late.cir is a leaky integrator of 1 + 0.5 sin(2 pi 2 MHz t) with
* a time constant of 0.1 us. It is started again from 0 by a reset twice,
* and the 4.5 us behind each reset are a window. The input is the same in
* both, 13 of its periods apart; the unknown is 0.74 V to 2.05 V in the
* early one and 16002 V to 16003.3 V in the late one, where the output
* swings by 1.3 V. Each window is measured against the closed form, which
* starts at the last timepoint at which the reset is active:
*   y(t) = 1 - exp(-(t - ta)/tau) + a sin(w t - phi)
*          - a sin(w ta - phi) exp(-(t - ta)/tau)
*   phi = atan(w tau), a = 0.5 cos(phi)
* The check is the one of the long-run suite of the compiler: the rms error
* of the late window is at most 2 times that of the early one, with at
* least half as many timepoints. A loader that takes the tolerance from
* the unknown has 371 timepoints and 3.2e-4 V early, 18 and 4.6e-2 V late.
* The circuit without the 16 kV has 371 and 308 timepoints, 3.2e-4 V and
* 4.9e-4 V with that loader: nothing but the size of the unknown tells the
* two windows apart.
*
* idtref-lte-late-compact.cmd is this test for the module compiled without
* hidden state.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-late.cir
* Defined before the analysis, so that they are not vectors of its plot,
* and each with a value that fails: a 'let' whose right side cannot be
* evaluated leaves its vector as it was, and a check on a vector that does
* not exist would pass.
let ran = 0
let tend = 0
let ta = 0
let np1 = 0
let np2 = 0
let err1 = 1e30
let err2 = 1e30
let uhi1 = 1e30
let ulo2 = 0
let swing = 1e30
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
let ix = vector(n)
let tau = 1e-7
let w0 = 2 * pi * 2e6
let phi = atan(w0 * tau)
let amp = 0.5 * cos(phi)
let unk = v(n1#implicit_equation_0)

* --- the early window: 4.5 us behind the reset that ends at 1.0015 us ------
let ia = vecmax(ix * ((v(rst) gt 0.5) and (time lt 3u)))
let ta = time[ia]
if ta < 1.001e-6 or ta > 1.002e-6
  echo "ERROR: the last timepoint of the first reset is at $&ta s, expected 1.001 us to 1.002 us; the circuit is not what this test assumes"
  quit 1
end
let win = (time gt ta) and (time le ta + 4.5u)
let np1 = n * mean(win)
let dt = (time - ta) * win
let want = 1 - exp(-dt / tau) + amp * sin(w0 * time - phi) - amp * sin(w0 * ta - phi) * exp(-dt / tau)
let dv = (v(out) - want) * win
let err1 = sqrt(n * mean(dv * dv) / np1)
let ulo1 = vecmin(abs(unk) + 1e30 * (1 - win))
let uhi1 = vecmax(abs(unk) * win)
echo "INFO: early window, from $&ta s: $&np1 timepoints, rms error $&err1 V; the unknown is $&ulo1 V to $&uhi1 V"

* --- the late window: 4.5 us behind the reset that ends at 7.5015 us -------
let ia = vecmax(ix * ((v(rst) gt 0.5) and (time lt 9u)))
let ta = time[ia]
if ta < 7.501e-6 or ta > 7.502e-6
  echo "ERROR: the last timepoint of the second reset is at $&ta s, expected 7.501 us to 7.502 us; the circuit is not what this test assumes"
  quit 1
end
let win = (time gt ta) and (time le ta + 4.5u)
let np2 = n * mean(win)
if np2 < 3
  echo "ERROR: $&np2 timepoints in the 4.5 us behind the second reset ($&np1 behind the first): the late window is not resolved"
  quit 1
end
let dt = (time - ta) * win
let want = 1 - exp(-dt / tau) + amp * sin(w0 * time - phi) - amp * sin(w0 * ta - phi) * exp(-dt / tau)
let dv = (v(out) - want) * win
let err2 = sqrt(n * mean(dv * dv) / np2)
let ulo2 = vecmin(abs(unk) + 1e30 * (1 - win))
let uhi2 = vecmax(abs(unk) * win)
* the output starts from 0 in the window and is not negative
let swing = vecmax(v(out) * win)
echo "INFO: late window, from $&ta s: $&np2 timepoints, rms error $&err2 V; the unknown is $&ulo2 V to $&uhi2 V, the output swings by $&swing V"

* --- the circuit is what this test assumes ---------------------------------
if uhi1 > 3
  echo "ERROR: the unknown is up to $&uhi1 V in the early window, expected the size of the output, below 3 V"
  quit 1
end
if ulo2 < 1000 * swing
  echo "ERROR: the unknown is $&ulo2 V in the late window, expected more than 1000 times the swing of the output, which is $&swing V"
  quit 1
end
if np1 < 200 or err1 > 1e-3
  echo "ERROR: the early window has $&np1 timepoints and an rms error of $&err1 V, expected more than 200 and less than 1 mV: it is no measure for the late one"
  quit 1
end

* --- late against early ----------------------------------------------------
let rerr = err2 / err1
let rnp = np2 / np1
echo "INFO: late against early: $&rerr times the rms error with $&rnp of the timepoints (allowed: at most 2 times, at least half)"
if err2 > 2 * err1
  echo "ERROR: the rms error is $&err2 V in the late window and $&err1 V in the early one, $&rerr times; allowed 2 times"
  quit 1
end
if np2 < 0.5 * np1
  echo "ERROR: the late window has $&np2 timepoints and the early one $&np1; at least half as many are expected"
  quit 1
end

echo "INFO: a reset behind which the unknown is 1e4 times the output was resolved like the first one"
quit 0
