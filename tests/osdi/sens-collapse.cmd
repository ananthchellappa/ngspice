* A sensitivity analysis of a parameter whose value in the deck makes two
* nets of a Verilog-A module one node
*
* A resistance of a compact model is written as a current through it,
* I(a, n) <+ V(a, n) / r, and as a tie where it is 0, V(a, n) <+ 0, which
* the simulator carries out by making the two nets one node
* (collapse-ref.cmd). The sensitivity analysis moves r by 1e-6, loads the
* instance once more and takes what that load changed in the matrix for
* the effect of r. With r moved away from 0 the module has 1e6 S between
* two nets that are one node of the circuit, which is nothing, and beside
* an entry of that size the others have lost seven digits: the analysis
* had 0 for r, or the rounding of that load, where the voltage across r
* Ohm in series is r times the current through the tie.
*
* coltemp_up.osdi is coltemp.va built with the release v24.0.2mob of
* OpenVAF-Reloaded (README). col_res has the inner net n at its terminal
* a with r = 0, r Ohm from a to n otherwise, and 1 kOhm from n to b.
*
* A. collapse-temp-res.cir: 3 V at a, 1 kOhm from b to the reference
*    node. v(b) = 3 * 1k / (2k + r): -0.75 mV per Ohm of r, and as before
*    0.5 per V of the source and 0.75 mV per Ohm of the resistor of the
*    deck. A second analysis has the same, an operating point behind them
*    has 1.5 V at b, and so has the analysis behind 'reset'.
* B. sens-collapse.cir: the same behind 1 kOhm of the deck, rs, and with
*    1 uF at b. a is held by no source there, and what the analysis has
*    for r is what it has for rs, which is in series with it:
*    -3 * 1k / 3k^2 = -1/3 mV per Ohm.
* C. The same deck in 'sens v(b) ac' at two frequencies, 1e3 and 1e4
*    rad/s: -zb / (zb + 2k)^2 for r and for rs at both, with zb the
*    1 kOhm and the 1 uF at b. The analysis sets the circuit up anew for
*    the second.
* D. sens-collapse-two.cir: two instances in series, the first of them
*    twice in parallel (m=2): -0.24 mV per Ohm of its r, half of what
*    the r of the second has. The current through the tie and what the
*    module has between the two nets with r moved are the module's own,
*    with its multiplier.
* E. sens-collapse-ref.cir: the terminal a at the reference node, and
*    1 mA into b: 0.25 mV per Ohm.
*
* A to E with KLU and with Sparse. The analysis moves a parameter by a
* millionth, so its numbers are held to 1e-4 of theirs: what it has for
* rs in B is off by 1e-6 of it. What it has for r is no difference of two
* loads. It is the current through the tie times what the module has at
* its inner net with the value of the deck, which are numbers of the
* circuit as it is, and in B, C and D, where no source holds the node of
* the tie, it is held to 1e-9 of the value worked out by hand.
*
* It fails on a ngspice that takes the load of the instance with r moved
* for the effect of r: 0 in A, and in B 0.0546 where -0.000333 is right.
* It fails in B on one that reads what the module has at its inner net
* with r moved: the entry of that net is then 1e6 S and 1 mS in one
* number, 1000000.001, which has the 1 mS to 4.7e-8 of it, and so has
* the result.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi coltemp_up.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let c = 1
let d = 1
let tight = 1
let r1 = 0

foreach solver klu sparse

* --- A. the terminal of the tie at a source
  source collapse-temp-res.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.r1 = 0
  let const.r1 = nq_r
  let const.c = 1
  let const.c = abs(nq_r / -0.75m - 1)
  let const.d = 1
  let const.d = abs(va / 0.5 - 1) + abs(rb / 0.75m - 1)
  if not (const.c + const.d < 1e-4)
    print nq_r va rb
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r of -0.75m (off by $&const.c of it), to the source of 0.5 and to rb of 0.75m (off by $&const.d of them)"
    quit 1
  end

  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the second sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r - const.r1)
  if not (const.c < 1e-12)
    print nq_r
    echo "ERROR: A, $solver: a second sensitivity analysis has another value for r than the first, $&const.r1 (off by $&const.c)"
    quit 1
  end

  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the operating point behind the sensitivity analyses left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b) - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: expected v(b) = 1.5 in an operating point behind the sensitivity analyses (off by $&const.c)"
    quit 1
  end

  reset
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the sensitivity analysis behind 'reset' left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r - const.r1)
  if not (const.c < 1e-9)
    print nq_r
    echo "ERROR: A, $solver: the sensitivity analysis behind 'reset' has another value for r than the first, $&const.r1 (off by $&const.c)"
    quit 1
  end
  remcirc

