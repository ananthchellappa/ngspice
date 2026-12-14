* With KLU, an analysis that accepts the solution of a matrix which is
* singular to working precision warns, once
*
* KLU finds a matrix singular only where a pivot is exactly zero, and it
* divides every row by its largest entry before it factors. In the first
* circuit below the two node equations contradict each other: v(a) -
* 2 v(c) is to be 1 and 0.5. A row (-1, 3, -2, -2) becomes thirds, the
* arithmetic is no longer exact, and the pivot that is zero comes out as
* 5.55e-17. The solution is the right-hand side divided by that: 9e+15 V
* at the node a, without a message, in an operating point, at every point
* of a dc sweep and at every time point. Sparse, which does not scale,
* meets the zero and says "singular matrix".
*
* Now the smallest pivot of the factors that made a solution which the
* iteration accepts is compared with the option pivtol, 1e-13 by default,
* which KLU did not read (NIiter() in src/maths/ni/niiter.c,
* SMPkluSmallestPivot() in src/maths/KLU/klusmp.c). Below it there is one
* line, and no more of them in the same run of an analysis:
*
*   Warning: nearly singular matrix:  check node c (KLU pivot 5.55e-17
*   is below pivtol 1e-13); the solution may be meaningless
*
* Nothing else changes: the analysis ends as it did, with the values it
* had.
*
* The circuit without an operating point, with KLU and with Sparse:
*
*   op, twice   KLU: each run has the line once. Sparse: never, and the
*               first run has its lines "Warning: singular matrix:"
*   dc          three points. KLU: once for the sweep
*   tran        59 rows. KLU: once, not at every time point
*
* The line names the node a or the node c.
*
* Three circuits that have an operating point, with Sparse and with KLU:
* no line, and what KLU has at the nodes a and b is within 1e-9 of what
* Sparse has there.
*
*   divider   1 V at 1 kOhm and 3 kOhm
*   diode     1 V at 1 kOhm and a diode
*   island    two nodes that 1 Ohm joins, each with 1e11 Ohm to ground,
*             and 1 pA into one of them. The smallest pivot is 2e-11 of
*             the largest entry of its row
*
* The island once more with KLU and 'option pivtol=1e-9': the line is
* there once, so the option governs it, and the two node voltages are bit
* for bit those of the run with the default.
*
* A solution with the sources stepped down is a stage of source stepping
* or of the ramp of the transient method, not what the analysis gives,
* and it is not looked at. Two nodes that 1 mOhm joins between two diodes
* are held by the leakage of the diodes only while the source is at zero,
* which source stepping begins with: the smallest pivot there is
* 2.66e-15. At the operating point the diodes conduct and no pivot is
* small. With KLU:
*
*   plain     no line
*   stepped   'option noopiter gminsteps=0' makes the operating point
*             begin with source stepping: no line, and the nodes a and b
*             are within 1e-4 of the plain run
*
* The circuit without an operating point with the same options: source
* stepping completes, and the line is there once, for what it ends with.
*
* It fails on a ngspice without the warning: "no operating point, klu,
* op, first run: 0 lines 'nearly singular matrix:', expected 1", and on
* one that looks at every accepted solution: "diodes, klu, op, stepped:
* 1 lines 'nearly singular matrix:', expected 0".
*
* The first circuit rests on rounding. Where the same elimination rounds
* to exactly zero, KLU says "singular matrix" as Sparse does, and the
* checks of that circuit fail without a defect of ngspice. The island
* with pivtol and the two diodes do not depend on it.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked before a value is read, and two runs are compared by
* the names of their plots. Each number that a check reads is seeded with
* a value that fails, and each check passes on a comparison that a number
* which is none does not pass. The analyses are counted.

set prompt = ""
set num_threads = 1
let c = -1
let kns_near = -1
let kns_named = -2
let kns_sing = -1
let kns_rows = -1
let kns_ran = 0

* the circuit without an operating point
set kns_nodes = ( a c )
foreach solver klu sparse
  strcmp isklu "$solver" "klu"
  set kns_want = 0
  if $isklu eq 0
    set kns_want = 1
  end
  circbyline klu, nearly singular: no operating point, $solver
  circbyline va as 0 1
  circbyline ra as a 1
  circbyline vc cs 0 -0.5
  circbyline rc cs c 0.5
  circbyline rca c a 0.5
  circbyline f1 a 0 vc -2
  circbyline .end
  option $solver

  foreach run first second
    set kns_last = "$curplot"
    shell rm -f kns_msg.txt
    op >& kns_msg.txt
    set kns_what = "no operating point, $solver, op, $run run"
    set kns_kind = op
    source klu-near-singular-count.sp
