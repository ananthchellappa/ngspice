* A sensitivity analysis of a parameter whose value in the deck makes a
* Verilog-A module a tie between two terminals, where the branch of the
* tie is the module's own and another instance joins the same two nodes
*
* tie_res of tieres.va is r Ohm from a to b and a tie where r is 0, and
* it has the current of its branch as a node: where its two terminals are
* two nodes of the circuit, the branch of 0 V that holds them is the
* module's equation (tie-source.cmd). The sensitivity analysis moves r by
* 1e-6 and loads the instance once more, and that load is the branch with
* r in it: the current of the branch through r, which is the value where
* the instance is alone between its two nodes.
*
* A second instance between the same two nodes gets no branch: its
* current flows through the branch of the first. With the r of the first
* moved the second is a tie still, and 0 is the value. The current of the
* branch is that of both, and the load has r times that current: -0.75 mV
* per Ohm in the deck of part A. The setup says of a branch that another
* instance leans on it, and the analysis has 0 for the parameter of an
* instance whose own branch is one of those.
*
* tieres_cur.osdi is tieres.va and sensapart_compact.osdi is sensapart.va,
* both built with OpenVAF-Reloaded (README). tieres_cur.osdi is loaded
* first, so that an instance of tie_res is set up ahead of one of ap_term
* and has the branch in part B.
*
* A. sens-lean-two.cir: two tie_res between the same two nodes. 0 for
*    each at DC and at two frequencies.
* B. sens-lean-mix.cir: a tie_res and an ap_term between the same two
*    nodes. tie_res has the branch and ap_term leans on it: 0 for each.
*    Part I of sens-terminal.cmd is the same deck with the libraries
*    loaded the other way round.
* C. sens-lean-one.cir: one tie_res alone. Nothing leans on its branch,
*    and the analysis loads it as before: -0.75 mV per Ohm, and
*    -zb / (zb + 1k)^2 at two frequencies, to 1e-9 of them.
* D. sens-lean-way.cir: two tie_res between the same two nodes and a
*    third in series, whose branch is not on the way between the two:
*    0, 0 and -0.75 mV per Ohm.
*
* A to D with KLU and with Sparse. sens-lean.absent holds that no line
* says of a parameter that it is not worked out.
*
* It fails on a ngspice that takes the current of a branch of a module
* for the current of the instance that has the branch, whatever leans on
* it: -0.75 mV per Ohm in A, B and D where 0 is right. C and the third
* instance of D fail on one that has 0 for every instance whose branch is
* its module's own.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi tieres_cur.osdi
osdi sensapart_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let c = 1
let d = 1

foreach solver klu sparse

* --- A. two branches of a module between the same two nodes
  source sens-lean-two.cir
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
  let const.c = abs(nt1_r) + abs(nt2_r)
  let const.d = 1
  let const.d = abs(rs / -0.75m - 1)
  if not (const.c < 1e-15)
    print nt1_r nt2_r rs
    echo "ERROR: A, $solver: expected a sensitivity of v(b) of 0 to the r of each of two instances of tie_res between the same two nodes, as the other one is a tie still (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nt1_r nt2_r rs
    echo "ERROR: A, $solver: expected a sensitivity of v(b) to rs of -0.75m (off by $&const.d of it)"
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
  let const.c = 1
  let const.c = vecmax(abs(nt1_r)) + vecmax(abs(nt2_r)) + abs(length(nt1_r) - 2)
  if not (const.c < 1e-15)
    print nt1_r nt2_r
    echo "ERROR: A, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of each of two instances of tie_res between the same two nodes (their magnitudes are $&const.c together)"
    quit 1
  end
  remcirc

* --- B. a branch of a module, and an instance without a current of its own
  source sens-lean-mix.cir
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
  let const.c = abs(nt_r) + abs(nq_r)
  let const.d = 1
  let const.d = abs(rs / -0.75m - 1)
  if not (const.c < 1e-15)
    print nt_r nq_r rs
    echo "ERROR: B, $solver: expected a sensitivity of v(b) of 0 to the r of a tie_res and to the r of an ap_term between the same two nodes, as the other one is a tie still (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nt_r nq_r rs
    echo "ERROR: B, $solver: expected a sensitivity of v(b) to rs of -0.75m (off by $&const.d of it)"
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
  let const.c = 1
  let const.c = vecmax(abs(nt_r)) + vecmax(abs(nq_r)) + abs(length(nt_r) - 2)
  if not (const.c < 1e-15)
    print nt_r nq_r
    echo "ERROR: B, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of a tie_res and to the r of an ap_term between the same two nodes (their magnitudes are $&const.c together)"
    quit 1
  end
  remcirc

* --- C. a branch of a module that nothing leans on
  source sens-lean-one.cir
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
  let const.c = abs(nt_r / -0.75m - 1)
  let const.d = 1
  let const.d = abs(nt_r / rs - 1)
  if not (const.c < 1e-9)
    print nt_r rs
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to the r of one tie_res alone of -0.75m to 1e-9 of it (off by $&const.c of it)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nt_r rs
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to the r of one tie_res alone that is the one to rs, in series with it (off by $&const.d of it)"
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
  let want = -zb / (zb + 1k)^2
  let const.c = 1
  let const.c = vecmax(abs(nt_r - want) / abs(want)) + abs(length(nt_r) - 2)
  if not (const.c < 1e-9)
    print nt_r want
    echo "ERROR: C, $solver: expected a sensitivity of v(b) to the r of one tie_res alone of -zb / (zb + 1k)^2 to 1e-9 of it at each of two frequencies (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- D. two between the same two nodes and a third in series
  source sens-lean-way.cir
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
  let const.c = abs(nt1_r) + abs(nt2_r)
  let const.d = 1
  let const.d = abs(nt3_r / -0.75m - 1)
  if not (const.c < 1e-15)
    print nt1_r nt2_r nt3_r rs
    echo "ERROR: D, $solver: expected a sensitivity of v(b) of 0 to the r of each of two instances of tie_res between the same two nodes (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-9)
    print nt1_r nt2_r nt3_r rs
    echo "ERROR: D, $solver: expected a sensitivity of v(b) of -0.75m to the r of the tie_res in series with the two, whose branch nothing leans on, to 1e-9 of it (off by $&const.d of it)"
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
  let want = -zb / (zb + 1k)^2
  let const.c = 1
  let const.c = vecmax(abs(nt1_r)) + vecmax(abs(nt2_r)) + abs(length(nt1_r) - 2)
  let const.d = 1
  let const.d = vecmax(abs(nt3_r - want) / abs(want))
  if not (const.c < 1e-15)
    print nt1_r nt2_r nt3_r
    echo "ERROR: D, $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to the r of each of two instances of tie_res between the same two nodes (their magnitudes are $&const.c together)"
    quit 1
  end
  if not (const.d < 1e-9)
    print nt3_r want
    echo "ERROR: D, $solver: expected a sensitivity of v(b) of -zb / (zb + 1k)^2 to the r of the tie_res in series with the two, to 1e-9 at each of two frequencies (off by $&const.d of it)"
    quit 1
  end
  remcirc
end

echo "INFO: a parameter of a Verilog-A module that is 0 in the deck and makes the module a tie between two terminals, with a branch of its own for it, has 0 for its sensitivity where another instance is a tie between the same two nodes, of the same module or of one that has no current of its own, and its value where nothing leans on its branch, at DC and at two frequencies, with KLU and with Sparse"
quit 0
