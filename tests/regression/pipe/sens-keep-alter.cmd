* Behind an ac sensitivity analysis, alter of a resistor moves an ac analysis
*
* A resistor has a resistance and may have a second one for the ac
* analyses, its parameter ac. Without it the ac analyses take the
* resistance. The ac sensitivity analysis perturbs every parameter of
* every device, also the ac of a resistor that has none, and RESparam()
* notes a parameter that is set as given. With the old value set again
* the resistor kept an ac resistance of its own from then on, the value
* its resistance had at that time: alter of the resistance moved the
* operating point and no ac analysis. sens_sens() in
* src/spicelib/analysis/cktsens.c now takes the change of a parameter
* back by putting back what the device held.
*
* sens-klu-resistors.cir, with Sparse and then with KLU:
*
*   ac lin 1 1k 1k            v(4) of the circuit as it was read
*   sens v(4) ac lin 1 1k 1k
*   alter r4 = 8k
*   ac lin 1 1k 1k            v(4) behind the analysis
*
* and on the circuit read anew, without a sensitivity analysis:
*
*   alter r4 = 8k
*   ac lin 1 1k 1k            what v(4) is to be
*
* No number is written down. That alter moves v(4) at all is asserted on
* the circuit that is read anew, by more than a thousandth.
*
* It fails on a ngspice that leaves the ac resistance given: v(4) behind
* the analysis and the alter is then the v(4) of the circuit as it was
* read.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first, and the plots are kept by name. Each number
* that a check reads is seeded with a value that fails, and each check
* passes on a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let d = 0
let rounds = 0

foreach solver sparse klu
  source sens-klu-resistors.cir
  option $solver

* --- the circuit as it was read
  set before = "$curplot"
  ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis of the circuit as it was read left no plot"
    quit 1
  end
  set plot_asread = "$curplot"

* --- behind the sensitivity analysis and the alter
  set before = "$curplot"
  sens v(4) ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: sens v(4) ac left no plot"
    quit 1
  end
  alter r4 = 8k
  set before = "$curplot"
  ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis behind sens v(4) ac and alter left no plot"
    quit 1
  end
  set plot_behind = "$curplot"
  remcirc

* --- the same alter on the circuit read anew
  source sens-klu-resistors.cir
  option $solver
  alter r4 = 8k
  set before = "$curplot"
  ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis of the altered circuit read anew left no plot"
    quit 1
  end
  set plot_anew = "$curplot"
  remcirc

* --- alter moves v(4) on the circuit read anew
  let const.d = 0
  let const.d = abs({$plot_anew}.v(4)[0] - {$plot_asread}.v(4)[0]) / (abs({$plot_asread}.v(4)[0]) + 1e-30)
  if not (1e-3 < const.d)
    print {$plot_asread}.v(4) {$plot_anew}.v(4)
    echo "ERROR: $solver: alter r4 = 8k on a circuit read anew moves v(4) of an ac analysis by $&const.d of its value, expected more than 1e-3"
    quit 1
  end

* --- and behind the sensitivity analysis it is the same value
  let const.d = 1
  let const.d = abs({$plot_behind}.v(4)[0] - {$plot_anew}.v(4)[0]) / (abs({$plot_anew}.v(4)[0]) + 1e-30)
  if not (const.d < 1e-6)
    print {$plot_asread}.v(4) {$plot_behind}.v(4) {$plot_anew}.v(4)
    echo "ERROR: $solver: behind sens v(4) ac, alter r4 = 8k leaves v(4) of an ac analysis $&const.d of its value away from what it is on a circuit read anew, expected less than 1e-6"
    quit 1
  end
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end

echo "INFO: behind an ac sensitivity analysis, alter of a resistor moves an ac analysis as it does on a circuit read anew, with Sparse and with KLU"
quit 0
