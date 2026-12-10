* $finish in the statement of an event ends a transient at that timepoint
*
* evact_hs.osdi is evact.va compiled with hidden state (openvaf-r -s). The
* statement of its event calls $finish (act=1) or $stop (act=2). The
* Verilog-AMS LRM (9.7.1): "If $finish is called during an accepted
* iteration, then the simulator shall exit after the current solution is
* complete." Here the analysis is what exits: the timepoint of the event is
* its last one, the data up to it is kept, and the commands after the
* analysis run. A message names $finish and the instance.
*
* finish-tran.cir: $finish at the rising crossing of 0.5 V at 0.5 us, in a
*   transient of 4 us. A second run ends in the same place: nothing is left
*   of the first.
* finish-timer.cir: $finish in a timer() that is due at 1.5 us.
* finish-leak.cir: an operating point analysis at which $finish is called,
*   an ac analysis with that operating point, then a transient with uic in
*   which it is not called. The ac analysis has all its points and a line
*   says that $finish is not acted on there: a transient and a DC sweep are
*   what it ends. The transient runs to its end: what was asked for at a
*   point is for the analysis of that point.
* finish-op.cir: $finish in an above() that occurs in the operating point of
*   a transient. The transient has that one point.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi evact_hs.osdi

* ---- finish-tran.cir ------------------------------------------------------
source finish-tran.cir
let run = 1
while run <= 2
  * defined before the analysis: it stays 0 if that one leaves no vectors,
  * and a check on a vector that does not exist would pass
  setplot const
  let ran = 0
  tran 10n 4u
  let ran = length(time)
  if ran < 2
    echo "ERROR: finish-tran, run $&run: the transient did not run"
    quit 1
  end
  let tend = time[ran - 1]
  let late = tend - 0.5u
  if late <= 0 or late > 1.001p
    echo "ERROR: finish-tran, run $&run: the transient ended at $&tend s; expected the timepoint of the event, 0 to 1 ps after 0.5 us"
    quit 1
  end
  let c = v(cc)[ran - 1]
  if abs(c - 1) > 1e-9
    echo "ERROR: finish-tran, run $&run: $&c crossings of 0.25 V counted, expected 1"
    quit 1
  end
  setplot const
  let run = run + 1
end

* ---- finish-timer.cir -----------------------------------------------------
source finish-timer.cir
setplot const
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: finish-timer: the transient did not run"
  quit 1
end
let tend = time[ran - 1]
if abs(tend - 1.5u) > 1e-17
  echo "ERROR: finish-timer: the transient ended at $&tend s, expected 1.5 us, where the timer is due"
  quit 1
end
let c = v(cc)[ran - 1]
if abs(c - 1) > 1e-9
  echo "ERROR: finish-timer: $&c crossings of 0.25 V counted, expected 1"
  quit 1
end

* ---- finish-leak.cir ------------------------------------------------------
source finish-leak.cir
setplot const
let ran = 0
op
let ran = length(v(ca))
if ran < 1
  echo "ERROR: finish-leak: the operating point analysis did not run"
  quit 1
end
let c = v(ca)[0]
if abs(c - 1) > 1e-9
  echo "ERROR: finish-leak: $&c events in the operating point, expected 1"
  quit 1
end
setplot const
let ran = 0
ac lin 3 1k 3k
let ran = length(frequency)
if abs(ran - 3) > 0.5
  echo "ERROR: finish-leak: the ac analysis has $&ran points, expected 3: the finish task at its operating point is not acted on"
  quit 1
end
setplot const
let ran = 0
tran 10n 1u uic
let ran = length(time)
if ran < 2
  echo "ERROR: finish-leak: the transient has $&ran points; the finish task of the operating point analysis before it is not for this one"
  quit 1
end
let tend = time[ran - 1]
if abs(tend - 1u) > 1e-15
  echo "ERROR: finish-leak: the transient ended at $&tend s, expected 1 us"
  quit 1
end

* ---- finish-op.cir --------------------------------------------------------
source finish-op.cir
setplot const
let ran = 0
tran 10n 1u
let ran = length(time)
if abs(ran - 1) > 0.5
  echo "ERROR: finish-op: the transient has $&ran points, expected 1: the finish task was called in its operating point"
  quit 1
end
let t0 = time[0]
let c = v(ca)[0]
if abs(t0) > 0 or abs(c - 1) > 1e-9
  echo "ERROR: finish-op: the point is at $&t0 s with $&c events, expected time 0 and 1 event"
  quit 1
end

echo "INFO: the finish task in an event statement ended each transient at the point of the event"
quit 0
