* idt(expr, ic, assert) in a module compiled without hidden state: a late
* reset is resolved like an early one
*
* idtref_compact.osdi is idtref.va compiled without -s. The offset of
* idt(expr, ic, assert) is hidden state in such a module as well: it has
* MODULEFLAG_COMPACT and MODULEFLAG_HIDDEN_STATE both, needs accept() like
* a module with hidden state, and names the reference of its unknown in
* the same way (MODULEFLAG_REACT_REF, react_ref_off).
*
* This is idtref-lte-late.cmd for that library, check for check: the
* circuit, the two windows and the closed form are described there. The
* numbers of a loader that takes the tolerance from the unknown are the
* same in both modes: 371 timepoints and 3.2e-4 V early, 18 and 4.6e-2 V
* late.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_compact.osdi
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
