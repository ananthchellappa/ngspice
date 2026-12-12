* @(initial_step) in a module that is compiled with -s and keeps nothing
*
* A module compiled with -s runs the statement under @(initial_step) only
* in an evaluation that is told INITIAL_STEP, with a variable that keeps
* its value or without one. The loader told only a module with hidden
* state, so in one without it the statement never ran.
*
* initstep_hs.osdi is initstep.va compiled with -s. istep, n1 of
* initstep.cir, has no hidden state and no event; istepk, n2, is the same
* with a variable that keeps the largest input, V(pk). Under
* @(initial_step) both double their gain for that evaluation and print a
* line. So V(o1) and V(o2) are 2 V(in) at a point that was solved with the
* statement running, and V(in) at every other one.
*
* What is held: the statement runs while the first point of an analysis is
* solved and at no later one. That is the operating point of 'op', of a
* transient and of an ac analysis, which is also linearized with it, and
* the first point of a DC sweep, of a second sweep, and of the inner sweep
* each time it starts over. It is so again in the analysis after another
* and after 'reset'. V(o1) is V(o2) throughout.
*
* The lines. n1 prints without an end of line and n2, which is evaluated
* behind it, with one. An evaluation of the circuit in which both ran the
* statement prints one line with both, initstep-nostate.expect. One in
* which only one of them ran it prints something else, and
* initstep-nostate.absent has every form of that: so the two print the
* same number of lines, in every analysis here. It also has a line with a
* time other than 0.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far an analysis is has no end either
set norefvalue
osdi initstep_hs.osdi
source initstep.cir
* defined before each analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0

* --- tran: the operating point, and no timepoint behind it -----------------
tran 100n 1u
let ran = length(time)
if ran < 3
  echo "ERROR: tran: the transient did not run"
  quit 1
end
let last = ran - 1
let a = -1
let a = v(o1)[0]
if abs(a - 1) > 1e-9
  echo "ERROR: tran: v(o1) at time 0 is $&a, expected 1, which is 2 V(in): @(initial_step) did not run in the operating point"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1)[1,last] - v(in)[1,last]))
if c > 1e-9
  echo "ERROR: tran: v(o1) is not V(in) behind the operating point (off by $&c): @(initial_step) ran at a later timepoint"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1) - v(o2)))
if c > 1e-9
  echo "ERROR: tran: v(o1) is not v(o2), the output of the twin with hidden state (off by $&c)"
  quit 1
end
* the input is back at 0.2 V: the twin is a module with hidden state
let a = -1
let a = v(pk)[last]
if abs(a - 1) > 1e-6
  echo "ERROR: tran: the twin holds $&a V at the end, expected the peak of 1 V"
  quit 1
end

* --- op, the analysis after another ----------------------------------------
setplot const
let ran = 0
op
let ran = length(v(o1))
if ran < 1
  echo "ERROR: the operating point was not found"
  quit 1
end
let a = -1
let b = -1
let a = v(o1)
let b = v(o2)
if abs(a - 1) > 1e-9 or abs(b - 1) > 1e-9
  echo "ERROR: op: v(o1) is $&a and v(o2) is $&b, expected 1 for both, which is 2 V(in)"
  quit 1
end

* --- a sweep upwards: the first point only ---------------------------------
setplot const
let ran = 0
dc vin 0.1 0.9 0.2
let ran = length(v(o1))
if abs(ran - 5) > 0.5
  echo "ERROR: sweep up, $&ran points, expected 5"
  quit 1
end
let a = -1
let a = v(o1)[0]
if abs(a - 0.2) > 1e-9
  echo "ERROR: sweep up: v(o1) at the first point is $&a, expected 0.2: @(initial_step) did not run there"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1)[1,4] - v(in)[1,4]))
if c > 1e-9
  echo "ERROR: sweep up: v(o1) is not V(in) at the later points (off by $&c): @(initial_step) is for the first point of a sweep"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1) - v(o2)))
if c > 1e-9
  echo "ERROR: sweep up: v(o1) is not v(o2), the output of the twin (off by $&c)"
  quit 1
end

* --- a second sweep, downwards: it has a first point of its own ------------
setplot const
let ran = 0
dc vin 0.9 0.1 -0.2
let ran = length(v(o1))
if abs(ran - 5) > 0.5
  echo "ERROR: sweep down, $&ran points, expected 5"
  quit 1
end
let a = -1
let a = v(o1)[0]
if abs(a - 1.8) > 1e-9
  echo "ERROR: sweep down: v(o1) at the first point is $&a, expected 1.8: the sweep before it is not over for the instance"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1)[1,4] - v(in)[1,4])) + vecmax(abs(v(o1) - v(o2)))
if c > 1e-9
  echo "ERROR: sweep down: v(o1) is not V(in) at the later points, or not v(o2) (off by $&c)"
  quit 1
end

* --- two sources: the inner sweep starts over, at the points 0 and 3 -------
setplot const
let ran = 0
dc vin 0.1 0.5 0.2 vb 0 1 1
let ran = length(v(o1))
if abs(ran - 6) > 0.5
  echo "ERROR: nested sweep, $&ran points, expected 6"
  quit 1
end
let c = 1
let c = abs(v(o1)[0] - 0.2) + abs(v(o1)[3] - 0.2)
if c > 1e-9
  echo "ERROR: nested sweep: v(o1) is not 0.2 at the first point of each inner sweep (off by $&c)"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1)[1,2] - v(in)[1,2])) + vecmax(abs(v(o1)[4,5] - v(in)[4,5])) + vecmax(abs(v(o1) - v(o2)))
if c > 1e-9
  echo "ERROR: nested sweep: v(o1) is not V(in) at the later points, or not v(o2) (off by $&c)"
  quit 1
end

* --- ac: the operating point and its linearization -------------------------
setplot const
let ran = 0
ac lin 1 1k 1k
let ran = length(v(o1))
if ran < 1
  echo "ERROR: the ac analysis did not run"
  quit 1
end
let a = -1
let b = -1
let a = mag(v(o1)[0])
let b = mag(v(o2)[0])
if abs(a - 2) > 1e-9 or abs(b - 2) > 1e-9
  echo "ERROR: ac: the gains are $&a and $&b, expected 2 for both: the operating point is linearized with @(initial_step)"
  quit 1
end

* --- after 'reset' ---------------------------------------------------------
reset
setplot const
let ran = 0
tran 100n 1u
let ran = length(time)
if ran < 3
  echo "ERROR: after reset: the transient did not run"
  quit 1
end
let last = ran - 1
let a = -1
let a = v(o1)[0]
if abs(a - 1) > 1e-9
  echo "ERROR: after reset: v(o1) at time 0 is $&a, expected 1"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1)[1,last] - v(in)[1,last])) + vecmax(abs(v(o1) - v(o2)))
if c > 1e-9
  echo "ERROR: after reset: v(o1) is not V(in) behind the operating point, or not v(o2) (off by $&c)"
  quit 1
end

echo "INFO: @(initial_step) of a module without hidden state ran at the first point of every analysis and nowhere else"
quit 0
