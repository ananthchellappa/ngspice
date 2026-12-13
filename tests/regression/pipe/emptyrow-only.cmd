* A circuit without any matrix element is solved, with KLU and with Sparse
*
* emptyrow-only.cir is nine current sources, each into a node of its own,
* and nothing else: no device has a matrix element, so every equation of
* the circuit is one without a row and a column (see emptyrow-values.cmd).
* The unknown of such an equation is what was loaded into its right-hand
* side: K mA read as K mV at the node nK, ten times that in an ac analysis.
* The circuit is solved with KLU and with Sparse, as an operating point,
* an ac analysis of three frequencies and a transient.
*
* It fails on a ngspice whose matrix has the size 0 where no device has an
* element, with either solver: the vectors of the solution then have one
* entry, the nine nodes are read and written behind it, and the right-hand
* side of a node is not cleared between two loads. A node then shows a
* multiple of its current, or the run ends with a signal.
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
  source emptyrow-only.cir
  option $solver

* --- the operating point
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-only, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(n1) - 1m) + abs(v(n2) - 2m) + abs(v(n3) - 3m) + abs(v(n4) - 4m) + abs(v(n5) - 5m) + abs(v(n6) - 6m) + abs(v(n7) - 7m) + abs(v(n8) - 8m) + abs(v(n9) - 9m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: emptyrow-only, $solver, op: expected v(nK) = K mV at the nine nodes (off by $&const.c)"
    quit 1
  end

* --- the ac analysis: every frequency
  set before = "$curplot"
  ac lin 3 1k 3k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-only, $solver: the ac analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(n1) - 10m)) + vecmax(abs(v(n2) - 20m)) + vecmax(abs(v(n3) - 30m)) + vecmax(abs(v(n4) - 40m)) + vecmax(abs(v(n5) - 50m)) + vecmax(abs(v(n6) - 60m)) + vecmax(abs(v(n7) - 70m)) + vecmax(abs(v(n8) - 80m)) + vecmax(abs(v(n9) - 90m))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: emptyrow-only, $solver, ac: expected v(nK) = 10 K mV at the nine nodes at every frequency (off by $&const.c)"
    quit 1
  end

* --- the transient: every timepoint
  set before = "$curplot"
  tran 1u 4u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: emptyrow-only, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(n1) - 1m)) + vecmax(abs(v(n2) - 2m)) + vecmax(abs(v(n3) - 3m)) + vecmax(abs(v(n4) - 4m)) + vecmax(abs(v(n5) - 5m)) + vecmax(abs(v(n6) - 6m)) + vecmax(abs(v(n7) - 7m)) + vecmax(abs(v(n8) - 8m)) + vecmax(abs(v(n9) - 9m))
  if not (const.c < 1e-9)
    echo "ERROR: emptyrow-only, $solver, tran: expected v(nK) = K mV at the nine nodes at every timepoint (off by $&const.c)"
    quit 1
  end
  remcirc
end

echo "INFO: a circuit without any matrix element is solved with KLU and with Sparse: every node holds what was loaded into its right-hand side"
quit 0
