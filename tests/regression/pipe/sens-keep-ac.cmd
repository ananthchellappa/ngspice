* Behind an ac sensitivity analysis a source without an ac value has none
*
* The sensitivity analysis sets one parameter of one device after the
* other to a value a millionth away, loads the device, and takes the
* change back (sens_sens() in src/spicelib/analysis/cktsens.c). While a
* parameter is set it is given, and DEVtemperature, which runs on the
* device in between, fills in what the deck leaves out by what is given:
* VSRCtemp() and ISRCtemp() take the amplitude 1 for a source that has
* an ac phase and no amplitude. That is a write into another parameter
* than the one that was set, and with the phase taken back nothing
* writes the old amplitude again: a supply was an ac source of 1 V from
* the phase of its first frequency on, in the rows behind the first and
* in every ac analysis behind the sensitivity analysis. The two
* routines leave the amplitude alone in a pass of the sensitivity
* analysis (CKTsensTemp of the circuit, see sens-phase.cmd). For what
* another device fills in, the analysis asks the parameters of a device
* before it sets the first of them, and sets again what one of the
* others answered where it answers something else behind the
* perturbation (sens-keep-dtemp.cmd).
*
* sens-keep-supply.cir, a source with an ac value, and a supply and a
* current source without one, with Sparse and then with KLU, on one
* circuit that is read once for each solver:
*
*   ac dec 1 1k 100k              kept
*   sens v(out) ac dec 1 1k 100k  kept
*   ac dec 1 1k 100k              v(in), v(out) and v(dd) of the first
*   sens v(out) ac dec 1 1k 100k  r1, r2, c1 and v1_acmag of the first
*
* It fails on a ngspice that leaves the amplitude: v(dd) of the second
* ac analysis is then 1 V and not 0 V, and v(out) that of three sources.
* And on one that leaves the ac resistance of a resistor given (see
* sens-keep-alter.cmd): the second sensitivity analysis then has 0 for
* r1.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first, and the plots are kept by name. For a vector,
* the analysis behind must have as many rows, and in every row it must be
* within 1e-6 of the first. The rows are judged one by one, 1 for a row
* that is near, and the smallest of these must be 1: the largest
* difference of a vector would pass over a row that is no number. The
* largest value of v(out), and of each sensitivity, must not be 0 in the
* first analysis; v(dd) is 0 there, and must stay so. Each number that a
* check reads is seeded with a value that fails, and each check passes on
* a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 0
let ref = 0
let rows = 0
let rounds = 0

foreach solver sparse klu
  source sens-keep-supply.cir
  option $solver

* --- the ac analysis and the sensitivity analysis of the circuit as it was read
  set before = "$curplot"
  ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the first ac analysis left no plot"
    quit 1
  end
  set plot_ac1 = "$curplot"
  set before = "$curplot"
  sens v(out) ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the first sens v(out) ac left no plot"
    quit 1
  end
  set plot_sens1 = "$curplot"

* --- and both once more, behind it
  set before = "$curplot"
  ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis behind sens v(out) ac left no plot"
    quit 1
  end
  set plot_ac2 = "$curplot"
  set before = "$curplot"
  sens v(out) ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the second sens v(out) ac left no plot"
    quit 1
  end
  set plot_sens2 = "$curplot"
  remcirc

* --- the ac analysis behind the sensitivity analysis is the one before it
  let const.ref = 0
  let const.ref = vecmax(abs({$plot_ac1}.v(out)))
  if not (0 < const.ref)
    echo "ERROR: $solver: the first ac analysis has no value that is not 0 for v(out)"
    quit 1
  end
  foreach n v(in) v(out) v(dd)
    let const.rows = -1
    let const.rows = length({$plot_ac2}.{$n}) - length({$plot_ac1}.{$n})
    if not (abs(const.rows) < 0.5)
      echo "ERROR: $solver: behind sens v(out) ac the ac analysis has not as many rows of $n as before it"
      quit 1
    end
    let const.c = 0
    let const.c = vecmin((abs({$plot_ac2}.{$n} - {$plot_ac1}.{$n}) / (abs({$plot_ac1}.{$n}) + 1e-30)) lt 1e-6)
    if not (0.5 < const.c)
      print {$plot_ac1}.{$n} {$plot_ac2}.{$n}
      echo "ERROR: $solver: behind sens v(out) ac, $n of an ac analysis is not within 1e-6 of what it was before the analysis in every row"
      quit 1
    end
  end

* --- and the second sensitivity analysis has the values of the first
  foreach n r1 r2 c1 v1_acmag
    let const.ref = 0
    let const.ref = vecmax(abs({$plot_sens1}.{$n}))
    if not (0 < const.ref)
      echo "ERROR: $solver: the first sens v(out) ac has no value that is not 0 for $n"
      quit 1
    end
    let const.rows = -1
    let const.rows = length({$plot_sens2}.{$n}) - length({$plot_sens1}.{$n})
    if not (abs(const.rows) < 0.5)
      echo "ERROR: $solver: the second sens v(out) ac has not as many rows of $n as the first"
      quit 1
    end
    let const.c = 0
    let const.c = vecmin((abs({$plot_sens2}.{$n} - {$plot_sens1}.{$n}) / (abs({$plot_sens1}.{$n}) + 1e-30)) lt 1e-6)
    if not (0.5 < const.c)
      print {$plot_sens1}.{$n} {$plot_sens2}.{$n}
      echo "ERROR: $solver: $n of a second sens v(out) ac is not within 1e-6 of what the first has in every row"
      quit 1
    end
  end
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end

echo "INFO: behind an ac sensitivity analysis, an ac analysis and a second sensitivity analysis of a circuit with a supply have the values they had before it, with Sparse and with KLU"
quit 0
