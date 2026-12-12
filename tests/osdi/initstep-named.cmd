* @(initial_step) of a module without hidden state, and a named event at the
* start of a transient
*
* When the first point of a transient is accepted, an event that occurs
* there has the instance evaluated once more on the operating point, with
* INITIAL_STEP as while that was solved. A named event that the statement
* of that event triggers occurs in a further evaluation, and there
* @(initial_step) is behind the instance: its statement has run at this
* point (src/osdi/osdi.h, above OsdiEvent). A module with hidden state is
* accepted between the two evaluations. One without it has nothing to
* accept, and @(initial_step) is behind it all the same.
*
* initstep_hs.osdi is initstep.va compiled with -s. istepev, n1 of
* initstep-named.cir, has no hidden state; istepevk, n2, is the same with
* a variable that keeps its value. In both a timer that is due at time 0
* triggers the named event, and each statement prints: those of the timer
* and of @(initial_step) without an end of line, that of the named event
* with one. initstep-named.once holds the line that the start of the
* transient prints for each instance: the timer, @(initial_step) once,
* the named event. On a loader that tells the further evaluation
* INITIAL_STEP as well, n1 prints the line of @(initial_step) twice there.
*
* What the statement under @(initial_step) does to the output is as in
* initstep-nostate.cmd: 2 V(in) in the operating point, V(in) behind it.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far an analysis is has no end either
set norefvalue
osdi initstep_hs.osdi
source initstep-named.cir
* defined before the analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0
tran 100n 1u
let ran = length(time)
if ran < 3
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
let a = -1
let b = -1
let a = v(o1)[0]
let b = v(o2)[0]
if abs(a - 1) > 1e-9 or abs(b - 1) > 1e-9
  echo "ERROR: v(o1) and v(o2) at time 0 are $&a and $&b, expected 1 for both, which is 2 V(in): @(initial_step) did not run in the operating point"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1)[1,last] - v(in)[1,last])) + vecmax(abs(v(o1) - v(o2)))
if c > 1e-9
  echo "ERROR: v(o1) is not V(in) behind the operating point, or not v(o2), the output of the twin with hidden state (off by $&c)"
  quit 1
end
let a = -1
let a = time[last]
if abs(a - 1u) > 1e-15
  echo "ERROR: the transient ended at $&a s, expected 1 us"
  quit 1
end

echo "INFO: the transient ran with a timer and a named event at its start, and @(initial_step) doubled the output in the operating point only"
quit 0
