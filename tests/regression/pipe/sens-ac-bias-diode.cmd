* sens ... ac has a diode as it is at the operating point
*
* An ac sensitivity analysis solves the small-signal circuit at each
* frequency and takes, for each parameter, what a value a millionth away
* changes in the matrix of that circuit (sens_sens() in
* src/spicelib/analysis/cktsens.c). The small-signal circuit is the one
* of the operating point: a diode in it is the conductance and the
* capacitance that it has at its voltage there. The analysis sets the
* circuit up anew for each frequency, which gives it new vectors for the
* solution and for what the devices keep, all 0, and it loaded the
* devices from those: every diode and every transistor was the one that
* has no voltage across it, at every frequency, and the capacitance of a
* junction was left out. And for a parameter of the diode itself it
* loaded the ac matrix twice from one evaluation, so that a parameter
* which acts through the evaluation, the saturation current, had 0.
*
* sens-ac-bias-diode.cir: 3 V, rs = 1 kOhm, the diode d1 from a to b, and
* rb = 1 kOhm with cb = 1 uF at b. With yd = gd + j w cd of the diode,
* zb = rb / (1 + j w rb cb) and zz = rs + 1 / yd + zb, v(b) = zb / zz and
*
*   rs      -zb / zz^2
*   rb      (rs + 1 / yd) (zb / rb)^2 / zz^2
*   cb      -j w zb^2 (rs + 1 / yd) / zz^2
*   d1:is   zb / (zz^2 yd^2) * gd / is
*
* gd and cd are read from the diode behind an operating point analysis,
* 45 mS and 33 nF (1.4 pS and 20 nF without a voltage). The values are
* those of the small-signal circuit with the voltages of the operating
* point held: what a parameter does to the operating point, which moves
* gd in turn, is not in them. rs moves it: its value here is 1 per cent
* off the difference of two ac analyses 0.2 Ohm apart. The is of d1
* moves it most: at a higher is the diode has nearly the same current,
* so nearly the same gd, and the value here, at the voltage of the
* operating point, is 92 times the difference of two ac analyses.
*
* With KLU and with Sparse, at three frequencies from 1e3 to 1e4 rad/s:
*
*   A. Each of the four to 1e-8 of the value by hand. The analysis moves
*      a resistance by 1e-6 of it and divides what that does to the
*      conductance by the step: what it has for a resistance is the
*      derivative over 1 + 1e-6, so rs and rb are held times 1 + 1e-6.
*      In cb and in the is of d1 the matrix is linear. What is left is
*      the rounding of a difference of two loads a millionth apart,
*      1e-10 of the value.
*   B. cb, which carries no direct current, to 1e-7 of the difference of
*      two ac analyses 1e-4 of it above and below (the square of that
*      step is what limits it).
*   C. Behind the analysis the diode has the conductance of the
*      operating point, to 1e-12 of it: each parameter leaves the device
*      as it was evaluated. Behind the analysis of all parameters, whose
*      last ones do not move the conductance, and behind one that is
*      asked for the is of d1 alone, which moves it by a millionth.
*   D. What must be as it was: the direct sensitivities of v(b), to 1e-7
*      of what the ngspice before this change had (they are the numbers
*      of one machine, and a second one had them 9.4e-10 away, with
*      either solver; sens-ac-bias-amp.cmd says where that comes
*      from); an op and an ac
*      analysis behind sens ... ac, which have the values of those
*      before it; a second sens ... ac, which has the values of the
*      first to 1e-12.
*   E. Behind 'alter rs = 2k' the value for rs is the one by hand with
*      2 kOhm and the gd and cd of that operating point, and behind
*      'reset' the analysis has the values of the first again.
*
* It fails in A on a ngspice that loads the devices from the new
* vectors: rs has (-9.6e-22, 9.6e-22) at the first frequency where
* (-2.7e-4, 4.1e-5) is right. On one that puts the operating point back
* and evaluates no device anew for its own parameter, the is of d1 has
* 0, and on one that puts it back and does not load in the small-signal
* mode the 33 nF are missing: both were seen with a ngspice built for
* that run.
*
* Every check is fail-fast with 'quit 1'. Each number that a check reads
* is seeded with a value that fails, and each check passes on a
* comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 1
let gd = 0
let cd = 0
let gd2 = 0
let vb = 0
let ref = 0
let rounds = 0

foreach solver klu sparse
  source sens-ac-bias-diode.cir
  option $solver

