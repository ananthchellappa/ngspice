* sens ... ac has a Verilog-A module as it is at the operating point
*
* An ac sensitivity analysis works on the small-signal circuit of the
* operating point, and takes for each parameter what a value a millionth
* away changes in the matrix of that circuit, with the voltages of the
* operating point held. It set the circuit up anew for each frequency and
* loaded every device from the new vectors, which are 0: a module was
* the one that has no voltage at its terminals. And it loaded the ac
* matrix of a module twice from one evaluation, so that a parameter of
* the module had 0 where its effect is in the evaluation, which is where
* a module has it unless its setup code works the value out
* (tests/regression/pipe/sens-ac-bias-diode.cmd has the same for a
* diode, and doc/codex/issues/0123 the whole).
*
* sensapart_compact.osdi is sensapart.va built with OpenVAF-Reloaded at
* its commit ab1a0664 (README).
*
* A. sens-ac-bias.cir, ap_eval with r = 1k: V(a, n) (1 + V(a, n)) / r
*    flows from a to the inner net n, a conductance of
*    g = (1 + 2 V(a, n)) / r, and 1 kOhm stands from n to b. 3 V, rs,
*    the module, and rb with cb at b. V(a, n) is 0.535 V at the
*    operating point, v(a) - 2 v(b) there, and g is 2.07 mS, 1 mS
*    without a voltage. With zb = rb / (1 + j w rb cb) and
*    zz = rs + 1 / g + 1k + zb, v(b) = zb / zz and
*
*      rs     -zb / zz^2
*      nq_r   -zb / zz^2 / (1 + 2 V(a, n))
*      nq_m   zb (1 / g + 1k) / zz^2
*      cb     -j w zb^2 (zz - zb) / zz^2
*
*    nq_m is the multiplier of the instance. Each of the four to 1e-8
*    of the value by hand. The analysis moves a parameter by 1e-6 of it
*    and divides what that does to the matrix by the step: for a
*    resistance, rs and the r of the module, it has the derivative over
*    1 + 1e-6, and those two are held times 1 + 1e-6. In the multiplier
*    and in cb the matrix is linear; cb is also held to 1e-7 of the
*    difference of two ac analyses 1e-4 of it above and below, as it
*    carries no direct current. What rs and r do to the operating point
*    is not in their values: the value for rs is 5 per cent off the
*    difference of two ac analyses 0.2 Ohm apart, and the one for r is
*    1.49 times that difference.
* B. sens-apart-eval.cir, the same module with r = 0, where n is at a
*    and r takes the two apart: -zb / (zb + 2k)^2. The analysis works
*    that out from the conductance which the module has between the two
*    nets with the moved value, and the module has that one from its
*    evaluation (sens-apart.cmd has the modules that have it from their
*    setup code, and this one at DC). And the multiplier of that
*    instance, zb 1k / (zb + 2k)^2.
* C. A with three threads, and the module evaluated by them: the numbers
*    of one thread.
* D. initstep-list.cir, the modules ilist and ilistk of
*    isteplist_hs.osdi (initstep-list.cmd), at 1, 2 and 3 kHz: the
*    output c1 of n1, and c2 of its twin with hidden state, is 2 V(in)
*    where the statement under @(initial_step("ac")) ran and V(in)
*    where it did not. An ac pass loads the modules in the small-signal
*    mode, as an ac analysis does behind its operating point, so a
*    module is told that analysis and the statement runs: the value for
*    the amplitude of the source is 2 for v(c1) and for v(c2), which is
*    what the ac analysis has for the two. The load of a new setup was
*    told the operating point alone, and the value was 1.
*
* With KLU and with Sparse, at three frequencies from 1e3 to 1e4 rad/s.
* What must be as it was: the direct sensitivities of v(b) in A, to 1e-7
* of what the ngspice before this change had (they are the numbers of
* one machine, and on a second one the value for the r of nq is 1.1e-9
* apart between KLU and Sparse in one build;
* tests/regression/pipe/sens-ac-bias-amp.cmd says where that comes
* from), and behind sens ... ac an
* ac analysis with the values of the one before it.
*
* It fails in A on a ngspice that loads the devices from vectors that
* are 0: rs has (-4.96e-5, 2.72e-5) at the first frequency, which is
* -zb / zz^2 with 1 mS, where (-6.95e-5, 3.38e-5) is right. On one that
* has the operating point and does not evaluate the module with the
* moved value, nq_r is (0, 0) in A, which was seen with a ngspice built
* for that run, and in B, which the ngspice before this change has.
* That one has (0.17, -0.16) and (0.23, -0.15) for nq_m in A and in B
* at the first frequency, where (0.10, -0.05) and (0.10, -0.04) are
* right: seen with the two formulas of those checks run on it. It has 1
* in D for both outputs, seen with the lines of that part run on it.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi sensapart_compact.osdi
osdi isteplist_hs.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let c = 1
let v = 0
let rounds = 0

