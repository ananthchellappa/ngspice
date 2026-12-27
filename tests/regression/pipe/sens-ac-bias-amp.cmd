* sens ... ac has a transistor as it is at the operating point
*
* sens-ac-bias-diode.cmd says what was wrong and holds the values of a
* diode by hand. This one holds three amplifiers against the difference
* of two ac analyses, for the parameters that leave the voltages of the
* operating point where they are: for those the analysis has to give
* what the two ac analyses give. What a parameter does to the operating
* point is not in its result (see there): in A the value for rc is 0.8
* per cent off the difference of two ac analyses, and the values for
* re, r1 and r2, which set the current of the transistor and are hardly
* in the small-signal circuit, are not held here; two ac analyses give
* 2 to 300 times as much for them.
*
* A. sens-ac-bias-bjt.cir, a common-emitter stage with its bias from a
*    divider, with cin ahead of the base and cout and rl behind the
*    collector: the three carry no direct current. The transistor has
*    resistances at its terminals, so three nodes of its own, which the
*    analysis makes anew for each frequency. At 20, 110 and 200 Hz,
*    where the two capacitors act.
* B. sens-ac-bias-mos.cir, a common-source stage whose drain is fed
*    through an inductor: the gate is at its source of 1.2 V and the
*    drain at the supply, whatever the transistor is, so its own
*    parameters move no voltage either: w of the instance, and kp, vto
*    and lambda of the model. They act through the evaluation of the
*    transistor, which the analysis makes anew with the moved value, at
*    the voltages of the operating point. The model is level 1, which
*    keeps what it evaluates in the instance and loads the matrix in
*    each evaluation. At 10, 55 and 100 kHz; at the last the
*    capacitances of the transistor are 3e-3 of what it drives.
* C. sens-ac-bias-bsim4.cir, two BSIM4 transistors fed the same way, on
*    one thread and on three, which share the load of that model: the w
*    of the first against two ac analyses, and the same numbers on three
*    threads as on one. The analysis is asked for three parameters
*    there: moved by 1e-6, many a parameter of that model is out of its
*    range, which is said in a line each.
*
* With KLU and with Sparse. The reference is the difference of two ac
* analyses 1e-4 of the parameter above and below its value, and the
* square of that step is what limits it: 1e-7 of the value. A
* capacitance, and w and kp in B, in which the matrix is linear, are
* held to that. So is a resistance, times 1 + 1e-6: the analysis moves
* it by 1e-6 of it and divides what that does to the conductance by the
* step, which is the derivative over 1 + 1e-6. The matrix is not linear
* in vto and lambda in B and in w in C, and the analysis takes its step
* of 1e-6 of the value to one side: the first two are held to 1e-6 and
* the last, which is 5.5e-7 off, to 3e-6.
*
* What must be as it was: the direct sensitivities, of v(c) in A to
* 1e-9 and of i(vdd) in B to 1e-7 of what the ngspice before this
* change had. The analysis divides what a step of 1e-6 of a value does
* to the output by that step, so the rounding of the output is a
* million times as large in the result, and the held numbers are those
* of one machine. In B the values for w, kp and lambda are -1.4375,
* -2.875 and -7.5e-4: the held numbers are 1.0e-10, 1.0e-10 and 3.4e-9
* of them away, and a second machine had them 6.5e-10, 6.5e-10 and
* 3.5e-9 away on the other side, with either solver, 8.4e-9 from the
* held numbers in the sum of the four. The value for vto is the same
* on both, 7.0e-7 off 1.15e-3 by the step to one side, and that is
* what the bound still holds: with a step that is twice as long the
* sum is 7.0e-7.
*
* It fails in A on a ngspice that loads the devices from vectors that
* are 0: the transistor is off, and rl has (6.8e-14, 4.3e-14) at 20 Hz
* where (-7.9e-5, -3.5e-4) is right.
*
* Every check is fail-fast with 'quit 1'. Each number that a check reads
* is seeded with a value that fails, and each check passes on a
* comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 1
let rounds = 0

foreach solver klu sparse

