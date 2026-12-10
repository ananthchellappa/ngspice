* every analysis starts from fresh state, also when one setup serves several
*
* 'run' does all the analyses of a deck after one setup of the circuit, a DC
* sweep before a transient. A module keeps its variables from one point of
* the sweep to the next (above-dc.cmd), so the sweep ends with them set; the
* transient must not start from that. The variables of a module are what
* the setup made them when an analysis starts, whether or not the module
* assigns them under @(initial_step).
*
* above-run.cir: the sample and hold of the LRM counts its events and has
* no @(initial_step). The sweep takes its sampling input through the
* threshold: one event. In the transient the sampling input is above the
* threshold from the start: one event in the operating point, and the count
* is 1 there, not 2.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi above_hs.osdi
source above-run.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
run

* the plot of the transient is the current one: it ran last
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = length(time) - 1
let c = v(cnt)[0]
let y = v(out)[0]
if abs(c - 1) > 1e-9 or abs(y - 0.7) > 1e-9
  echo "ERROR: transient after a sweep, t = 0: $&c events and v(out) = $&y, expected 1 and 0.7: the count of the sweep was not put back"
  quit 1
end
let c = v(cnt)[last]
if abs(c - 1) > 1e-9
  echo "ERROR: transient after a sweep, at the end: $&c events, expected 1"
  quit 1
end

* and the sweep itself, the plot before it
setplot previous
let ran = length(v(cnt))
if abs(ran - 10) > 0.5
  echo "ERROR: the plot before the transient is not the sweep of 10 points"
  quit 1
end
let c = vecmax(abs(v(cnt)[0,4])) + vecmax(abs(v(cnt)[5,9] - 1))
if c > 1e-9
  echo "ERROR: the sweep did not count 0 up to 2.45 and 1 from 2.55"
  quit 1
end

echo "INFO: a transient after a DC sweep in one run started from fresh state"
quit 0
