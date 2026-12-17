* A sensitivity analysis of a parameter whose value in the deck makes two
* nets of a Verilog-A module one node: the kinds of it that col_res is not
*
* sens-collapse.cmd holds what the analysis has for the r of col_res,
* which is 0 in the deck: the inner net n is at the terminal a, the tie is
* written V(a, n) <+ 0, what stands behind it is that one net, and the
* module has no charge. The analysis works the effect of such a parameter
* out by itself: the part of the module behind the tie is lower by the
* current into it times the resistance. The modules of sensapart.va have
* what col_res has not, and each part here is a deck whose value is
* worked out by hand.
*
* sensapart_compact.osdi is sensapart.va built with OpenVAF-Reloaded at
* its commit ab1a0664 (README).
*
* A. sens-apart-rev.cir, ap_rev: the tie written V(n, a) <+ 0, so that the
*    net that floats is the first one of the pair. r in series with the
*    1 kOhm of the deck, rs, between 3 V and 1 kOhm with 1 uF:
*    -3 * 1k / 3k^2 = -1/3 mV per Ohm, and -zb / (zb + 2k)^2 at two
*    frequencies, zb being the 1 kOhm and the 1 uF at b.
* B. sens-apart-ref.cir, ap_ref: an inner net t at the reference node,
*    V(t) <+ 0, with rth Ohm to it otherwise. t takes Va / 1k + Vb / 2k
*    from the two terminals, and b follows it by zt / 2k, zt being what b
*    has to the reference node: (1.5 / 1k + 1.5 / 2k) * 1.5k / 2k =
*    1.6875 mV per Ohm at DC, and (0.5 / 1k + 1m * zt / 2k) * zt / 2k at
*    two frequencies.
* C. sens-apart-two.cir, ap_two: two inner nets at the terminal a under
*    r1 and r2, both 0. Behind r1 stand both nets, with the 2 kOhm of the
*    one and the 1 kOhm of the other: -3 * 1k / (8k/3)^2 = -27/64 mV per
*    Ohm of r1. Behind r2 stands the second alone: 4/9 of that,
*    -3/16 mV per Ohm. At two frequencies -zb / (zb + 1k + 2k/3)^2 and
*    4/9 of it.
* D. sens-apart-inner.cir, ap_two with r1 = 1 kOhm: the first inner net
*    is a node of the circuit, and the second is at it under r2 = 0:
*    -(4/9) * 3 * 1k / (11k/3)^2 = -12/121 mV per Ohm of r2, and
*    -(4/9) zb / (zb + 2k + 2k/3)^2 at two frequencies. r1 is no 0, and
*    the analysis has it the common way, -27/121 mV per Ohm.
*    The node of the two nets has the name of the first, nq#n1, and it
*    is the second that r2 takes off it. That node is lower than the
*    source by the current through the 2 kOhm ahead of it:
*    (4/9) * 3 * 2k / (11k/3)^2 = 24/121 mV per Ohm of r2, and
*    (4/9) 2k / (zb + 2k + 2k/3)^2 at two frequencies. With the first
*    net taken for the one that comes off, b has the same value and
*    this node is lower by the current through r2, 6/11 mA:
*    -42/121 mV per Ohm.
* E. sens-apart-cap.cir, ap_cap: charges at the inner net, 0.5 uF beside
*    its 1 kOhm to b and 0.25 uF to the reference node, and 1 F beside
*    the r Ohm. -1/3 mV per Ohm at DC. At a frequency, with zs the way
*    from n over b to the reference node, 1 / ym + zb, and zn that beside
*    the 0.25 uF: -zn / (1k + zn)^2 * zb / zs. The 1 F is not in it: the
*    voltage across a resistance that goes to 0 is the resistance times
*    the current, whatever stands beside it.
* F. sens-apart-eval.cir, ap_eval: a conductance between the two nets
*    that the module works out in each evaluation, at DC: -1/3 mV per
*    Ohm. The analysis evaluates the instance with r moved before it
*    reads what stands between the two nets.
* G. sens-apart-pair.cir, ap_term: a tie between two terminals, which
*    a branch of 0 V of the simulator holds together, and two instances
*    of it between the same two nodes, which have one such branch. 0 for
*    the r of each, at DC and at two frequencies: the other instance is
*    a tie still. For the 1 kOhm of the deck in series -3 * 1k / 2k^2 =
*    -0.75 mV per Ohm.
* H. sens-apart-chain.cir: two of ap_rev and two of ap_two in series,
*    -27/256 mV per Ohm of each r and r1 and -3/64 mV per Ohm of each r2,
*    on one thread and on three, with the same numbers.
*
* A to H with KLU and with Sparse. What the analysis has for such a
* parameter is no difference of two loads: each value is held to 1e-9 of
* the one worked out by hand. Where the parameter is in series with rs,
* it is also held to 1e-4 of what the analysis has for rs, which it moves
* by a millionth.
*
* Each part passed on the ngspice that it was written on, the one of
* sens-collapse.cmd. What A to F fail on was seen with a ngspice that
* had one line of the loader changed for it, built for that run and
* built back. A fails on a ngspice that takes the second net of every
* pair for the one that floats, B on one that looks for what stands
* between the two nets in the row of the other net alone, which the
* reference node has not, C on one that takes the current into one net
* of the part for the current into the part, D on one that takes an
* inner net which is a node of the circuit for a part that floats, by
* its value at that net alone (off by 2.75 of it; its values at b are
* what they are without that), E on one that leaves the charges at the
* inner net out, or that takes the charge beside the resistance into
* what stands between the two nets (off by 1e-3 of the value at the
* first frequency), and F on one that reads the entries of the module
* without evaluating it, which has 0 there. G is by the code of the
* loader alone: it fails on a ngspice that takes the current of the
* branch of 0 V for the current through the instance that has the
* branch, which has -0.75 mV per Ohm for that one, and none was built
* that does. Not held here: the r of ap_eval in 'sens ... ac',
* which was 0 as long as nothing was evaluated there and which part B
* of sens-ac-bias.cmd holds (doc/codex/issues/0123), and the r of one
* ap_term alone between two nodes, for which the analysis has 0 where
* the value of a resistor in series is right (doc/codex/issues/0118).
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi sensapart_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let c = 1
let d = 1
let k = 1
let one = 0