* --- the operating point, and an ac analysis, before the first sens ... ac
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.gd = 0
  let const.gd = @d1[gd]
  let const.cd = 0
  let const.cd = @d1[cd]
  let const.vb = 0
  let const.vb = v(b)
  if not (abs(const.gd / 45.315m - 1) < 1e-3)
    echo "ERROR: $solver: expected 45.3 mS for the diode at the operating point (it has $&const.gd)"
    quit 1
  end
  if not (abs(const.cd / 32.788n - 1) < 1e-3)
    echo "ERROR: $solver: expected 32.8 nF for the diode at the operating point (it has $&const.cd)"
    quit 1
  end
  set before = "$curplot"
  ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis left no plot"
    quit 1
  end
  set plot_ac1 = "$curplot"

* --- D. the direct sensitivities are what they were
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(rs / -5.78815928223068e-04 - 1) + abs(rb / 5.91589007933043e-04 - 1) + abs(va / 4.94543307480621e-01 - 1) + abs(d1:is / 1.277309247145e+12 - 1)
  if not (const.c < 1e-7)
    print rs rb va d1:is
    echo "ERROR: D, $solver: expected the direct sensitivities of v(b) to rs, rb, va and the is of d1 that the analysis had before, -5.78815928223068e-04, 5.91589007933043e-04, 4.94543307480621e-01 and 1.277309247145e+12, to 1e-7 of them (off by $&const.c)"
    quit 1
  end

* --- A. the values by hand
  set before = "$curplot"
  sens v(b) ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  set plot_s1 = "$curplot"
  let w = 2 * pi * frequency
  let yd = const.gd + j(w * const.cd)
  let zb = 1k / (1 + j(w * 1m))
  let zz = 1k + 1 / yd + zb
  let want = -zb / zz^2
  let const.c = 1
  let const.c = vecmax(abs(rs * (1 + 1e-6) - want) / abs(want)) + abs(length(rs) - 3)
  if not (const.c < 1e-8)
    print rs want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to rs of -zb / zz^2 over 1 + 1e-6, to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  let want = (1k + 1 / yd) * (zb / 1k)^2 / zz^2
  let const.c = 1
  let const.c = vecmax(abs(rb * (1 + 1e-6) - want) / abs(want)) + abs(length(rb) - 3)
  if not (const.c < 1e-8)
    print rb want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to rb of (rs + 1 / yd) (zb / rb)^2 / zz^2 over 1 + 1e-6, to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  let want = -j(w) * zb^2 * (1k + 1 / yd) / zz^2
  let const.c = 1
  let const.c = vecmax(abs(cb - want) / abs(want)) + abs(length(cb) - 3)
  if not (const.c < 1e-8)
    print cb want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to cb of -j w zb^2 (rs + 1 / yd) / zz^2 to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  let want = zb / (zz^2 * yd^2) * const.gd / 1e-14
  let const.c = 1
  let const.c = vecmax(abs(d1:is - want) / abs(want)) + abs(length(d1:is) - 3)
  if not (const.c < 1e-8)
    print d1:is want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to the is of d1 of zb / (zz^2 yd^2) * gd / is to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

* --- C. the diode behind the analysis
  let const.c = 1
  let const.c = abs(@d1[gd] / const.gd - 1)
  if not (const.c < 1e-12)
    echo "ERROR: C, $solver: behind sens ... ac the diode has not the conductance of the operating point (off by $&const.c of it)"
    quit 1
  end
  set before = "$curplot"
  sens v(b) d1:is ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis for the is of d1 alone left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(d1:is - {$plot_s1}.d1:is) / abs({$plot_s1}.d1:is)) + abs(length(d1:is) - 3)
  if not (const.c < 1e-12)
    print d1:is {$plot_s1}.d1:is
    echo "ERROR: C, $solver: sens ... ac for the is of d1 alone has not the values of the analysis of all parameters (off by $&const.c of them)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(@d1[gd] / const.gd - 1)
  if not (const.c < 1e-12)
    echo "ERROR: C, $solver: behind sens ... ac for the is of d1 alone the diode has not the conductance of the operating point (off by $&const.c of it)"
    quit 1
  end

