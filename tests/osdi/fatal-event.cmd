* $fatal in the statement of an event ends the transient at the event, and
* the line of ngspice behind it names the task
*
* fatalat_compact.osdi: see fatal-setup.cmd. With evt=1 its module calls
* $fatal in the statement of a timer that is due at tth. The loader runs
* the statement at the timepoint of the event, behind the solution of that
* timepoint, and returns the error of the task from there. No other method
* tries again behind it, so this is what a user sees with nothing set:
*   doAnalyses: a Verilog-A module ended the analysis with $fatal
* fatal-event.once holds that line, the line of the module and the line of
* the front end, each a whole line that is printed once; fatal-event.absent
* holds that ngspice does not call the task of a module an error of its own
* that cannot occur.
*
* fatal-event.cir: 1 V over the conductance of 1 mS, the timer due at 1 us
*   of a transient to 2 us. The transient keeps its rows before the event
*   and none behind it. The operating point of the same circuit is solved
*   in the same session: no event is due in it.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi fatalat_compact.osdi

* defined before the first analysis, with values that fail: they keep them
* if an analysis leaves no vectors
let last = 0
let ran = 0
let c = 1

* ---- fatal-event.cir ------------------------------------------------------
source fatal-event.cir
tran 0.1u 2u
let last = time[length(time) - 1]
if last < 0.5u
  echo "ERROR: fatal-event: the transient has no row near the event at 1 us (its last time is $&last)"
  quit 1
end
if last > 1.000001u
  echo "ERROR: fatal-event: the transient went on to $&last behind the event at 1 us; the fatal task in the statement of the timer did not end it"
  quit 1
end

setplot const
op
let ran = length(v(a))
if ran < 1
  echo "ERROR: fatal-event: the operating point analysis behind the ended transient did not run"
  quit 1
end
let c = abs(v(a) - 1) + abs(vin#branch + 1e-3)
if c > 1e-9
  echo "ERROR: fatal-event: the operating point is not 1 V and -1 mA (off by $&c)"
  quit 1
end

echo "INFO: the fatal task in the statement of a timer ended the transient at the event, and the operating point ran behind it"
quit 0
