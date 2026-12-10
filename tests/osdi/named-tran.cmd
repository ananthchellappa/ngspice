* named events in a transient: a crossing triggers one, whose statement
* triggers another
*
* nevent_hs.osdi is nevent.va compiled with hidden state (openvaf-r -s).
* "event hit;" declares a named event, "-> hit;" in the statement of an
* event triggers it, and "@(hit)" waits for it (Verilog-AMS LRM 5.10.4).
* The module only says which of its named events a statement has
* triggered. The loader makes the event occur: at the timepoint of the
* statement that triggered it, once, in an evaluation of its own that
* starts from what the evaluation before it assigned (src/osdi/osdi.h,
* above OsdiEvent).
*
* named-tran.cir has two triangles on V(in). n1 has a threshold of 0.3 V:
* two rising crossings, at 0.3 us and 2.5 us, and two falling ones, at
* 1.7 us and 3.5 us.
*   - The statement of the rising crossing counts and triggers hit. Three
*     statements wait for hit, one of them before the trigger in the text
*     and one in the form without parentheses: each runs once per crossing.
*   - The first of them reads the count of the crossings and finds the
*     crossing that triggered it counted: what the statement of the
*     crossing assigned is kept before the statements of hit run. It also
*     keeps the time, which is that of the crossing's timepoint.
*   - The second triggers chain. One statement waits for chain or a
*     falling crossing: it runs four times.
*   - idle is waited for and never triggered: its statement never runs.
* n2 is the same module with a threshold of 0.8 V, which only the first
* triangle reaches: one crossing each way. Its events are its own.
* n3 has a ring, in which a triggers b and b triggers a, and an event s
* whose statement triggers s. An event occurs once at a timepoint, so each
* of them occurs once per crossing and the timepoint ends.
*
* A second transient starts from fresh state.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi nevent_hs.osdi
source named-tran.cir

* defined before the analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
let tend = time[last]
if abs(tend - 4u) > 1e-15
  echo "ERROR: the transient ended at $&tend s, expected 4 us"
  quit 1
end

* every value that is checked is set to one that fails first: a vector
* that is missing leaves it there

* --- n1 at the end: two crossings, and each statement of hit ran twice ---
let na = -1
let nb = -1
let nc = -1
let nx = -1
let na = v(a1)[last]
let nb = v(b1)[last]
let nc = v(c1)[last]
let nx = v(e1)[last]
if abs(na - 2) > 1e-9
  echo "ERROR: n1 has counted $&na rising crossings of 0.3 V, expected 2: what the statement of a crossing assigns has to be kept when the event it triggers occurs"
  quit 1
end
if abs(nb - 2) > 1e-9 or abs(nc - 2) > 1e-9 or abs(nx - 2) > 1e-9
  echo "ERROR: the three statements of hit in n1 ran $&nb, $&nc and $&nx times, expected 2 each"
  quit 1
end
let seen = -9
let seen = v(s1)[last]
if abs(seen - 2) > 1e-9
  echo "ERROR: the statement of hit read a count of $&seen crossings at the second one, expected 2: it runs behind the statement that triggers it"
  quit 1
end
let late = -1
let late = v(t1)[last] - 2.5
if late <= 0 or late > 1.001e-6
  echo "ERROR: the second hit of n1 is $&late us after the crossing at 2.5 us, expected 0 to 1e-6 us: the timepoint of the crossing"
  quit 1
end
let nd = -1
let nd = v(d1)[last]
if abs(nd - 4) > 1e-9
  echo "ERROR: the statement of chain or a falling crossing ran $&nd times in n1, expected 4"
  quit 1
end
let ni = -1
let ni = vecmax(abs(v(i1)))
if ni > 1e-9
  echo "ERROR: the statement of idle ran in n1; nothing triggers that event"
  quit 1
end

* --- n1 on the way: the counts are those of the events so far ------------
let c = 1
let c = vecmax(abs(v(a1) * (time le 0.29u))) + vecmax(abs(v(b1) * (time le 0.29u))) + vecmax(abs(v(d1) * (time le 0.29u)))
if c > 1e-9
  echo "ERROR: n1 has counted an event before the first crossing at 0.3 us"
  quit 1
end
let c = 1
let c = abs(vecmax(v(a1) * (time le 1u)) - 1) + abs(vecmax(v(b1) * (time le 1u)) - 1) + abs(vecmax(v(c1) * (time le 1u)) - 1) + abs(vecmax(v(e1) * (time le 1u)) - 1) + abs(vecmax(v(s1) * (time le 1u)) - 1)
if c > 1e-9
  echo "ERROR: at 1 us n1 has not counted one crossing and one run of each statement of hit"
  quit 1