* --- A. the common-emitter stage
  source sens-ac-bias-bjt.cir
  option $solver
  set before = "$curplot"
  sens v(c)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(rc / -4.40432926963e-04 - 1) + abs(r1 / 5.5499029948807e-05 - 1) + abs(r2 / -2.4858232050325e-04 - 1) + abs(re / 1.5986238056425e-03 - 1) + abs(vcc / 3.6833551463357e-01 - 1)
  if not (const.c < 1e-9)
    print rc r1 r2 re vcc
    echo "ERROR: A, $solver: expected the direct sensitivities of v(c) to rc, r1, r2, re and vcc that the analysis had before, -4.40432926963e-04, 5.5499029948807e-05, -2.4858232050325e-04, 1.5986238056425e-03 and 3.6833551463357e-01, to 1e-9 of them (off by $&const.c)"
    quit 1
  end
  set before = "$curplot"
  sens v(out) ac lin 3 20 200
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  set plot_s = "$curplot"

  alter rl = 10001
  ac lin 3 20 200
  set plot_up = "$curplot"
  alter rl = 9999
  ac lin 3 20 200
  alter rl = 10k
  let want = ({$plot_up}.v(out) - v(out)) / 2
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.rl * (1 + 1e-6) - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.rl) - 3)
  if not (const.c < 1e-7)
    print {$plot_s}.rl want
    echo "ERROR: A, $solver: expected a sensitivity of v(out) to rl that is the difference of two ac analyses over 1 + 1e-6, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

  alter cout = 1.0001u
  ac lin 3 20 200
  set plot_up = "$curplot"
  alter cout = 0.9999u
  ac lin 3 20 200
  alter cout = 1u
  let want = ({$plot_up}.v(out) - v(out)) / 0.0002u
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.cout - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.cout) - 3)
  if not (const.c < 1e-7)
    print {$plot_s}.cout want
    echo "ERROR: A, $solver: expected a sensitivity of v(out) to cout that is the difference of two ac analyses, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

  alter cin = 1.0001u
  ac lin 3 20 200
  set plot_up = "$curplot"
  alter cin = 0.9999u
  ac lin 3 20 200
  alter cin = 1u
  let want = ({$plot_up}.v(out) - v(out)) / 0.0002u
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.cin - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.cin) - 3)
  if not (const.c < 1e-7)
    print {$plot_s}.cin want
    echo "ERROR: A, $solver: expected a sensitivity of v(out) to cin that is the difference of two ac analyses, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- B. the common-source stage that is fed through an inductor
  source sens-ac-bias-mos.cir
  option $solver
  set before = "$curplot"
  sens i(vdd)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(m1_w / -1.4375000001463 - 1) + abs(m1:kp / -2.8750000002926 - 1) + abs(m1:vto / 1.149999194882e-03 - 1) + abs(m1:lambda / -7.49999997450e-04 - 1)
  if not (const.c < 1e-7)
    print m1_w m1:kp m1:vto m1:lambda
    echo "ERROR: B, $solver: expected the direct sensitivities of i(vdd) to the w of m1 and to its kp, vto and lambda that the analysis had before, -1.4375000001463, -2.8750000002926, 1.149999194882e-03 and -7.49999997450e-04, to 1e-7 of them (off by $&const.c)"
    quit 1
  end
  set before = "$curplot"
  sens v(out) ac lin 3 10k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  set plot_s = "$curplot"

  alter rl = 2000.2
  ac lin 3 10k 100k
  set plot_up = "$curplot"
  alter rl = 1999.8
  ac lin 3 10k 100k
  alter rl = 2k
  let want = ({$plot_up}.v(out) - v(out)) / 0.4
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.rl * (1 + 1e-6) - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.rl) - 3)
  if not (const.c < 1e-7)
    print {$plot_s}.rl want
    echo "ERROR: B, $solver: expected a sensitivity of v(out) to rl that is the difference of two ac analyses over 1 + 1e-6, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

  alter m1 w = 200.02u
  ac lin 3 10k 100k
  set plot_up = "$curplot"
  alter m1 w = 199.98u
  ac lin 3 10k 100k
  alter m1 w = 200u
  let want = ({$plot_up}.v(out) - v(out)) / 0.04u
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.m1_w - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.m1_w) - 3)
  if not (const.c < 1e-7)
    print {$plot_s}.m1_w want
    echo "ERROR: B, $solver: expected a sensitivity of v(out) to the w of m1 that is the difference of two ac analyses, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

  altermod mn kp = 100.01u
  ac lin 3 10k 100k
  set plot_up = "$curplot"
  altermod mn kp = 99.99u
  ac lin 3 10k 100k
  altermod mn kp = 100u
  let want = ({$plot_up}.v(out) - v(out)) / 0.02u
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.m1:kp - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.m1:kp) - 3)
  if not (const.c < 1e-7)
    print {$plot_s}.m1:kp want
    echo "ERROR: B, $solver: expected a sensitivity of v(out) to the kp of m1 that is the difference of two ac analyses, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

  altermod mn vto = 0.70007
  ac lin 3 10k 100k
  set plot_up = "$curplot"
  altermod mn vto = 0.69993
  ac lin 3 10k 100k
  altermod mn vto = 0.7
  let want = ({$plot_up}.v(out) - v(out)) / 0.00014
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.m1:vto - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.m1:vto) - 3)
  if not (const.c < 1e-6)
    print {$plot_s}.m1:vto want
    echo "ERROR: B, $solver: expected a sensitivity of v(out) to the vto of m1 that is the difference of two ac analyses, to 1e-6 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

  altermod mn lambda = 0.050005
  ac lin 3 10k 100k
  set plot_up = "$curplot"
  altermod mn lambda = 0.049995
  ac lin 3 10k 100k
  altermod mn lambda = 0.05
  let want = ({$plot_up}.v(out) - v(out)) / 0.00001
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.m1:lambda - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.m1:lambda) - 3)
  if not (const.c < 1e-6)
    print {$plot_s}.m1:lambda want
    echo "ERROR: B, $solver: expected a sensitivity of v(out) to the lambda of m1 that is the difference of two ac analyses, to 1e-6 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- C. two BSIM4 transistors, on one thread and on three
  set num_threads = 1
  source sens-ac-bias-bsim4.cir
  option $solver
  set before = "$curplot"
  sens v(out) m1_w m2_w rl ac lin 3 10k 100meg
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis on one thread left no plot"
    quit 1
  end
  set plot_s = "$curplot"
  alter m1 w = 2.0002u
  ac lin 3 10k 100meg
  set plot_up = "$curplot"
  alter m1 w = 1.9998u
  ac lin 3 10k 100meg
  alter m1 w = 2u
  let want = ({$plot_up}.v(out) - v(out)) / 0.0004u
  let const.c = 1
  let const.c = vecmax(abs({$plot_s}.m1_w - want) / abs(want)) + abs(length(want) - 3) + abs(length({$plot_s}.m1_w) - 3)
  if not (const.c < 3e-6)
    print {$plot_s}.m1_w want
    echo "ERROR: C, $solver: expected a sensitivity of v(out) to the w of m1 that is the difference of two ac analyses, to 3e-6 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc
  set num_threads = 3
  source sens-ac-bias-bsim4.cir
  option $solver
  set before = "$curplot"
  sens v(out) m1_w m2_w rl ac lin 3 10k 100meg
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis on three threads left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(m1_w - {$plot_s}.m1_w) / abs({$plot_s}.m1_w)) + vecmax(abs(m2_w - {$plot_s}.m2_w) / abs({$plot_s}.m2_w)) + vecmax(abs(rl - {$plot_s}.rl) / abs({$plot_s}.rl)) + abs(length(m1_w) - 3)
  if not (const.c < 1e-12)
    print m1_w {$plot_s}.m1_w m2_w {$plot_s}.m2_w
    echo "ERROR: C, $solver: sens ... ac on three threads has not the values of one thread for the w of m1 and of m2 and for rl (off by $&const.c)"
    quit 1
  end
  remcirc
  set num_threads = 1
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with KLU and with Sparse, came to their end"
  quit 1
end

echo "INFO: sens ... ac has the transistors of the operating point, with KLU and with Sparse"
quit 0
