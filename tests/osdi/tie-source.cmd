* A current that the library has at the reference node as it has the
* current of a tie, and that is the current of a source beside the tie:
* the analysis ends with an error, and has no solution
*
* A tie between two terminals is carried out with a branch of 0 V (see
* collapse-open.cmd), and the branch is the module's own where the module
* has the current of the tie as a node (collapse-branch-name.cmd). The
* library does not say which branch a current belongs to. The loader
* takes a node for the current of the tie between two terminals if the
* Jacobian has it in the rows of the two and the two in its row, and if
* the library says of it that it is the reference node while the tie is
* on. It then leaves that node an unknown and makes no branch of its own:
* the module's equation of that current is the branch.
*
* tiepar_up.osdi is tiepar.va built with the release of the compiler that
* this fork's compiler comes from (README has both). Its two modules are
* alike in all that the loader looks at in its setup:
*   tie_par  V(pb) <+ 0 on a branch from a to b, and beside it, on the
*            branch without a name, 9 kOhm and 1 mA. flow(a,b) is the
*            current of that source, with the equation
*            flow(a,b) - V(a, b) / 9k - 1m = 0, and the tie has no
*            current in this library
*   tie_sw   a branch br from a to b that is a tie or 1 kOhm, by a
*            parameter of the instance, with its current sent out at c.
*            flow(br) is the current of the tie, and its equation is
*            V(a, b) = 0 with the tie on
* What tells the two apart is a value: what the module loads into the
* matrix in the row and the column of that current is 0 for the equation
* of a branch of 0 V and is not 0 for any other. The loader reads it
* behind every load of the instance.
*
* tie-source-par0.cir, tie-source-par1.cir: tie_par with 3 V at a,
*   1 kOhm from b to the reference node and c held at 0 V, with sense = 0
*   and with sense = 1, which sends twice the current of the source into
*   c. The module has a wire from a to b: b is at 3 V. With the node taken
*   for the current of the tie there is no wire, 9 kOhm and 1 mA are all
*   that joins a and b, and b is at 1.2 V. The operating point analysis
*   ends with an error that names the instance, the module, the current
*   and the two terminals, and its plot has no point.
* tie-source-first.cir: two such instances in one circuit. The error
*   names one of them, the one that the load comes to first, and it is
*   said once, though the operating point analysis loads the circuit
*   again and again on its way through the methods it has.
* tie-source-sw.cir: tie_sw with the same three elements, with tie = 1
*   and with tie = 0. With the tie b is at 3 V and the 3 mA of the 1 kOhm
*   are the current flow(br), which leaves at c; without it the module is
*   1 kOhm, b is at 1.5 V and the current is 1.5 mA. No error: the
*   current of a tie that can be switched is the current of the tie.
* tie-source-res.cir: tie_res of tieres.va, built with the same
*   compiler: a branch that is a tie with r = 0, and r Ohm otherwise,
*   with 3 V at a and 1 kOhm from b to the reference node. Its current,
*   flow(br), is the current of the tie. A DC sensitivity analysis loads
*   the instance, moves r by 1e-6 and loads it once more, in the setup
*   that has the tie: the second load is that of a resistor, and what
*   stands in the row and the column of the current is not 0. The module
*   has said, when r was moved, that the tie is off, and the loader does
*   not look at a branch from then on: no error, and the sensitivity of
*   v(b) to r is -3 mV per Ohm.
* tie-source-temp.cir: tie_temp of tieres.va, the same branch as a tie up
*   to 350 K and 1 kOhm above, in a sweep of the temperature from 27 to
*   127 degrees. It is one setup, with the tie; at the second point the
*   module is a resistor, and has said so when the temperature was set.
*   No error: 3 V and 3 mA at the first point, 1.5 V and 1.5 mA at the
*   second.
* tie-source-hot.cir: tie_hot of tieres.va, which is tie_par with its tie
*   up to 350 K only, in a sweep of the temperature from 127 to 27
*   degrees. The circuit is set up with the tie. At the first point the
*   module has taken it back: the source alone joins a and b, and b is at
*   1.2 V, which is right there. At the second point the module has the
*   tie again, and it cannot be made: the sweep ends there with the error
*   and has no second point.
* Each with KLU and with Sparse, but for tie-source-first.cir, which is
* run once. At the end tie-source-par0.cir is run once more with the
* other methods of the operating point taken away ('optran 1 0 0 0 0 0',
* see fatal-load.cmd): the analysis ends with the error of its first
* load, which ngspice prints.
*
* tie-source.expect holds the lines of the error for np0, np1 and nh and
* what ngspice says of an analysis that ended so, tie-source.once that
* one instance of tie-source-first.cir is named, once, and the error of
* the load, and tie-source.absent that no instance of tie_sw, tie_res or
* tie_temp is named.
*
* The test fails on a loader that takes the current of the source for
* the current of the tie and solves the circuit, on one that says so in
* every load, on one that refuses the tie that can be switched, and on
* one that takes a load of the module as a resistor, in a sensitivity
* analysis or in a sweep of the temperature, for a current that is not
* the current of a tie, and on one that does not look again at a branch
* where the module has taken its tie back and has it on once more.
* tie-source-cur.cmd has the decks of tiepar.va with the library of this
* fork's compiler, in which tie_par has no such node and is solved.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi tiepar_up.osdi
osdi tieres_up.osdi
let c = 1
let d = 1
let ran = 1

