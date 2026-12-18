* a stop that is met at the timepoint where $stop suspends a transient does not stop the analysis that is given in place of that run
*
* evact_hs.osdi and stop-tran.cir: see stop-tran.cmd. $stop of the module
* suspends the transient at the timepoint of its event, the rising
* crossing of 0.5 V at 0.5 us.
*
* A stop of the command 'stop' that a row meets makes a request to stop,
* which the simulator takes where it asks whether to pause, behind the
* timepoint. Where $stop suspends the run at that timepoint it does not
* ask: the run is stopped already. The request stayed, and when the run
* was not gone on with and another analysis was given in its place, that
* one took it: 'operating point given up on an interrupt', $sim_status 1.
* An analysis that begins has no such request now
* (doc/codex/issues/0130).
*
* The transient is run to the first $stop, which gives the number of its
* rows there. It is given anew with 'stop after' that number, so that the
* stop is met at the row of the event: both are said (stop-request.expect).
* Then an operating point in place of the run, and one more.
*
* Not held here, and as it was: 'resume' in place of the operating point
* goes on with the run, which then stops once more, one timepoint later
* and without a message, before it goes on to the next event.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi evact_hs.osdi

source stop-tran.cir
* defined before the analyses, with values that fail: a check on a vector
* that does not exist would pass
let n1 = -1
let t1 = -1
let n2 = -1
let s_op1 = 1
let s_op2 = 1

tran 10n 4u
let const.n1 = length(tran1.time)
if not (const.n1 > 1)
  echo "ERROR: stop-request: the transient has $&const.n1 rows at its first suspension, expected the rows up to the event at 0.5 us"
  quit 1
end
let const.t1 = tran1.time[const.n1 - 1] - 0.5u
if not (const.t1 > 0)
  echo "ERROR: stop-request: suspended first $&const.t1 s behind 0.5 us, expected the timepoint of the event, 0 to 1 ps behind it"
  quit 1
end
if not (const.t1 < 1.001p)
  echo "ERROR: stop-request: suspended first $&const.t1 s behind 0.5 us, expected the timepoint of the event, 0 to 1 ps behind it"
  quit 1
end

set nstop = "$&const.n1"
stop after $nstop
tran 10n 4u
let const.n2 = length(tran2.time)
if const.n2 ne const.n1
  echo "ERROR: stop-request: with 'stop after $nstop' the transient is suspended with $&const.n2 rows, expected the $&const.n1 of the run without the stop: the stop is not met at the row of the event"
  quit 1
end
delete all

op
let const.s_op1 = $sim_status
if not (const.s_op1 < 1)
  echo "ERROR: stop-request: the operating point in place of the suspended run left sim_status $&const.s_op1, expected 0: it took the request to stop of the stop that was met where the run was suspended"
  quit 1
end
op
let const.s_op2 = $sim_status
if not (const.s_op2 < 1)
  echo "ERROR: stop-request: the second operating point left sim_status $&const.s_op2, expected 0"
  quit 1
end

echo "INFO: a stop that is met where the stop task suspends a transient does not stop the analysis that takes the place of that run"
quit 0