foreach solver klu sparse

* --- A. a conductance that hangs on the voltage across it
  set num_threads = 1
  set osdi_threads_from = 0
  source sens-ac-bias.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.v = 0
  let const.v = v(a) - 2 * v(b)
  if not (abs(const.v / 0.535183763419 - 1) < 1e-9)
    echo "ERROR: A, $solver: expected 0.535183763419 V across the conductance of the module at the operating point (it has $&const.v)"
    quit 1
  end
  set before = "$curplot"
  ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the ac analysis left no plot"
    quit 1
  end
  set plot_ac1 = "$curplot"

  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(rs / -2.3588951186882e-04 - 1) + abs(rb / 5.8571508040918e-04 - 1) + abs(nq_r / -1.1393605659090e-04 - 1) + abs(va / 2.8710831716853e-01 - 1)
  if not (const.c < 1e-7)
    print rs rb nq_r va
    echo "ERROR: A, $solver: expected the direct sensitivities of v(b) to rs, rb, the r of nq and va that the analysis had before, -2.3588951186882e-04, 5.8571508040918e-04, -1.1393605659090e-04 and 2.8710831716853e-01, to 1e-7 of them (off by $&const.c)"
    quit 1
  end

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
  let zb = 1k / (1 + j(w * 1m))
  let zz = 1k + 1k / (1 + 2 * const.v) + 1k + zb
  let want = -zb / zz^2
  let const.c = 1
  let const.c = vecmax(abs(rs * (1 + 1e-6) - want) / abs(want)) + abs(length(rs) - 3)
  if not (const.c < 1e-8)
    print rs want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to rs of -zb / zz^2 over 1 + 1e-6, to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  let want = -zb / zz^2 / (1 + 2 * const.v)
  let const.c = 1
  let const.c = vecmax(abs(nq_r * (1 + 1e-6) - want) / abs(want)) + abs(length(nq_r) - 3)
  if not (const.c < 1e-8)
    print nq_r want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to the r of nq of -zb / zz^2 / (1 + 2 V(a, n)) over 1 + 1e-6, to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  let want = zb * (1k / (1 + 2 * const.v) + 1k) / zz^2
  let const.c = 1
  let const.c = vecmax(abs(nq_m - want) / abs(want)) + abs(length(nq_m) - 3)
  if not (const.c < 1e-8)
    print nq_m want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to the multiplier of nq of zb (1 / g + 1k) / zz^2 to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  let want = -j(w) * zb^2 * (zz - zb) / zz^2
  let const.c = 1
  let const.c = vecmax(abs(cb - want) / abs(want)) + abs(length(cb) - 3)
  if not (const.c < 1e-8)
    print cb want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to cb of -j w zb^2 (zz - zb) / zz^2 to 1e-8 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end

  set before = "$curplot"
  ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the ac analysis behind sens ... ac left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(b) - {$plot_ac1}.v(b)) / abs({$plot_ac1}.v(b))) + abs(length(v(b)) - 3)
  if not (const.c < 1e-12)
    print v(b) {$plot_ac1}.v(b)
    echo "ERROR: A, $solver: behind sens ... ac an ac analysis has not the v(b) of the one before it (off by $&const.c of it)"
    quit 1
  end

  alter cb = 1.0001u
  ac lin 3 159.15494309189535 1591.5494309189535
  set plot_up = "$curplot"
  alter cb = 0.9999u
  ac lin 3 159.15494309189535 1591.5494309189535
  alter cb = 1u
  let want = ({$plot_up}.v(b) - v(b)) / 0.0002u
  let const.c = 1
  let const.c = vecmax(abs({$plot_s1}.cb - want) / abs(want)) + abs(length(want) - 3)
  if not (const.c < 1e-7)
    print {$plot_s1}.cb want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to cb that is the difference of two ac analyses, to 1e-7 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- B. the same conductance where its two nets are one node
  source sens-apart-eval.cir
  option $solver
  set before = "$curplot"
  sens v(b) ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 2k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq_r - want) / abs(want)) + abs(length(nq_r) - 3)
  if not (const.c < 1e-9)
    print nq_r want
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to the r of nq, which is 0, of -zb / (zb + 2k)^2 to 1e-9 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  let want = zb * 1k / (zb + 2k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq_m - want) / abs(want)) + abs(length(nq_m) - 3)
  if not (const.c < 1e-9)
    print nq_m want
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to the multiplier of nq of zb 1k / (zb + 2k)^2 to 1e-9 of it at each of three frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- C. on three threads
  set num_threads = 3
  set osdi_threads_from = 1
  source sens-ac-bias.cir
  option $solver
  set before = "$curplot"
  sens v(b) ac lin 3 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis on three threads left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(rs - {$plot_s1}.rs) / abs({$plot_s1}.rs)) + vecmax(abs(nq_r - {$plot_s1}.nq_r) / abs({$plot_s1}.nq_r)) + vecmax(abs(nq_m - {$plot_s1}.nq_m) / abs({$plot_s1}.nq_m)) + vecmax(abs(cb - {$plot_s1}.cb) / abs({$plot_s1}.cb)) + abs(length(rs) - 3)
  if not (const.c < 1e-12)
    print rs {$plot_s1}.rs nq_r {$plot_s1}.nq_r nq_m {$plot_s1}.nq_m
    echo "ERROR: C, $solver: sens ... ac on three threads has not the values of one thread for rs, the r and the multiplier of nq and cb (off by $&const.c)"
    quit 1
  end
  remcirc

