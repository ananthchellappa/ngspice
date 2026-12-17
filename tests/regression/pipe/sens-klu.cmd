* A sensitivity analysis has the values of Sparse with KLU, dc and ac
*
* The analysis solves the circuit and then, for one parameter of one
* device after the other, sets the device up once more for a matrix of
* its own, which holds what a small change of the parameter does to the
* device, and solves the circuit matrix for it (sens_sens() in
* src/spicelib/analysis/cktsens.c). The circuit matrix is the one of the
* solver. The matrix of the change is a Sparse matrix with either solver.
*
* Every analysis below is run twice, each time on a circuit that is read
* anew: with Sparse and then with KLU. What KLU answers is compared with
* what Sparse answers, so no number is written down here.
*
*   sens-klu-resistors.cir  sens v(4) dc
*                           sens v(4) ac, one frequency
*   sens-klu-diode.cir      sens v(3) dc
*                           sens v(3) ac, 1 kHz, 10 kHz and 100 kHz
*                           sens i(v1) ac, the same three
*
* It fails on a ngspice that, in an ac analysis with KLU, takes the matrix
* of the change for a KLU matrix: the run ends with a segmentation fault
* at the first parameter of the first ac analysis with KLU, and the driver
* reports the exit status 139. The dc analysis of the resistors stands
* first: it ran with KLU before, and is held.
*
* Compared are the sensitivities to the value of every resistor and
* capacitor, to the area of the diode, to the source (v1 in a dc analysis,
* v1_acmag in an ac analysis), in the dc analysis also to is and n of the
* diode's model, and in an ac analysis the frequencies. The analysis
* perturbs every other parameter of the devices too, with both solvers;
* those vectors are not compared.
*
* The diode of the deck has a saturation current that lets it conduct
* with no voltage across it. That is from the ac analysis as it was, with
* both solvers (doc/codex/issues/0102, "Also Met, Not Changed"): it took
* a diode at 0 V and without its capacitance. It has the diode of the
* operating point now (doc/codex/issues/0123), which sens-ac-bias-diode.cmd
* holds, and what is compared here is as before, what the two solvers
* answer. The sweeps are by decades. That a
* row behind the first has the values of its frequency, the resistors
* too, and that a linear sweep has its frequencies, is held by
* sens-rows-dec.cmd and sens-rows-lin.cmd.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first. The two plots of an analysis are kept by name,
* and the names are forgotten before the next one: a command that fails
* ends the loop over the solvers, and the plots of the analysis before
* would then be compared with each other. For a vector, the largest value
* that Sparse has must not be 0, KLU must have as many rows as Sparse, and
* in every row KLU must be within 1e-6 of what Sparse has there, 0 where
* Sparse has 0. The rows are judged one by one, 1 for a row that is
* near, and the smallest of these must be 1: the largest difference of a
* vector would pass over a row that is no number. Each number that a
* check reads is seeded with a value that fails, so a vector that is not
* there fails it, and each check passes on a comparison that a number
* which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 1
let ref = 0
let rows = 0

* --- the six resistors, dc: ran with KLU before
set plot_sparse = none
set plot_klu = none
foreach solver sparse klu
  source sens-klu-resistors.cir
  option $solver
  set before = "$curplot"
  sens v(4) dc
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: resistors, sens v(4) dc, $solver: the analysis left no plot"
    quit 1
  end
  set plot_$solver = "$curplot"
  remcirc
end
set same = 0
strcmp same "$plot_klu" "none"
if $same eq 0
  echo "ERROR: resistors, sens v(4) dc: the runs with Sparse and with KLU did not both come to their end"
  quit 1
