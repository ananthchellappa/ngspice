* named events where no time passes: in an operating point, at a point of
* a DC sweep, and at the start of a transient
*
* nevent_hs.osdi: see named-tran.cmd. A named event occurs at a point at
* which a statement that ran there triggered it, and what its own statement
* assigns is part of the solution of that point. In an operating point and
* at a point of a DC sweep the loader does what it does for above() there:
* it solves the point, looks which named events the statements have
* triggered, and solves it again with the statements of those running as
* well, until no event is new (src/osdi/osdi.h, above OsdiEvent).
*
* The module of named-op.cir has two named events.
*   - start is triggered under @(initial_step). Its statement counts and
*     samples V(in), and what it sampled drives a divider.
*   - high is triggered by the statement of an above(). Its statement
*     counts and samples V(in) too.
*   - A third statement waits for high or that above(). At a point where
*     both occur, both are in one solution, and it runs once.
* n1 has a threshold of 0.6 V and n2 one of 2 V, which V(in) never
* reaches: its high is waited for and not triggered.
*
* n3 is a module in which @(initial_step) triggers one named event and the
* statement of a timer() that is due at time 0 another. A timer has no
* event in an operating point. In a transient it occurs when the point at
* time 0 is accepted, and the instance is evaluated once more on the
* operating point for it: the statement of the first named event runs
* again in that evaluation, and is not lost to it.
*
* In a DC sweep @(initial_step) is for the first point, so start occurs
* there and nowhere else, and what it sampled stays. high occurs at the
* point at which V(in) has crossed the threshold from below.
*
* In a transient start occurs in the operating point. high occurs at the
* timepoint of the crossing, as in named-tran.cmd: there the above() occurs
* first and high behind it, in an evaluation of its own, so the statement
* that waits for either of them runs for each.
*
* named-uic.cir: with uic nothing is solved at time 0. start, which the
* evaluation of the initial conditions triggered, and the above() occur
* when the first point is accepted, and high behind them.
*
* named-uic-alone.cir: one instance, and its threshold is out of reach, so
* start is all that occurs at the start. What its statement assigned is in
* no solution yet. A timepoint follows within the time tolerance of an
* event, a thousandth of the print step here, as behind an above() or a
* timer() that occurs there.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi nevent_hs.osdi
source named-op.cir
* defined before each analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0

* --- op: V(in) is 0.7 V --------------------------------------------------------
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
let y = -1
let y = v(half)
if abs(y - 0.35) > 1e-9
  echo "ERROR: op: v(half) = $&y, expected 0.35: what the statement of start assigned is not in the solution"
  quit 1
end
let nh = -1
let y = -1
let nh = v(h1)
let y = v(z1)
if abs(nh - 1) > 1e-9 or abs(y - 0.7) > 1e-9
  echo "ERROR: op, n1: high occurred $&nh times and sampled $&y V, expected 1 and 0.7: the statement of an above() triggers it"
  quit 1
end
let nl = -1
let nl = v(l1)
if abs(nl - 1) > 1e-9
  echo "ERROR: op, n1: the statement of high or above() ran $&nl times, expected 1"
  quit 1
end
let ns = -1
let nh = -1
let nl = -1
let ns = v(s2)
let nh = v(h2)
let nl = v(l2)
if abs(ns - 1) > 1e-9 or abs(nh) > 1e-9 or abs(nl) > 1e-9
  echo "ERROR: op, n2: counts $&ns, $&nh and $&nl, expected 1, 0 and 0: start occurs, and high is not triggered below the threshold"
  quit 1
end

let ns = -1
let nt = -1
let ns = v(ks)
let nt = v(kt)
if abs(ns - 1) > 1e-9 or abs(nt) > 1e-9
  echo "ERROR: op, n3: counts $&ns and $&nt, expected 1 and 0: start occurs, and a timer has no event in an operating point"
  quit 1
end

