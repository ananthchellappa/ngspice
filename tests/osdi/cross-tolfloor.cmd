* @(cross()): an event is inside the tolerances its module gave, or a
* warning says which one it is not
*
* A transient does not take steps of any length: its smallest is 1e-11 of
* its largest, and the loader neither turns down a step shorter than 16
* times that for an event nor asks for one shorter than 4 times that. A
* module may ask for a time_tol below this. That is not out of reach: where
* a timepoint ends does not hang on how long the step to it is, as long as
* the timepoint before it is far enough away. So the tolerance the module
* gave is the one the event point is aimed at and judged by.
*
* cross-tolfloor.cir, 'tran 100m 10': the smallest step is 1 ps.
*   na  time_tol 1 ps, crossing far from any timepoint: the event is within
*       1 ps behind it. No warning.
*   nb, nc, nd  watch a crossing 2 ps behind a corner of the input, where a
*       timepoint is. The next one cannot be nearer than 4 ps, so the event
*       is 2 ps behind the crossing whatever was asked for.
*       nb asked for a time_tol of 1 ps: a warning names nb and time_tol.
*       nc asked for an expr_tol of 0.1 pV and the expression is 0.4 pV:
*          a warning names nc and expr_tol.
*       nd asked for 1 ns and 1 mV: no warning.
* cross-tolfloor.expect holds the warnings that have to be there and
* cross-tolfloor.absent the ones that must not be.
*
* The vectors are read by index, see cross-sine.cmd.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-tolfloor.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
tran 100m 10
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = length(time) - 1

let c = abs(v(ca)[last] - 1) + abs(v(cb)[last] - 1) + abs(v(cc)[last] - 1) + abs(v(cd)[last] - 1)
if c > 1e-9
  echo "ERROR: not one event at each of the four detectors"
  quit 1
end

* --- na: 1 ps asked for and met -----------------------------------------------
let late = v(ta)[last] - 0.3003 / 0.2
if late < -1e-15 or late > 1.0001e-12
  echo "ERROR: na: the event is $&late s after its crossing, allowed 0 to 1e-12"
  quit 1
end

* --- nb, nc, nd: 2 ps behind the crossing, as near as a step allows -----------
let late = v(tb)[last] - 2.500000000002
if late < 1e-12 or late > 16.0001e-12
  echo "ERROR: nb: the event is $&late s after its crossing; this test needs it outside 1 ps and no further than the 16 ps the loader says it keeps to"
  quit 1
end
let x = v(vc)[last]
if x < 1e-13 or x > 1e-11
  echo "ERROR: nc: the expression is $&x at the event; this test needs it outside 1e-13"
  quit 1
end
let late = v(td)[last] - 2.500000000002
if late < -1e-15 or late > 1e-9
  echo "ERROR: nd: the event is $&late s after its crossing, allowed 0 to 1e-9"
  quit 1
end

echo "INFO: an event below the shortest step was inside its tolerances or named in a warning"
quit 0