* --- D. an op, an ac and a second sens ... ac behind it
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the operating point analysis behind sens ... ac left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b) / const.vb - 1) + abs(@d1[gd] / const.gd - 1)
  if not (const.c < 1e-12)
    echo "ERROR: D, $solver: behind sens ... ac an operating point analysis has not the v(b) and the gd of d1 of the one before it (off by $&const.c)"
    quit 1
  end
  set before = "$curplot"
  ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the ac analysis behind sens ... ac left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(b) - {$plot_ac1}.v(b)) / abs({$plot_ac1}.v(b))) + abs(length(v(b)) - 3)
  if not (const.c < 1e-12)
    print v(b) {$plot_ac1}.v(b)
    echo "ERROR: D, $solver: behind sens ... ac an ac analysis has not the v(b) of the one before it (off by $&const.c of it)"
    quit 1
  end
  set before = "$curplot"
  sens v(b) ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the second ac sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(rs - {$plot_s1}.rs) / abs({$plot_s1}.rs)) + vecmax(abs(rb - {$plot_s1}.rb) / abs({$plot_s1}.rb)) + vecmax(abs(cb - {$plot_s1}.cb) / abs({$plot_s1}.cb)) + vecmax(abs(d1:is - {$plot_s1}.d1:is) / abs({$plot_s1}.d1:is)) + abs(length(rs) - 3)
  if not (const.c < 1e-12)
    print rs {$plot_s1}.rs d1:is {$plot_s1}.d1:is
    echo "ERROR: D, $solver: a second sens ... ac has not the values of the first for rs, rb, cb and the is of d1 (off by $&const.c)"
    quit 1
  end

* --- B. cb against two ac analyses
  alter cb = 1.0001u
  set before = "$curplot"
  ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the ac analysis with cb above its value left no plot"
    quit 1
  end
  set plot_up = "$curplot"
  alter cb = 0.9999u
  set before = "$curplot"
  ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the ac analysis with cb below its value left no plot"
    quit 1
  end
  alter cb = 1u
  let want = ({$plot_up}.v(b) - v(b)) / 0.0002u
  let const.c = 1
  let const.c = vecmax(abs({$plot_s1}.cb - want) / abs(want)) + abs(length(want) - 3)
  if not (const.c < 1e-7)
    print {$plot_s1}.cb want
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to cb that is the difference of two ac analyses, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

* --- E. behind alter, and behind reset
  alter rs = 2k
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the operating point analysis behind alter left no plot"
    quit 1
  end
  let const.gd2 = 0
  let const.gd2 = @d1[gd]
  let const.cd = 0
  let const.cd = @d1[cd]
  if not (abs(const.gd2 / const.gd - 0.68) < 0.05)
    echo "ERROR: E, $solver: expected a diode of 0.68 of its conductance with rs = 2k (it has $&const.gd2 and had $&const.gd)"
    quit 1
  end
  set before = "$curplot"
  sens v(b) ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the ac sensitivity analysis behind alter left no plot"
    quit 1
  end
  let w = 2 * pi * frequency
  let yd = const.gd2 + j(w * const.cd)
  let zb = 1k / (1 + j(w * 1m))
  let zz = 2k + 1 / yd + zb
  let want = -zb / zz^2
  let const.c = 1
  let const.c = vecmax(abs(rs * (1 + 1e-6) - want) / abs(want)) + abs(length(rs) - 3)
  if not (const.c < 1e-8)
    print rs want
    echo "ERROR: E, $solver: behind alter rs = 2k, expected a sensitivity of v(b) to rs of -zb / zz^2 over 1 + 1e-6 with that rs, to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  reset
  option $solver
  set before = "$curplot"
  sens v(b) ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the ac sensitivity analysis behind reset left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(rs - {$plot_s1}.rs) / abs({$plot_s1}.rs)) + vecmax(abs(rb - {$plot_s1}.rb) / abs({$plot_s1}.rb)) + vecmax(abs(cb - {$plot_s1}.cb) / abs({$plot_s1}.cb)) + vecmax(abs(d1:is - {$plot_s1}.d1:is) / abs({$plot_s1}.d1:is)) + abs(length(rs) - 3)
  if not (const.c < 1e-12)
    print rs {$plot_s1}.rs d1:is {$plot_s1}.d1:is
    echo "ERROR: E, $solver: behind reset, sens ... ac has not the values of the first for rs, rb, cb and the is of d1 (off by $&const.c)"
    quit 1
  end
  remcirc
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with KLU and with Sparse, came to their end"
  quit 1
end

echo "INFO: sens ... ac has the diode of the operating point, with KLU and with Sparse"
quit 0