* what Sparse has always said of this circuit
    strcmp isfirst "$run" "first"
    if $isklu ne 0
      if $isfirst eq 0
        if not (0.5 < const.kns_sing)
          shell cat kns_msg.txt
          echo "ERROR: $kns_what: $&const.kns_sing lines 'Warning: singular matrix:', expected at least one"
          quit 1
        end
      end
    end
  end

  set kns_last = "$curplot"
  shell rm -f kns_msg.txt
  dc va 0 1 0.5 >& kns_msg.txt
  set kns_what = "no operating point, $solver, dc"
  set kns_kind = dc
  source klu-near-singular-count.sp
  let const.kns_rows = -1
  let const.kns_rows = length({$curplot}.a)
  if not (abs(const.kns_rows - 3) < 0.1)
    echo "ERROR: $kns_what: the sweep has $&const.kns_rows points, expected 3"
    quit 1
  end

  set kns_last = "$curplot"
  shell rm -f kns_msg.txt
  tran 1n 10n >& kns_msg.txt
  set kns_what = "no operating point, $solver, tran"
  set kns_kind = tran
  source klu-near-singular-count.sp
  let const.kns_rows = -1
  let const.kns_rows = length({$curplot}.a)
  if not (10 < const.kns_rows)
    echo "ERROR: $kns_what: the transient has $&const.kns_rows rows, expected more than 10"
    quit 1
  end
  remcirc
end

* the circuits that have one
set kns_nodes = ( a b )
set kns_want = 0
foreach ctl divider diode island
  set kns_p_sparse = none
  set kns_p_klu = none
  foreach solver sparse klu
    circbyline klu, nearly singular: $ctl, $solver
    strcmp same "$ctl" "divider"
    if $same eq 0
      circbyline v1 a 0 dc 1
      circbyline r1 a b 1k
      circbyline r2 b 0 3k
    end
    strcmp same "$ctl" "diode"
    if $same eq 0
      circbyline v1 a 0 dc 1
      circbyline r1 a b 1k
      circbyline d1 b 0 dmod
      circbyline .model dmod d(is=1e-14)
    end
    strcmp same "$ctl" "island"
    if $same eq 0
      circbyline i1 0 a dc 1p
      circbyline r1 a b 1
      circbyline r2 a 0 1e11
      circbyline r3 b 0 1e11
    end
    circbyline .end
    option $solver
    set kns_last = "$curplot"
    shell rm -f kns_msg.txt
    op >& kns_msg.txt
    set kns_what = "$ctl, $solver, op"
    set kns_kind = op
    source klu-near-singular-count.sp
    set kns_p_$solver = "$curplot"
    remcirc
  end

  foreach v a b
    let const.c = 0
    let const.c = abs({$kns_p_sparse}.$v)
    if not (1e-3 < const.c)
      echo "ERROR: $ctl, sparse: the node $v is at $&const.c V, expected a voltage above 1 mV"
      quit 1
    end
    let const.c = 0
    let const.c = (abs({$kns_p_klu}.$v - {$kns_p_sparse}.$v) / abs({$kns_p_sparse}.$v)) lt 1e-9
    if not (0.5 < const.c)
      print {$kns_p_sparse}.$v {$kns_p_klu}.$v
      echo "ERROR: $ctl: the node $v with KLU is not within 1e-9 of what it is with Sparse"
      quit 1
    end
  end
end

* the island with a pivtol above its smallest pivot. The plot of the run
* with the default is the last one of the loop above
set kns_p_default = "$kns_p_klu"
circbyline klu, nearly singular: island, klu, pivtol
circbyline i1 0 a dc 1p
circbyline r1 a b 1
circbyline r2 a 0 1e11
circbyline r3 b 0 1e11
circbyline .end
option klu
option pivtol=1e-9
set kns_last = "$curplot"
shell rm -f kns_msg.txt
op >& kns_msg.txt
set kns_what = "island, klu, pivtol=1e-9, op"
set kns_kind = op
set kns_want = 1
source klu-near-singular-count.sp
set kns_same = 0
strcmp kns_same "$curplot" "$kns_p_default"
if $kns_same eq 0
  echo "ERROR: $kns_what: the plot to compare with is the one of this run, $curplot"
  quit 1
