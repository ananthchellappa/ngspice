* A sensitivity analysis of a parameter whose value in the deck makes a
* tie of a Verilog-A module, where the analysis does not work out what
* the moved value does
*
* The analysis has the value of such a parameter where the tie alone
* holds a net inside the module (sens-collapse.cmd, sens-apart.cmd) and
* where it alone joins two nodes of the circuit (sens-terminal.cmd), and
* 0 where something else holds the two together still (sens-ring.cmd).
* For any other tie that the moved value takes away it has no number. It
* gives 0 for the parameter then, with no rounding of a load in it, and
* says so: one warning for a parameter of an instance in an analysis,
* which names the instance, the module and the parameter.
*
* sensapart_compact.osdi is sensapart.va built with OpenVAF-Reloaded at
* its commit ab1a0664 (README).
*
* A. rp_one: the ring of rp_ring with one parameter r under its three
*    ties, in the deck of sens-ring.cir. With r moved nothing holds the
*    two inner nets at a, and the right value is no 0: they are lower
*    than a by r (2 i1 + i2) / 3 and r (i1 + 2 i2) / 3, with i1 and i2
*    the currents through the 2 kOhm and the 1 kOhm of the module, which
*    is 14/27 Ohm in series for each Ohm of r, -7/32 mV per Ohm. The
*    analysis gives 0 and the warning.
* B. ap_row: three terminals tied in a row, a to m under r1 and m to b
*    under r2. The two branches of 0 V that hold them both run from a,
*    so the current through the tie from a to m is that of both, and the
*    one through the tie from m to b is that of the second: neither is
*    the current of one branch. -0.72 mV per Ohm is right for each, by
*    hand; the analysis gives 0 for each and a warning for each.
* C. ap_term, the tie between two terminals of sens-terminal.cmd, in a
*    run that has a sweep of the temperature ahead of the sensitivity
*    analysis, and a second module in the circuit, tie_hot of tieres.va,
*    whose tie that sweep switches. Both analyses are one setup of the
*    circuit, which has a branch for the tie of tie_hot that is open or
*    closed (sweep-switch.cmd). Such a branch stays open where its two
*    nodes are joined without it, and its instance then leans on what
*    joins them as an instance without a branch does, which nothing says
*    of a branch. So in a circuit that has one the analysis does not take
*    the current of the branch of ap_term for that of its tie: 0 and the
*    warning, where -0.75 mV per Ohm is right in this deck, in which the
*    two modules have no node in common.
* D. rp_open: the ring of A with nothing in the place of its ties. With
*    r moved the module has no current between the nets that were tied,
*    and a parameter that puts nothing between two nets does nothing for
*    the analysis, whether it has a number for such a tie or not: 0, and
*    no warning.
*
* A and B at DC and at two frequencies, C and D at DC, with KLU and with
* Sparse. Each analysis has a circuit of its own, written here line by
* line, so that its instance has a name of its own and a warning names
* its analysis: nd and na with the name of the solver for the DC and the
* ac analysis of A, nrd and nra for those of B, ns for C and no for D.
* sens-unworked.once holds each line, once, and so that an ac analysis
* of two frequencies has one line for a parameter and not two;
* sens-unworked.absent holds that no other parameter and no other device
* has such a line, and that D has none.
*
* It fails on a ngspice that loads the instance with the moved value: A
* has the rounding of that load, 6.9e-2, and no warning. On one that has
* the 0 and says nothing the lines are missing.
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

foreach solver klu sparse

