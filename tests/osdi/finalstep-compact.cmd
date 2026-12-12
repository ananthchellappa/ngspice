* @(final_step) in compact models: the statement runs in every evaluation,
* and the loader does not warn, with hidden state or without
*
* finalstep_compact.osdi is finalstep.va compiled without -s: the modules
* of finalstep-warn.cmd as compact models. A compact model runs the
* statement under @(final_step) in every evaluation, whatever the
* simulator tells it, so the warning for a statement that never runs would
* be wrong there. fstepi, n3 of finalstep.cir, is the one that shows which
* flag the loader asks: its integral with a reset is hidden state in a
* compact model too, so it has MODULEFLAG_HIDDEN_STATE beside
* MODULEFLAG_COMPACT. On a loader that warns of every module with hidden
* state and @(final_step) it is warned of, and its statement runs.
*
* finalstep-compact.absent holds that there is no warning, and
* finalstep-compact.expect the line that each instance prints at the last
* timepoint.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi finalstep_compact.osdi
source finalstep.cir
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
let a = time[last]
if abs(a - 1u) > 1e-15
  echo "ERROR: the transient ended at $&a s, expected 1 us"
  quit 1
end

* n3: the integral reaches 0.28 V where V(in) passes 0.75 V, and the reset
* holds it at 0 from there on. The module keeps the offset of the reset.
let a = -1
let b = -1
let a = vecmax(v(o3))
let b = v(o3)[last]
if a < 0.25 or a > 0.32 or abs(b) > 1e-6
  echo "ERROR: v(o3) has a largest value of $&a and is $&b at the end, expected 0.28 and 0: the integral of fstepi or its reset"
  quit 1
end

echo "INFO: three compact models with @(final_step) were loaded and ran a transient of $&ran timepoints"
quit 0