foreach solver klu sparse

* --- A. the inner net is the first net of the pair
  source sens-apart-rev.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r * 3k + 1)
  let const.d = 1
  let const.d = abs(nq_r / rs - 1)
  if not (const.c < 1e-9)
    print nq_r rs
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r of -1/3 m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r rs
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 2k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq_r - want) / abs(want)) + abs(length(nq_r) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nq_r - rs) / abs(rs))
  if not (const.c < 1e-9)
    print nq_r want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r of -zb / (zb + 2k)^2 to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r rs
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r at two frequencies that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- B. an inner net at the reference node
  source sens-apart-ref.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_rth / 1.6875m - 1)
  if not (const.c < 1e-9)
    print nq_rth
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to rth of 1.6875m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zt = 1 / (1 / 6k + 1 / 2k + j(2 * pi * frequency * 1u))
  let want = (0.5m + 1m * zt / 2k) * zt / 2k
  let const.c = 1
  let const.c = vecmax(abs(nq_rth - want) / abs(want)) + abs(length(nq_rth) - 2)
  let const.d = 1
  let const.d = abs(real(want[0]) - 4.8816568e-5) + abs(imag(want[0]) + 3.3284024e-4)
  if not (const.c < 1e-9)
    print nq_rth want
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to rth of (0.5m + 1m zt / 2k) zt / 2k to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-10)
    print want
    echo "ERROR: B, $solver: expected (4.8816568e-5, -3.3284024e-4) for the value worked out by hand at the first frequency (off by $&const.d)"
    quit 1
  end
  remcirc

