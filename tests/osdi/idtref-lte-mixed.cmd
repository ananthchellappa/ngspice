* A module in which nodes with a reference of their stored quantity stand
* between nodes without one: its states are walked as they were counted
*
* A loader keeps two states for a node with a reactive residual q, q and
* dq/dt, and a third one, q - r, for a node with a reference r
* (src/osdi/osdi.h, "Reference of a stored quantity"; src/osdi/osdidefs.h,
* osdi_react_states()). The states of the nodes of an instance follow each
* other, and three places walk them: the setup, which counts them, the
* load, which writes them, and the truncation error, which reads them.
* Where a module has one node with a reactive residual, or nodes of one
* kind only, the three cannot disagree. mixed of idtref_mix.va has four
* such nodes in the order without, with, without, with a reference
* (README says how that is read in idtref_mix_hs.osdi), so a node with two
* states is behind one with three, twice. The same file has the four
* functions once more, each in a module of its own: mixcap, mixo1, mixo2
* and mixo3.
*
* idtref-mixed.cir has two instances of mixed, so that the states of one
* begin where the count says those of the other end, and
* idtref-mixed-sep.cir has four instances of the separate modules in the
* place of each. The sources, the options and the analysis are the same.
* Both are run, and this test holds that
*   the two runs have the same number of timepoints (903);
*   the largest difference of the time, of each of the six outputs and of
*   each of the six unknowns of the integrals is exactly 0;
*   the circuit is one in which the references decide: from 5 us on the
*   unknown of each of the four integrals with a reset is at least 100
*   times the swing of its result (it is 25000 times and more). The
*   result of an integral is its input minus its output.
* Each of the four functions decides the time step somewhere in the 6 us:
* the integral without a reset while it comes down from the 16 kV, the two
* with a reset where they start again from 0, one after the other, with a
* tolerance that is taken from a result near 0 beside an unknown of 16 kV,
* and the capacitors, by a little, where everything follows the sine (874
* timepoints with capacitors of 1 fF). A state that is written or read at
* the place of another one is a quantity of another size there, and the
* timepoints move.
*
* What a loader does here in which the three disagree, each tried alone.
* A truncation error that steps by two states for every node: the
* transient with mixed ends at the first reset, 2.2 us, in "Timestep too
* small". A load that does: it ends in the same way 0.6 ns after its
* start. A count of two states for every node: 142092 timepoints with
* mixed, and its last states lie behind those of the circuit, for which
* the C library ended the process.
*
* The comparison is exact because of the form of the integrals:
* idtref_mix.va says why the solver has one order for their unknowns
* however the two circuits number them. Should a change of the solver, and
* not of the loader, make the two runs differ in their last digits, that
* is the order of its pivots.
*
* This holds in a loader that does not know the reference, too (844
* timepoints in both runs): the test is there for the one that does.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_mix_hs.osdi
* Defined before the first analysis, so that they are not vectors of one
* plot, and each with a value that fails: a 'let' whose right side cannot
* be evaluated leaves its vector as it was.
let n1 = 0
let n2 = 0
let tend = 0
let r1 = 0
let r2 = 0
let r3 = 0
let r4 = 0
let dt = -1
let da1 = -1
let da2 = -1
let da3 = -1
let db1 = -1
let db2 = -1
let db3 = -1
let du1 = -1
let du2 = -1
let du3 = -1
let dv1 = -1
let dv2 = -1
let dv3 = -1
let dsum = -1
* the smallest and the largest value of x where w is 1; w is 0 elsewhere
define lo(x, w) vecmin(w * x + (1 - w) * 1e30)
define hi(x, w) vecmax(w * x - (1 - w) * 1e30)

* --- the four functions in separate modules --------------------------------
source idtref-mixed-sep.cir
tran 10u 6u 0 10u
let n1 = length(time)
if n1 < 300
  echo "ERROR: the transient with the separate modules has $&n1 timepoints"
  quit 1
end

