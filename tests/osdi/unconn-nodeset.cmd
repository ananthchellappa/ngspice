* Nets of a module that nothing is connected to, beside a .nodeset or a
* .ic card: the circuit is solved with Sparse as it is with KLU
*
* unconn_compact.osdi: see unconn-op.cmd. The eight nets f0 to f7 of
* unconn_eight are unknowns of the circuit that no row and no column of
* the matrix belongs to.
*
* A node with a .nodeset card is held at its voltage in the first
* iterations of an operating point, and one with a .ic card in the
* operating point of a transient. To hold it, CKTload() empties its row:
* ZeroNoncurRow() asks SMPfindElt() for the element of that row in the
* column of every node of the circuit, the eight nets among them. For a
* node without a column the table of a Sparse matrix has -1. The
* SMPfindElt() of a build with KLU, in its part for Sparse, took that for
* a column and read in front of the lists of the columns: ngspice ended
* with a segmentation fault. With KLU the same decks ran.
*
*   unconn-nodeset.cir  1 V behind 1 kOhm at a, .nodeset v(a)=0.6
*                       op: a at 5/11 V, mid at 2/11 V, 6/11 mA
*   unconn-ic.cir       the same with .ic v(a)=0.6
*                       tran: a starts at 0.6 V and mid at 0.24 V, and
*                       both end where the operating point has them
*
* Each with KLU and with Sparse. The eight nets are at 0 throughout.
*
* The test fails on a ngspice whose SMPfindElt() reads the column -1 of a
* Sparse matrix: the operating point with Sparse ends it with a
* segmentation fault, and the driver reports the exit status 139.
*
* See transition-ramp.cmd for how this directory asserts, and unconn-op.cmd
* for the checks: the plot of an analysis is a new one, the sums that a
* check compares are seeded with 1, and a sum that is not a number fails
* it.

set prompt = ""
set num_threads = 1
osdi unconn_compact.osdi
let c = 1
let d = 1
let rows = 0
let rounds = 0

foreach solver klu sparse
* --- the .nodeset card: the operating point
  source unconn-nodeset.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: unconn-nodeset, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a) - 5/11) + abs(v(n1#mid) - 2/11) + 1k * abs(i(va) + 6m/11)
  let const.d = 1
  let const.d = abs(v(n1#f0)) + abs(v(n1#f1)) + abs(v(n1#f2)) + abs(v(n1#f3)) + abs(v(n1#f4)) + abs(v(n1#f5)) + abs(v(n1#f6)) + abs(v(n1#f7))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: unconn-nodeset, $solver, op: expected v(a) = 5/11, v(n1#mid) = 2/11, i(va) = -6m/11 and the eight nets at 0 (off by $&const.c, the nets by $&const.d)"
    quit 1
  end
  remcirc

* --- the .ic card: the operating point of a transient, and its end
  source unconn-ic.cir
  option $solver
  set before = "$curplot"
  tran 1u 4u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: unconn-ic, $solver: the transient left no plot"
    quit 1
  end
  let const.rows = 0
  let const.rows = length(v(a))
  if not (1.5 < const.rows)
    echo "ERROR: unconn-ic, $solver: the transient has $&const.rows rows, expected two or more"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a)[0] - 0.6) + abs(v(n1#mid)[0] - 0.24) + abs(v(a)[const.rows - 1] - 5/11) + abs(v(n1#mid)[const.rows - 1] - 2/11)
  let const.d = 1
  let const.d = vecmax(abs(v(n1#f0))) + vecmax(abs(v(n1#f1))) + vecmax(abs(v(n1#f2))) + vecmax(abs(v(n1#f3))) + vecmax(abs(v(n1#f4))) + vecmax(abs(v(n1#f5))) + vecmax(abs(v(n1#f6))) + vecmax(abs(v(n1#f7)))
  if not (const.c + const.d < 1e-9)
    echo "ERROR: unconn-ic, $solver, tran: expected v(a) from 0.6 to 5/11, v(n1#mid) from 0.24 to 2/11 and the eight nets at 0 at every timepoint (off by $&const.c, the nets by $&const.d)"
    quit 1
  end
  remcirc
  let const.rounds = const.rounds + 1
end

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the 2 rounds (KLU and Sparse) came to their end"
  quit 1
end

echo "INFO: with eight nets that nothing is connected to, an operating point beside a .nodeset card and a transient beside a .ic card are solved with KLU and with Sparse"
quit 0
