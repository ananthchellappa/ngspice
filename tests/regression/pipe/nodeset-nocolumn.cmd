* With Sparse, a node without a column beside a .nodeset or a .ic card
*
* A node with a .nodeset card is held at its voltage in the first
* iterations of an operating point, and one with a .ic card in the
* operating point of a transient. To hold it, CKTload() empties its row:
* ZeroNoncurRow() asks SMPfindElt() for the element of that row in the
* column of every node of the circuit. A node at which no device makes
* an element of the matrix has no column in a Sparse matrix: the table
* from the numbers of the circuit to those of the matrix has -1 for it.
* The SMPfindElt() of a build with KLU, in its part for Sparse, took the
* -1 for a column and read the list of the elements of that column, in
* front of the first list: ngspice ended with a segmentation fault. It
* now answers that there is no element, as it does for a column that has
* none, and as the SMPfindElt() of a build without KLU did.
*
* Two ways to such a node. An analysis command that is refused because
* its node is not there leaves that node in the circuit: 'tf v(nope) v1'
* is refused, and every analysis of that circuit behind it has a node
* 'nope' at 0 V. And in a plain deck, a node at which only an
* independent current source stands: the source loads the right-hand
* side and makes no element.
*
*   tf-nodeset-diode-with.cir     a resistor and a diode, .nodeset v(a)=0.6
*   nodeset-nocolumn-ic.cir       a resistor and a capacitor, .ic v(a)=0.25
*   nodeset-nocolumn-isrc.cir     the diode, and 'i1 0 x 0'
*   nodeset-nocolumn-isrc-ic.cir  the capacitor, and 'i1 0 x 0'
*
* With Sparse and with KLU, each of the first two decks is read and run
* as it is, for the values to compare with, and then read anew and run
* behind the command that is refused:
*
*   the diode      op, then tf v(a) v1
*   the capacitor  tran 1u 20u
*
* The two decks with the current source are run as they are, the diode
* by op and the capacitor by tran 1u 20u.
*
* The command that is refused leaves no plot, and the analysis behind it
* has the node 'nope': without it this test would not come to the place
* it is for. Each analysis leaves a plot of its own. Its values are those
* of the run without the command, within 1e-9 of the value: a node that
* nothing is connected to changes no equation. And Sparse has what KLU
* has, as far as an operating point is solved, 1e-6 of the value with
* the tolerances of the deck. The transient starts at 0.25 V. The decks
* with the current source have a node 'x' at 0 V, and the values of the
* decks without it within 1e-9 of the value.
*
* It fails on a ngspice whose SMPfindElt() reads the column -1: the first
* 'op' behind the command that is refused, with Sparse, ends it with a
* segmentation fault, and the driver reports the exit status 139. The
* decks with the current source end such a ngspice the same way by
* themselves.
*
* Every check is fail-fast with 'quit 1'. The plots of a round are kept
* by name, and the names are forgotten before the next. Each number that
* a check reads is seeded with a value that fails, so a vector that is
* not there fails it, and each check passes on a comparison that a
* number which is none does not pass.

set prompt = ""
set num_threads = 1
let ref = 0
let d = 1
let rows = 0
let rounds = 0
set op_sparse = none
set op_klu = none

foreach solver sparse klu
* ---- the diode and the .nodeset card: the values to compare with
  set op_ref = none
  set tf_ref = none
  set op_got = none
  set tf_got = none
  source tf-nodeset-diode-with.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the diode as it is: op left no plot"
    quit 1
  end
  set op_ref = "$curplot"
  set before = "$curplot"
  tf v(a) v1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the diode as it is: tf v(a) v1 left no plot"
    quit 1
  end
  set tf_ref = "$curplot"
  remcirc

