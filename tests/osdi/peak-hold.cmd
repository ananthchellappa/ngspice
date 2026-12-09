* a variable that keeps its value from one timepoint to the next, and
* @(initial_step)
*
* peak.va holds the largest V(in) seen so far in 'pk', which starts at the
* parameter 'start' = 0.25, assigned under @(initial_step) and nowhere else.
* In a model compiled with hidden state the body of @(initial_step) runs only
* while the simulator says so (the INITIAL_STEP flag, set for an operating
* point), and 'pk' is carried to the next timepoint only by accept().
*
* V(in) is 0 until 2 ns, ramps to 1 V at 3 ns, stays, and is back at 0 from
* 5 ns on. So V(out) is 0.25 from the start (0 without the flag), follows the
* input from 0.25 V up, and stays at 1 V when the input has gone (0 without
* accept(), because every step starts again from a 'pk' that never moved).
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi peak_hs.osdi
source peak.cir
tran 10p 8n

meas tran a find v(out) at=1n
if abs(a - 0.25) > 1e-9
  echo "ERROR: v(out) at 1 ns is $&a, expected 0.25: @(initial_step) did not run"
  quit 1
end
meas tran a find v(out) at=2.5n
if abs(a - 0.5) > 1e-6
  echo "ERROR: v(out) at 2.5 ns is $&a, expected 0.5: the output follows a rising input"
  quit 1
end
meas tran a find v(out) at=3.5n
if abs(a - 1) > 1e-9
  echo "ERROR: v(out) at 3.5 ns is $&a, expected 1"
  quit 1
end
meas tran a find v(out) at=7n
if abs(a - 1) > 1e-9
  echo "ERROR: v(out) at 7 ns is $&a, expected 1: the peak was not kept"
  quit 1
end

echo "INFO: @(initial_step) ran at the operating point and the peak was kept"
quit 0