* --- A. a ring of three ties under one parameter, at DC
  circbyline * tests/osdi: a ring of three ties under one parameter, $solver, DC
  circbyline va s 0 dc 3 ac 1
  circbyline rs s a 1k
  circbyline rb b 0 1k
  circbyline cb b 0 1u
  circbyline .model mq rp_one
  circbyline nd$solver a b mq r=0
  circbyline .end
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
  let const.c = abs(nd{$solver}_r) / abs(rs)
  let const.d = 1
  let const.d = abs(rs * 64k / 27 + 1)
  if not (const.c < 1e-12)
    print nd{$solver}_r rs
    echo "ERROR: A, $solver: expected 0 for the sensitivity of v(b) to r, one parameter under the three ties of a ring, which is not worked out (its magnitude is $&const.c of that of rs)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nd{$solver}_r rs
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to rs of -27/64 m (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- A. the same at two frequencies
  circbyline * tests/osdi: a ring of three ties under one parameter, $solver, ac
  circbyline va s 0 dc 3 ac 1
  circbyline rs s a 1k
  circbyline rb b 0 1k
  circbyline cb b 0 1u
  circbyline .model mq rp_one
  circbyline na$solver a b mq r=0
  circbyline .end
  option $solver
  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 1k + 2k / 3)^2
  let const.c = 1
  let const.c = vecmax(abs(na{$solver}_r) / abs(rs)) + abs(length(rs) - 2)
  let const.d = 1
  let const.d = vecmax(abs(rs - want) / abs(want))
  if not (const.c < 1e-12)
    print na{$solver}_r rs
    echo "ERROR: A, $solver: expected 0 at each of two frequencies for the sensitivity of v(b) to r, one parameter under the three ties of a ring (its magnitude is $&const.c of that of rs)"
    quit 1
  end
  if not (const.d < 1e-4)
    print rs want
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to rs of -zb / (zb + 1k + 2k/3)^2 at each of two frequencies (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- B. three terminals tied in a row, at DC
  circbyline * tests/osdi: three terminals tied in a row, $solver, DC
  circbyline va s 0 dc 3 ac 1
  circbyline rs s a 1k
  circbyline rm m 0 2k
  circbyline rb b 0 1k
  circbyline cb b 0 1u
  circbyline .model mq ap_row
  circbyline nrd$solver a m b mq r1=0 r2=0
  circbyline .end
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
  let const.c = (abs(nrd{$solver}_r1) + abs(nrd{$solver}_r2)) / abs(rs)
  let const.d = 1
  let const.d = abs(rs / -0.72m - 1)
  if not (const.c < 1e-12)
    print nrd{$solver}_r1 nrd{$solver}_r2 rs
    echo "ERROR: B, $solver: expected 0 for the sensitivity of v(b) to r1 and to r2 of three terminals tied in a row, which is not worked out (their magnitudes are $&const.c of that of rs together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nrd{$solver}_r1 nrd{$solver}_r2 rs
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to rs of -0.72m (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- B. the same at two frequencies
  circbyline * tests/osdi: three terminals tied in a row, $solver, ac
  circbyline va s 0 dc 3 ac 1
  circbyline rs s a 1k
  circbyline rm m 0 2k
  circbyline rb b 0 1k
  circbyline cb b 0 1u
  circbyline .model mq ap_row
  circbyline nra$solver a m b mq r1=0 r2=0
  circbyline .end
  option $solver
  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zl = 1 / (1 / 2k + 1 / 1k + j(2 * pi * frequency * 1u))
  let want = -zl / (zl + 1k)^2
  let const.c = 1
  let const.c = vecmax((abs(nra{$solver}_r1) + abs(nra{$solver}_r2)) / abs(rs)) + abs(length(rs) - 2)
  let const.d = 1
  let const.d = vecmax(abs(rs - want) / abs(want))
  if not (const.c < 1e-12)
    print nra{$solver}_r1 nra{$solver}_r2 rs
    echo "ERROR: B, $solver: expected 0 at each of two frequencies for the sensitivity of v(b) to r1 and to r2 of three terminals tied in a row (their magnitudes are $&const.c of that of rs together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print rs want
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to rs of -zl / (zl + 1k)^2 at each of two frequencies, zl being what the three nodes have to the reference node (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- C. a tie between two terminals, behind a sweep that switches another tie
  circbyline * tests/osdi: a tie between two terminals in a run with a sweep that switches a tie, $solver
  circbyline va s 0 dc 3
  circbyline rs s a 1k
  circbyline rb b 0 1k
  circbyline .model mq ap_term
  circbyline ns$solver a b mq r=0
  circbyline vh ah 0 dc 3
  circbyline rh bh 0 1k
  circbyline vc ch 0 dc 0
  circbyline .model mh tie_hot
  circbyline nh ah bh ch mh
  circbyline .dc temp 27 127 100
  circbyline .sens v(b)
  circbyline .end
  option $solver
  set before = "$curplot"
  run
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the run left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(ns{$solver}_r) / abs(rs)
  let const.d = 1
  let const.d = abs(rs / -0.75m - 1)
  if not (const.c < 1e-12)
    print ns{$solver}_r rs
    echo "ERROR: C, $solver: expected 0 for the sensitivity of v(b) to the r of a tie between two terminals in a circuit with a branch that a sweep switches, which is not worked out (its magnitude is $&const.c of that of rs)"
    quit 1
  end
  if not (const.d < 1e-4)
    print ns{$solver}_r rs
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to rs of -0.75m behind the sweep (off by $&const.d of it)"
    quit 1
  end
  remcirc

* --- D. a ring of three ties under one parameter, with nothing in their place
  circbyline * tests/osdi: a ring of three ties under one parameter with nothing in their place, $solver
  circbyline va s 0 dc 3 ac 1
  circbyline rs s a 1k
  circbyline rb b 0 1k
  circbyline cb b 0 1u
  circbyline .model mq rp_open
  circbyline no$solver a b mq r=0
  circbyline .end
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
  let const.c = abs(no{$solver}_r) / abs(rs)
  let const.d = 1
  let const.d = abs(rs * 64k / 27 + 1)
  if not (const.c < 1e-12)
    print no{$solver}_r rs
    echo "ERROR: D, $solver: expected 0 for the sensitivity of v(b) to r, with which the module has nothing between the nets that it tied (its magnitude is $&const.c of that of rs)"
    quit 1
  end
  if not (const.d < 1e-4)
    print no{$solver}_r rs
    echo "ERROR: D, $solver: expected a sensitivity of v(b) to rs of -27/64 m (off by $&const.d of it)"
    quit 1
  end
  remcirc
end

echo "INFO: a parameter of a Verilog-A module whose tie the sensitivity analysis does not work out, one parameter under the three ties of a ring, a tie among three terminals in a row and a tie between two terminals beside a branch that a sweep switches, has 0 and one warning in an analysis, and 0 with no warning where it leaves nothing in the place of the ties, at DC and at two frequencies, with KLU and with Sparse"
quit 0
