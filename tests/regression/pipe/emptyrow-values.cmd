* A node that no device has a matrix element for does not move the others
*
* The equation of such a node has no row and no column in the matrix: the
* controlling node of a source whose output is grounded, the temperature
* node of a transistor whose self-heating is switched off, a net of a
* Verilog-A module that a parameter leaves unconnected. Sparse numbers its
* rows and columns as elements are made and never has one for it: the
* unknown is what the devices loaded into its right-hand side, 0 for a
* node that nothing drives. KLU has a row and a column for every equation
* of the circuit and gives the same.
*
* emptyrow-middle.cir has two such nodes between a and b, x that nothing
* drives and w with a current source of 2 mA: v(a) = 1 V, v(b) = 2 V, 1 mA
* and 2 mA through the voltage sources, x at 0 and w at 2 mV. It is solved
* with KLU and with Sparse, as an operating point, an ac analysis (1 V,
* 0.5 V, 3 mV at w) and a transient. It fails on a ngspice whose KLU matrix
* leaves the two equations out and takes the right-hand side of the ones
* behind them from the wrong place: v(a) = 0 at the operating point, with
* no message.
*
* emptyrow-last.cir has w behind every element of the matrix. It is solved
* with KLU and with Sparse: v(a) = 1 V and w at 2 mV, in an ac analysis
* 3 mV at every frequency, in a transient 2 mV at every timepoint, and
* 1 mV, 2 mV and 3 mV in a sweep of its current source from 1 mA to 3 mA.
* It fails on a ngspice whose matrix ends at its last element and whose
* solution vectors have the length of that matrix, with either solver: w
* is then read and loaded behind the end of the vectors, where no load
* clears its right-hand side first, and w climbs with every frequency,
* every timepoint and every point of the sweep.
*
* Every check is fail-fast with 'quit 1'. A check reads the plot that the
* analysis before it made: that the plot is a new one is checked first, and
* the sum that a check compares is seeded with 1, so that a vector that is
* not there fails it. A check passes where the sum is below the bound, so
* a sum that is not a number fails it.

set prompt = ""
set num_threads = 1
let c = 1

foreach solver klu sparse
  source emptyrow-middle.cir
  option $solver

* --- the operating point
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-middle, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a) - 1) + abs(v(b) - 2) + abs(v(x)) + abs(v(w) - 2m) + 1k * (abs(i(v1) + 1m) + abs(i(v2) + 2m))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: emptyrow-middle, $solver, op: expected v(a) = 1, v(b) = 2, v(x) = 0, v(w) = 2m, i(v1) = -1m, i(v2) = -2m (off by $&const.c)"
    quit 1
  end

* --- the ac analysis: the complex matrix
  set before = "$curplot"
  ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-middle, $solver: the ac analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a) - 1) + abs(v(b) - 0.5) + abs(v(x)) + abs(v(w) - 3m) + 1k * (abs(i(v1) + 1m) + abs(i(v2) + 0.5m))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: emptyrow-middle, $solver, ac: expected v(a) = 1, v(b) = 0.5, v(x) = 0, v(w) = 3m, i(v1) = -1m, i(v2) = -0.5m (off by $&const.c)"
    quit 1
  end

* --- the transient: every timepoint
  set before = "$curplot"
  tran 1u 4u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-middle, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - 1)) + vecmax(abs(v(b) - 2)) + vecmax(abs(v(x))) + vecmax(abs(v(w) - 2m)) + 1k * (vecmax(abs(i(v1) + 1m)) + vecmax(abs(i(v2) + 2m)))
  if not (const.c < 1e-9)
    echo "ERROR: emptyrow-middle, $solver, tran: expected v(a) = 1, v(b) = 2, v(x) = 0, v(w) = 2m, i(v1) = -1m, i(v2) = -2m at every timepoint (off by $&const.c)"
    quit 1
  end
  remcirc
end

foreach solver klu sparse
  source emptyrow-last.cir
  option $solver

* --- the operating point
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-last, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a) - 1) + abs(v(w) - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: emptyrow-last, $solver, op: expected v(a) = 1, v(w) = 2m (off by $&const.c)"
    quit 1
  end

* --- the ac analysis: every frequency
  set before = "$curplot"
  ac lin 3 1k 3k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-last, $solver: the ac analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a))) + vecmax(abs(v(w) - 3m))
  if not (const.c < 1e-9)
    print v(a) v(w)
    echo "ERROR: emptyrow-last, $solver, ac: expected v(a) = 0, v(w) = 3m at every frequency (off by $&const.c)"
    quit 1
  end

* --- the transient: every timepoint
  set before = "$curplot"
  tran 1u 4u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-last, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - 1)) + vecmax(abs(v(w) - 2m))
  if not (const.c < 1e-9)
    echo "ERROR: emptyrow-last, $solver, tran: expected v(a) = 1, v(w) = 2m at every timepoint (off by $&const.c)"
    quit 1
  end

* --- the sweep of the current into w: every point
  set before = "$curplot"
  dc i2 1m 3m 1m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-last, $solver: the sweep left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - 1)) + abs(v(w)[0] - 1m) + abs(v(w)[1] - 2m) + abs(v(w)[2] - 3m)
  if not (const.c < 1e-9)
    print v(a) v(w)
    echo "ERROR: emptyrow-last, $solver, dc: expected v(a) = 1 and v(w) = 1m, 2m, 3m (off by $&const.c)"
    quit 1
  end
  remcirc
end

echo "INFO: a node without a row and a column of the matrix holds what was loaded into its right-hand side and the others are solved, with KLU and with Sparse"
quit 0
