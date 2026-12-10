* @(cross()): a crossing in the first step is an event, and it is late
*
* The transient loop accepts its first step without asking any device
* whether the step was too long: the truncation error is not estimated
* there, and that is the call in which the loader looks for crossings. A
* crossing inside the first step is therefore found only when the step has
* been accepted. The event occurs at that timepoint all the same, and since
* the timepoint is 0.1 ns after the crossing where 1 ps was asked for, a
* warning says so. cross-firststep.expect holds it.
*
* The second crossing, a period later, is placed like any other.
*
* The vectors are read by index, see cross-sine.cmd.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-firststep.cir
tran 10n 1.5u

let n = length(time)
let ix = vector(n)

* --- the first event: at the end of the first step ---------------------------
let c = v(cnt)[2]
if abs(c - 1) > 1e-9
  echo "ERROR: $&c events at the third timepoint, expected 1: the crossing in the first step"
  quit 1
end
let te = v(tev)[2] * 1e-6
if abs(te - time[1]) > 1e-18
  echo "ERROR: the first event is at $&te s, expected the end of the first step"
  quit 1
end

* --- the second: placed, 0 to 1 ps after its crossing ------------------------
let c = v(cnt)[n - 1]
if abs(c - 2) > 1e-9
  echo "ERROR: $&c events at the end, expected 2"
  quit 1
end
let j = vecmin(ix + n * (v(cnt) lt 1.5))
let late = v(tev)[j] - 1.00000003978874
if late < -1e-10 or late > 1.0001e-6
  echo "ERROR: the second event is $&late us after its crossing, allowed 0 to 1e-6"
  quit 1
end

echo "INFO: a crossing in the first step was an event, with a warning"
quit 0