* ---- the same behind a command that is refused and leaves its node
  source tf-nodeset-diode-with.cir
  option $solver
  set before = "$curplot"
  tf v(nope) v1
  set same = 1
  strcmp same "$curplot" "$before"
  if $same ne 0
    echo "ERROR: $solver, the diode: tf v(nope) v1 left a plot, $curplot, though the circuit has no node of that name"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the diode: op behind the command that was refused left no plot"
    quit 1
  end
  set op_got = "$curplot"
  let const.d = 1
  let const.d = abs({$op_got}.v(nope))
  if not (const.d < 1e-12)
    echo "ERROR: $solver, the diode: the operating point behind tf v(nope) v1 has no node nope at 0 V, so this test does not come to a node without a column"
    quit 1
  end
  let const.ref = 0
  let const.ref = abs({$op_ref}.v(a))
  if not (0.5 < const.ref)
    echo "ERROR: $solver, the diode as it is: v(a) is $&const.ref, expected about 0.63"
    quit 1
  end
  let const.d = 1
  let const.d = abs({$op_got}.v(a) - {$op_ref}.v(a)) / const.ref
  if not (const.d < 1e-9)
    print {$op_got}.v(a) {$op_ref}.v(a)
    echo "ERROR: $solver, the diode: v(a) behind the command that was refused is $&const.d of its value away from what it is without the command, expected less than 1e-9"
    quit 1
  end
  set op_$solver = "$op_got"

  set before = "$curplot"
  tf v(a) v1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the diode: tf v(a) v1 behind the command that was refused left no plot"
    quit 1
  end
  set tf_got = "$curplot"
  foreach n transfer_function v1#input_impedance output_impedance_at_v(a)
    let const.ref = 0
    let const.ref = abs({$tf_ref}.$n)
    if not (0 < const.ref)
      echo "ERROR: $solver, the diode as it is: $n is 0 or no number"
      quit 1
    end
    let const.d = 1
    let const.d = abs({$tf_got}.$n - {$tf_ref}.$n) / const.ref
    if not (const.d < 1e-9)
      print {$tf_got}.$n {$tf_ref}.$n
      echo "ERROR: $solver, the diode: $n behind the command that was refused is $&const.d of its value away from what it is without the command, expected less than 1e-9"
      quit 1
    end
  end
  remcirc

* ---- the capacitor and the .ic card: the operating point of a transient
  set tran_ref = none
  set tran_got = none
  source nodeset-nocolumn-ic.cir
  option $solver
  set before = "$curplot"
  tran 1u 20u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the capacitor as it is: the transient left no plot"
    quit 1
  end
  set tran_ref = "$curplot"
  remcirc
  source nodeset-nocolumn-ic.cir
  option $solver
  set before = "$curplot"
  tf v(nope) v1
  set same = 1
  strcmp same "$curplot" "$before"
  if $same ne 0
    echo "ERROR: $solver, the capacitor: tf v(nope) v1 left a plot, $curplot, though the circuit has no node of that name"
    quit 1
  end
  set before = "$curplot"
  tran 1u 20u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the capacitor: the transient behind the command that was refused left no plot"
    quit 1
  end
  set tran_got = "$curplot"
  let const.d = 1
  let const.d = vecmax(abs({$tran_got}.v(nope)))
  if not (const.d < 1e-12)
    echo "ERROR: $solver, the capacitor: the transient behind tf v(nope) v1 has no node nope at 0 V, so this test does not come to a node without a column"
    quit 1
  end
  let const.d = 1
  let const.d = abs({$tran_got}.v(a)[0] - 0.25)
  if not (const.d < 1e-9)
    echo "ERROR: $solver, the capacitor: the transient behind the command that was refused starts $&const.d V away from the 0.25 V of the .ic card"
    quit 1
  end
  let const.rows = 0
  let const.rows = length({$tran_got}.v(a)) - length({$tran_ref}.v(a))
  if not (abs(const.rows) < 0.5)
    echo "ERROR: $solver, the capacitor: the transient behind the command that was refused has $&const.rows rows more than without the command"
    quit 1
  end
  let const.d = 1
  let const.d = vecmax(abs({$tran_got}.v(a) - {$tran_ref}.v(a)))
  if not (const.d < 1e-9)
    echo "ERROR: $solver, the capacitor: v(a) of the transient behind the command that was refused is up to $&const.d V away from what it is without the command, expected less than 1e-9"
    quit 1
  end
  remcirc

