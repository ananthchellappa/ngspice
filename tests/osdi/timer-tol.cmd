* @(timer(start, period, time_tol)): the event is within time_tol of the
* time it is due, or a warning says that it is not
*
* A timer event occurs at a timepoint, and the loader asks for one at the
* time the timer is due. It does not always get it: two breakpoints that
* would be closer together than a transient keeps them are made one, the
* earlier one. A timer that is due just behind a corner of a source then
* has no timepoint of its own, and its event occurs at the corner. That is
* early, by less than the distance at which breakpoints are merged, which
* is 6 ps in this run. The Verilog-AMS LRM (5.10.3.3) has the simulator
* place "a time point within time_tol of an event", so a module that gave a
* time_tol below what it got is told, once per event and analysis.
*
* timer-tol.cir, 'tran 100m 3', a corner of a source 5 ps before 1 s and
* another 5 ps before 2 s:
*   nx  due at 1 s, time_tol 1 ps: the event is 5 ps early. A warning names
*       nx and time_tol.
*   ny  due at 1 s, time_tol 1 ns: the same event point, inside. No warning.
*   nz  due at 2.5 s, time_tol 1 ps: on its time. No warning.
*   nw  due at 1 s, 2 s and 3 s, time_tol 1 ps: 5 ps early twice. One
*       warning, not two.
* timer-tol.expect holds the warning that has to be there, timer-tol.absent
* the ones that must not be, and timer-tol.once the one that is printed
* once.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi timertol_hs.osdi
source timer-tol.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
tran 100m 3
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = length(time) - 1

let c = abs(v(cx)[last] - 1) + abs(v(cy)[last] - 1) + abs(v(cz)[last] - 1)
if c > 1e-9
  echo "ERROR: not one event at each of the three single timers"
  quit 1
end
* the third event of nw is at the last timepoint, and its count shows one
* timepoint later
let c = v(cw)[last]
if abs(c - 2) > 1e-9
  echo "ERROR: nw: $&c events before the last timepoint, expected 2"
  quit 1
end
let off = v(tw)[last] - 2
if abs(off) < 1e-12 or abs(off) > 1e-11
  echo "ERROR: nw: its second event is $&off s from the time it is due; this test needs it outside 1 ps, at the corner 5 ps before"
  quit 1
end

* --- nx and ny: at the corner, 5 ps before the time ---------------------------
let off = v(tx)[last] - 1
if abs(off) < 1e-12 or abs(off) > 1e-11
  echo "ERROR: nx: the event is $&off s from the time it is due; this test needs it outside 1 ps, at the corner 5 ps before"
  quit 1
end
let off = v(ty)[last] - 1
if abs(off) > 1e-9
  echo "ERROR: ny: the event is $&off s from the time it is due, allowed 1e-9"
  quit 1
end

* --- nz: on its time ----------------------------------------------------------
let off = v(tz)[last] - 2.5
if abs(off) > 1e-15
  echo "ERROR: nz: the event is $&off s from the time it is due, expected 0"
  quit 1
end

echo "INFO: a timer event outside its time_tol was named in a warning, the others were not"
quit 0
