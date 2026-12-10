* @(cross()): what the event samples, and when the circuit sees it
*
* The statement of the event reads V(in), so what it stores shows where the
* event point is: the input moves by 1 uV in 1 ps. The stored value drives
* the output directly, without a transition().
*
* The statement runs when its timepoint is accepted, on the solution of that
* timepoint. What it assigns is therefore in the output from the next
* timepoint on, and the loader asks for that one a time_tol after the event,
* so that the output has its new value 2 ps after the crossing and does not
* drift to it over a step of whatever length.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-samplehold.cir
tran 5n 1u 0 20n

* --- nine samples, each within 1 uV above the value at the crossing ---------
let k = 0
while k < 9
  let tprobe = 150n + k * 100n
  let want = 0.105 + k * 0.1
  meas tran y find v(out) at=$&tprobe
  let over = y - want
  if over < -1e-9 or over > 1.0001e-6
    echo "ERROR: sample $&k is $&y, which is $&over above $&want; allowed 0 to 1e-6"
    quit 1
  end
  let k = k + 1
end

* --- the output holds until the event, and has the sample 3 ps after it -----
meas tran y find v(out) at=304.9n
if abs(y - 0.205) > 1.0001e-6
  echo "ERROR: v(out) is $&y just before the third clock edge, expected the second sample 0.205"
  quit 1
end
meas tran y find v(out) at=305.003n
if abs(y - 0.305) > 1.0001e-6
  echo "ERROR: v(out) is $&y 3 ps after the third clock edge, expected the third sample 0.305"
  quit 1
end

echo "INFO: the sample and hold took nine samples at the clock edges"
quit 0
