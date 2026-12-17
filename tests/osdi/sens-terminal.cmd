* A sensitivity analysis of a parameter whose value in the deck makes a
* Verilog-A module a tie between two terminals
*
* ap_term of sensapart.va is r Ohm from a to b, and a tie where r is 0.
* Its two terminals are two nodes of the circuit, which are not made one:
* the simulator holds them together with a branch of 0 V of its own,
* tie:a:b#branch of the instance (collapse-terminal.cmd). The sensitivity
* analysis moves r by 1e-6. A load of the instance with that value has
* 1e6 S between two nodes that the branch holds at one voltage, which is
* nothing: the analysis had 0 for r. What the moved value does is a
* voltage across the branch, r times its current, and the analysis has it
* from there: the value of r Ohm in series.
*
* sensapart_compact.osdi is sensapart.va built with OpenVAF-Reloaded at
* its commit ab1a0664 (README). tieres_cur.osdi, which has tie_res of
* tieres.va, is loaded behind it, for part I.
*
* A. sens-terminal.cir: r in series with the 1 kOhm of the deck, rs,
*    between 3 V and 1 kOhm with 1 uF: -3 * 1k / 2k^2 = -0.75 mV per Ohm,
*    and -zb / (zb + 1k)^2 at two frequencies, zb being the two at b.
* B. sens-terminal-src.cir: the terminal a at the source. -3 mV per Ohm,
*    and -1 / zb at two frequencies.
* C. sens-terminal-cur.cir: 1 mA into a, and v(a): 1 mV per Ohm at DC
*    and at two frequencies.
* D. sens-terminal-ref.cir: the terminal b at the reference node, where
*    the branch runs from a to that node, and 1 mA into a: 1 mV per Ohm
*    of v(a) at DC and at two frequencies.
* E. sens-terminal-same.cir: both terminals at one node of the deck. No
*    branch, and nothing between a node and itself: 0.
* F. sens-terminal-two.cir: two instances in series, each with a branch
*    of its own, the second twice in parallel (m=2): -0.75 mV per Ohm of
*    the r of the first and half of that per Ohm of the r of the second,
*    on one thread and on three, with the same numbers.
* G. sens-terminal-lean.cir: two instances between the same two nodes,
*    which have one branch between them, and a third in series, which
*    has its own: 0, 0 and -0.75 mV per Ohm. The branch of the two is the
*    current of both, and with the r of one moved the other is a tie
*    still (part G of sens-apart.cmd); the branch of the third is its
*    own current.
* H. sens-terminal-ring.cir: three instances in a ring over three nodes,
*    with two branches: 0 for each, as the other two are ties still.
* I. sens-lean-mix.cir: an ap_term and a tie_res of tieres.va between
*    the same two nodes. sensapart_compact.osdi is loaded first here, so
*    ap_term is set up first and has the branch, and tie_res, whose
*    branch would be its module's own, leans on it: 0 for each (part B
*    of sens-lean.cmd has the two the other way round).
* J. sens-terminal-star.cir: three instances in a star around a node h
*    and a fourth across two ends of the star, which has no branch. The
*    way between its two nodes leads over h, along two branches, and the
*    branch from h to the third end is not on it: 0 for the three of the
*    ring, and -0.75 mV per Ohm for the one that is in series with rs.
* K. sens-terminal-row.cir: ap_row with one of its two resistances at 0,
*    a tie between two terminals of a module that has 1 kOhm at one of
*    them: -0.375 mV per Ohm, and its value at two frequencies.
*
* A to K with KLU and with Sparse. What the analysis has for such a
* parameter is no difference of two loads: each value is held to 1e-9 of
* the one worked out by hand. Where the parameter is in series with rs,
* it is also held to 1e-4 of what the analysis has for rs, which it moves
* by a millionth. sens-terminal.absent holds that no line says of a
* parameter that it is not worked out.
*
* It fails on a ngspice that takes the load of the instance with r moved
* for the effect of r, which has 0 in A to D, F, G and J, and in K the
* rounding of that load, 3.3 mV per Ohm with the other sign. G, H and J
* fail on one that takes the current of a branch for the current of the
* instance that has the branch, whatever leans on it: -0.75 mV per Ohm
* where 0 is right. G and J fail on one that has 0 for every instance of
* a group of nodes in which one instance has no branch of its own: the
* third of G is not between the two nodes of the other two, and the
* branch from g to h of J is not on the way from a to b. J fails as well
* on one that follows that way from one of its ends alone: the second
* branch on it then has the value of a resistance in series.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi sensapart_compact.osdi
osdi tieres_cur.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let c = 1
let d = 1
let one = 0

