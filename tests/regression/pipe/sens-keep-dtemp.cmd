* Behind a sensitivity analysis a resistor has the dtemp of the deck
*
* The sensitivity analysis sets one parameter of one device after the
* other to a value a millionth away, loads the device, and takes the
* change back (sens_sens() in src/spicelib/analysis/cktsens.c). While a
* parameter is set it is given, and DEVtemperature, which runs on the
* device in between, fills in what the deck leaves out by what is given:
* REStemp() sets the dtemp of a resistor to 0 while the resistor has a
* temperature of its own. That is a write into another parameter than
* the one that was set. With the temperature taken back nothing wrote
* the dtemp of the deck again: the resistor was as warm as the circuit
* from then on. The analysis now asks the parameters of the device
* before it sets one, and sets again what one of the others answered
* where it answers something else.
*
* sens-keep-dtemp.cir, 1 V over a resistor with tc1=0.01 and dtemp=50
* and a plain one, with Sparse and then with KLU, on one circuit that is
* read once for each solver:
*
*   op                          v(out) of the circuit as it was read
*   sens v(out)
*   op                          the same
*   sens v(out) ac lin 1 1k 1k
*   op                          the same
*
* and on the circuit read anew:
*
*   alter r1 dtemp = 0
*   op                          another v(out), by more than a thousandth
*
* No number is written down. That the dtemp moves v(out) at all is
* asserted on the circuit that is read anew.
*
* It fails on a ngspice that leaves the dtemp at 0: v(out) behind the
* analysis is then the v(out) of the circuit without the dtemp.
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
  source sens-keep-dtemp.cir
  option $solver

* --- the circuit as it was read
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point of the circuit as it was read left no plot"
    quit 1
  end
  set plot_asread = "$curplot"

* --- behind a dc sensitivity analysis
  set before = "$curplot"
  sens v(out)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: sens v(out) left no plot"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point behind sens v(out) left no plot"
    quit 1
  end
  set plot_dc = "$curplot"

* --- behind an ac sensitivity analysis
  set before = "$curplot"
  sens v(out) ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: sens v(out) ac left no plot"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point behind sens v(out) ac left no plot"
    quit 1
  end
  set plot_ac = "$curplot"
  remcirc

* --- the circuit read anew, without the dtemp
  source sens-keep-dtemp.cir
  option $solver
  alter r1 dtemp = 0
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point of the circuit without the dtemp left no plot"
    quit 1
  end
  set plot_plain = "$curplot"
  remcirc

* --- the dtemp moves v(out)
  let const.d = 0
  let const.d = abs({$plot_plain}.v(out)[0] - {$plot_asread}.v(out)[0]) / (abs({$plot_asread}.v(out)[0]) + 1e-30)
  if not (1e-3 < const.d)
    print {$plot_asread}.v(out) {$plot_plain}.v(out)
    echo "ERROR: $solver: alter r1 dtemp = 0 on a circuit read anew moves v(out) of an operating point by $&const.d of its value, expected more than 1e-3"
    quit 1
  end

* --- and behind either sensitivity analysis v(out) is what it was
  let const.d = 1
  let const.d = abs({$plot_dc}.v(out)[0] - {$plot_asread}.v(out)[0]) / (abs({$plot_asread}.v(out)[0]) + 1e-30)
  if not (const.d < 1e-6)
    print {$plot_asread}.v(out) {$plot_dc}.v(out) {$plot_plain}.v(out)
    echo "ERROR: $solver: behind sens v(out), v(out) of an operating point is $&const.d of its value away from what it was before the analysis, expected less than 1e-6"
    quit 1
  end
  let const.d = 1
  let const.d = abs({$plot_ac}.v(out)[0] - {$plot_asread}.v(out)[0]) / (abs({$plot_asread}.v(out)[0]) + 1e-30)
  if not (const.d < 1e-6)
    print {$plot_asread}.v(out) {$plot_ac}.v(out) {$plot_plain}.v(out)
    echo "ERROR: $solver: behind sens v(out) ac, v(out) of an operating point is $&const.d of its value away from what it was before the analysis, expected less than 1e-6"
    quit 1
  end
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end

echo "INFO: behind a sensitivity analysis, dc and ac, a resistor has the dtemp of the deck, with Sparse and with KLU"
quit 0
