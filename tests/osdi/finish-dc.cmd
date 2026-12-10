* $finish and $stop in the statement of an event of a DC sweep
*
* evact_hs.osdi: see finish-tran.cmd. above() occurs at the point of a sweep
* at which its expression has risen above zero, and at a first point at
* which it is positive (above-dc.cmd). What its statement asks for is acted
* on when that point has been solved and written.
*
* finish-dc.cir: $finish where V(in) has risen above 0.45 V.
*   - a sweep from 0 to 1 V in steps of 0.1 V ends at 0.5 V, with the event
*     in the solution of that point;
*   - a sweep from 1 V down has the event at its first point and ends there;
*   - a sweep that stays below the threshold runs to its end: nothing is
*     left of the sweeps before it;
*   - with a second source swept around it, the analysis ends at the first
*     0.5 V: $finish is for the analysis, not for the inner sweep.
* stop-dc.cir: $stop in the same place. The sweep is suspended behind 0.5 V
*   and 'resume' takes it to 1 V; the event does not occur again. A sweep
*   that is suspended behind its last point has nothing left to do when it
*   is resumed. With a second source swept around it, the sweep is
*   suspended behind the last point of each inner sweep, and the first
*   'resume' goes on with the next inner sweep from its start.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi evact_hs.osdi

* ---- finish-dc.cir --------------------------------------------------------
source finish-dc.cir
* defined before each analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
dc vin 0 1 0.1
let ran = length(v(in))
if abs(ran - 6) > 0.5
  echo "ERROR: finish-dc, sweep up: $&ran points, expected 6"
  quit 1
end
let y = v(in)[5]
let c = vecmax(abs(v(cf)[0,4])) + abs(v(cf)[5] - 1)
if abs(y - 0.5) > 1e-9 or c > 1e-9
  echo "ERROR: finish-dc, sweep up: the last point is $&y V, expected 0.5 V, with no event before it and one in its solution (off by $&c)"
  quit 1
end

setplot const
let ran = 0
dc vin 1 0 -0.1
let ran = length(v(in))
if abs(ran - 1) > 0.5
  echo "ERROR: finish-dc, sweep down: $&ran points, expected 1"
  quit 1
end
let y = v(in)[0]
let c = v(cf)[0]
if abs(y - 1) > 1e-9 or abs(c - 1) > 1e-9
  echo "ERROR: finish-dc, sweep down: the point is $&y V with $&c events, expected 1 V and 1 event"
  quit 1
end

setplot const
let ran = 0
dc vin 0 0.4 0.1
let ran = length(v(in))
if abs(ran - 5) > 0.5
  echo "ERROR: finish-dc, sweep below the threshold: $&ran points, expected 5"
  quit 1
end

setplot const
let ran = 0
dc vin 0 1 0.1 v2 0 1 1
let ran = length(v(in))
if abs(ran - 6) > 0.5
  echo "ERROR: finish-dc, two sources: $&ran points, expected 6, the first inner sweep up to 0.5 V"
  quit 1
end

* ---- stop-dc.cir ----------------------------------------------------------
source stop-dc.cir
setplot const
let ran = 0
dc vin 0 1 0.1
let ran = length(v(in))
if abs(ran - 6) > 0.5
  echo "ERROR: stop-dc: $&ran points when the sweep is suspended, expected 6"
  quit 1
end
resume
let ran = length(v(in))
if abs(ran - 11) > 0.5
  echo "ERROR: stop-dc: $&ran points after 'resume', expected 11"
  quit 1
end
let c = vecmax(abs(v(cs)[0,4])) + vecmax(abs(v(cs)[5,10] - 1))
let y = vecmax(abs(v(in) - 0.1 * vector(11)))
if c > 1e-9 or y > 1e-9
  echo "ERROR: stop-dc: after 'resume' the counts are not 0 below 0.5 V and 1 from there on (off by $&c), or the points are not 0, 0.1 .. 1 V (off by $&y)"
  quit 1
end

setplot const
let ran = 0
dc vin 0 0.5 0.1
let ran = length(v(in))
if abs(ran - 6) > 0.5
  echo "ERROR: stop-dc, event at the last point: $&ran points, expected 6"
  quit 1
end
resume
let ran = length(v(in))
if abs(ran - 6) > 0.5
  echo "ERROR: stop-dc, event at the last point: $&ran points after 'resume', expected 6 still"
  quit 1
end

setplot const
let ran = 0
dc vin 0 0.5 0.1 v2 0 1 1
let ran = length(v(in))
if abs(ran - 6) > 0.5
  echo "ERROR: stop-dc, two sources: $&ran points when the sweep is suspended, expected 6, the first inner sweep"
  quit 1
end
resume
let ran = length(v(in))
if abs(ran - 12) > 0.5
  echo "ERROR: stop-dc, two sources: $&ran points after 'resume', expected 12, both inner sweeps"
  quit 1
end
let k = vector(12)
let y = vecmax(abs(v(in) - 0.1 * (k - 6 * (k >= 6)))) + vecmax(abs(v(x) - (k >= 6)))
if y > 1e-9
  echo "ERROR: stop-dc, two sources: after 'resume' the points are not 0, 0.1 .. 0.5 V at 0 V and then at 1 V of the outer source (off by $&y)"
  quit 1
end
resume
let ran = length(v(in))
if abs(ran - 12) > 0.5
  echo "ERROR: stop-dc, two sources: $&ran points after the second 'resume', expected 12 still"
  quit 1
end

echo "INFO: the finish task ended each sweep at the point of the event, the stop task suspended it there"
quit 0
