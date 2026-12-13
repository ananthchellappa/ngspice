* A transfer function analysis ends where its operating point has failed
*
* TFanal() begins with an operating point and solves the matrix of its
* last iteration twice more, for the transfer function and the input
* resistance and for the output resistance. It kept what CKTop() returns
* and never read it. On a circuit without an operating point it went on
* to solve a matrix that was not factored: with Sparse ngspice ended on
* the assertion of spSolve(), "IS_VALID(Matrix) && IS_FACTORED(Matrix)",
* and with KLU, which says "KLUnumeric object is NULL" and returns, the
* analysis left a plot with a transfer function of 0. It now ends with
* the error of its operating point, as the other analyses that begin
* with one do.
*
*   tf-op-failed.cir                two voltage sources of 1 V and 2 V
*                                   on one node: no operating point
*   tf-nodeset-divider-without.cir  two resistors: transfer function 0.5
*   tf-op-failed-opvmax.cir         1 A into 1 GOhm: an operating point
*                                   at 1 GV
*
* With Sparse and then with KLU, and in two ways, the command
* 'tf v(a) v1' and 'run' on the .tf card of the deck:
*
*   - the analysis of the first deck leaves no plot;
*   - ngspice goes on: the second deck is read, and its analysis has a
*     plot of its own and the transfer function 0.5.
*
* And with each solver, an operating point that is found and refused:
* behind 'option opvmax=1000' the analysis of the third deck leaves no
* plot, and behind 'option opvmax=0' the same command on the same
* circuit has one, with a transfer function of 1 GOhm within 1 percent.
* Before, the analysis printed the refusal of its operating point and
* went on. The iteration had come to its end, so the matrix was
* factored, and a plot with numbers was left behind the error.
*
* It fails on a ngspice whose transfer function analysis does not read
* what its operating point returns: the first analysis, with Sparse, ends
* it on the assertion, and the driver reports the exit status 134. With
* KLU alone the first check fails: a plot was made. With the first deck
* out of the way, the check of the third deck fails: a plot was made.
*
* Every check is fail-fast with 'quit 1'. Each number that a check reads
* is seeded with a value that fails, so a vector that is not there fails
* it, and each check passes on a comparison that a number which is none
* does not pass.

set prompt = ""
set num_threads = 1
let got = -1
let rounds = 0
let limits = 0

foreach solver sparse klu
  foreach way command card
    source tf-op-failed.cir
    option $solver
    set before = "$curplot"
    set same = 1
    strcmp same "$way" "command"
    if $same eq 0
      tf v(a) v1
    else
      run
    end
    set same = 1
    strcmp same "$curplot" "$before"
    if $same ne 0
      let const.got = -1
      let const.got = transfer_function
      echo "ERROR: $solver, $way: the transfer function analysis of a circuit without an operating point left a plot, $curplot, with the transfer function $&const.got"
      quit 1
    end
    remcirc

    source tf-nodeset-divider-without.cir
    option $solver
    set before = "$curplot"
    set same = 1
    strcmp same "$way" "command"
    if $same eq 0
      tf v(a) v1
    else
      run
    end
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $way: the transfer function analysis behind the one that failed left no plot"
      quit 1
    end
    let const.got = -1
    let const.got = transfer_function
    if not (abs(const.got - 0.5) < 1e-9)
      echo "ERROR: $solver, $way: the transfer function behind the analysis that failed is $&const.got, expected 0.5"
      quit 1
    end
    remcirc
    let const.rounds = const.rounds + 1
  end

* ---- an operating point that is found and that option opvmax refuses
  source tf-op-failed-opvmax.cir
  option $solver
  option opvmax=1000
  set before = "$curplot"
  tf v(a) i1
  set same = 1
  strcmp same "$curplot" "$before"
  if $same ne 0
    let const.got = -1
    let const.got = transfer_function
    echo "ERROR: $solver, opvmax: the transfer function analysis of a circuit whose operating point is beyond opvmax left a plot, $curplot, with the transfer function $&const.got"
    quit 1
  end
  option opvmax=0
  set before = "$curplot"
  tf v(a) i1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, opvmax: the transfer function analysis behind option opvmax=0 left no plot"
    quit 1
  end
  let const.got = -1
  let const.got = transfer_function
  if not (abs(const.got - 1e9) < 1e7)
    echo "ERROR: $solver, opvmax: the transfer function behind option opvmax=0 is $&const.got, expected 1e9 within 1 percent"
    quit 1
  end
  remcirc
  let const.limits = const.limits + 1
end

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 4) < 0.5)
  echo "ERROR: $&const.rounds of the 4 rounds (two solvers, two ways) came to their end"
  quit 1
end

if not (abs(const.limits - 2) < 0.5)
  echo "ERROR: $&const.limits of the 2 rounds with option opvmax (Sparse and KLU) came to their end"
  quit 1
end

echo "INFO: a transfer function analysis whose operating point fails, or is refused by option opvmax, leaves no plot, with Sparse and with KLU, and the next analysis runs"
quit 0