foreach solver klu sparse

* --- tie_par: no operating point
* An analysis that ended without an operating point has begun its plot
* and has no point in it, or has left the plot that was current, which
* has no v(b). Nothing can be read from a vector without values: the
* second 'let' below is refused then, and ran stays 0.
  foreach sense 0 1
    source tie-source-par{$sense}.cir
    option $solver
    setplot const
    op
    let const.ran = 0
    let const.ran = length(v(b))
    if not (const.ran < 1)
      print all
      echo "ERROR: tie_par with sense = $sense, $solver: the operating point analysis has a solution. The library has no tie between a and b that could be made: v(b) = 1.2 is the circuit with 9 kOhm and 1 mA in the place of the wire"
      quit 1
    end
    remcirc
  end

* --- tie_sw: the current of a tie that can be switched
  source tie-source-sw.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: tie_sw, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1) - 3) + abs(v(b1) - 3) + abs(v(a0) - 3) + abs(v(b0) - 1.5)
  let const.d = 1
  let const.d = 1k * abs("ns1#flow(br)" - 3m) + 1k * abs(i(vc1) - 3m) + 1k * abs(i(va1) + 3m) + 1k * abs("ns0#flow(br)" - 1.5m) + 1k * abs(i(vc0) - 1.5m) + 1k * abs(i(va0) + 1.5m)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: tie_sw, $solver: expected v(b1) = 3 with the tie and v(b0) = 1.5 without it (off by $&const.c), ns1#flow(br) = 3m and ns0#flow(br) = 1.5m, each as i(vc) and -i(va) of its instance (off by $&const.d mA)"
    quit 1
  end
  remcirc

* --- tie_res: a tie under a real parameter, which a sensitivity analysis
* --- moves
  source tie-source-res.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: tie_res, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nr_r / -3m - 1)
  if not (const.c < 1e-4)
    print all
    echo "ERROR: tie_res, $solver: expected a sensitivity of v(b) to r of -3m (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- tie_temp: a tie that a sweep of the temperature takes away
  source tie-source-temp.cir
  option $solver
  set before = "$curplot"
  dc temp 27 127 100
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: tie_temp, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 3) + abs(v(b)[1] - 1.5)
  let const.d = 1
  let const.d = 1k * abs("nt#flow(br)"[0] - 3m) + 1k * abs("nt#flow(br)"[1] - 1.5m) + 1k * abs(i(va)[0] + 3m) + 1k * abs(i(va)[1] + 1.5m)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: tie_temp, $solver: expected v(b) = 3 at 27 degrees and 1.5 at 127 (off by $&const.c), nt#flow(br) = 3m and 1.5m, each as -i(va) (off by $&const.d mA)"
    quit 1
  end
  remcirc

* --- tie_hot: the tie of tie_par, which a sweep of the temperature
* --- brings back
  source tie-source-hot.cir
  option $solver
  set before = "$curplot"
  dc temp 127 27 -100
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: tie_hot, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: tie_hot, $solver: expected v(b) = 1.2 at 127 degrees, where the module has no tie (off by $&const.c)"
    quit 1
  end
  let const.ran = 2
  let const.ran = length(v(b))
  if not (const.ran < 2)
    print all
    echo "ERROR: tie_hot, $solver: the sweep has a point at 27 degrees. The module has its tie there, which cannot be made from this library: v(b) = 1.2 is the circuit with the source in the place of the wire"
    quit 1
  end
  remcirc
end

* --- two instances of tie_par: no operating point, said once for one
source tie-source-first.cir
option klu
setplot const
op
let const.ran = 0
let const.ran = length(v(b1))
if not (const.ran < 1)
  print all
  echo "ERROR: two instances of tie_par: the operating point analysis has a solution"
  quit 1
end
remcirc

* --- the error of the load, with no method behind the first iteration
source tie-source-par0.cir
optran 1 0 0 0 0 0
setplot const
op
let const.ran = 0
let const.ran = length(v(b))
if not (const.ran < 1)
  print all
  echo "ERROR: tie_par with the first iteration alone: the operating point analysis has a solution"
  quit 1
end

echo "INFO: a current that the library has at the reference node and that is not the current of a tie ends the analysis with an error that names it, once, and the current of a tie that can be switched is taken as before, with KLU and with Sparse"
quit 0
