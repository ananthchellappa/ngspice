* A module with a reference of its stored quantity: a second analysis is
* the first one again
*
* What a loader keeps for the reference of a node (src/osdi/osdi.h,
* "Reference of a stored quantity") belongs to one analysis. The first run
* of idtref-late.cir ends with the unknown of the integral at 16003 V and
* the output near 1 V, so whatever is left of it in the second run shows:
* that one starts with the unknown at 0 and has to be the first one again,
* number for number. The same after a 'reset', which parses the circuit
* again.
*
* The three runs are compared timepoint for timepoint, the time, the output
* and the unknown, and the largest difference has to be exactly 0. This
* holds in a loader that does not know the reference, too: the test is
* there for the one that does.
*
* Each run is named by its plot, tran1, tran2 and tran3: were a later
* analysis not run, the vectors of the current plot would be those of the
* run before it, which would be compared with itself.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-late.cir
* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let n1 = 0
let n2 = 0
let n3 = 0
let dmax = -1
let last = 0

tran 10u 12.1u 0 10u
let n1 = length(time)
if n1 < 100
  echo "ERROR: the first transient has $&n1 timepoints"
  quit 1
end
let last = v(n1#implicit_equation_0)[n1 - 1]
if last < 16000
  echo "ERROR: the unknown is $&last V at the end of the first run, expected more than 16000 V; the circuit is not what this test assumes"
  quit 1
end

* --- the same analysis once more -------------------------------------------
tran 10u 12.1u 0 10u
let n2 = length(tran2.time)
if n2 ne n1
  echo "ERROR: the second run has $&n2 timepoints and the first $&n1"
  quit 1
end
let dmax = vecmax(abs(tran2.time - tran1.time) + abs(tran2.v(out) - tran1.v(out)) + abs(tran2.v(n1#implicit_equation_0) - tran1.v(n1#implicit_equation_0)))
echo "INFO: the second run: $&n2 timepoints, as the first; largest difference of time, output and unknown $&dmax"
if dmax ne 0
  echo "ERROR: the second run differs from the first by up to $&dmax (time, output and unknown, summed); expected 0"
  quit 1
end

* --- and after the circuit was parsed again --------------------------------
let dmax = -1
reset
tran 10u 12.1u 0 10u
let n3 = length(tran3.time)
if n3 ne n1
  echo "ERROR: the run after 'reset' has $&n3 timepoints and the first $&n1"
  quit 1
end
let dmax = vecmax(abs(tran3.time - tran1.time) + abs(tran3.v(out) - tran1.v(out)) + abs(tran3.v(n1#implicit_equation_0) - tran1.v(n1#implicit_equation_0)))
echo "INFO: the run after 'reset': $&n3 timepoints, as the first; largest difference $&dmax"
if dmax ne 0
  echo "ERROR: the run after 'reset' differs from the first by up to $&dmax (time, output and unknown, summed); expected 0"
  quit 1
end

echo "INFO: a second run and a run after 'reset' were the first run again, number for number"
quit 0