end
foreach v a b
  let const.c = 0
  let const.c = {$curplot}.$v eq {$kns_p_default}.$v
  if not (0.5 < const.c)
    print {$kns_p_default}.$v {$curplot}.$v
    echo "ERROR: $kns_what: the node $v is not bit for bit what it is with the default pivtol"
    quit 1
  end
end
remcirc
shell rm -f kns_msg.txt

* a solution with the sources stepped down is not looked at
set kns_nodes = ( a b )
set kns_want = 0
set kns_p_plain = none
set kns_p_stepped = none
foreach how plain stepped
  circbyline klu, nearly singular: diodes, klu, $how
  circbyline v1 in 0 5
  circbyline r1 in x 1k
  circbyline d0 x a dmod
  circbyline rs a b 1m
  circbyline d1 b 0 dmod
  circbyline .model dmod d
  circbyline .end
  option klu
  strcmp isstepped "$how" "stepped"
  if $isstepped eq 0
    option noopiter gminsteps=0
  end
  set kns_last = "$curplot"
  shell rm -f kns_msg.txt
  op >& kns_msg.txt
  set kns_what = "diodes, klu, op, $how"
  set kns_kind = op
  source klu-near-singular-count.sp
  set kns_p_$how = "$curplot"
* the stepped run did begin with source stepping
  if $isstepped eq 0
    set kns_step = 0
    set kns_n1 = 1
    set kns_f1 = -1
    fopen kns_f1 kns_msg.txt r
    if $kns_f1 < 0
      echo "ERROR: $kns_what: there is no file kns_msg.txt with what the analysis wrote"
      quit 1
    end
    while $kns_n1 >= 0
      set kns_ln = "none"
      fread kns_ln $kns_f1 kns_n1
      if $kns_n1 >= 0
        set kns_pos = -1
        strstr kns_pos "$kns_ln" "Starting source stepping"
        if $kns_pos >= 0
          set kns_step = 1
        end
      end
    end
    fclose $kns_f1
    if $kns_step ne 1
      shell cat kns_msg.txt
      echo "ERROR: $kns_what: the operating point did not begin with source stepping"
      quit 1
    end
  end
  remcirc
end
set kns_same = 0
strcmp kns_same "$kns_p_plain" "$kns_p_stepped"
if $kns_same eq 0
  echo "ERROR: diodes, klu: the plain and the stepped run have one plot, $kns_p_plain"
  quit 1
end
foreach v a b
  let const.c = 0
  let const.c = abs({$kns_p_plain}.$v)
  if not (0.1 < const.c)
    echo "ERROR: diodes, klu, plain: the node $v is at $&const.c V, expected a diode voltage"
    quit 1
  end
  let const.c = 0
  let const.c = (abs({$kns_p_stepped}.$v - {$kns_p_plain}.$v) / abs({$kns_p_plain}.$v)) lt 1e-4
  if not (0.5 < const.c)
    print {$kns_p_plain}.$v {$kns_p_stepped}.$v
    echo "ERROR: diodes, klu: the node $v of the stepped run is not within 1e-4 of the plain run"
    quit 1
  end
end

* what source stepping ends with is looked at
circbyline klu, nearly singular: no operating point, klu, stepped
circbyline va as 0 1
circbyline ra as a 1
circbyline vc cs 0 -0.5
circbyline rc cs c 0.5
circbyline rca c a 0.5
circbyline f1 a 0 vc -2
circbyline .end
option klu
option noopiter gminsteps=0
set kns_nodes = ( a c )
set kns_want = 1
set kns_last = "$curplot"
shell rm -f kns_msg.txt
op >& kns_msg.txt
set kns_what = "no operating point, klu, op, stepped"
set kns_kind = op
source klu-near-singular-count.sp
remcirc
shell rm -f kns_msg.txt

* the analyses are counted: a loop that was left early fails here
if not (abs(const.kns_ran - 18) < 0.5)
  echo "ERROR: $&const.kns_ran of the 18 analyses were seen"
  quit 1
end

echo "INFO: with KLU an operating point, a dc sweep and a transient of a circuit whose matrix is singular to working precision warn once in a run, Sparse does not, three circuits with an operating point do not, and the option pivtol governs the warning and changes no value"
quit 0
