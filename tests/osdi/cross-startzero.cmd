* @(cross()), @(above()): an expression that is zero in the operating point
* and leaves zero with the first step
*
* An expression that has been zero since the analysis began has no sign,
* and the first one it takes counts as a crossing (cross-touch.cmd). A sine
* that starts at phase 0, watched at a threshold of 0, takes its first sign
* in the first step of the transient. That step is accepted without the
* devices being asked, so a crossing inside it is otherwise an event at its
* end, late, with a warning (cross-firststep.cmd). Here the loader knows in
* the operating point that a crossing may follow at once: the expression is
* exactly zero. It asks for a timepoint one time_tol after the start, so
* that the event is inside its tolerance and there is nothing to warn of.
*
* cross-startzero.cir: sin(2 pi 1 MHz t) and a threshold of 0. Rising at
* 0, 1 and 2 us, falling at 0.5 and 1.5 us. cross-startzero.absent holds
* the warning that must not be there.
*
* The vectors are read by index, see cross-sine.cmd.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi edge_hs.osdi
source cross-startzero.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0
tran 10n 2.3u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let n = length(time)
let ix = vector(n)
let last = n - 1

* --- the operating point: zero is not positive, and no cross() event --------
let bad = abs(v(cr)[0]) + abs(v(cf)[0]) + abs(v(ca)[0])
if bad > 1e-9
  echo "ERROR: an event in the operating point, where the expression is zero"
  quit 1
end

* --- how many -----------------------------------------------------------------
let r = v(cr)[last]
let f = v(cf)[last]
let a = v(ca)[last]
if abs(r - 3) > 1e-9 or abs(f - 2) > 1e-9 or abs(a - 3) > 1e-9
  echo "ERROR: $&r rising, $&f falling and $&a above() events, expected 3, 2 and 3"
  quit 1
end
let c = v(c0)[last]
if abs(c - 5) > 1e-9
  echo "ERROR: $&c events in either direction, expected 5"
  quit 1
end

* --- the first: within time_tol after the start --------------------------------
let j = vecmin(ix + n * (v(cr) lt 0.5))
let te = v(tr)[j]
if te < 1e-12 or te > 1.0001e-6
  echo "ERROR: the first rising event is at $&te us, allowed 0 to 1e-6: the expression leaves zero at t = 0"
  quit 1
end

* --- the comparator follows the sign ------------------------------------------
let i = vecmax(ix * (time le 250n))
let y = v(out)[i]
if abs(y - 1) > 1e-9
  echo "ERROR: the comparator is at $&y at 250 ns, expected set"
  quit 1
end
let i = vecmax(ix * (time le 750n))
let y = v(out)[i]
if abs(y) > 1e-9
  echo "ERROR: the comparator is at $&y at 750 ns, expected reset"
  quit 1
end

echo "INFO: an expression that left zero with the first step had its event within time_tol, without a warning"
quit 0
