* A noise source with a negative power in the noise of an S-parameter analysis
*
* noise-negative.cmd is for the noise analysis. An S-parameter analysis
* that is asked for its noise, 'sp ... 1', has the modules hand it the
* powers of their noise sources as well, through a routine of its own
* (CKTspnoise() in src/spicelib/analysis/span.c), and OSDInoise() has an
* arm of its own for it, which puts each power into the noise matrix of
* the ports. That arm goes on with the magnitude of a negative power too,
* and the source is named in the same line: once for a source of a model
* in an analysis, with the first instance and the frequency at which the
* power was negative.
*
* noise-negative-sp.cir has two ports and n1 between them, negnoise of
* negnoise.va (README) with pw = -2e-23 for its white source "extra".
*
* A. The analysis as a command. One line for "extra", none for "thermal".
*    With pw = 2e-23 every number of the noise is the one it was with the
*    negative power, NF, Rn, NFmin, SOpt and the four entries of the noise
*    matrix Cy, and there is no line. With pw = 0 there is no line, and
*    Cy_2_2 is less by 2e-23 * 100 / 441, which is what the magnitude of
*    the power adds to it (the deck says why). A second analysis with the
*    negative power has its line. With KLU and with Sparse.
* B. The deck with 'run', which takes the analyses from its three cards:
*    an S-parameter analysis with noise, a noise analysis and a second
*    S-parameter analysis with noise. The circuit is set up once for the
*    three, where each command of A sets it up anew. Each has its line.
*
* The lines are held by noise-negative-sp.once, each exactly once, and
* noise-negative-sp.absent holds the one that must not be there. Every
* analysis with the negative power starts at a frequency of its own, so
* that its line is told from those of the others by the frequency it
* names; the analyses with the positive and the zero power of A start
* where the first one did, and a line of theirs would be a second one.
*
* On a ngspice that says nothing the numbers are the same and the lines
* are missing. B fails on one that names a source once for a setup of the
* circuit: the lines of the analyses that run second and third are
* missing.
*
* Makefile.am lists the test for a build that has the S-parameter
* analysis, which --disable-sp leaves out.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi negnoise_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let c = 1
let d = 1
let ran = 0

* the frequencies at which the analyses of the round with KLU start; the
* end of the round sets those of the round with Sparse
set fa = 1k
set fb = 3k

foreach solver klu sparse

* --- A. the analysis as a command
* 'destroy all' has the plots of the round counted from sp1 again
  destroy all
  source noise-negative-sp.cir
  option $solver
  sp dec 1 $fa 400k 1
  let const.ran = 0
  let const.ran = length(sp1.NF)
  if not (abs(const.ran - 3) < 0.5)
    echo "ERROR: A, $solver: the S-parameter analysis from $fa on has $&const.ran points with a noise figure, expected 3"
    quit 1
  end

* the power positive: the numbers are those of the negative one
  alter n1 pw = 2e-23
  let const.c = 0
  let const.c = @n1[pw]
  if not (const.c > 1e-23)
    echo "ERROR: A, $solver: alter has not made the power of n1 positive: pw is $&const.c"
    quit 1
  end
  sp dec 1 $fa 400k 1
  let const.c = 1
  let const.c = vecmax(abs(sp2.NF / sp1.NF - 1)) + vecmax(abs(sp2.Rn / sp1.Rn - 1)) + vecmax(abs(sp2.NFmin / sp1.NFmin - 1)) + vecmax(abs(sp2.SOpt / sp1.SOpt - 1))
  let const.d = 1
  let const.d = vecmax(abs(sp2.Cy_1_1 / sp1.Cy_1_1 - 1)) + vecmax(abs(sp2.Cy_1_2 / sp1.Cy_1_2 - 1)) + vecmax(abs(sp2.Cy_2_1 / sp1.Cy_2_1 - 1)) + vecmax(abs(sp2.Cy_2_2 / sp1.Cy_2_2 - 1))
  if not (const.c + const.d < 1e-12)
    print sp1.NF sp2.NF sp1.Rn sp2.Rn sp1.Cy_2_2 sp2.Cy_2_2
    echo "ERROR: A, $solver: the noise of the S-parameter analysis with the negative power is not that with the positive one: NF, Rn, NFmin and SOpt are off by $&const.c of them, the entries of Cy by $&const.d"
    quit 1
  end

* the power 0: what the magnitude of the negative one added
  alter n1 pw = 0
  sp dec 1 $fa 400k 1
  let const.c = 1
  let const.c = vecmax(abs((sp1.Cy_2_2 - sp3.Cy_2_2) / (2e-23 * 100 / 441) - 1))
  if not (const.c < 1e-9)
    print sp1.Cy_2_2 sp3.Cy_2_2
    echo "ERROR: A, $solver: expected Cy_2_2 with pw = -2e-23 to be that with pw = 0 and 2e-23 * 100 / 441, the magnitude of the power at the port; what is added is off by $&const.c of it"
    quit 1
  end

* the negative power again, in a second analysis of the circuit; the
* circuit has resistors alone, so Rn is the same at every frequency
  alter n1 pw = -2e-23
  sp dec 1 $fb 400k 1
  let const.ran = 0
  let const.ran = length(sp4.NF)
  let const.c = 1
  let const.c = vecmax(abs(sp4.Rn / sp1.Rn - 1))
  if not (abs(const.ran - 3) < 0.5) or not (const.c < 1e-12)
    echo "ERROR: A, $solver: the second S-parameter analysis with the negative power, from $fb on, has $&const.ran points with a noise figure, expected 3, and its Rn is off by $&const.c of that of the first"
    quit 1
  end
  remcirc

  set fa = 2k
  set fb = 4k
end

* --- B. the analyses as three cards of the deck: S-parameter analyses
* with noise from 7 kHz and from 9 kHz on and a noise analysis from 8 kHz
* on. The .once file holds that each of the three ran and has its line.
destroy all
source noise-negative-sp.cir
run

echo "INFO: a negative power of a noise source of a Verilog-A module is used as its magnitude in the noise of an S-parameter analysis, with KLU and with Sparse"
quit 0
