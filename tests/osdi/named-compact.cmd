* named events in a module without hidden state
*
* nevent_compact.osdi is nevent.va compiled without -s: the modules of
* named-tran.cmd and named-op.cmd as compact models. Such a module keeps
* nothing from one evaluation to the next, and it runs the statements
* under @(initial_step) in every evaluation. Two things follow for its
* named events (src/osdi/osdi.h, above OsdiEvent).
*
* A named event that @(initial_step) triggers is triggered in every
* evaluation. It occurs once at a point all the same, so an operating
* point ends, and it occurs at every point of a DC sweep, where the module
* with hidden state has it at the first point only: here what its
* statement samples follows the sweep.
*
* What the statement of an event assigns is in the solution of an
* operating point and of a point of a sweep, which are solved with the
* statement running, and nowhere else. In a transient the statements of
* the events run at the timepoint of the crossing, one evaluation after
* the other, and nothing is left of them at the next: every count is 0
* there. That they run shows in the timepoints that are placed, and in a
* transient that the statement of a named event ends.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi nevent_compact.osdi
source named-op.cir
* defined before each analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0

* --- op: as with hidden state ----------------------------------------------
op
let ran = length(v(s1))
if ran < 1
  echo "ERROR: the operating point was not found"
  quit 1
end
let ns = -1
let y = -1
let ns = v(s1)
let y = v(y1)
if abs(ns - 1) > 1e-9 or abs(y - 0.7) > 1e-9
  echo "ERROR: op, n1: start occurred $&ns times and sampled $&y V, expected 1 and 0.7"
  quit 1
end
let nh = -1
let y = -1
let nl = -1
let nh = v(h1)
let y = v(z1)
let nl = v(l1)
if abs(nh - 1) > 1e-9 or abs(y - 0.7) > 1e-9 or abs(nl - 1) > 1e-9
  echo "ERROR: op, n1: high occurred $&nh times and sampled $&y V, its statement with above() ran $&nl times; expected 1, 0.7 and 1"
  quit 1
end
let ns = -1
let nh = -1
let ns = v(s2)
let nh = v(h2)
if abs(ns - 1) > 1e-9 or abs(nh) > 1e-9
  echo "ERROR: op, n2: counts $&ns and $&nh, expected 1 and 0"
  quit 1
end

* --- a sweep upwards: start at every point, high at the fourth only ----------
setplot const
let ran = 0
dc vin 0.1 0.9 0.2
let ran = length(v(s1))
if abs(ran - 5) > 0.5
  echo "ERROR: sweep up, $&ran points, expected 5"
  quit 1
end
let c = 1
let c = vecmax(abs(v(s1) - 1)) + vecmax(abs(v(y1) - v(in))) + vecmax(abs(v(half) - 0.5 * v(in)))
if c > 1e-9
  echo "ERROR: sweep up, n1: start did not occur once at every point and sample V(in) there (off by $&c)"
  quit 1
end
let y = -1
let y = v(y1)[4]
if abs(y - 0.9) > 1e-9
  echo "ERROR: sweep up, n1: start sampled $&y V at the last point, expected 0.9"
  quit 1
end
let c = 1
let c = abs(v(h1)[0]) + abs(v(h1)[1]) + abs(v(h1)[2]) + abs(v(h1)[3] - 1) + abs(v(h1)[4])
if c > 1e-9
  echo "ERROR: sweep up, n1: high did not occur at 0.7 V alone: nothing is kept for the point behind it"
  quit 1
end
let y = -1
let nl = -1
let y = v(z1)[3]
let nl = v(l1)[3]
if abs(y - 0.7) > 1e-9 or abs(nl - 1) > 1e-9
  echo "ERROR: sweep up, n1 at 0.7 V: high sampled $&y V and its statement with above() ran $&nl times, expected 0.7 and 1"
  quit 1
end

* --- tran: start in the operating point, and nothing kept behind it ----------
setplot const
let ran = 0
tran 10n 1u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
let tend = time[last]
if abs(tend - 1u) > 1e-15
  echo "ERROR: tran: the transient ended at $&tend s, expected 1 us"
  quit 1
end
let ns = -1
let y = -1
let ns = v(s1)[0]
let y = v(y1)[0]
if abs(ns - 1) > 1e-9 or abs(y - 0.2) > 1e-9
  echo "ERROR: tran, n1 at time 0: start occurred $&ns times and sampled $&y V, expected 1 and 0.2"
  quit 1
end
let c = 1
let c = vecmax(abs(v(s1)[1,last])) + vecmax(abs(v(h1))) + vecmax(abs(v(l1)))
if c > 1e-9
  echo "ERROR: tran, n1: a count is not 0 behind the operating point; a module without hidden state keeps none"
  quit 1
end
let hit = 0
let hit = vecmax((time gt 0.5u) and (time le 0.5u + 1.001p))
if hit < 0.5
  echo "ERROR: tran: no timepoint within 1 ps after the crossing at 0.5 us"
  quit 1
end

* --- the chain and the ring of named-tran.cir: the timepoints end ------------
source named-tran.cir
setplot const
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: chain and ring: the transient did not run"
  quit 1
end
let last = ran - 1
let tend = time[last]
if abs(tend - 4u) > 1e-15
  echo "ERROR: chain and ring: the transient ended at $&tend s, expected 4 us"
  quit 1
end
let c = 1
let c = vecmax(abs(v(a1))) + vecmax(abs(v(b1))) + vecmax(abs(v(d1))) + vecmax(abs(v(r0))) + vecmax(abs(v(ra))) + vecmax(abs(v(rb))) + vecmax(abs(v(rs)))
if c > 1e-9
  echo "ERROR: chain and ring: a count is not 0; a module without hidden state keeps none"
  quit 1
end
let hit = 0
let hit = vecmax((time gt 0.3u) and (time le 0.3u + 1.001p)) + vecmax((time gt 2.5u) and (time le 2.5u + 1.001p))
if hit < 1.5
  echo "ERROR: chain and ring: no timepoint within 1 ps after each of the rising crossings at 0.3 us and 2.5 us"
  quit 1
end

* --- the finish task in the statement of a named event ends the transient ----
source named-finish.cir
setplot const
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: finish: the transient did not run"
  quit 1
end
let tend = time[ran - 1]
let late = tend - 0.5u
if late <= 0 or late > 1.001p
  echo "ERROR: finish: the transient ended at $&tend s; expected the timepoint of the event, 0 to 1 ps after 0.5 us"
  quit 1
end

echo "INFO: named events of a module without hidden state occurred once at a point"
quit 0
