* @(initial_step) in a module without hidden state that is a compact model
*
* initstep_compact.osdi is initstep.va compiled without -s: the modules of
* initstep-nostate.cmd as compact models. A compact model runs the
* statement under @(initial_step) in every evaluation, whatever the
* simulator tells it, and that is not to change with what a module
* compiled with -s is told. So here V(o1) and V(o2) are 2 V(in) at every
* point of every analysis, where initstep-nostate.cmd has that at the
* first point only.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi initstep_compact.osdi
source initstep.cir
* defined before each analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0

* --- tran: every timepoint -------------------------------------------------
tran 100n 1u
let ran = length(time)
if ran < 3
  echo "ERROR: tran: the transient did not run"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1) - 2 * v(in))) + vecmax(abs(v(o2) - 2 * v(in)))
if c > 1e-9
  echo "ERROR: tran: v(o1) and v(o2) are not 2 V(in) at every timepoint (off by $&c): a compact model runs @(initial_step) in every evaluation"
  quit 1
end

* --- op --------------------------------------------------------------------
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

* --- a sweep: every point --------------------------------------------------
setplot const
let ran = 0
dc vin 0.1 0.9 0.2
let ran = length(v(o1))
if abs(ran - 5) > 0.5
  echo "ERROR: sweep, $&ran points, expected 5"
  quit 1
end
let c = 1
let c = vecmax(abs(v(o1) - 2 * v(in))) + vecmax(abs(v(o2) - 2 * v(in)))
if c > 1e-9
  echo "ERROR: sweep: v(o1) and v(o2) are not 2 V(in) at every point (off by $&c)"
  quit 1
end

* --- ac --------------------------------------------------------------------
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
  echo "ERROR: ac: the gains are $&a and $&b, expected 2 for both"
  quit 1
end

echo "INFO: a compact model ran @(initial_step) at every point of a transient, an op, a DC sweep and an ac analysis"
quit 0
