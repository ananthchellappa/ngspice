* An entry of react_ref_off for a node without a reactive residual is
* ignored
*
* The reference of a node belongs to what the module stores for it, its
* reactive residual (src/osdi/osdi.h, "Reference of a stored quantity").
* The compiler gives an entry only to an internal node whose reactive
* residual is its unknown, and the header says of the other case: "An
* entry of a node without a reactive residual is ignored." A loader that
* counts its states by the entries, or that looks at the entry of a node
* before it has asked whether the node stores anything, goes wrong there:
* it reads a double that is not the instance's, or it refuses the file.
*
* idtref_entry.osdi is idtref_hs.osdi with two entries more in the array
* of its first module: the terminal in and the internal node flow(out),
* which have no reactive residual, get 4294967280 and 228. Neither is an
* offset of a double inside the instance data, which are 232 bytes long,
* and on the node that stores something the second one has the file
* refused (idtref-load-outside.cmd). That module is renamed from leakyr to
* leakyx and the file is cut down to it, so that it can be loaded beside
* idtref_hs.osdi (README has the bytes).
*
* idtref-late.cir is run with leakyr of idtref_hs.osdi and idtref-entry.cir,
* the same circuit, with leakyx. The two runs are compared timepoint for
* timepoint, the time, the output and the unknown, and the largest
* difference has to be exactly 0. The circuit is the one of
* idtref-lte-late.cmd, in which the reference decides the time step, so a
* loader that uses the reference is compared with itself where it uses it.
*
* This holds in a loader that does not know the member, too: the test is
* there for the one that does.
*
* The second run is named by its plot, tran2. Where idtref_entry.osdi is
* refused, the second circuit is not parsed and no transient is run; the
* vectors of the current plot are then those of the first run, which would
* be compared with itself.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
osdi idtref_entry.osdi
* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let n1 = 0
let n2 = 0
let dmax = -1

source idtref-late.cir
tran 10u 12.1u 0 10u
let n1 = length(time)
if n1 < 100
  echo "ERROR: the transient with leakyr has $&n1 timepoints"
  quit 1
end

source idtref-entry.cir
tran 10u 12.1u 0 10u
let n2 = length(tran2.time)
if n2 < 100
  echo "ERROR: the transient with leakyx has $&n2 timepoints; idtref_entry.osdi was not loaded, or its module does not run"
  quit 1
end
if n2 ne n1
  echo "ERROR: $&n2 timepoints with the two entries and $&n1 without"
  quit 1
end
let dmax = vecmax(abs(tran2.time - tran1.time) + abs(tran2.v(out) - tran1.v(out)) + abs(tran2.v(n1#implicit_equation_0) - tran1.v(n1#implicit_equation_0)))
echo "INFO: $&n2 timepoints with the two entries, as without; largest difference of time, output and unknown $&dmax"
if dmax ne 0
  echo "ERROR: the run with the two entries differs from the one without by up to $&dmax (time, output and unknown, summed); expected 0"
  quit 1
end

echo "INFO: entries of nodes without a reactive residual changed nothing"
quit 0
