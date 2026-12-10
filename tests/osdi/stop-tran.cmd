* $stop in the statement of an event suspends a transient at that timepoint
*
* evact_hs.osdi: see finish-tran.cmd. The Verilog-AMS LRM (9.7.2): "A call
* to $stop during an accepted iteration causes simulation to be suspended at
* a converged timepoint. ... The mechanism for resuming simulation is left
* to the implementation." Here the transient returns to the command line at
* the timepoint of the event, as it does when the user interrupts it, and
* 'resume' continues it. The event has occurred; it does not occur again.
*
* stop-tran.cir: $stop at the rising crossings of 0.5 V at 0.5 us and at
*   2.5 us, in a transient of 4 us. It is suspended twice and resumed
*   twice. The data is one transient: time rises from point to point, both
*   events are counted once, and so are the two crossings of 0.25 V that
*   another instance counts.
* stop-start.cir: $stop in a timer() that is due at time 0. A transient
*   that is resumed at time 0 starts over, operating point and all, and
*   would stop there again without end. So it is suspended at the first
*   timepoint after 0, and a message says so.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi evact_hs.osdi

* ---- stop-tran.cir --------------------------------------------------------
source stop-tran.cir
* defined before the analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: stop-tran: the transient did not run"
  quit 1
end
let tend = time[ran - 1]
let late = tend - 0.5u
if late <= 0 or late > 1.001p
  echo "ERROR: stop-tran: suspended first at $&tend s; expected the timepoint of the event, 0 to 1 ps after 0.5 us"
  quit 1
end
let first = ran

resume
let ran = length(time)
let tend = time[ran - 1]
let late = tend - 2.5u
if late <= 0 or late > 1.001p
  echo "ERROR: stop-tran: suspended again at $&tend s; expected the timepoint of the second event, 0 to 1 ps after 2.5 us"
  quit 1
end

resume
let ran = length(time)
let tend = time[ran - 1]
if abs(tend - 4u) > 1e-15
  echo "ERROR: stop-tran: after the second 'resume' the transient ended at $&tend s, expected 4 us"
  quit 1
end
let d = vecmin(time[1, ran - 1] - time[0, ran - 2])
if d <= 0
  echo "ERROR: stop-tran: time does not rise from point to point through the suspensions (smallest step $&d s)"
  quit 1
end
let evs = v(cs)[ran - 1]
let evc = v(cc)[ran - 1]
if abs(evs - 2) > 1e-9 or abs(evc - 2) > 1e-9
  echo "ERROR: stop-tran: $&evs events of the instance that stops and $&evc of the other, expected 2 and 2"
  quit 1
end
let t1 = v(ts)[first] - 0.5
let t2 = v(ts)[ran - 1] - 2.5
if t1 <= 0 or t1 > 1.001e-6 or t2 <= 0 or t2 > 1.001e-6
  echo "ERROR: stop-tran: the events are $&t1 us and $&t2 us after their crossings, expected 0 to 1e-6 us"
  quit 1
end

* ---- stop-start.cir -------------------------------------------------------
source stop-start.cir
setplot const
let ran = 0
tran 10n 1u
let ran = length(time)
if ran < 2
  echo "ERROR: stop-start: $&ran points when the transient is suspended; expected the first timepoint after 0 to be there"
  quit 1
end
let tend = time[ran - 1]
if tend <= 0 or tend > 0.1u
  echo "ERROR: stop-start: suspended at $&tend s, expected the first timepoint after 0"
  quit 1
end
resume
let ran = length(time)
let tend = time[ran - 1]
let c = v(ct)[ran - 1]
if abs(tend - 1u) > 1e-15 or abs(c - 1) > 1e-9
  echo "ERROR: stop-start: after 'resume' the transient ended at $&tend s with $&c events, expected 1 us and 1 event"
  quit 1
end

echo "INFO: the stop task in an event statement suspended each transient at the point of the event"
quit 0