end
foreach n r1 r2 r3 r4 r5 r6 v1
  let const.ref = 0
  let const.ref = vecmax(abs({$plot_sparse}.$n))
  if not (0 < const.ref)
    echo "ERROR: resistors, sens v(4) dc: Sparse has no value that is not 0 for $n"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$plot_klu}.$n) - length({$plot_sparse}.$n)
  if not (abs(const.rows) < 0.5)
    echo "ERROR: resistors, sens v(4) dc: $n has not as many rows with KLU as with Sparse"
    quit 1
  end
  let const.c = 0
  let const.c = vecmin((abs({$plot_klu}.$n - {$plot_sparse}.$n) / (abs({$plot_sparse}.$n) + 1e-30)) lt 1e-6)
  if not (0.5 < const.c)
    print {$plot_sparse}.$n {$plot_klu}.$n
    echo "ERROR: resistors, sens v(4) dc: $n with KLU is not within 1e-6 of what it is with Sparse in every row"
    quit 1
  end
end

* --- the six resistors, ac at one frequency
set plot_sparse = none
set plot_klu = none
foreach solver sparse klu
  source sens-klu-resistors.cir
  option $solver
  set before = "$curplot"
  sens v(4) ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: resistors, sens v(4) ac, $solver: the analysis left no plot"
    quit 1
  end
  set plot_$solver = "$curplot"
  remcirc
end
set same = 0
strcmp same "$plot_klu" "none"
if $same eq 0
  echo "ERROR: resistors, sens v(4) ac: the runs with Sparse and with KLU did not both come to their end"
  quit 1
end
let const.rows = 0
let const.rows = length({$plot_klu}.frequency)
if not (abs(const.rows - 1) < 0.5)
  echo "ERROR: resistors, sens v(4) ac: $&const.rows rows with KLU, expected 1"
  quit 1
end
foreach n frequency r1 r2 r3 r4 r5 r6 v1_acmag
  let const.ref = 0
  let const.ref = vecmax(abs({$plot_sparse}.$n))
  if not (0 < const.ref)
    echo "ERROR: resistors, sens v(4) ac: Sparse has no value that is not 0 for $n"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$plot_klu}.$n) - length({$plot_sparse}.$n)
  if not (abs(const.rows) < 0.5)
    echo "ERROR: resistors, sens v(4) ac: $n has not as many rows with KLU as with Sparse"
    quit 1
  end
  let const.c = 0
  let const.c = vecmin((abs({$plot_klu}.$n - {$plot_sparse}.$n) / (abs({$plot_sparse}.$n) + 1e-30)) lt 1e-6)
  if not (0.5 < const.c)
    print {$plot_sparse}.$n {$plot_klu}.$n
    echo "ERROR: resistors, sens v(4) ac: $n with KLU is not within 1e-6 of what it is with Sparse in every row"
    quit 1
  end
end

* --- resistors, capacitors and a diode, dc
set plot_sparse = none
set plot_klu = none
foreach solver sparse klu
  source sens-klu-diode.cir
  option $solver
  set before = "$curplot"
  sens v(3) dc
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: diode, sens v(3) dc, $solver: the analysis left no plot"
    quit 1
  end
  set plot_$solver = "$curplot"
  remcirc
end
set same = 0
strcmp same "$plot_klu" "none"
if $same eq 0
  echo "ERROR: diode, sens v(3) dc: the runs with Sparse and with KLU did not both come to their end"
  quit 1
end
foreach n r1 r2 r3 r4 d1_area d1:is d1:n v1
  let const.ref = 0
  let const.ref = vecmax(abs({$plot_sparse}.$n))
  if not (0 < const.ref)
    echo "ERROR: diode, sens v(3) dc: Sparse has no value that is not 0 for $n"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$plot_klu}.$n) - length({$plot_sparse}.$n)
  if not (abs(const.rows) < 0.5)
    echo "ERROR: diode, sens v(3) dc: $n has not as many rows with KLU as with Sparse"
    quit 1
  end
  let const.c = 0
  let const.c = vecmin((abs({$plot_klu}.$n - {$plot_sparse}.$n) / (abs({$plot_sparse}.$n) + 1e-30)) lt 1e-6)
  if not (0.5 < const.c)
    print {$plot_sparse}.$n {$plot_klu}.$n
    echo "ERROR: diode, sens v(3) dc: $n with KLU is not within 1e-6 of what it is with Sparse in every row"
    quit 1
  end