* --- B. the terminal of the tie behind a resistor of the deck
  source sens-collapse.cir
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
  let const.c = abs(nq_r / rs - 1)
  let const.d = 1
  let const.d = abs(rs * 3k + 1) + abs(rb * 1.5k - 1) + abs(va * 3 - 1)
  if not (const.c + const.d < 1e-4)
    print nq_r rs rb va
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to r that is the one to rs, in series with it (off by $&const.c of it), -0.333333m for rs, 0.666667m for rb and 0.333333 for the source (off by $&const.d of them)"
    quit 1
  end
  let const.tight = 1
  let const.tight = abs(nq_r * 3k + 1)
  if not (const.tight < 1e-9)
    print nq_r
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to r of -1/3 m to 1e-9 of it, as it is no difference of two loads (off by $&const.tight of it)"
    quit 1
  end

* --- C. the same at two frequencies
  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 2k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq_r - want)) + abs(length(nq_r) - 2)
  let const.d = 1
  let const.d = vecmax(abs(rs - want)) + abs(real(want[0]) + 1.005917e-4) + abs(imag(want[0]) - 4.142012e-5)
  if not (const.c + const.d < 1e-8)
    print nq_r rs want
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to r of -zb / (zb + 2k)^2 at each of two frequencies, (-1.005917e-4, 4.142012e-5) at the first (off by $&const.c), and the same to rs (off by $&const.d)"
    quit 1
  end
  let const.tight = 1
  let const.tight = vecmax(abs(nq_r - want) / abs(want))
  if not (const.tight < 1e-9)
    print nq_r want
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to r of -zb / (zb + 2k)^2 to 1e-9 of it at both frequencies, as it is no difference of two loads (off by $&const.tight of it)"
    quit 1
  end
  remcirc

* --- D. two in series, the first twice in parallel
  source sens-collapse-two.cir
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
  let const.c = abs(nq1_r / -0.24m - 1) + abs(nq2_r / -0.48m - 1)
  let const.d = 1
  let const.d = abs(rb / 0.72m - 1) + abs(va / 0.4 - 1)
  if not (const.c + const.d < 1e-4)
    print nq1_r nq2_r rb va
    echo "ERROR: D, $solver: expected a sensitivity of v(b) to the r of nq1 of -0.24m and to that of nq2 of -0.48m (off by $&const.c of them), 0.72m for rb and 0.4 for the source (off by $&const.d of them)"
    quit 1
  end
  let const.tight = 1
  let const.tight = abs(nq1_r / -0.24m - 1) + abs(nq2_r / -0.48m - 1)
  if not (const.tight < 1e-9)
    print nq1_r nq2_r
    echo "ERROR: D, $solver: expected a sensitivity of v(b) to the r of nq1 of -0.24m and to that of nq2 of -0.48m to 1e-9 of them, as they are no difference of two loads (off by $&const.tight of them)"
    quit 1
  end
  remcirc

* --- E. the terminal of the tie at the reference node
  source sens-collapse-ref.cir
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
  let const.c = abs(nq_r / 0.25m - 1)
  let const.d = 1
  let const.d = abs(rb / 0.25m - 1) + abs(ib / 500 - 1)
  if not (const.c + const.d < 1e-4)
    print nq_r rb ib
    echo "ERROR: E, $solver: expected a sensitivity of v(b) to r of 0.25m (off by $&const.c of it), 0.25m for rb and 500 for the source (off by $&const.d of them)"
    quit 1
  end
  remcirc
end

echo "INFO: a parameter of a Verilog-A module that is 0 in the deck and makes two nets one node has its sensitivity, at DC and at two frequencies, with KLU and with Sparse"
quit 0