* --- a sweep upwards: 0.1, 0.3 .. 0.9. start at the first point, high at
* --- the fourth -----------------------------------------------------------
setplot const
let ran = 0
dc vin 0.1 0.9 0.2
let ran = length(v(s1))
if abs(ran - 5) > 0.5
  echo "ERROR: sweep up, $&ran points, expected 5"
  quit 1
end
let c = 1
let c = vecmax(abs(v(s1) - 1)) + vecmax(abs(v(y1) - 0.1)) + vecmax(abs(v(half) - 0.05))
if c > 1e-9
  echo "ERROR: sweep up, n1: start did not occur once, at the first point, with 0.1 V sampled and kept (off by $&c)"
  quit 1
end
let c = 1
let c = vecmax(abs(v(h1)[0,2])) + vecmax(abs(v(z1)[0,2])) + vecmax(abs(v(l1)[0,2]))
if c > 1e-9
  echo "ERROR: sweep up, n1: high occurred at a point below the threshold"
  quit 1
end
let nh = -1
let y = -1
let nl = -1
let nh = v(h1)[3]
let y = v(z1)[3]
let nl = v(l1)[3]
if abs(nh - 1) > 1e-9 or abs(y - 0.7) > 1e-9 or abs(nl - 1) > 1e-9
  echo "ERROR: sweep up, n1 at 0.7 V: high occurred $&nh times and sampled $&y V, its statement with above() ran $&nl times; expected 1, 0.7 and 1, in the solution of that point"
  quit 1
end
let nh = -1
let y = -1
let nl = -1
let nh = v(h1)[4]
let y = v(z1)[4]
let nl = v(l1)[4]
if abs(nh - 1) > 1e-9 or abs(y - 0.7) > 1e-9 or abs(nl - 1) > 1e-9
  echo "ERROR: sweep up, n1 at 0.9 V: counts $&nh and $&nl, sample $&y V; expected 1, 1 and 0.7, what the point before left"
  quit 1
end
let c = 1
let c = vecmax(abs(v(s2) - 1)) + vecmax(abs(v(h2))) + vecmax(abs(v(l2)))
if c > 1e-9
  echo "ERROR: sweep up, n2: start did not occur once or high occurred"
  quit 1
end

* --- a sweep downwards: start and high both at the first point, 0.9 V ---------
setplot const
let ran = 0
dc vin 0.9 0.1 -0.2
let ran = length(v(s1))
if abs(ran - 5) > 0.5
  echo "ERROR: sweep down, $&ran points, expected 5"
  quit 1
end
let c = 1
let c = vecmax(abs(v(s1) - 1)) + vecmax(abs(v(y1) - 0.9)) + vecmax(abs(v(h1) - 1)) + vecmax(abs(v(z1) - 0.9)) + vecmax(abs(v(l1) - 1))
if c > 1e-9
  echo "ERROR: sweep down, n1: start and high did not both occur once, at the first point, with 0.9 V sampled (off by $&c)"
  quit 1
end

* --- tran: start in the operating point, high at the crossing at 0.5 us -------
setplot const
let ran = 0
tran 10n 1u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
let c = 1
let c = vecmax(abs(v(s1) - 1)) + vecmax(abs(v(y1) - 0.2)) + vecmax(abs(v(half) - 0.1))
if c > 1e-9
  echo "ERROR: tran, n1: start did not occur once, in the operating point, with 0.2 V sampled and kept (off by $&c)"
  quit 1
end
let c = 1
let c = vecmax(abs(v(h1) * (time le 0.49u))) + vecmax(abs(v(l1) * (time le 0.49u)))
if c > 1e-9
  echo "ERROR: tran, n1: high occurred before the crossing at 0.5 us"
  quit 1
end
let nh = -1
let late = -1
let nh = v(h1)[last]
let late = v(z1)[last] - 0.6
if abs(nh - 1) > 1e-9 or late <= 0 or late > 0.801e-6
  echo "ERROR: tran, n1: high occurred $&nh times and sampled V(in) $&late V above the threshold; expected 1 and 0 to 0.8 uV, the timepoint of the crossing"
  quit 1
