* @(above()): the event occurs in an operating point
*
* above() is cross() for a rising crossing, and one thing more (Verilog-AMS
* LRM 5.10.3.2): it "also triggers during initialization or dc analysis".
* If its expression is positive when the operating point has been solved,
* the event occurs there, and what its statement assigns is part of that
* operating point. So the loader solves the point, looks at the expressions,
* and solves it again with the statements of the events that occur running.
*
* above-op.cir has, on an input of 0.7 V:
*   - the sample and hold of the LRM three times, with its sampling input
*     above, below and exactly on the threshold. Only the first has an
*     event: zero is not positive.
*   - a detector above its threshold, and the same with enable = 0.
*   - a module with two events, the second of which watches a node that the
*     statement of the first drives. It is positive only once the first has
*     occurred, and occurs at the same point.
*   - a divider whose lower arm an event switches from 1 mS to 3 mS. The
*     small-signal analysis has to be linearized in the state the operating
*     point was solved in.
*   - a module with an above() event and a timer that is due at 0. The timer
*     occurs when the first point of the transient is accepted; the above()
*     event has occurred before that, and must not be lost to it.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi above_hs.osdi
source above-op.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0

* --- op ----------------------------------------------------------------------
op
let ran = length(v(chi))
if ran < 1
  echo "ERROR: the operating point was not found"
  quit 1
end
let c = v(chi)
let y = v(ohi)
if abs(c - 1) > 1e-9 or abs(y - 0.7) > 1e-9
  echo "ERROR: op, sampling input above the threshold: $&c events and v(out) = $&y, expected 1 and 0.7"
  quit 1
end
let c = v(clo)
let y = v(olo)
if abs(c) > 1e-9 or abs(y) > 1e-9
  echo "ERROR: op, sampling input below the threshold: $&c events and v(out) = $&y, expected 0 and 0"
  quit 1
end
let c = v(ceq)
let y = v(oeq)
if abs(c) > 1e-9 or abs(y) > 1e-9
  echo "ERROR: op, sampling input on the threshold: $&c events and v(out) = $&y, expected 0 and 0"
  quit 1
end
let c = v(cd)
let y = v(ld)
if abs(c - 1) > 1e-9 or abs(y - 1) > 1e-9
  echo "ERROR: op, detector above its threshold: $&c events and level $&y, expected 1 and 1"
  quit 1
end
let t = v(td)
let x = v(vd)
if abs(t) > 1e-12 or abs(x - 0.1) > 1e-9
  echo "ERROR: op, the event ran at $&t us with V(in) - vth = $&x, expected 0 and 0.1"
  quit 1
end
let c = v(co)
let t = v(to)
if abs(c) > 1e-9 or abs(t + 1) > 1e-12
  echo "ERROR: op, detector with enable at 0: $&c events, event time $&t us, expected 0 and -1"
  quit 1
end
let c = v(c1)
let d = v(c2)
let y = v(mid)
if abs(c - 1) > 1e-9 or abs(d - 1) > 1e-9 or abs(y - 1) > 1e-9
  echo "ERROR: op, chain of two events: counts $&c and $&d, v(mid) = $&y, expected 1, 1 and 1"
  quit 1
end
let y = v(m)
if abs(y - 0.25) > 1e-9
  echo "ERROR: op, v(m) = $&y, expected 0.25: the divider with the 3 mS of the event"
  quit 1
end
let c = v(a1)
let d = v(a2)
if abs(c - 1) > 1e-9 or abs(d) > 1e-9
  echo "ERROR: op, above() and timer(): counts $&c and $&d, expected 1 and 0: a timer has no event in an operating point"
  quit 1
end

* --- ac: linearized in the state of its operating point -----------------------
ac lin 1 1k 1k
let y = vm(m)
if abs(y - 0.25) > 1e-9
  echo "ERROR: ac, |v(m)| = $&y, expected 0.25: the linearization lost the event of the operating point"
  quit 1
end

* --- tran: the event of the operating point is in the first point, and does
* --- not occur again ---------------------------------------------------------
tran 10n 250n
let last = length(time) - 1
let c = v(chi)[0]
let y = v(ohi)[0]
if abs(c - 1) > 1e-9 or abs(y - 0.7) > 1e-9
  echo "ERROR: tran, t = 0, sampling input above the threshold: $&c events and v(out) = $&y, expected 1 and 0.7"
  quit 1
end
let c = vecmax(abs(v(chi) - 1)) + vecmax(abs(v(cd) - 1)) + vecmax(abs(v(c1) - 1)) + vecmax(abs(v(c2) - 1))
if c > 1e-9
  echo "ERROR: tran, an event of the operating point is missing at a later point or occurred again"
  quit 1
end
let c = vecmax(abs(v(clo))) + vecmax(abs(v(ceq))) + vecmax(abs(v(co)))
if c > 1e-9
  echo "ERROR: tran, an event occurred that has no crossing"
  quit 1
end
let y = vecmax(abs(v(ohi) - 0.7)) + vecmax(abs(v(m) - 0.25))
if y > 1e-9
  echo "ERROR: tran, what the events of the operating point assigned did not stay"
  quit 1
end
let c = vecmax(abs(v(a1) - 1))
if c > 1e-9
  echo "ERROR: tran, above() and timer(): the above() event of the operating point was lost when the timer occurred at 0"
  quit 1
end
let c = v(a2)[0]
let d = v(a2)[last]
if abs(c) > 1e-9 or abs(d - 3) > 1e-9
  echo "ERROR: tran, above() and timer(): the timer counts $&c at 0 and $&d at the end, expected 0 and 3"
  quit 1
end

echo "INFO: above() events occurred in the operating point, and their statements are part of it"
quit 0
