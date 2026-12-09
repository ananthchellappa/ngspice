* transition() that is interrupted before it ends (Verilog-AMS LRM 4.5.8)
*
* When the input changes while the output is still moving, the output goes
* on from where it is, with the slope of a full transition from an origin to
* the new target: the origin of the interrupted transition if the new one
* goes the same way, and the target of the interrupted one if it turns back.
*
* tr = 1 ns, tf = 2 ns, td = 0. The staircase of quant-interrupt.cir crosses
* a threshold at each of the times below; the output is piecewise linear
* between these corners:
*
*      t/ns    V      what happens
*      1       0      0 -> 1, runs to the end                 1 V/ns
*      2       1
*      4       1      1 -> 0, runs to the end                -0.5 V/ns
*      6       0
*      8       0      0 -> 1
*      8.5     0.5    interrupted by 1 -> 2, same way:
*                     origin 0, slope (2 - 0)/tr              2 V/ns
*      9.25    2
*     11       2      2 -> 1                                 -0.5 V/ns
*     12       1.5    interrupted by 1 -> 0, same way:
*                     origin 2, slope (0 - 2)/tf             -1 V/ns
*     13.5     0
*     15       0      0 -> 1
*     15.5     0.5    interrupted by 1 -> 0, turns back:
*                     origin 1, slope (0 - 1)/tf             -0.5 V/ns
*     16.5     0
*     18       0      0 -> 1, runs to the end
*     19       1
*     21       1      1 -> 0                                 -0.5 V/ns
*     22       0.5    interrupted by 0 -> 1, turns back:
*                     origin 0, slope (1 - 0)/tr              1 V/ns
*     22.5     1
*
* A change takes effect at the first accepted timepoint after its crossing,
* which is at most 0.5 ps late (the edge is 1 ps wide and ends on a
* breakpoint). On the steepest slope that is 1 mV, and an interruption that
* is 0.5 ps late moves the corner after it by as much again, so values on a
* slope are asserted to 3 mV. Values after a corner are asserted to 1 uV:
* they say that the output has arrived, which is what tells the slopes above
* from a transition that starts over from the current value.
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi quant_hs.osdi
source quant-interrupt.cir
tran 10p 25n

* --- two transitions that run to the end -----------------------------------
meas tran a find v(out) at=1.5n
if abs(a - 0.5) > 3e-3
  echo "ERROR: v(out) at 1.5 ns is $&a, expected 0.5 (rise 0 -> 1)"
  quit 1
end
meas tran a find v(out) at=3n
if abs(a - 1) > 1e-6
  echo "ERROR: v(out) at 3 ns is $&a, expected 1"
  quit 1
end
meas tran a find v(out) at=5n
if abs(a - 0.5) > 3e-3
  echo "ERROR: v(out) at 5 ns is $&a, expected 0.5 (fall 1 -> 0)"
  quit 1
end
meas tran a find v(out) at=7n
if abs(a) > 1e-6
  echo "ERROR: v(out) at 7 ns is $&a, expected 0"
  quit 1
end

* --- a rise interrupted by a rise ------------------------------------------
meas tran a find v(out) at=8.25n
if abs(a - 0.25) > 3e-3
  echo "ERROR: v(out) at 8.25 ns is $&a, expected 0.25 (rise 0 -> 1)"
  quit 1
end
meas tran a find v(out) at=9.2n
if abs(a - 1.9) > 3e-3
  echo "ERROR: v(out) at 9.2 ns is $&a, expected 1.9 (2 V/ns from 0.5 V at 8.5 ns)"
  quit 1
end
meas tran a find v(out) at=9.3n
if abs(a - 2) > 1e-6
  echo "ERROR: v(out) at 9.3 ns is $&a, expected 2: the rise ends at 9.25 ns"
  quit 1
end

* --- a fall interrupted by a fall ------------------------------------------
meas tran a find v(out) at=11.5n
if abs(a - 1.75) > 3e-3
  echo "ERROR: v(out) at 11.5 ns is $&a, expected 1.75 (fall 2 -> 1)"
  quit 1
end
meas tran a find v(out) at=13.4n
if abs(a - 0.1) > 3e-3
  echo "ERROR: v(out) at 13.4 ns is $&a, expected 0.1 (-1 V/ns from 1.5 V at 12 ns)"
  quit 1
end
meas tran a find v(out) at=13.6n
if abs(a) > 1e-6
  echo "ERROR: v(out) at 13.6 ns is $&a, expected 0: the fall ends at 13.5 ns"
  quit 1
end

* --- a rise interrupted by a fall ------------------------------------------
meas tran a find v(out) at=15.25n
if abs(a - 0.25) > 3e-3
  echo "ERROR: v(out) at 15.25 ns is $&a, expected 0.25 (rise 0 -> 1)"
  quit 1
end
meas tran a find v(out) at=16.4n
if abs(a - 0.05) > 3e-3
  echo "ERROR: v(out) at 16.4 ns is $&a, expected 0.05 (-0.5 V/ns from 0.5 V at 15.5 ns)"
  quit 1
end
meas tran a find v(out) at=16.6n
if abs(a) > 1e-6
  echo "ERROR: v(out) at 16.6 ns is $&a, expected 0: the fall ends at 16.5 ns"
  quit 1
end

* --- a fall interrupted by a rise ------------------------------------------
meas tran a find v(out) at=20n
if abs(a - 1) > 1e-6
  echo "ERROR: v(out) at 20 ns is $&a, expected 1"
  quit 1
end
meas tran a find v(out) at=21.5n
if abs(a - 0.75) > 3e-3
  echo "ERROR: v(out) at 21.5 ns is $&a, expected 0.75 (fall 1 -> 0)"
  quit 1
end
meas tran a find v(out) at=22.4n
if abs(a - 0.9) > 3e-3
  echo "ERROR: v(out) at 22.4 ns is $&a, expected 0.9 (1 V/ns from 0.5 V at 22 ns)"
  quit 1
end
meas tran a find v(out) at=22.6n
if abs(a - 1) > 1e-6
  echo "ERROR: v(out) at 22.6 ns is $&a, expected 1: the rise ends at 22.5 ns"
  quit 1
end

echo "INFO: four interrupted transitions took the slopes of LRM 4.5.8"
quit 0