* --- D. a module is told the small-signal analysis
  set num_threads = 1
  set osdi_threads_from = 0
  source initstep-list.cir
  option $solver
  set before = "$curplot"
  ac lin 3 1k 3k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the ac analysis left no plot"
    quit 1
  end
  set plot_ac2 = "$curplot"
  let const.c = 1
  let const.c = vecmax(abs(v(c1) - 2)) + vecmax(abs(v(c2) - 2)) + abs(length(v(c1)) - 3)
  if not (const.c < 1e-9)
    print v(c1) v(c2)
    echo "ERROR: D, $solver: expected v(c1) and v(c2) of 2 at each of three frequencies of an ac analysis, where the statement that waits for the first step of an ac analysis ran (off by $&const.c): the circuit is not the one this part is written for"
    quit 1
  end
  foreach out c1 c2
    set before = "$curplot"
    sens v($out) vin_acmag ac lin 3 1k 3k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: D, $solver: the ac sensitivity analysis of v($out) left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = vecmax(abs(vin_acmag - {$plot_ac2}.v($out))) + abs(length(vin_acmag) - 3)
    if not (const.c < 1e-9)
      print vin_acmag {$plot_ac2}.v($out)
      echo "ERROR: D, $solver: expected a sensitivity of v($out) to the amplitude of vin of 2 at each of three frequencies, the v($out) of the ac analysis, in which the statement that waits for the first step of an ac analysis runs (off by $&const.c)"
      quit 1
    end
  end
  remcirc
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with KLU and with Sparse, came to their end"
  quit 1
end

set num_threads = 1
unset osdi_threads_from
echo "INFO: sens ... ac has the module of the operating point, with KLU and with Sparse"
quit 0