* --- C. two inner nets behind one terminal
  source sens-apart-two.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r1 * 64k / 27 + 1) + abs(nq_r2 * 16k / 3 + 1)
  let const.d = 1
  let const.d = abs(nq_r1 / rs - 1)
  if not (const.c < 1e-9)
    print nq_r1 nq_r2 rs
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to r1 of -27/64 m and to r2 of -3/16 m to 1e-9 of them (off by $&const.c of them)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r1 rs
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to r1 that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 1k + 2k / 3)^2
  let const.c = 1
  let const.c = vecmax(abs(nq_r1 - want) / abs(want)) + vecmax(abs(nq_r2 - want * 4 / 9) / abs(want)) + abs(length(nq_r1) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nq_r1 - rs) / abs(rs))
  if not (const.c < 1e-9)
    print nq_r1 nq_r2 want
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to r1 of -zb / (zb + 1k + 2k/3)^2 and to r2 of 4/9 of it, to 1e-9 at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r1 rs
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to r1 at two frequencies that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- D. an inner net at an inner net that is a node of the circuit
  source sens-apart-inner.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r2 * 121k / 12 + 1)
  let const.d = 1
  let const.d = abs(nq_r1 * 121k / 27 + 1) + abs(nq_r1 / rs - 1)
  if not (const.c < 1e-9)
    print nq_r1 nq_r2 rs
    echo "ERROR: D, $solver: expected a sensitivity of v(b) to r2 of -12/121 m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r1 rs
    echo "ERROR: D, $solver: expected a sensitivity of v(b) to r1, which is 1 kOhm, of -27/121 m, and the same to rs, in series with it (off by $&const.d of them)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 2k + 2k / 3)^2
  let const.c = 1
  let const.c = vecmax(abs(nq_r2 - want * 4 / 9) / abs(want)) + abs(length(nq_r2) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nq_r1 - want) / abs(want))
  if not (const.c < 1e-9)
    print nq_r2 want
    echo "ERROR: D, $solver: expected a sensitivity of v(b) to r2 of 4/9 of -zb / (zb + 2k + 2k/3)^2 to 1e-9 at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r1 want
    echo "ERROR: D, $solver: expected a sensitivity of v(b) to r1, which is 1 kOhm, of -zb / (zb + 2k + 2k/3)^2 at each of two frequencies (off by $&const.d of it)"
    quit 1
  end

* the node of the two nets has the name of n1, and n2 is the one that
* comes off it: which of the two the analysis takes for that shows in the
* voltage of this node alone
  set before = "$curplot"
  sens v(nq#n1)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the sensitivity analysis of the inner net left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r2 * 121k / 24 - 1)
  if not (const.c < 1e-9)
    print nq_r1 nq_r2 rs
    echo "ERROR: D, $solver: expected a sensitivity of v(nq#n1), the inner net that r2 leaves where it is, to r2 of 24/121 m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(nq#n1) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the ac sensitivity analysis of the inner net left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = 2k / (zb + 2k + 2k / 3)^2 * 4 / 9
  let const.c = 1
  let const.c = vecmax(abs(nq_r2 - want) / abs(want)) + abs(length(nq_r2) - 2)
  if not (const.c < 1e-9)
    print nq_r2 want
    echo "ERROR: D, $solver: expected a sensitivity of v(nq#n1), the inner net that r2 leaves where it is, to r2 of 4/9 of 2k / (zb + 2k + 2k/3)^2 to 1e-9 at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- E. charges at the inner net and beside the resistance
  source sens-apart-cap.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r * 3k + 1)
  let const.d = 1
  let const.d = abs(nq_r / rs - 1)
  if not (const.c < 1e-9)
    print nq_r rs
    echo "ERROR: E, $solver: expected a sensitivity of v(b) to r of -1/3 m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r rs
    echo "ERROR: E, $solver: expected a sensitivity of v(b) to r that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let w = 2 * pi * frequency
  let zb = 1k / (1 + j(w * 1m))
  let zs = 1k / (1 + j(w * 0.5m)) + zb
  let zn = 1 / (j(w * 0.25u) + 1 / zs)
  let want = -zn / (1k + zn)^2 * zb / zs
  let const.c = 1
  let const.c = vecmax(abs(nq_r - want) / abs(want)) + abs(length(nq_r) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nq_r - rs) / abs(rs))
  let const.k = 1
  let const.k = abs(real(want[0]) + 1.3322343e-4) + abs(imag(want[0]) - 1.0447057e-5)
  if not (const.c < 1e-9)
    print nq_r want
    echo "ERROR: E, $solver: expected a sensitivity of v(b) to r of -zn / (1k + zn)^2 zb / zs to 1e-9 of it at each of two frequencies, with the charges at the inner net and without the 1 F beside r (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r rs
    echo "ERROR: E, $solver: expected a sensitivity of v(b) to r at two frequencies that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end
  if not (const.k < 1e-10)
    print want
    echo "ERROR: E, $solver: expected (-1.3322343e-4, 1.0447057e-5) for the value worked out by hand at the first frequency (off by $&const.k)"
    quit 1
  end
  remcirc

