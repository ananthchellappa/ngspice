* Behind a sensitivity analysis a transient has the values it had before it
*
* The sensitivity analysis sets one parameter of one device after the
* other to a value a millionth away, loads the device, and takes the
* change back (sens_sens() in src/spicelib/analysis/cktsens.c). Setting a
* parameter does more to a device than change a number: the routine of
* the device also notes that the parameter was given, and VSRCparam()
* makes a voltage source a port source when its power (pwr) or its
* frequency (freq) is set. Setting the old value again leaves that, so
* the change is taken back by putting back what the device held.
*
* sens-klu-diode.cir, a source of 5 V with resistors, two capacitors and
* a diode, with Sparse and then with KLU, on one circuit that is read
* once for each solver:
*
*   tran 1u 2u                  kept
*   sens v(3) dc
*   tran 1u 2u                  the time, v(1) and v(3) of the first
*   sens v(3) ac dec 1 1k 100k
*   tran 1u 2u                  the same
*
* It fails on a ngspice that sets the old value and leaves the source a
* port source: a port source without a power is 0 V in a transient, so
* the transient behind the analysis has 0 V at the source in every row.
* An operating point does not show it: there the dc value is taken.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first, and the plots are kept by name. For a vector,
* the largest value of the first transient must not be 0, the transient
* behind the analysis must have as many rows, and in every row it must be
* within 1e-6 of the first. The rows are judged one by one, 1 for a row
* that is near, and the smallest of these must be 1: the largest
* difference of a vector would pass over a row that is no number. Each
* number that a check reads is seeded with a value that fails, and each
* check passes on a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 0
let ref = 0
let rows = 0
let rounds = 0

foreach solver sparse klu
  source sens-klu-diode.cir
  option $solver

* --- the transient of the circuit as it was read
  set before = "$curplot"
  tran 1u 2u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the first transient left no plot"
    quit 1
  end
  set plot_first = "$curplot"

* --- behind a dc sensitivity analysis
  set before = "$curplot"
  sens v(3) dc
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: sens v(3) dc left no plot"
    quit 1
  end
  set before = "$curplot"
  tran 1u 2u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the transient behind sens v(3) dc left no plot"
    quit 1
  end
  set plot_dc = "$curplot"
  foreach n time v(1) v(3)
    let const.ref = 0
    let const.ref = vecmax(abs({$plot_first}.$n))
    if not (0 < const.ref)
      echo "ERROR: $solver: the first transient has no value that is not 0 for $n"
      quit 1
    end
    let const.rows = -1
    let const.rows = length({$plot_dc}.$n) - length({$plot_first}.$n)
    if not (abs(const.rows) < 0.5)
      echo "ERROR: $solver: behind sens v(3) dc the transient has not as many rows of $n as before it"
      quit 1
    end
    let const.c = 0
    let const.c = vecmin((abs({$plot_dc}.$n - {$plot_first}.$n) / (abs({$plot_first}.$n) + 1e-30)) lt 1e-6)
    if not (0.5 < const.c)
      print {$plot_first}.$n {$plot_dc}.$n
      echo "ERROR: $solver: behind sens v(3) dc, $n of a transient is not within 1e-6 of what it was before the analysis in every row"
      quit 1
    end
  end

* --- behind an ac sensitivity analysis
  set before = "$curplot"
  sens v(3) ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: sens v(3) ac left no plot"
    quit 1
  end
  set before = "$curplot"
  tran 1u 2u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the transient behind sens v(3) ac left no plot"
    quit 1
  end
  set plot_ac = "$curplot"
  foreach n time v(1) v(3)
    let const.rows = -1
    let const.rows = length({$plot_ac}.$n) - length({$plot_first}.$n)
    if not (abs(const.rows) < 0.5)
      echo "ERROR: $solver: behind sens v(3) ac the transient has not as many rows of $n as before it"
      quit 1
    end
    let const.c = 0
    let const.c = vecmin((abs({$plot_ac}.$n - {$plot_first}.$n) / (abs({$plot_first}.$n) + 1e-30)) lt 1e-6)
    if not (0.5 < const.c)
      print {$plot_first}.$n {$plot_ac}.$n
      echo "ERROR: $solver: behind sens v(3) ac, $n of a transient is not within 1e-6 of what it was before the analysis in every row"
      quit 1
    end
  end
  remcirc
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end

echo "INFO: behind a sensitivity analysis, dc and ac, a transient has the values it had before it, with Sparse and with KLU"
quit 0
