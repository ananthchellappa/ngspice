* a transition() whose input changes at a timepoint at which a named event
* occurs
*
* nevent_hs.osdi: see named-tran.cmd. A timepoint at which a named event
* occurs has two evaluations or more, one behind the other, and the module
* is accepted between them: the second starts from what the first assigned.
* The accept() of a module also says which of its transition() calls have a
* new input, and it says so once: the next accept() of the same timepoint
* finds the input as the one before left it and reports no change. So what
* accept() reports is read behind each of them, and each is given the step
* that led to the timepoint; with a step of 0 it reports no change at all
* (src/osdi/osdi.h, above OsdiEvent).
*
* named-transition.cir has two triangles on V(in), which rises through
* 0.4 V at 0.4 us and at 2.4 us and falls through it at 1.6 us and at
* 3.6 us.
*   - In n1 the statement of a crossing sets a level, 1 on the way up and
*     0 on the way down, and triggers a named event. v(o1) is the
*     transition() of that level, with a rise of 100 ns and a fall of
*     60 ns: its change is reported by the accept() between the two
*     evaluations.
*   - The statement of the named event counts and sets a second level,
*     twice the first. v(d1) is the transition() of that one, 30 ns late:
*     its change is reported by the last accept() of the timepoint.
*   - n2 is the same module without the named event: the statement of the
*     crossing does it all, in one evaluation.
* The outputs of the two are the same waveforms. A loader that looks at
* what accept() reports only when the events of a timepoint are done
* leaves v(o1) at 0 V, and one that accepts with a step of 0 between the
* evaluations has it jump.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi nevent_hs.osdi
source named-transition.cir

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

* --- with and without the named event: the same waveforms -----------------
let top = 0
let top = vecmax(v(o2))
if abs(top - 1) > 1e-9
  echo "ERROR: v(o2), without a named event, has a maximum of $&top V, expected 1"
  quit 1
end
let d = 1
let d = vecmax(abs(v(o1) - v(o2)))
if d > 1e-9
  echo "ERROR: v(o1) is up to $&d V off v(o2): the change that the statement of a crossing made is not taken from the accept() that follows it"
  quit 1
end
let top = 0
let top = vecmax(v(d2))
if abs(top - 2) > 1e-9
  echo "ERROR: v(d2), without a named event, has a maximum of $&top V, expected 2"
  quit 1
end
let d = 1
let d = vecmax(abs(v(d1) - v(d2)))
if d > 1e-9
  echo "ERROR: v(d1) is up to $&d V off v(d2): the change that the statement of the named event made is not taken from the last accept() of the timepoint"
  quit 1
end

* --- v(o1): 100 ns up from the crossing at 0.4 us, 60 ns down from the one
* --- at 1.6 us. The event is up to 1 ps behind its crossing ----------------
let c = 1
let c = vecmax(abs(v(o1) * (time le 0.39u)))
if c > 1e-9
  echo "ERROR: v(o1) has left 0 V before the first crossing at 0.4 us"
  quit 1
end
let r50 = -1
meas tran r50 when v(o1)=0.5 rise=1
let late = r50 - 0.45u
if late < -0.1p or late > 1.1p
  echo "ERROR: v(o1) rises through 0.5 V at $&r50 s, expected 0 to 1 ps after 0.45 us: a rise of 100 ns from the timepoint of the crossing"
  quit 1
end
let v1 = -1
meas tran v1 find v(o1) at=1u
if abs(v1 - 1) > 1e-9
  echo "ERROR: v(o1) at 1 us is $&v1, expected 1"
  quit 1
end
let f50 = -1
meas tran f50 when v(o1)=0.5 fall=1
let late = f50 - 1.63u
if late < -0.1p or late > 1.1p
  echo "ERROR: v(o1) falls through 0.5 V at $&f50 s, expected 0 to 1 ps after 1.63 us: a fall of 60 ns from the timepoint of the crossing"
  quit 1
end
let v2 = -1
meas tran v2 find v(o1) at=2u
if abs(v2) > 1e-9
  echo "ERROR: v(o1) at 2 us is $&v2, expected 0"
  quit 1
end

* --- v(d1): twice the level, 30 ns behind ---------------------------------
let c = 1
let c = vecmax(abs(v(d1) * (time le 0.42u)))
if c > 1e-9
  echo "ERROR: v(d1) has left 0 V less than 30 ns after the first crossing at 0.4 us"
  quit 1
end
let r50 = -1
meas tran r50 when v(d1)=1 rise=1
let late = r50 - 0.48u
if late < -0.1p or late > 1.1p
  echo "ERROR: v(d1) rises through 1 V at $&r50 s, expected 0 to 1 ps after 0.48 us: 30 ns of delay and half of a rise of 100 ns"
  quit 1
end
let v1 = -1
meas tran v1 find v(d1) at=1u
if abs(v1 - 2) > 1e-9
  echo "ERROR: v(d1) at 1 us is $&v1, expected 2: the statement of the named event reads the level that the statement of the crossing set"
  quit 1
end
let f50 = -1
meas tran f50 when v(d1)=1 fall=1
let late = f50 - 1.66u
if late < -0.1p or late > 1.1p
  echo "ERROR: v(d1) falls through 1 V at $&f50 s, expected 0 to 1 ps after 1.66 us: 30 ns of delay and half of a fall of 60 ns"
  quit 1
end

echo "INFO: transition() ramped from the timepoints of four named events as it does without them"
quit 0
