* a module that looks for SCHEDULES_EVENTS in the flags of eval() finds it
*
* evflag_hs.osdi is evflag.va compiled with hidden state (openvaf-r -s), by
* a compiler whose modules look at what the simulator says of itself. A
* simulator that schedules monitored events sets SCHEDULES_EVENTS in the
* flags of every eval() (src/osdi/osdi.h, above OsdiEvent). A module with
* an event that is evaluated without the flag reports that through
* osdi_log, as a warning, once per module. The loader schedules the events
* and says so, and this test holds both halves.
*
* event-flag.cir has three instances of the module on three triangles that
* are 1 V, 0.6 V and 0.3 V high. They count the rising crossings of 0.2 V,
* 0.5 V and 0.8 V: three, two and one. So the events occur.
*
* event-flag.absent has the words of the report: no line that the run
* prints may contain them. The run prints its commands too, these comments
* among them, which is why the report is not quoted here. It comes with the
* first eval() that lacks the flag, whatever the analysis, so a DC sweep
* and an ac analysis follow the transient. The older models of this
* directory were built before the compiler had the report and print
* nothing in either case.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi evflag_hs.osdi
source event-flag.cir

* --- a transient: the events occur ------------------------------------------
* defined before the analysis: they keep these values if that one leaves no
* vectors or not the one that is asked for, and a check on a vector that
* does not exist would pass
let ran = 0
let c = -1
tran 10n 6u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
let c = v(c1)[last]
if abs(c - 3) > 1e-9
  echo "ERROR: n1 has counted $&c rising crossings of 0.2 V, expected 3"
  quit 1
end
let c = v(c2)[last]
if abs(c - 2) > 1e-9
  echo "ERROR: n2 has counted $&c rising crossings of 0.5 V, expected 2"
  quit 1
end
let c = v(c3)[last]
if abs(c - 1) > 1e-9
  echo "ERROR: n3 has counted $&c rising crossings of 0.8 V, expected 1"
  quit 1
end

* --- a DC sweep and an ac analysis: their eval() calls have the flag too -----
setplot const
let ran = 0
dc vin 0 1 0.25
let ran = length(v(c1))
if abs(ran - 5) > 0.5
  echo "ERROR: the DC sweep has $&ran points, expected 5"
  quit 1
end
setplot const
let ran = 0
ac lin 3 1k 3k
let ran = length(frequency)
if abs(ran - 3) > 0.5
  echo "ERROR: the ac analysis has $&ran points, expected 3"
  quit 1
end

echo "INFO: three instances counted their events, and the module made no report of a simulator without them"
quit 0