end

* --- resistors, capacitors and a diode, ac at three frequencies, a voltage
set plot_sparse = none
set plot_klu = none
foreach solver sparse klu
  source sens-klu-diode.cir
  option $solver
  set before = "$curplot"
  sens v(3) ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: diode, sens v(3) ac, $solver: the analysis left no plot"
    quit 1
  end
  set plot_$solver = "$curplot"
  remcirc
end
set same = 0
strcmp same "$plot_klu" "none"
if $same eq 0
  echo "ERROR: diode, sens v(3) ac: the runs with Sparse and with KLU did not both come to their end"
  quit 1
end
let const.rows = 0
let const.rows = length({$plot_klu}.frequency)
if not (abs(const.rows - 3) < 0.5)
  echo "ERROR: diode, sens v(3) ac: $&const.rows rows with KLU, expected 3"
  quit 1
end
foreach n frequency r1 r2 r3 r4 c1 c2 d1_area v1_acmag
  let const.ref = 0
  let const.ref = vecmax(abs({$plot_sparse}.$n))
  if not (0 < const.ref)
    echo "ERROR: diode, sens v(3) ac: Sparse has no value that is not 0 for $n"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$plot_klu}.$n) - length({$plot_sparse}.$n)
  if not (abs(const.rows) < 0.5)
    echo "ERROR: diode, sens v(3) ac: $n has not as many rows with KLU as with Sparse"
    quit 1
  end
  let const.c = 0
  let const.c = vecmin((abs({$plot_klu}.$n - {$plot_sparse}.$n) / (abs({$plot_sparse}.$n) + 1e-30)) lt 1e-6)
  if not (0.5 < const.c)
    print {$plot_sparse}.$n {$plot_klu}.$n
    echo "ERROR: diode, sens v(3) ac: $n with KLU is not within 1e-6 of what it is with Sparse in every row"
    quit 1
  end
end

* --- the same, the current through the source
set plot_sparse = none
set plot_klu = none
foreach solver sparse klu
  source sens-klu-diode.cir
  option $solver
  set before = "$curplot"
  sens i(v1) ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: diode, sens i(v1) ac, $solver: the analysis left no plot"
    quit 1
  end
  set plot_$solver = "$curplot"
  remcirc
end
set same = 0
strcmp same "$plot_klu" "none"
if $same eq 0
  echo "ERROR: diode, sens i(v1) ac: the runs with Sparse and with KLU did not both come to their end"
  quit 1
end
let const.rows = 0
let const.rows = length({$plot_klu}.frequency)
if not (abs(const.rows - 3) < 0.5)
  echo "ERROR: diode, sens i(v1) ac: $&const.rows rows with KLU, expected 3"
  quit 1
end
foreach n frequency r1 r2 r3 r4 c1 c2 d1_area v1_acmag
  let const.ref = 0
  let const.ref = vecmax(abs({$plot_sparse}.$n))
  if not (0 < const.ref)
    echo "ERROR: diode, sens i(v1) ac: Sparse has no value that is not 0 for $n"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$plot_klu}.$n) - length({$plot_sparse}.$n)
  if not (abs(const.rows) < 0.5)
    echo "ERROR: diode, sens i(v1) ac: $n has not as many rows with KLU as with Sparse"
    quit 1
  end
  let const.c = 0
  let const.c = vecmin((abs({$plot_klu}.$n - {$plot_sparse}.$n) / (abs({$plot_sparse}.$n) + 1e-30)) lt 1e-6)
  if not (0.5 < const.c)
    print {$plot_sparse}.$n {$plot_klu}.$n
    echo "ERROR: diode, sens i(v1) ac: $n with KLU is not within 1e-6 of what it is with Sparse in every row"
    quit 1
  end
end

echo "INFO: a sensitivity analysis has the values of Sparse with KLU: dc, ac at one frequency and at three, a voltage and a current, with resistors, capacitors and a diode"
quit 0