* --- F. a conductance that the evaluation works out
  source sens-apart-eval.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r * 3k + 1)
  let const.d = 1
  let const.d = abs(nq_r / rs - 1)
  if not (const.c < 1e-9)
    print nq_r rs
    echo "ERROR: F, $solver: expected a sensitivity of v(b) to r of -1/3 m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r rs
    echo "ERROR: F, $solver: expected a sensitivity of v(b) to r that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- G. two ties between the same two terminals
  source sens-apart-pair.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq1_r) + abs(nq2_r)
  let const.d = 1
  let const.d = abs(rs / -0.75m - 1)
  if not (const.c < 1e-12)
    print nq1_r nq2_r rs
    echo "ERROR: G, $solver: expected a sensitivity of v(b) of 0 to the r of each of two instances between the same two nodes, as the other one is a tie still (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq1_r nq2_r rs
    echo "ERROR: G, $solver: expected a sensitivity of v(b) to rs of -0.75m (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 1k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq1_r)) + vecmax(abs(nq2_r)) + abs(length(nq1_r) - 2)
  let const.d = 1
  let const.d = vecmax(abs(rs - want) / abs(want))
  if not (const.c < 1e-12)
    print nq1_r nq2_r rs
    echo "ERROR: G, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of each of two instances between the same two nodes, as the other one is a tie still (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print rs want
    echo "ERROR: G, $solver: expected a sensitivity of v(b) to rs of -zb / (zb + 1k)^2 at each of two frequencies (off by $&const.d of it)"
    quit 1
  end
  remcirc
end

* --- H. four instances in series, on one thread and on three
foreach solver klu sparse
  set num_threads = 1
  set osdi_threads_from = 0
  source sens-apart-chain.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the sensitivity analysis on one thread left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq1_r * 256k / 27 + 1) + abs(nq3_r * 256k / 27 + 1) + abs(nq2_r1 * 256k / 27 + 1) + abs(nq4_r1 * 256k / 27 + 1) + abs(nq2_r2 * 64k / 3 + 1) + abs(nq4_r2 * 64k / 3 + 1)
  let const.one = 0
  let const.one = nq1_r + 2 * nq2_r1 + 4 * nq2_r2 + 8 * nq3_r + 16 * nq4_r1 + 32 * nq4_r2
  if not (const.c < 1e-9)
    print nq1_r nq2_r1 nq2_r2 nq3_r nq4_r1 nq4_r2
    echo "ERROR: H, $solver: expected, on one thread, a sensitivity of v(b) of -27/256 m to the r of nq1 and nq3 and to the r1 of nq2 and nq4, and of -3/64 m to the r2 of nq2 and nq4, to 1e-9 of them (off by $&const.c of them)"
    quit 1
  end
  remcirc

  set num_threads = 3
  set osdi_threads_from = 1
  source sens-apart-chain.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the sensitivity analysis on three threads left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq1_r * 256k / 27 + 1) + abs(nq3_r * 256k / 27 + 1) + abs(nq2_r1 * 256k / 27 + 1) + abs(nq4_r1 * 256k / 27 + 1) + abs(nq2_r2 * 64k / 3 + 1) + abs(nq4_r2 * 64k / 3 + 1)
  let const.d = 1
  let const.d = abs((nq1_r + 2 * nq2_r1 + 4 * nq2_r2 + 8 * nq3_r + 16 * nq4_r1 + 32 * nq4_r2) / const.one - 1)
  if not (const.c < 1e-9)
    print nq1_r nq2_r1 nq2_r2 nq3_r nq4_r1 nq4_r2
    echo "ERROR: H, $solver: expected, on three threads, a sensitivity of v(b) of -27/256 m to the r of nq1 and nq3 and to the r1 of nq2 and nq4, and of -3/64 m to the r2 of nq2 and nq4, to 1e-9 of them (off by $&const.c of them)"
    quit 1
  end
  if not (const.d < 1e-12)
    print nq1_r nq2_r1 nq2_r2 nq3_r nq4_r1 nq4_r2
    echo "ERROR: H, $solver: the sensitivity analysis on three threads has other values than on one thread (their sum is off by $&const.d of it)"
    quit 1
  end
  remcirc
end

echo "INFO: a parameter of a Verilog-A module that is 0 in the deck has its sensitivity where the inner net is written first, is at the reference node, is one of two, stands at another inner net and has charges, and 0 where another instance is a tie between the same two nodes, at DC and at two frequencies, with KLU and with Sparse, on one thread and on three"
quit 0
