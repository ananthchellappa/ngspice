* sens ... ac leaves a numerical device of CIDER as its operating point
* left it, at every frequency
*
* An ac sensitivity analysis solves the small-signal circuit at each
* frequency and takes, for each parameter, what a value a millionth away
* changes in the matrix of that circuit (sens_sens() in
* src/spicelib/analysis/cktsens.c). In an ac pass it evaluates the one
* device with the moved value at the operating point, between the two
* loads of its matrix (sens-ac-bias-diode.cmd). A numerical device is not
* evaluated there. Its load does not work the device out from the
* voltages it is given: it solves the device anew, to a tolerance, from
* the solution that the device keeps inside itself, and that solution is
* what its ac load reads. Evaluated for a parameter of its own, the
* device was another one from then on, for every parameter and every
* frequency behind it.
*
* rawfile-ac-device-cider.cir: a numerical diode d1 in one dimension,
* area = 100, behind rs = 10 Ohm at 0.7 V, so this is a test of a build
* with CIDER only (--enable-cider), and with Sparse only: with KLU the
* analysis is refused (sens-klu-cider.cmd). With y the admittance of the
* diode, v(a) = 1 / (1 + rs y) and
*
*   rs        -y / (1 + rs y)^2
*   d1_area   -rs y / area / (1 + rs y)^2
*
* y is read from the diode in an ac analysis, @d1[y11], at 1, 10 and
* 100 MHz: (0.21 mS, 0.011 mS), (0.21 mS, 0.11 mS) and (0.28 mS, 1.1 mS).
*
*   A. rs and the area of d1 to 1e-8 of the value by hand, at each of the
*      three frequencies. The analysis moves a resistance by 1e-6 of it
*      and divides what that does to the conductance by the step: what it
*      has for rs is the derivative over 1 + 1e-6. In the area the matrix
*      is linear. What is left is the rounding of a difference of two
*      loads a millionth apart, 1e-10 of the value.
*   B. rs to 5e-3 of the difference of two ac analyses 1e-4 of it above
*      and below. rs carries the current of the diode, so it moves the
*      operating point, which is not in the value of the analysis: 0.21,
*      0.19 and 0.13 per cent at the three frequencies.
*   C. A second sens ... ac has the values of the first, to 1e-12.
*
* It fails in A on a ngspice that evaluates the numerical diode for its
* area and its temperature: rs is right at the first frequency and has
* (-1.9e-4, -5.4e-4) at the second, where (-2.1e-4, -1.1e-4) is right, and
* is 17 times off at the third.
*
* Not held: the temperature of d1, for which the analysis has
* (-1.7e-6, -4.3e-7) at 1 MHz where two ac analyses give
* (-1.3e-4, -4.9e-6), since the device is not solved with the moved
* value; and the analysis that is asked for rs alone, 'sens v(a) rs ac',
* which is right at its first frequency only (doc/codex/issues/0123,
* "Found on the way").
*
* Every check is fail-fast with 'quit 1'. Each number that a check reads
* is seeded with a value that fails, and each check passes on a
* comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 1
let rows = 0

source rawfile-ac-device-cider.cir
option sparse

* --- the admittance of the diode at the three frequencies
save v(a) @d1[y11]
set before = "$curplot"
ac dec 1 1meg 100meg
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the ac analysis left no plot"
  quit 1
end
set plot_ac = "$curplot"
let const.rows = 0
let const.rows = length(@d1[y11])
if not (abs(const.rows - 3) < 0.5)
  echo "ERROR: the ac analysis has $&const.rows rows of the admittance of d1, expected 3"
  quit 1
end
let const.c = 0
let const.c = vecmin(imag(@d1[y11]))
if not (1e-5 < const.c)
  print @d1[y11]
  echo "ERROR: expected an admittance of d1 with an imaginary part of 0.01 mS and more at each frequency (the smallest is $&const.c S): the circuit is not the one this file is written for"
  quit 1
end
save all

* --- A. the values by hand
set before = "$curplot"
sens v(a) ac dec 1 1meg 100meg
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: A: the ac sensitivity analysis left no plot"
  quit 1
end
set plot_s1 = "$curplot"
let y = {$plot_ac}.@d1[y11]
let want = -y / (1 + 10 * y)^2
let const.c = 1
let const.c = vecmax(abs(rs * (1 + 1e-6) - want) / abs(want)) + abs(length(rs) - 3)
if not (const.c < 1e-8)
  print rs want
  echo "ERROR: A: expected a sensitivity of v(a) to rs of -y / (1 + rs y)^2 over 1 + 1e-6, to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
  quit 1
end
let want = -10 * y / 100 / (1 + 10 * y)^2
let const.c = 1
let const.c = vecmax(abs(d1_area - want) / abs(want)) + abs(length(d1_area) - 3)
if not (const.c < 1e-8)
  print d1_area want
  echo "ERROR: A: expected a sensitivity of v(a) to the area of d1 of -rs y / area / (1 + rs y)^2, to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
  quit 1
end

* --- C. a second sens ... ac
set before = "$curplot"
sens v(a) ac dec 1 1meg 100meg
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: C: the second ac sensitivity analysis left no plot"
  quit 1
end
let const.c = 1
let const.c = vecmax(abs(rs - {$plot_s1}.rs) / abs({$plot_s1}.rs)) + vecmax(abs(d1_area - {$plot_s1}.d1_area) / abs({$plot_s1}.d1_area)) + abs(length(rs) - 3)
if not (const.c < 1e-12)
  print rs {$plot_s1}.rs d1_area {$plot_s1}.d1_area
  echo "ERROR: C: a second sens ... ac has not the values of the first for rs and the area of d1 (off by $&const.c)"
  quit 1
end

* --- B. rs against two ac analyses
alter rs = 10.001
set before = "$curplot"
ac dec 1 1meg 100meg
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: B: the ac analysis with rs above its value left no plot"
  quit 1
end
set plot_up = "$curplot"
alter rs = 9.999
set before = "$curplot"
ac dec 1 1meg 100meg
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: B: the ac analysis with rs below its value left no plot"
  quit 1
end
alter rs = 10
let want = ({$plot_up}.v(a) - v(a)) / 0.002
let const.c = 1
let const.c = vecmax(abs({$plot_s1}.rs - want) / abs(want)) + abs(length(want) - 3)
if not (const.c < 5e-3)
  print {$plot_s1}.rs want
  echo "ERROR: B: expected a sensitivity of v(a) to rs that is the difference of two ac analyses, to 5e-3 of it at each of three frequencies (off by $&const.c of it)"
  quit 1
end

echo "INFO: sens ... ac has the numerical diode of the operating point at each of three frequencies, with Sparse"
quit 0