foreach solver klu sparse

* --- A. behind a resistor of the deck
  source sens-terminal.cir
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
  let const.c = abs(nq_r / -0.75m - 1)
  let const.d = 1
  let const.d = abs(nq_r / rs - 1)
  if not (const.c < 1e-9)
    print nq_r rs
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r of -0.75m to 1e-9 of it (off by $&const.c of it)"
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
  let want = -zb / (zb + 1k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq_r - want) / abs(want)) + abs(length(nq_r) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nq_r - rs) / abs(rs)) + abs(real(want[0]) + 2.8e-4) + abs(imag(want[0]) - 4e-5)
  if not (const.c < 1e-9)
    print nq_r want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r of -zb / (zb + 1k)^2 to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r rs want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to r at two frequencies that is the one to rs, in series with it, and (-2.8e-4, 4e-5) for the value worked out by hand at the first (off by $&const.d)"
    quit 1
  end
  remcirc

* --- B. at a source
  source sens-terminal-src.cir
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
  let const.c = abs(nq_r / -3m - 1)
  if not (const.c < 1e-9)
    print nq_r
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to r of -3m to 1e-9 of it (off by $&const.c of it)"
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
  let want = -(1 + j(2 * pi * frequency * 1m)) / 1k
  let const.c = 1
  let const.c = vecmax(abs(nq_r - want) / abs(want)) + abs(length(nq_r) - 2)
  if not (const.c < 1e-9)
    print nq_r want
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to r of -1 / zb to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- C. behind a current source
  source sens-terminal-cur.cir
  option $solver
  set before = "$curplot"
  sens v(a)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r / 1m - 1)
  if not (const.c < 1e-9)
    print nq_r
    echo "ERROR: C, $solver: expected a sensitivity of v(a) to r of 1m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(a) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(nq_r - 1m) / 1m) + abs(length(nq_r) - 2)
  if not (const.c < 1e-9)
    print nq_r
    echo "ERROR: C, $solver: expected a sensitivity of v(a) to r of 1m to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- D. the second terminal at the reference node
  source sens-terminal-ref.cir
  option $solver
  set before = "$curplot"
  sens v(a)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r / 1m - 1)
  if not (const.c < 1e-9)
    print nq_r
    echo "ERROR: D, $solver: expected a sensitivity of v(a) to r of 1m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(a) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(nq_r - 1m) / 1m) + abs(length(nq_r) - 2)
  if not (const.c < 1e-9)
    print nq_r
    echo "ERROR: D, $solver: expected a sensitivity of v(a) to r of 1m to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- E. both terminals at one node of the deck
  source sens-terminal-same.cir
  option $solver
  set before = "$curplot"
  sens v(a)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r)
  let const.d = 1
  let const.d = abs(rs / -0.75m - 1)
  if not (const.c < 1e-15)
    print nq_r rs
    echo "ERROR: E, $solver: expected a sensitivity of v(a) of 0 to the r of an instance with both terminals at one node (its magnitude is $&const.c)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r rs
    echo "ERROR: E, $solver: expected a sensitivity of v(a) to rs of -0.75m (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(a) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(nq_r)) + abs(length(nq_r) - 2)
  if not (const.c < 1e-15)
    print nq_r
    echo "ERROR: E, $solver: expected a sensitivity of v(a) of 0 at each of two frequencies to the r of an instance with both terminals at one node (its magnitude is $&const.c)"
    quit 1
  end
  remcirc

