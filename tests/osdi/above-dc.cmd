* @(above()): the event occurs in a DC sweep, and the module keeps its state
* from one point of the sweep to the next
*
* The Verilog-AMS LRM (5.10.3.2): "During a dc sweep, the above() function
* shall also generate an event when the expression crosses zero from below;
* however, the step size of the dc sweep is not controlled to accurately
* resolve the crossing." The first point of a sweep is an operating point,
* where the event occurs if the expression is positive. At a later point it
* occurs if the expression has crossed zero from below in the sweep: it is
* positive, and was negative when it was last not zero (cross-touch.cmd).
*
* For that to mean anything the variables of a module have to last from one
* point to the next, and @(initial_step) must run at the first point only
* (LRM, table of initial_step and final_step). peak.va, which has no event
* at all, shows the same: it holds the largest input so far.
*
* above-dc.cir: the sample and hold of the LRM samples 0.2 V(smpl), with a
* threshold of 2.5 V on V(smpl); a detector with @(initial_step) watches the
* same threshold; the peak detector sees 4 (s - 2.05)(2.95 - s) / 0.81,
* which is 0 at both ends of the sweep and 0.98765 at 2.45 and 2.55.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi above_hs.osdi
osdi peak_hs.osdi
source above-dc.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0

* --- up: 2.05, 2.15 .. 2.95. The event at 2.55, the sixth point -------------
dc vs 2.05 2.95 0.1
let ran = length(v(out))
if abs(ran - 10) > 0.5
  echo "ERROR: sweep up, $&ran points, expected 10"
  quit 1
end
let c = vecmax(abs(v(cnt)[0,4])) + vecmax(abs(v(out)[0,4])) + vecmax(abs(v(cd)[0,4])) + vecmax(abs(v(lvl)[0,4]))
if c > 1e-9
  echo "ERROR: sweep up, an event at a point below the threshold"
  quit 1
end
let c = v(cnt)[5]
let y = v(out)[5]
if abs(c - 1) > 1e-9 or abs(y - 0.51) > 1e-9
  echo "ERROR: sweep up, at 2.55: $&c events and v(out) = $&y, expected 1 and 0.51, in the solution of that point"
  quit 1
end
let c = vecmax(abs(v(cnt)[5,9] - 1))
let y = vecmax(abs(v(out)[5,9] - 0.51))
if c > 1e-9 or y > 1e-9
  echo "ERROR: sweep up, after the event: the count or the held value did not stay (off by $&c and $&y)"
  quit 1
end
let c = vecmax(abs(v(cd)[5,9] - 1)) + vecmax(abs(v(lvl)[5,9] - 1)) + vecmax(abs(v(vev)[5,9] - 0.05))
if c > 1e-9
  echo "ERROR: sweep up, detector with @(initial_step): what its event assigned at 2.55 did not stay; initial_step is for the first point only"
  quit 1
end
let y = v(opk)[0]
if abs(y - 0.25) > 1e-9
  echo "ERROR: sweep up, peak detector at the first point: $&y, expected 0.25 from @(initial_step)"
  quit 1
end
let y = v(opk)[9]
if abs(y - 0.8 / 0.81) > 1e-9
  echo "ERROR: sweep up, peak detector at the last point: $&y, expected 0.98765, the largest input of the sweep"
  quit 1
end

* --- down: 2.95, 2.85 .. 2.05. The event at the first point, none after it --
dc vs 2.95 2.05 -0.1
let c = vecmax(abs(v(cnt) - 1)) + vecmax(abs(v(cd) - 1))
let y = vecmax(abs(v(out) - 0.59)) + vecmax(abs(v(vev) - 0.45))
if c > 1e-9 or y > 1e-9
  echo "ERROR: sweep down: one event at the first point and none after it expected (counts off by $&c, values by $&y)"
  quit 1
end

* --- below the threshold all the way: no event ------------------------------
dc vs 2.05 2.45 0.1
let c = vecmax(abs(v(cnt))) + vecmax(abs(v(cd)))
if c > 1e-9
  echo "ERROR: sweep below the threshold: an event occurred"
  quit 1
end

* --- a point exactly on the threshold: 2, 2.5, 3. Zero is not positive, and
* --- an expression that is zero has not crossed: the event is at 3. One
* --- that touches zero from above and goes up again has not crossed either.
dc vs 2 3 0.5
let ran = length(v(cnt))
if abs(ran - 3) > 0.5 or abs(v(smpl)[1] - 2.5) > 0
  echo "ERROR: sweep through the threshold: not three points with the second exactly on 2.5"
  quit 1
end
let c = abs(v(cnt)[0]) + abs(v(cnt)[1]) + abs(v(cnt)[2] - 1) + abs(v(out)[2] - 0.6)
if c > 1e-9
  echo "ERROR: sweep with a point on the threshold: the sample and hold did not count 0, 0, 1 and hold 0.6"
  quit 1
end
let c = abs(v(ct)[0] - 1) + abs(v(ct)[1] - 1) + abs(v(ct)[2] - 1)
if c > 1e-9
  echo "ERROR: an expression that is positive, zero and positive again: not one event, at the first point"
  quit 1
end

* --- the first point on the threshold: no event there, and the event when
* --- the expression leaves it upwards ------------------------------------------
dc vs 2.5 3 0.5
let c = abs(v(cnt)[0]) + abs(v(cnt)[1] - 1)
if c > 1e-9
  echo "ERROR: sweep that starts on the threshold: the sample and hold did not count 0, 1"
  quit 1
end

* --- and the same as the inner one of two sweeps: the second time it starts
* --- on the threshold it has no sign either, whatever the first one left -----
dc vs 2.5 3 0.5 vx 0 1 1
let ran = length(v(cnt))
if abs(ran - 4) > 0.5
  echo "ERROR: nested sweep from the threshold, $&ran points, expected 4"
  quit 1
end
let c = abs(v(cnt)[0]) + abs(v(cnt)[1] - 1) + abs(v(cnt)[2]) + abs(v(cnt)[3] - 1)
if c > 1e-9
  echo "ERROR: nested sweep that starts on the threshold: the sample and hold did not count 0, 1 in each of the two inner sweeps"
  quit 1
end

* --- a sweep inside a sweep: the inner one starts over for every value of
* --- the outer one, from fresh state and with @(initial_step) at its first
* --- point -------------------------------------------------------------------
dc vs 2.45 2.65 0.1 vx 0 1 1
let ran = length(v(cd))
if abs(ran - 6) > 0.5
  echo "ERROR: nested sweep, $&ran points, expected 6"
  quit 1
end
let c = abs(v(cd)[0]) + abs(v(cd)[1] - 1) + abs(v(cd)[2] - 1) + abs(v(cd)[3]) + abs(v(cd)[4] - 1) + abs(v(cd)[5] - 1)
if c > 1e-9
  echo "ERROR: nested sweep: the detector did not count 0, 1, 1 in each of the two inner sweeps"
  quit 1
end
* the sample and hold assigns nothing under @(initial_step): its count is put
* back by the simulator
let c = abs(v(cnt)[0]) + abs(v(cnt)[1] - 1) + abs(v(cnt)[2] - 1) + abs(v(cnt)[3]) + abs(v(cnt)[4] - 1) + abs(v(cnt)[5] - 1)
if c > 1e-9
  echo "ERROR: nested sweep: the sample and hold did not count 0, 1, 1 in each of the two inner sweeps"
  quit 1
end

echo "INFO: above() events occurred in DC sweeps, and the modules kept their state from point to point"
quit 0
