* The analysis behind a pole-zero analysis is the analysis without one,
* for modules with events, kept variables, transition() and absdelay()
*
* The pole-zero analysis sets the circuit up a second time, after its
* operating point (CKTpzSetup(), see pz-lowpass.cmd). What the first setup
* allocated for an instance stays in use until the next analysis takes
* that setup down: the state of the events, the waveform of each
* transition(), the arrays of each absdelay(). A loader that sets an
* instance up from the start there makes its nodes again, and the analysis
* behind the pole-zero analysis ends ngspice ("Internal Error: incomplete
* CKTunsetup()", exit status 1).
*
* Two circuits, and the same three steps for each: a transient, a
* pole-zero analysis, the transient once more. The second transient has to
* be the first one again, timepoint for timepoint, with a largest
* difference of exactly 0.
*
*   cross-sine.cir  four detectors of cross.va on a sine. Each has a
*                   cross() event, a transition(), variables that keep
*                   their value and four nodes of its own. Up to 2.3 us
*                   the detector for both directions counts 5 crossings.
*   absdelay.cir    one absdelay() of 1 ns, with two nodes of its own.
*
* What the pole-zero analysis answers is not asserted. Neither circuit has
* a transfer function it can find: a detector does not pass its input on
* in the small signal, and a delay is no ratio of polynomials.
*
* Each run is named by its plot. A plot is named after its analysis, with
* a number that goes up when the name is taken: the transients are tran1
* and tran2 for the first circuit, tran3 and tran4 for the second. Were
* the second transient of a circuit not run, its plot would not be there.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi cross_hs.osdi
osdi absdelay_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let na = 0
let nb = 0
let cnt = -1
let top = -1
let dmax = -1

* --- cross(), transition() and kept variables -------------------------------
source cross-sine.cir
tran 10n 2.3u 0 200n
let na = length(tran1.time)
let cnt = tran1.v(cany)[na - 1]
if na < 20 or abs(cnt - 5) > 1e-9
  echo "ERROR: the first transient has $&na timepoints and $&cnt crossings, expected 5 crossings; the circuit is not what this test assumes"
  quit 1
end
pz in 0 oany 0 vol pz
tran 10n 2.3u 0 200n
let nb = length(tran2.time)
if nb ne na
  echo "ERROR: cross(): the transient behind pz has $&nb timepoints and the first $&na"
  quit 1
end
let dmax = vecmax(abs(tran2.time - tran1.time) + abs(tran2.v(oup) - tran1.v(oup)) + abs(tran2.v(odn) - tran1.v(odn)) + abs(tran2.v(oany) - tran1.v(oany)) + abs(tran2.v(tany) - tran1.v(tany)) + abs(tran2.v(vany) - tran1.v(vany)) + abs(tran2.v(cany) - tran1.v(cany)) + abs(tran2.v(coff) - tran1.v(coff)))
echo "INFO: cross(): the transient behind pz has $&nb timepoints, as the first; largest difference $&dmax"
if dmax ne 0
  echo "ERROR: cross(): the transient behind pz differs from the first by up to $&dmax (time, three outputs, the time, the expression and the count of the events, summed); expected 0"
  quit 1
end
remcirc

* --- absdelay() ---------------------------------------------------------------
let na = 0
let nb = 0
let dmax = -1
source absdelay.cir
tran 5p 16n
let na = length(tran3.time)
let top = vecmax(tran3.v(out))
if na < 100 or abs(top - 1) > 1e-9
  echo "ERROR: the first transient has $&na timepoints and v(out) reaches $&top, expected 1; the circuit is not what this test assumes"
  quit 1
end
pz in 0 out 0 vol pz
tran 5p 16n
let nb = length(tran4.time)
if nb ne na
  echo "ERROR: absdelay(): the transient behind pz has $&nb timepoints and the first $&na"
  quit 1
end
let dmax = vecmax(abs(tran4.time - tran3.time) + abs(tran4.v(out) - tran3.v(out)))
echo "INFO: absdelay(): the transient behind pz has $&nb timepoints, as the first; largest difference $&dmax"
if dmax ne 0
  echo "ERROR: absdelay(): the transient behind pz differs from the first by up to $&dmax (time and output, summed); expected 0"
  quit 1
end

echo "INFO: a transient behind pz was the transient before it, for cross() with transition() and for absdelay()"
quit 0