* --- F. two in series, on one thread and on three
  set num_threads = 1
  set osdi_threads_from = 0
  source sens-terminal-two.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the sensitivity analysis on one thread left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq1_r / -0.75m - 1) + abs(nq2_r / -0.375m - 1)
  let const.d = 1
  let const.d = abs(nq1_r / rs - 1)
  let const.one = 0
  let const.one = nq1_r + 4 * nq2_r
  if not (const.c < 1e-9)
    print nq1_r nq2_r rs
    echo "ERROR: F, $solver: expected, on one thread, a sensitivity of v(b) of -0.75m to the r of the first of two instances in series and of half of that to the r of the second, which is twice in parallel, to 1e-9 of them (off by $&const.c of them)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq1_r rs
    echo "ERROR: F, $solver: expected a sensitivity of v(b) to the r of the first instance that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 1k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq1_r - want) / abs(want)) + vecmax(abs(nq2_r - want / 2) / abs(want)) + abs(length(nq1_r) - 2)
  if not (const.c < 1e-9)
    print nq1_r nq2_r want
    echo "ERROR: F, $solver: expected a sensitivity of v(b) of -zb / (zb + 1k)^2 to the r of the first of two instances in series and of half of that to the r of the second, to 1e-9 at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

  set num_threads = 3
  set osdi_threads_from = 1
  source sens-terminal-two.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the sensitivity analysis on three threads left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq1_r / -0.75m - 1) + abs(nq2_r / -0.375m - 1)
  let const.d = 1
  let const.d = abs((nq1_r + 4 * nq2_r) / const.one - 1)
  if not (const.c < 1e-9)
    print nq1_r nq2_r rs
    echo "ERROR: F, $solver: expected, on three threads, a sensitivity of v(b) of -0.75m to the r of the first of two instances in series and of half of that to the r of the second, to 1e-9 of them (off by $&const.c of them)"
    quit 1
  end
  if not (const.d < 1e-12)
    print nq1_r nq2_r
    echo "ERROR: F, $solver: the sensitivity analysis on three threads has other values than on one thread (their sum is off by $&const.d of it)"
    quit 1
  end
  remcirc
  set num_threads = 1
  set osdi_threads_from = 0

* --- G. two between the same two nodes and a third in series
  source sens-terminal-lean.cir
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
  let const.d = abs(nq3_r / -0.75m - 1)
  if not (const.c < 1e-15)
    print nq1_r nq2_r nq3_r rs
    echo "ERROR: G, $solver: expected a sensitivity of v(b) of 0 to the r of each of two instances between the same two nodes, as the other one is a tie still (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-9)
    print nq1_r nq2_r nq3_r rs
    echo "ERROR: G, $solver: expected a sensitivity of v(b) of -0.75m to the r of the instance in series with the two, which has a branch of its own, to 1e-9 of it (off by $&const.d of it)"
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
  let const.d = vecmax(abs(nq3_r - want) / abs(want))
  if not (const.c < 1e-15)
    print nq1_r nq2_r nq3_r
    echo "ERROR: G, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of each of two instances between the same two nodes (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-9)
    print nq3_r want
    echo "ERROR: G, $solver: expected a sensitivity of v(b) of -zb / (zb + 1k)^2 to the r of the instance in series with the two, to 1e-9 at each of two frequencies (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- H. three in a ring
  source sens-terminal-ring.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq1_r) + abs(nq2_r) + abs(nq3_r)
  let const.d = 1
  let const.d = abs(rs / -0.75m - 1)
  if not (const.c < 1e-15)
    print nq1_r nq2_r nq3_r rs
    echo "ERROR: H, $solver: expected a sensitivity of v(b) of 0 to the r of each of three instances in a ring, as the other two are ties still (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq1_r nq2_r nq3_r rs
    echo "ERROR: H, $solver: expected a sensitivity of v(b) to rs of -0.75m (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(nq1_r)) + vecmax(abs(nq2_r)) + vecmax(abs(nq3_r)) + abs(length(nq1_r) - 2)
  if not (const.c < 1e-15)
    print nq1_r nq2_r nq3_r
    echo "ERROR: H, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of each of three instances in a ring (their magnitudes are $&const.c together)"
    quit 1
  end
  remcirc