end
let late = -1
let late = vecmax(v(t1) * (time le 1u)) - 0.3
if late <= 0 or late > 1.001e-6
  echo "ERROR: the first hit of n1 is $&late us after the crossing at 0.3 us, expected 0 to 1e-6 us"
  quit 1
end
let c = 1
let c = abs(vecmax(v(d1) * (time le 1u)) - 1) + abs(vecmax(v(d1) * (time le 2u)) - 2) + abs(vecmax(v(d1) * (time le 3u)) - 3)
if c > 1e-9
  echo "ERROR: the statement of chain or a falling crossing has not run once by 1 us, twice by 2 us and three times by 3 us in n1"
  quit 1
end

* --- n2: its own events, one crossing each way ---------------------------
let c = 1
let c = vecmax(abs(v(a2) * (time le 0.79u))) + vecmax(abs(v(b2) * (time le 0.79u))) + vecmax(abs(v(d2) * (time le 0.79u)))
if c > 1e-9
  echo "ERROR: n2 has counted an event before its crossing at 0.8 us; the events of n1 are not its own"
  quit 1
end
let na = -1
let nb = -1
let nc = -1
let nx = -1
let nd = -1
let na = v(a2)[last]
let nb = v(b2)[last]
let nc = v(c2)[last]
let nx = v(e2)[last]
let nd = v(d2)[last]
if abs(na - 1) > 1e-9 or abs(nb - 1) > 1e-9 or abs(nc - 1) > 1e-9 or abs(nx - 1) > 1e-9
  echo "ERROR: n2 has counted $&na crossings of 0.8 V and $&nb, $&nc and $&nx runs of the statements of hit, expected 1 each"
  quit 1
end
if abs(nd - 2) > 1e-9
  echo "ERROR: the statement of chain or a falling crossing ran $&nd times in n2, expected 2"
  quit 1
end
let late = -1
let late = v(t2)[last] - 0.8
if late <= 0 or late > 1.001e-6
  echo "ERROR: the hit of n2 is $&late us after the crossing at 0.8 us, expected 0 to 1e-6 us"
  quit 1
end

* --- n3: a ring and an event that triggers itself -------------------------
let n0 = -1
let na = -1
let nb = -1
let ns = -1
let n0 = v(r0)[last]
let na = v(ra)[last]
let nb = v(rb)[last]
let ns = v(rs)[last]
if abs(n0 - 2) > 1e-9
  echo "ERROR: n3 has counted $&n0 rising crossings of 0.3 V, expected 2"
  quit 1
end
if abs(na - 2) > 1e-9 or abs(nb - 2) > 1e-9
  echo "ERROR: the ring of n3: a occurred $&na times and b $&nb times, expected 2 each, once per crossing"
  quit 1
end
if abs(ns - 2) > 1e-9
  echo "ERROR: the event of n3 that triggers itself occurred $&ns times, expected 2, once per crossing"
  quit 1
end
let c = 1
let c = abs(vecmax(v(r0) * (time le 1u)) - 1) + abs(vecmax(v(ra) * (time le 1u)) - 1) + abs(vecmax(v(rb) * (time le 1u)) - 1) + abs(vecmax(v(rs) * (time le 1u)) - 1)
if c > 1e-9
  echo "ERROR: at 1 us n3 has not counted one crossing and one occurrence of each of its named events"
  quit 1
end

* --- a second transient starts from fresh state ---------------------------
setplot const
let ran = 0
tran 10n 4u
let ran = length(time)
if ran < 2
  echo "ERROR: the second transient did not run"
  quit 1
end
let last = ran - 1
let c = 1
let c = abs(v(a1)[last] - 2) + abs(v(b1)[last] - 2) + abs(v(c1)[last] - 2) + abs(v(e1)[last] - 2) + abs(v(d1)[last] - 4) + abs(v(s1)[last] - 2)
if c > 1e-9
  echo "ERROR: second transient: n1 has not counted as in the first (off by $&c)"
  quit 1
end
let c = 1
let c = abs(v(r0)[last] - 2) + abs(v(ra)[last] - 2) + abs(v(rb)[last] - 2) + abs(v(rs)[last] - 2)
if c > 1e-9
  echo "ERROR: second transient: n3 has not counted as in the first (off by $&c)"
  quit 1
end

echo "INFO: named events occurred once at the timepoint of the statement that triggered them, in a chain and in a ring"
quit 0
