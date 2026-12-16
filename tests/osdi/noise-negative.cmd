* A noise source of a Verilog-A module whose power is negative
*
* The noise analysis asks a module for the power of each of its noise
* sources at each frequency. The power of a source that is not correlated
* with another is not negative: a module that hands back a negative one
* has an error in its equations or in its parameters. ngspice goes on with
* the magnitude of such a power, as it always has (OSDInoise() in
* src/osdi/osdinoise.c), so that the results are those of a source of the
* same size, and it says so: one line for each source of a model and
* analysis, which names the first instance and the frequency at which the
* power was negative.
*
* negnoise_compact.osdi is negnoise.va (README). negnoise is a resistor
* with its thermal noise, the source "thermal", a white source "extra" of
* the power pw and a flicker source "slow" of the power pf / f; pw and pf
* are parameters of the instance, of either sign. negnoise_v has "thermal"
* and a white source "swing" whose power is pw times the voltage at its
* third terminal.
*
* A. noise-negative.cir: one instance, n1, with pw = -2e-23 and
*    pf = -2e-20. At out, which sees 500 Ohm, "extra" is
*    sqrt(2e-23) * 500 V per root Hz and "slow" sqrt(2e-20 / f) * 500.
*    One line for "extra" and one for "slow", none for "thermal". With
*    both powers positive every number of the analysis is the one it was
*    with the negative ones, the spectra and the integrated totals, and
*    there is no line; with both 0 the two sources have no noise and
*    there is no line. A second analysis with the negative powers has its
*    two lines, and so has the analysis behind 'reset'.
* B. noise-negative-models.cir: two instances of one model that both
*    have a negative "extra", which is one line and not two; a second
*    model with a negative one, which is a line of its own; a model with
*    a positive one, which is none; and a model with three instances of
*    which the one in the middle has a negative one: the line names that
*    instance, which is not the first one of its model.
* C. noise-negative-swing.cir: "swing" is positive at the first point of
*    the analysis and negative from a later one on, where the source bc
*    of the deck has -4 V for a frequency above 5 kHz. The line names
*    that later point and not the first. Which point it is: ngspice
*    solves the operating point of a frequency ahead of setting that
*    frequency (NOISEan()), so bc has the frequency of the point before,
*    and 0 Hz at the first point of a circuit that has had no analysis:
*    the power is negative from the third point on. With bc at the
*    frequency of the point it would be from the second on. The .once
*    file takes either.
* A, B and C with KLU and with Sparse.
* D. noise-negative.cir with 'run', which takes the analyses from the two
*    .noise cards of the deck: the two lines for each. The circuit is set
*    up once for both cards, where each command of A sets it up anew.
*
* The lines are held by noise-negative.once, each exactly once, and
* noise-negative.absent holds the ones that must not be there. Every
* analysis starts at a frequency of its own, so that its lines are told
* from those of the others by the frequency they name; the analyses with
* the positive and the zero powers of A start where the first one did,
* and a line of theirs would be a second one.
*
* On a ngspice that says nothing the numbers are the same and the lines
* are missing. D fails on one that names a source once for a setup of the
* circuit: the lines of the analysis that runs second are missing.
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
let e = 1
let ran = 0

* the frequencies at which the analyses of the round with KLU start; the
* end of the round sets those of the round with Sparse
set fa = 1k
set fb = 3k
set fc = 5k

foreach solver klu sparse

* --- A. one instance with two negative powers
* 'destroy all' has the plots of the part counted from noise1 again: the
* spectra of its first analysis are noise1 and the integrated noise
* noise2, those of the second noise3 and noise4, and so on
  destroy all
  source noise-negative.cir
  option $solver
  noise v(out) vin dec 1 $fa 400k 1
  let const.ran = 0
  let const.ran = length(noise1.onoise_spectrum)
  if not (abs(const.ran - 3) < 0.5)
    echo "ERROR: A, $solver: the noise analysis from $fa on has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(noise1.onoise_n1_extra / (sqrt(2e-23) * 500) - 1))
  let const.d = 1
  let const.d = vecmax(abs(noise1.onoise_n1_slow^2 * noise1.frequency / (2e-20 * 250000) - 1))
  if not (const.c + const.d < 1e-9)
    print noise1.onoise_n1_extra noise1.onoise_n1_slow
    echo "ERROR: A, $solver: expected the noise of the magnitudes at out, sqrt(2e-23) * 500 for extra (off by $&const.c of it) and sqrt(2e-20 / f) * 500 for slow (its square off by $&const.d of it)"
    quit 1
  end