* ---- a node at which only a current source stands: the diode
  set op_isrc = none
  set tran_isrc = none
  source nodeset-nocolumn-isrc.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the diode and the current source: op left no plot"
    quit 1
  end
  set op_isrc = "$curplot"
  let const.d = 1
  let const.d = abs({$op_isrc}.v(x))
  if not (const.d < 1e-12)
    echo "ERROR: $solver, the diode and the current source: the operating point has no node x at 0 V, so this test does not come to a node without a column"
    quit 1
  end
  let const.ref = 0
  let const.ref = abs({$op_ref}.v(a))
  if not (0.5 < const.ref)
    echo "ERROR: $solver, the diode as it is: v(a) is $&const.ref, expected about 0.63"
    quit 1
  end
  let const.d = 1
  let const.d = abs({$op_isrc}.v(a) - {$op_ref}.v(a)) / const.ref
  if not (const.d < 1e-9)
    print {$op_isrc}.v(a) {$op_ref}.v(a)
    echo "ERROR: $solver, the diode and the current source: v(a) is $&const.d of its value away from what it is without the source, expected less than 1e-9"
    quit 1
  end
  remcirc

* ---- the same node beside the .ic card: the capacitor
  source nodeset-nocolumn-isrc-ic.cir
  option $solver
  set before = "$curplot"
  tran 1u 20u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, the capacitor and the current source: the transient left no plot"
    quit 1
  end
  set tran_isrc = "$curplot"
  let const.d = 1
  let const.d = vecmax(abs({$tran_isrc}.v(x)))
  if not (const.d < 1e-12)
    echo "ERROR: $solver, the capacitor and the current source: the transient has no node x at 0 V, so this test does not come to a node without a column"
    quit 1
  end
  let const.d = 1
  let const.d = abs({$tran_isrc}.v(a)[0] - 0.25)
  if not (const.d < 1e-9)
    echo "ERROR: $solver, the capacitor and the current source: the transient starts $&const.d V away from the 0.25 V of the .ic card"
    quit 1
  end
  let const.rows = 0
  let const.rows = length({$tran_isrc}.v(a)) - length({$tran_ref}.v(a))
  if not (abs(const.rows) < 0.5)
    echo "ERROR: $solver, the capacitor and the current source: the transient has $&const.rows rows more than without the source"
    quit 1
  end
  let const.d = 1
  let const.d = vecmax(abs({$tran_isrc}.v(a) - {$tran_ref}.v(a)))
  if not (const.d < 1e-9)
    echo "ERROR: $solver, the capacitor and the current source: v(a) of the transient is up to $&const.d V away from what it is without the source, expected less than 1e-9"
    quit 1
  end
  remcirc
  let const.rounds = const.rounds + 1
end

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the 2 rounds (Sparse and KLU) came to their end"
  quit 1
end

* ---- Sparse has what KLU has
set same = 0
strcmp same "$op_sparse" "none"
if $same eq 0
  echo "ERROR: no operating point with Sparse behind the command that was refused"
  quit 1
end
set same = 0
strcmp same "$op_klu" "none"
if $same eq 0
  echo "ERROR: no operating point with KLU behind the command that was refused"
  quit 1
end
let const.ref = 0
let const.ref = abs({$op_klu}.v(a))
if not (0.5 < const.ref)
  echo "ERROR: the diode with KLU: v(a) is $&const.ref, expected about 0.63"
  quit 1
end
let const.d = 1
let const.d = abs({$op_sparse}.v(a) - {$op_klu}.v(a)) / const.ref
if not (const.d < 1e-6)
  print {$op_sparse}.v(a) {$op_klu}.v(a)
  echo "ERROR: the diode behind the command that was refused: v(a) with Sparse is $&const.d of its value away from v(a) with KLU, expected less than 1e-6"
  quit 1
end

echo "INFO: with a node that has no column, an operating point beside a .nodeset card and a transient beside a .ic card run with Sparse and have the values of KLU"
quit 0
