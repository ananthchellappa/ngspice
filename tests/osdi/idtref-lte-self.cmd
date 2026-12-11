* idt(expr, 0, assert) with an assert that is always nonzero: a reference
* that is the stored quantity itself
*
* The reference r of a node is a double of its own in the instance data,
* with one exception (src/osdi/osdi.h, "Where r is"): the result of
* idt(expr, 0, 1) is 0 in every evaluation, so r is the unknown itself and
* the entry of the node in react_ref_off is the offset of its reactive
* residual. q and r are the same double there, and q - r is exactly 0.
* zero0 of idtref.va is that module. In idtref_hs.osdi the entry of its
* node implicit_equation_0 and the react_residual_off of that node are
* both 104; README says how the two are read in the file.
*
* A loader has to take such a module as it is: the entry lies inside the
* instance data, and it is not at fault for being the offset of a
* residual. idtref-self.cir drives the module with a sine for 10 us, and
* this test holds that
*   the module is loaded and the transient reaches its end;
*   the output is 0 at every timepoint, to 1e-12 V;
*   the timepoints are no more than 32. Nothing moves in this circuit but
*   a source, so the steps double from the first one up to the end, 16
*   timepoints in a loader that does not know the reference; twice as many
*   would be a tolerance that shortens steps for a quantity that is
*   exactly 0.
* It passes in a loader that does not know the reference, and is there
* for the one that does.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-self.cir
* Defined before the analysis, so that they are not vectors of its plot,
* and each with a value that fails: a 'let' whose right side cannot be
* evaluated leaves its vector as it was, and a check on a vector that does
* not exist would pass.
let ran = 0
let tend = 0
let vmax = 1e30
tran 10u 10u 0 10u
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let n = length(time)
let tend = time[n - 1]
if tend < 9.9999e-6
  echo "ERROR: the transient ended at $&tend s, not at 10 us"
  quit 1
end
let vmax = vecmax(abs(v(out)))
let umax = vecmax(abs(v(n1#implicit_equation_0)))
echo "INFO: $&ran timepoints in 10 us, the output is within $&vmax V of 0, the unknown within $&umax V"
if vmax > 1e-12
  echo "ERROR: the output is up to $&vmax V from 0, allowed 1e-12 V"
  quit 1
end
if ran > 32
  echo "ERROR: $&ran timepoints in 10 us, allowed 32"
  quit 1
end

echo "INFO: a module whose reference is its stored quantity was loaded and solved"
quit 0