* both powers positive: the numbers are those of the negative ones
  alter n1 pw = 2e-23
  alter n1 pf = 2e-20
  let const.c = 0
  let const.c = @n1[pw]
  let const.d = 0
  let const.d = @n1[pf]
  if not (const.c > 1e-23) or not (const.d > 1e-20)
    echo "ERROR: A, $solver: alter has not made the powers of n1 positive: pw is $&const.c and pf is $&const.d"
    quit 1
  end
  noise v(out) vin dec 1 $fa 400k 1
  let const.c = 1
  let const.c = vecmax(abs(noise3.onoise_spectrum / noise1.onoise_spectrum - 1)) + vecmax(abs(noise3.inoise_spectrum / noise1.inoise_spectrum - 1))
  let const.d = 1
  let const.d = vecmax(abs(noise3.onoise_n1_extra / noise1.onoise_n1_extra - 1)) + vecmax(abs(noise3.onoise_n1_slow / noise1.onoise_n1_slow - 1))
  let const.e = 1
  let const.e = vecmax(abs(noise3.onoise_n1 / noise1.onoise_n1 - 1)) + vecmax(abs(noise3.onoise_n1_thermal / noise1.onoise_n1_thermal - 1))
  if not (const.c + const.d + const.e < 1e-12)
    print noise1.onoise_spectrum noise3.onoise_spectrum noise1.onoise_n1_extra noise3.onoise_n1_extra noise1.onoise_n1_slow noise3.onoise_n1_slow
    echo "ERROR: A, $solver: the spectra with the negative powers are not those with the positive ones: the output and the input noise are off by $&const.c of them, extra and slow by $&const.d, the instance and thermal by $&const.e"
    quit 1
  end
  let const.c = 1
  let const.c = abs(noise4.onoise_total / noise2.onoise_total - 1) + abs(noise4.inoise_total / noise2.inoise_total - 1)
  let const.d = 1
  let const.d = abs(noise4.onoise_total_n1_extra / noise2.onoise_total_n1_extra - 1) + abs(noise4.inoise_total_n1_extra / noise2.inoise_total_n1_extra - 1)
  let const.e = 1
  let const.e = abs(noise4.onoise_total_n1_slow / noise2.onoise_total_n1_slow - 1) + abs(noise4.inoise_total_n1_slow / noise2.inoise_total_n1_slow - 1) + abs(noise4.onoise_total_n1 / noise2.onoise_total_n1 - 1)
  if not (const.c + const.d + const.e < 1e-12)
    print noise2.all noise4.all
    echo "ERROR: A, $solver: the integrated noise with the negative powers is not that with the positive ones: the totals are off by $&const.c of them, those of extra by $&const.d, those of slow and of the instance by $&const.e"
    quit 1
  end

* both powers 0: the two sources have no noise
  alter n1 pw = 0
  alter n1 pf = 0
  noise v(out) vin dec 1 $fa 400k 1
  let const.c = 1
  let const.c = vecmax(abs(noise5.onoise_n1_extra)) + vecmax(abs(noise5.onoise_n1_slow))
  let const.d = 1
  let const.d = vecmax(abs(noise5.onoise_n1 / noise5.onoise_n1_thermal - 1))
  if not (const.c < 1e-15) or not (const.d < 1e-12)
    print noise5.onoise_n1_extra noise5.onoise_n1_slow noise5.onoise_n1 noise5.onoise_n1_thermal
    echo "ERROR: A, $solver: with pw = 0 and pf = 0, expected no noise of extra and slow (it is $&const.c V per root Hz) and the noise of n1 to be its thermal noise (off by $&const.d of it)"
    quit 1
  end

* the negative powers again, in a second analysis of the circuit
  alter n1 pw = -2e-23
  alter n1 pf = -2e-20
  noise v(out) vin dec 1 $fb 400k 1
  let const.ran = 0
  let const.ran = length(noise7.onoise_spectrum)
  let const.c = 1
  let const.c = vecmax(abs(noise7.onoise_n1_extra / (sqrt(2e-23) * 500) - 1))
  if not (abs(const.ran - 3) < 0.5) or not (const.c < 1e-9)
    echo "ERROR: A, $solver: the second analysis with the negative powers, from $fb on, has $&const.ran points, expected 3, and its noise of extra is off by $&const.c of sqrt(2e-23) * 500"
    quit 1
  end

