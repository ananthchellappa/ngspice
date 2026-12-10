* $finish and $stop in the statement of a named event
*
* nevent_hs.osdi: see named-tran.cmd. In its module nevact a rising
* crossing triggers a named event, and the statement of that one calls
* $finish (act=1) or $stop (act=2). The statement of a named event is the
* statement of an event like any other: what it asks of the simulator is
* acted on at the timepoint at which the event occurs, which is that of the
* crossing (finish-tran.cmd and stop-tran.cmd have the tasks themselves).
*
* named-finish.cir: the finish task at the rising crossing of 0.5 V at
*   0.5 us, in a transient of 4 us. The transient ends there, and a second
*   one ends in the same place.
* named-stop.cir: the stop task at the rising crossings of 0.5 V at 0.5 us
*   and at 2.5 us. The transient is suspended twice and resumed twice, and
*   both events are counted once.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi nevent_hs.osdi

* ---- named-finish.cir -----------------------------------------------------
source named-finish.cir
* ran is defined before each analysis: it stays 0 if that one leaves no
* vectors, and a check on a vector that does not exist would pass
let run = 1
while run <= 2
  setplot const
  let ran = 0
  tran 10n 4u
  let ran = length(time)
  if ran < 2
    echo "ERROR: finish, run $&run: the transient did not run"
    quit 1
  end
  let tend = time[ran - 1]
  let late = tend - 0.5u
  if late <= 0 or late > 1.001p
    echo "ERROR: finish, run $&run: the transient ended at $&tend s; expected the timepoint of the event, 0 to 1 ps after 0.5 us"
    quit 1
  end
  let evc = -1
  let evc = v(cc)[ran - 1]
  if abs(evc - 1) > 1e-9
    echo "ERROR: finish, run $&run: $&evc named events of the crossings of 0.25 V counted, expected 1"
    quit 1
  end
  setplot const
  let run = run + 1
end

* ---- named-stop.cir -------------------------------------------------------
source named-stop.cir
setplot const
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: stop: the transient did not run"
  quit 1
end
let tend = time[ran - 1]
let late = tend - 0.5u
if late <= 0 or late > 1.001p
  echo "ERROR: stop: suspended first at $&tend s; expected the timepoint of the event, 0 to 1 ps after 0.5 us"
  quit 1
end

resume
let ran = length(time)
let tend = time[ran - 1]
let late = tend - 2.5u
if late <= 0 or late > 1.001p
  echo "ERROR: stop: suspended again at $&tend s; expected the timepoint of the second event, 0 to 1 ps after 2.5 us"
  quit 1
end

resume
let ran = length(time)
let tend = time[ran - 1]
if abs(tend - 4u) > 1e-15
  echo "ERROR: stop: after the second 'resume' the transient ended at $&tend s, expected 4 us"
  quit 1
end
let evs = -1
let evc = -1
let evs = v(cs)[ran - 1]
let evc = v(cc)[ran - 1]
if abs(evs - 2) > 1e-9 or abs(evc - 2) > 1e-9
  echo "ERROR: stop: $&evs named events of the instance that stops and $&evc of the other, expected 2 and 2"
  quit 1
end

echo "INFO: the finish task and the stop task in the statement of a named event ended and suspended the transient at the point of the event"
quit 0
