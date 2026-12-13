* A net of a module that nothing is connected to is at 0, and the circuit
* is solved, with KLU and with Sparse
*
* unconn_compact.osdi is unconn.va compiled without '-s'. Its modules are
* a divider of 2 mS from a to mid and 3 mS from mid to b, and nets whose
* only connection is one that the parameter tie switches: with tie = 0,
* the default, such a net is an unknown of the circuit that no row and no
* column of the matrix belongs to. unconn_mid has one, f0, ahead of mid in
* the order of the unknowns; unconn_last has it behind mid, where it is the
* last unknown of the circuit.
*
* Sparse numbers its rows and columns as elements are made and never has
* one for such a net: its unknown is what was loaded into its right-hand
* side, 0 here. The matrix of KLU has a row and a column for every unknown
* of the circuit, with a 1 on the diagonal where no device has an element,
* and gives the same.
*
* unconn-mid.cir and unconn-last.cir: 1 V at a. 1.2 mA flows, mid is at
* 0.4 V and f0 at 0. Each is solved with KLU and with Sparse, as an
* operating point, an ac analysis and a transient. The test fails on a
* ngspice whose KLU matrix leaves the equation of the net out and takes the
* right-hand side of the ones behind it from the wrong place: with
* unconn-mid.cir the source of 1 V reads 0 V at the operating point, with
* no message, and in an ac analysis the 0.4 V of mid stand at f0.
*
* With Sparse the net of unconn-last.cir stands behind the last row of the
* matrix, and the solution vector ends before it: its value is not checked
* there.
*
* A file that is built by a compiler which leaves these nets out of the
* unknowns has no vector n1#f0, and fails every check: the sum that a
* check compares is seeded with 1.
*
* See transition-ramp.cmd for how this directory asserts. A check reads the
* plot that the analysis before it made: that the plot is a new one is
* checked first. A check passes where its sums are below the bound, so a
* sum that is not a number fails it; the storage behind a vector can hold
* one. The value of a net that is not checked is not read.

set prompt = ""
set num_threads = 1
osdi unconn_compact.osdi
let c = 1
let d = 1

foreach deck unconn-mid.cir unconn-last.cir
  foreach solver klu sparse
    source $deck
    option $solver
* the net is behind the solution of Sparse where it is the last unknown
    set held = 1
    strcmp islast "$deck" "unconn-last.cir"
    strcmp issparse "$solver" "sparse"
    if $islast eq 0 and $issparse eq 0
      set held = 0
    end

* --- the operating point
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $deck, $solver: the operating point analysis left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(a) - 1) + abs(v(n1#mid) - 0.4) + 1k * abs(i(va) + 1.2m)
    let const.d = 0
    if $held eq 1
      let const.d = 1
      let const.d = abs(v(n1#f0))
    end
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: $deck, $solver, op: expected v(a) = 1, v(n1#mid) = 0.4, v(n1#f0) = 0, i(va) = -1.2m (off by $&const.c, the net by $&const.d)"
      quit 1
    end

* --- the ac analysis: the complex matrix
    set before = "$curplot"
    ac lin 1 1k 1k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $deck, $solver: the ac analysis left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(a) - 1) + abs(v(n1#mid) - 0.4) + 1k * abs(i(va) + 1.2m)
    let const.d = 0
    if $held eq 1
      let const.d = 1
      let const.d = abs(v(n1#f0))
    end
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: $deck, $solver, ac: expected v(a) = 1, v(n1#mid) = 0.4, v(n1#f0) = 0, i(va) = -1.2m (off by $&const.c, the net by $&const.d)"
      quit 1
    end

* --- the transient: every timepoint
    set before = "$curplot"
    tran 1u 4u
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $deck, $solver: the transient left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = vecmax(abs(v(a) - 1)) + vecmax(abs(v(n1#mid) - 0.4)) + 1k * vecmax(abs(i(va) + 1.2m))
    let const.d = 0
    if $held eq 1
      let const.d = 1
      let const.d = vecmax(abs(v(n1#f0)))
    end
    if not (const.c + const.d < 1e-9)
      echo "ERROR: $deck, $solver, tran: expected v(a) = 1, v(n1#mid) = 0.4, v(n1#f0) = 0, i(va) = -1.2m at every timepoint (off by $&const.c, the net by $&const.d)"
      quit 1
    end
    remcirc
  end
end

echo "INFO: with a net that nothing is connected to, ahead of the other unknowns of its module or behind them, the circuit is solved with KLU and with Sparse"
quit 0