* --- the four functions in one module --------------------------------------
source idtref-mixed.cir
tran 10u 6u 0 10u
let n2 = length(tran2.time)
if n2 < 300
  echo "ERROR: the transient with the module mixed has $&n2 timepoints"
  quit 1
end
let tend = time[n2 - 1]
if tend < 5.9999e-6
  echo "ERROR: the transient with the module mixed ended at $&tend s, not at 6 us"
  quit 1
end

* --- the references matter in this circuit ---------------------------------
let w = time ge 5e-6
let r1 = lo(v(n1#implicit_equation_0), w) / (hi(v(in1) - v(a1), w) - lo(v(in1) - v(a1), w))
let r2 = lo(v(n1#implicit_equation_2), w) / (hi(v(in1) - v(a3), w) - lo(v(in1) - v(a3), w))
let r3 = lo(v(n2#implicit_equation_0), w) / (hi(v(in2) - v(b1), w) - lo(v(in2) - v(b1), w))
let r4 = lo(v(n2#implicit_equation_2), w) / (hi(v(in2) - v(b3), w) - lo(v(in2) - v(b3), w))
echo "INFO: unknown over swing of the result from 5 us on, the integrals with a reset: $&r1 and $&r2 in n1, $&r3 and $&r4 in n2"
if r1 < 100 | r2 < 100 | r3 < 100 | r4 < 100
  echo "ERROR: an unknown is less than 100 times the swing of its result ($&r1, $&r2, $&r3, $&r4); the circuit is not what this test assumes"
  quit 1
end

* --- the two runs are one run ----------------------------------------------
if n2 ne n1
  echo "ERROR: $&n2 timepoints with the module mixed and $&n1 with the separate modules"
  quit 1
end
let dt = vecmax(abs(time - tran1.time))
let da1 = vecmax(abs(v(a1) - tran1.v(a1)))
let da2 = vecmax(abs(v(a2) - tran1.v(a2)))
let da3 = vecmax(abs(v(a3) - tran1.v(a3)))
let db1 = vecmax(abs(v(b1) - tran1.v(b1)))
let db2 = vecmax(abs(v(b2) - tran1.v(b2)))
let db3 = vecmax(abs(v(b3) - tran1.v(b3)))
let du1 = vecmax(abs(v(n1#implicit_equation_0) - tran1.v(n1x#implicit_equation_0)))
let du2 = vecmax(abs(v(n1#implicit_equation_1) - tran1.v(n1y#implicit_equation_0)))
let du3 = vecmax(abs(v(n1#implicit_equation_2) - tran1.v(n1z#implicit_equation_0)))
let dv1 = vecmax(abs(v(n2#implicit_equation_0) - tran1.v(n2x#implicit_equation_0)))
let dv2 = vecmax(abs(v(n2#implicit_equation_1) - tran1.v(n2y#implicit_equation_0)))
let dv3 = vecmax(abs(v(n2#implicit_equation_2) - tran1.v(n2z#implicit_equation_0)))
echo "INFO: $&n2 timepoints with the module mixed, as with the separate modules; largest difference of the time $&dt s"
echo "INFO: largest difference of the outputs: $&da1 $&da2 $&da3 V in n1, $&db1 $&db2 $&db3 V in n2"
echo "INFO: largest difference of the unknowns: $&du1 $&du2 $&du3 V in n1, $&dv1 $&dv2 $&dv3 V in n2"
* each of them is a largest absolute value, so the sum is 0 if all are
let dsum = dt + da1 + da2 + da3 + db1 + db2 + db3 + du1 + du2 + du3 + dv1 + dv2 + dv3
if dsum ne 0
  echo "ERROR: the run with the module mixed differs from the run with the separate modules: time $&dt s, outputs $&da1 $&da2 $&da3 $&db1 $&db2 $&db3 V, unknowns $&du1 $&du2 $&du3 $&dv1 $&dv2 $&dv3 V; expected 0 for each"
  quit 1
end

echo "INFO: a module with both kinds of node was solved like its functions in separate modules, number for number"
quit 0
