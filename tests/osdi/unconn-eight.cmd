* Eight nets of a module that nothing is connected to: the circuit is
* solved, with KLU and with Sparse
*
* unconn_compact.osdi: see unconn-op.cmd. unconn_eight has eight such
* nets, f0 to f3 ahead of mid in the order of the unknowns and f4 to f7
* behind it, where they are the last unknowns of the circuit.
*
* unconn-eight.cir: 1 V at a. 1.2 mA flows, mid is at 0.4 V and the eight
* nets are at 0. It is solved with KLU and with Sparse, as an operating
* point, an ac analysis and a transient. With Sparse f4 to f7 stand behind
* the last row of the matrix, and the solution vector ends before them:
* their values are not checked there.
*
* The test fails on a ngspice whose KLU matrix is made of the rows and
* columns that have elements, three here, and whose solution vectors have
* its length: the module reads and loads the voltage of mid at the place
* of the eighth unknown, past their end, and the right-hand side is taken
* through a table that has no entry for a row that was left out. Such a
* run ends with a segmentation fault, with v(a) = inf or with 0 V, by what
* stands in the storage behind the vectors.
*
* unconn-eight-tied.cir: the same with tie = 1, where each of the eight
* nets is mid and the instance has one unknown of its own, which has the
* name of the first of them, n1#f0. It is the control, solved with KLU: no
* unknown is without an element, and any ngspice passes it.
*
* See transition-ramp.cmd for how this directory asserts, and unconn-op.cmd
* for the checks: the plot of an analysis is a new one, the sums that a
* check compares are seeded with 1, and a sum that is not a number fails
* it. The values of f4 to f7 are not read where they are not checked.

set prompt = ""
set num_threads = 1
osdi unconn_compact.osdi
let c = 1
let d = 1

foreach solver klu sparse
  source unconn-eight.cir
  option $solver
* f4 to f7 are behind the solution of Sparse
  set held = 1
  strcmp issparse "$solver" "sparse"
  if $issparse eq 0
    set held = 0
  end

* --- the operating point
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: unconn-eight, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a) - 1) + abs(v(n1#mid) - 0.4) + 1k * abs(i(va) + 1.2m) + abs(v(n1#f0)) + abs(v(n1#f1)) + abs(v(n1#f2)) + abs(v(n1#f3))
  let const.d = 0
  if $held eq 1
    let const.d = 1
    let const.d = abs(v(n1#f4)) + abs(v(n1#f5)) + abs(v(n1#f6)) + abs(v(n1#f7))
  end
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: unconn-eight, $solver, op: expected v(a) = 1, v(n1#mid) = 0.4, i(va) = -1.2m and the eight nets at 0 (off by $&const.c, f4 to f7 by $&const.d)"
    quit 1
  end

* --- the ac analysis: the complex matrix
  set before = "$curplot"
  ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: unconn-eight, $solver: the ac analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a) - 1) + abs(v(n1#mid) - 0.4) + 1k * abs(i(va) + 1.2m) + abs(v(n1#f0)) + abs(v(n1#f1)) + abs(v(n1#f2)) + abs(v(n1#f3))
  let const.d = 0
  if $held eq 1
    let const.d = 1
    let const.d = abs(v(n1#f4)) + abs(v(n1#f5)) + abs(v(n1#f6)) + abs(v(n1#f7))
  end
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: unconn-eight, $solver, ac: expected v(a) = 1, v(n1#mid) = 0.4, i(va) = -1.2m and the eight nets at 0 (off by $&const.c, f4 to f7 by $&const.d)"
    quit 1
  end

* --- the transient: every timepoint
  set before = "$curplot"
  tran 1u 4u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: unconn-eight, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - 1)) + vecmax(abs(v(n1#mid) - 0.4)) + 1k * vecmax(abs(i(va) + 1.2m)) + vecmax(abs(v(n1#f0))) + vecmax(abs(v(n1#f1))) + vecmax(abs(v(n1#f2))) + vecmax(abs(v(n1#f3)))
  let const.d = 0
  if $held eq 1
    let const.d = 1
    let const.d = vecmax(abs(v(n1#f4))) + vecmax(abs(v(n1#f5))) + vecmax(abs(v(n1#f6))) + vecmax(abs(v(n1#f7)))
  end
  if not (const.c + const.d < 1e-9)
    echo "ERROR: unconn-eight, $solver, tran: expected v(a) = 1, v(n1#mid) = 0.4, i(va) = -1.2m and the eight nets at 0 at every timepoint (off by $&const.c, f4 to f7 by $&const.d)"
    quit 1
  end
  remcirc
end

* ---- unconn-eight-tied.cir ------------------------------------------------
source unconn-eight-tied.cir
option klu
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: unconn-eight-tied, klu: the operating point analysis left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(a) - 1) + abs(v(n1#f0) - 0.4) + 1k * abs(i(va) + 1.2m)
if not (const.c < 1e-9)
  print all
  echo "ERROR: unconn-eight-tied, klu, op: expected v(a) = 1, v(n1#f0) = 0.4, i(va) = -1.2m (off by $&const.c)"
  quit 1
end

echo "INFO: with eight nets that nothing is connected to the circuit is solved with KLU and with Sparse"
quit 0
