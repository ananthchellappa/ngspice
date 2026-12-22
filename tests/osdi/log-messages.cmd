* what a module prints comes out whole and once, behind the prefix of its level
*
* A display task of a module ($strobe, $display, $write, $debug, $info,
* $warning, $error) formats its message and hands it to the osdi_log
* callback of the loader, which prints it behind "OSDI", the level and the
* name of the instance. logmsg_hs.osdi is logmsg.va compiled with hidden
* state (openvaf-r -s). The head of logmsg.va lists the forms of message it
* has and says which one arrives as a format string that could not be
* formatted.
*
* The tasks stand in the statement of a timer() event. The loader runs that
* statement once, on the timepoint it has accepted for the event, so each
* message is printed once whatever the number of iterations and of
* timepoints is. A task in the analog block itself is run in every
* iteration of every timepoint, the discarded ones too: $debug, $info,
* $warning and $error would print in each of them, and $strobe, $display
* and $write once for each accepted timepoint (display-accept-tran.cmd).
* log-messages.cir
* has two instances, n1 with its event at 1 us and n2 with its event at
* 2 us. V(c1) and V(c2) count the events: a line that is there twice beside
* a count of one is the doing of the callback.
*
* log-messages.once holds the lines: each has to be printed, whole, on
* exactly one line. log-messages.expect holds the one line that both
* instances print alike.
*
* osdi_log also frees the message, which the module allocated for it. That
* does not show in what is printed, and this test passes on a loader that
* leaks every message; README says how the leak is looked for with
* valgrind. The format string that could not be formatted is no allocation,
* and a loader that frees that one too does not live through this run.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* A transient that takes a quarter of a second of processor time reports
* how far it is, on a line without an end, and what is printed next is then
* not at the start of a line. A run under valgrind is that slow.
set norefvalue
osdi logmsg_hs.osdi
source log-messages.cir

* defined before the analysis: they keep these values if that one leaves no
* vectors or not the one that is asked for, and a check on a vector that
* does not exist would pass
let ran = 0
let c = -1
tran 0.1u 3u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
* no task of the module ends the analysis
let c = time[last]
if abs(c - 3e-6) > 1e-12
  echo "ERROR: the transient ended at $&c s, expected 3e-06"
  quit 1
end
let c = v(c1)[last]
if abs(c - 1) > 1e-9
  echo "ERROR: n1 has had $&c events, expected 1"
  quit 1
end
let c = v(c2)[last]
if abs(c - 1) > 1e-9
  echo "ERROR: n2 has had $&c events, expected 1"
  quit 1
end

echo "INFO: two instances had one event each and the transient ran to its end"
quit 0
