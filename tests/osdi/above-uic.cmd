* @(above()) at the start of a transient with uic
*
* With uic there is no operating point: the transient starts from the
* initial conditions, and nothing is solved at t = 0. An above() event whose
* expression is positive in those initial conditions occurs there all the
* same, when the first point is accepted, the way a cross() event occurs at
* any later one: its statement runs once, on the initial conditions, and
* what it assigned is in the circuit from the first step on.
*
* The sample and hold of the LRM, with its sampling input above the
* threshold from the start (one event, the input of 0.7 V is held) and below
* it (no event).
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi above_hs.osdi
source above-uic.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
tran 1n 20n uic
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = length(time) - 1

let c = v(chi)[last]
let y = v(ohi)[last]
if abs(c - 1) > 1e-9 or abs(y - 0.7) > 1e-9
  echo "ERROR: uic, sampling input above the threshold: $&c events and v(out) = $&y at the end, expected 1 and 0.7"
  quit 1
end
let c = v(chi)[1]
let y = v(ohi)[1]
if abs(c - 1) > 1e-9 or abs(y - 0.7) > 1e-9
  echo "ERROR: uic, at the first step: $&c events and v(out) = $&y, expected 1 and 0.7"
  quit 1
end
let c = vecmax(abs(v(clo)))
let y = vecmax(abs(v(olo)))
if c > 1e-9 or y > 1e-9
  echo "ERROR: uic, sampling input below the threshold: an event occurred"
  quit 1
end

echo "INFO: above() occurred at the start of a transient with uic"
quit 0