* --- I. beside an instance of a module with a branch of its own, which leans
  source sens-lean-mix.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: I, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq_r) + abs(nt_r)
  let const.d = 1
  let const.d = abs(rs / -0.75m - 1)
  if not (const.c < 1e-15)
    print nq_r nt_r rs
    echo "ERROR: I, $solver: expected a sensitivity of v(b) of 0 to the r of an ap_term and to the r of a tie_res between the same two nodes, as the other one is a tie still (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r nt_r rs
    echo "ERROR: I, $solver: expected a sensitivity of v(b) to rs of -0.75m (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: I, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(nq_r)) + vecmax(abs(nt_r)) + abs(length(nq_r) - 2)
  if not (const.c < 1e-15)
    print nq_r nt_r
    echo "ERROR: I, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of an ap_term and to the r of a tie_res between the same two nodes (their magnitudes are $&const.c together)"
    quit 1
  end
  remcirc

* --- J. a star, and one across two of its ends
  source sens-terminal-star.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: J, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nq1_r) + abs(nq2_r) + abs(nq3_r)
  let const.d = 1
  let const.d = abs(nq0_r / -0.75m - 1)
  if not (const.c < 1e-15)
    print nq0_r nq1_r nq2_r nq3_r rs
    echo "ERROR: J, $solver: expected a sensitivity of v(b) of 0 to the r of each of three instances in a ring, two arms of a star and one across their ends (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-9)
    print nq0_r nq1_r nq2_r nq3_r rs
    echo "ERROR: J, $solver: expected a sensitivity of v(b) of -0.75m to the r of the third arm of the star, which is not on the way between the two ends of the others, to 1e-9 of it (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: J, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 1k)^2
  let const.c = 1
  let const.c = vecmax(abs(nq1_r)) + vecmax(abs(nq2_r)) + vecmax(abs(nq3_r)) + abs(length(nq1_r) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nq0_r - want) / abs(want))
  if not (const.c < 1e-15)
    print nq0_r nq1_r nq2_r nq3_r
    echo "ERROR: J, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of each of three instances in a ring, two arms of a star and one across their ends (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-9)
    print nq0_r want
    echo "ERROR: J, $solver: expected a sensitivity of v(b) of -zb / (zb + 1k)^2 to the r of the third arm of the star, to 1e-9 at each of two frequencies (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- K. a module with a resistor at one node of its tie
  source sens-terminal-row.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: K, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nr_r1 / -0.375m - 1)
  let const.d = 1
  let const.d = abs(nr_r1 / rs - 1)
  if not (const.c < 1e-9)
    print nr_r1 rs
    echo "ERROR: K, $solver: expected a sensitivity of v(b) to r1 of -0.375m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nr_r1 rs
    echo "ERROR: K, $solver: expected a sensitivity of v(b) to r1 that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: K, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let zm = 2k * (1k + zb) / (3k + zb)
  let want = -zm / (zm + 1k)^2 * zb / (zb + 1k)
  let const.c = 1
  let const.c = vecmax(abs(nr_r1 - want) / abs(want)) + abs(length(nr_r1) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nr_r1 - rs) / abs(rs))
  if not (const.c < 1e-9)
    print nr_r1 want
    echo "ERROR: K, $solver: expected a sensitivity of v(b) to r1 of -zm / (zm + 1k)^2 * zb / (zb + 1k) to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nr_r1 rs want
    echo "ERROR: K, $solver: expected a sensitivity of v(b) to r1 at two frequencies that is the one to rs, in series with it (off by $&const.d of it)"
    quit 1
  end
  remcirc
end

echo "INFO: a parameter of a Verilog-A module that is 0 in the deck and makes the module a tie between two terminals has its sensitivity, the voltage across the branch of 0 V that holds the two: behind a resistor, at a source, behind a current source and to the reference node, for two in series on one thread and on three, and 0 where the two terminals are one node or another instance is a tie between the two still, of the same module or of one with a branch of its own, in a ring over two nodes, over three and across two arms of a star, and its value where the module has a resistor at one node of the tie, at DC and at two frequencies, with KLU and with Sparse"
quit 0
