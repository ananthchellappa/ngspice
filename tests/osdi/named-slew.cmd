* slew() and last_crossing() at a timepoint at which a named event occurs
*
* nevent_hs.osdi: see named-tran.cmd. A timepoint at which a named event
* occurs has two evaluations or more, and the module is accepted between
* them (named-transition.cmd). slew() moves its output by no more than its
* rate times the step, starting from the output of the last accepted
* point, and the module is told the step. The evaluation behind an accept
* of the same timepoint starts from the output of that timepoint, and no
* time lies between the two: told the step that led there once more,
* slew() moves by it once more, and its output is ahead of its rate by
* that much. So the loader tells that evaluation that the step is as good
* as none (occur() in src/osdi/osdievent.c).
*
* named-slew.cir has two triangles on V(in) with slopes of 1 V/us, which
* cross 0.4 V at 0.4 us, 1.6 us, 2.4 us and 3.6 us. n1 and n2 follow them
* with slew() at 0.5 V/us, so the output is on its way at that rate at
* every crossing. In n1 a crossing triggers a named event, whose statement
* counts; in n2, the same module without the named event, the statement of
* the crossing counts. Their outputs are the same waveform, and so is the
* time that last_crossing() gives for the last rising crossing.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi nevent_hs.osdi
source named-slew.cir

* defined before the analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
let tend = time[last]
if abs(tend - 4u) > 1e-15
  echo "ERROR: the transient ended at $&tend s, expected 4 us"
  quit 1
end

* every value that is checked is set to one that fails first: a vector
* that is missing leaves it there

* --- the named event occurred at each of the four crossings ---------------
let n1 = -1
let n2 = -1
let n1 = v(c1)[last]
let n2 = v(c2)[last]
if abs(n1 - 4) > 1e-9 or abs(n2 - 4) > 1e-9
  echo "ERROR: n1 has counted $&n1 named events and n2 $&n2 crossings, expected 4 and 4"
  quit 1
end

* --- slew(): 0.5 V/us from time 0, so 0.2 V at the first crossing and
* --- 0.5 V at the top of the first triangle -------------------------------
let a = -1
meas tran a find v(s2) at=1u
if abs(a - 0.5) > 1e-6
  echo "ERROR: v(s2), without a named event, is $&a V at 1 us, expected 0.5: 0.5 V/us from time 0"
  quit 1
end
let a = -1
meas tran a find v(s1) at=1u
if abs(a - 0.5) > 1e-6
  echo "ERROR: v(s1) is $&a V at 1 us, expected 0.5: slew() has not moved at 0.5 V/us through the timepoint of the named event at 0.4 us"
  quit 1
end
let d = 1
let d = vecmax(abs(v(s1) - v(s2)))
if d > 1e-9
  echo "ERROR: v(s1) is up to $&d V off v(s2): slew() does not move at a timepoint with a named event as it does without one"
  quit 1
end

* --- last_crossing(): the rising crossings at 0.4 us and at 2.4 us -------
let a = -9
meas tran a find v(x2) at=0.2u
if abs(a + 1) > 1e-9
  echo "ERROR: v(x2) at 0.2 us is $&a, expected -1: nothing has crossed yet"
  quit 1
end
let a = -9
let a = v(x2)[last]
if abs(a - 2.4) > 1e-6
  echo "ERROR: v(x2), without a named event, ends at $&a, expected 2.4: the last rising crossing, in us"
  quit 1
end
let d = 1
let d = vecmax(abs(v(x1) - v(x2)))
if d > 1e-9
  echo "ERROR: v(x1) is up to $&d off v(x2): last_crossing() does not give the same time at a timepoint with a named event as without one"
  quit 1
end

echo "INFO: slew() and last_crossing() went through the timepoints of four named events as they do without them"
quit 0