end
let nl = -1
let nl = v(l1)[last]
if abs(nl - 2) > 1e-9
  echo "ERROR: tran, n1: the statement of high or above() ran $&nl times, expected 2: once for the above() and once for high, which occurs behind it"
  quit 1
end
let c = 1
let c = vecmax(abs(v(s2) - 1)) + vecmax(abs(v(h2))) + vecmax(abs(v(l2)))
if c > 1e-9
  echo "ERROR: tran, n2: start did not occur once or high occurred"
  quit 1
end

let c = 1
let c = vecmax(abs(v(ks) - 1))
if c > 1e-9
  echo "ERROR: tran, n3: start did not occur once, in the operating point, and stay counted: its statement was lost when the timer occurred at time 0"
  quit 1
end
let nt = -1
let ns = -1
let nt = v(kt)[0]
let ns = v(kt)[1]
if abs(nt) > 1e-9 or abs(ns - 1) > 1e-9
  echo "ERROR: tran, n3: the named event of the timer is counted $&nt times at time 0 and $&ns times at the first step, expected 0 and 1"
  quit 1
end
let nt = -1
let nt = v(kt)[last]
if abs(nt - 4) > 1e-9
  echo "ERROR: tran, n3: the named event of the timer occurred $&nt times, expected 4: at 0, 300 ns, 600 ns and 900 ns"
  quit 1
end

* --- tran with uic: start, the above() and high when the first point is
* --- accepted ----------------------------------------------------------------
source named-uic.cir
setplot const
let ran = 0
tran 1n 20n uic
let ran = length(time)
if ran < 2
  echo "ERROR: uic: the transient did not run"
  quit 1
end
let last = ran - 1
let c = 1
let c = vecmax(abs(v(s1)[1,last] - 1)) + vecmax(abs(v(y1)[1,last] - 0.7))
if c > 1e-9
  echo "ERROR: uic, n1: start did not occur once, with 0.7 V sampled, from the first step on (off by $&c)"
  quit 1
end
let c = 1
let c = vecmax(abs(v(h1)[1,last] - 1)) + vecmax(abs(v(z1)[1,last] - 0.7))
if c > 1e-9
  echo "ERROR: uic, n1: high did not occur once, with 0.7 V sampled, from the first step on (off by $&c)"
  quit 1
end
let c = 1
let c = vecmax(abs(v(s2)[1,last] - 1)) + vecmax(abs(v(h2)))
if c > 1e-9
  echo "ERROR: uic, n2: start did not occur once or high occurred"
  quit 1
end

let ns = -1
let nt = -1
let ns = v(ks)[1]
let nt = v(kt)[1]
if abs(ns - 1) > 1e-9 or abs(nt - 1) > 1e-9
  echo "ERROR: uic, n3: counts $&ns and $&nt at the first step, expected 1 and 1: start and the named event of the timer that is due at 0"
  quit 1
end

* --- tran with uic, a named event and nothing else at the start: a timepoint
* --- follows within the tolerance ------------------------------------------
source named-uic-alone.cir
setplot const
let ran = 0
tran 10n 1u uic
let ran = length(time)
if ran < 2
  echo "ERROR: uic, alone: the transient did not run"
  quit 1
end
let c = 1
let c = abs(v(s2)[1] - 1) + abs(v(y2)[1] - 0.7)
if c > 1e-9
  echo "ERROR: uic, alone: start did not occur once, with 0.7 V sampled, at the first step (off by $&c)"
  quit 1
end
let t1 = 1
let t1 = time[1]
if t1 > 1e-11
  echo "ERROR: uic, alone: the first timepoint behind the start is at $&t1 s, expected within 1e-11 s, the time tolerance of an event"
  quit 1
end

echo "INFO: named events occurred in an operating point, in DC sweeps and at the start of a transient, and their statements are part of the solution"
quit 0