* and behind reset, which has the powers of the deck
  reset
  option $solver
  noise v(out) vin dec 1 $fc 400k 1
  let const.ran = 0
  let const.ran = length(noise9.onoise_spectrum)
  let const.c = 1
  let const.c = vecmax(abs(noise9.onoise_n1_extra / (sqrt(2e-23) * 500) - 1))
  if not (abs(const.ran - 2) < 0.5) or not (const.c < 1e-9)
    echo "ERROR: A, $solver: the analysis behind reset, from $fc on, has $&const.ran points, expected 2, and its noise of extra is off by $&const.c of sqrt(2e-23) * 500"
    quit 1
  end
  remcirc

* --- B. several instances and models; out sees 500 Ohm
  destroy all
  source noise-negative-models.cir
  option $solver
  noise v(out) vin dec 1 $fa 400k 1
  let const.ran = 0
  let const.ran = length(noise1.onoise_spectrum)
  if not (abs(const.ran - 3) < 0.5)
    echo "ERROR: B, $solver: the noise analysis from $fa on has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(noise1.onoise_na_extra / (sqrt(2e-23) * 500) - 1)) + vecmax(abs(noise1.onoise_nc_extra / (sqrt(3e-23) * 500) - 1))
  let const.d = 1
  let const.d = vecmax(abs(noise1.onoise_nb_extra / noise1.onoise_nd_extra - 1)) + vecmax(abs(noise1.onoise_nf_extra / noise1.onoise_ne_extra - 1))
  if not (const.c < 1e-9) or not (const.d < 1e-12)
    print noise1.onoise_na_extra noise1.onoise_nb_extra noise1.onoise_nc_extra noise1.onoise_nd_extra noise1.onoise_ne_extra noise1.onoise_nf_extra
    echo "ERROR: B, $solver: expected the noise of the magnitudes at out, sqrt(2e-23) * 500 for extra of na and sqrt(3e-23) * 500 for that of nc (off by $&const.c of them), and that of nb and nf, which are negative, to be that of nd and ne, which are positive (off by $&const.d of them)"
    quit 1
  end
  remcirc

* --- C. a power that is negative at some frequencies only: the first
* point has 2e-23 and the last -8e-23, twice the noise
  destroy all
  source noise-negative-swing.cir
  option $solver
  noise v(out) vin dec 1 $fa 400k 1
  let const.ran = 0
  let const.ran = length(noise1.onoise_spectrum)
  if not (abs(const.ran - 3) < 0.5)
    echo "ERROR: C, $solver: the noise analysis from $fa on has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(noise1.onoise_nv_swing[0] / (sqrt(2e-23) * 500) - 1)
  let const.d = 1
  let const.d = abs(noise1.onoise_nv_swing[2] / (sqrt(8e-23) * 500) - 1)
  if not (const.c + const.d < 1e-9)
    print noise1.onoise_nv_swing
    echo "ERROR: C, $solver: expected the noise of swing at out to be sqrt(2e-23) * 500 at the first point (off by $&const.c of it) and sqrt(8e-23) * 500 at the last (off by $&const.d of it)"
    quit 1
  end
  remcirc

  set fa = 2k
  set fb = 4k
  set fc = 6k
end

* --- D. the analyses as two cards of the deck, from 7 kHz and from 8 kHz
* on: noise1 and noise2 are of the analysis that runs first, noise3 and
* noise4 of the other. ngspice runs the one of the last card first.
destroy all
source noise-negative.cir
run
let const.ran = 0
let const.ran = length(noise1.onoise_spectrum)
let const.c = 1
let const.c = vecmax(abs(noise1.onoise_n1_extra / (sqrt(2e-23) * 500) - 1))
if not (abs(const.ran - 2) < 0.5) or not (const.c < 1e-9)
  echo "ERROR: D: the first analysis of the run has $&const.ran points, expected 2, and its noise of extra is off by $&const.c of sqrt(2e-23) * 500"
  quit 1
end
let const.ran = 0
let const.ran = length(noise3.onoise_spectrum)
let const.c = 1
let const.c = vecmax(abs(noise3.onoise_n1_extra / (sqrt(2e-23) * 500) - 1))
if not (abs(const.ran - 2) < 0.5) or not (const.c < 1e-9)
  echo "ERROR: D: the second analysis of the run has $&const.ran points, expected 2, and its noise of extra is off by $&const.c of sqrt(2e-23) * 500"
  quit 1
end

echo "INFO: negative powers of the noise sources of a Verilog-A module are used as their magnitudes, in the spectra and in the integrated noise, with KLU and with Sparse"
quit 0
