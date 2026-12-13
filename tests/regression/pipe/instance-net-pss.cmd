* The periodic steady state analysis runs whatever its node is
*
* pss is given a node, the node of the oscillation, by name, on a card or
* on a command, as tf, sens, noise and pz are given theirs
* (instance-net-analysis.cmd). It keeps the node and does not use it: the
* analysis finds the period from every unknown of the circuit. The decks
* of examples/pss name a node 1 that their circuits do not have.
*
* instance-net-pss.cir is the Van der Pol oscillator of those examples.
* The analysis is run with a node of the netlist (gib), with a name that
* is no node (1) and with a net inside an instance (la#branch, the
* current of the inductor), each as the first analysis of the circuit and
* behind an operating point, and instance-net-pss-card.cir has it on a
* card with the node 1. Each run has to make its plots and to find the
* oscillation of the circuit, between 4 and 5 MHz.
*
* The test fails on a ngspice that refuses the analysis for a node that
* is not there, as tf is refused: no plot. It fails on one in which the
* name of the command is made into a node behind the nets of the
* instances when it comes behind another analysis, which ends ngspice
* when the circuit is taken down.
*
* The frequency is read from the plot that the analysis made: that the
* plot is a new one is checked first. It is seeded with 0, so that a
* vector that is not there fails the check, and the check passes where
* the difference is below the bound, so that a value that is not a number
* fails it.

set prompt = ""
set num_threads = 1
let fail_count = 0
let f1 = 0

foreach node gib 1 la#branch
  foreach pre 0 1
    source instance-net-pss.cir
    set when = "as the first analysis"
    if $pre = 1
      set when = "behind an op"
      op
    end
    let const.f1 = 0
    set before = "$curplot"
    pss 0.5e6 100e-6 $node 50 10 50 5e-3 uic
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: pss with the node $node, $when, left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.f1 = frequency[1]
    end
    if not (abs(const.f1 - 4.5e6) < 0.5e6)
      echo "ERROR: pss with the node $node, $when, has its first harmonic at $&const.f1 Hz, expected 4 to 5 MHz"
      let const.fail_count = const.fail_count + 1
    end
    remcirc
  end
end

* ---- the analysis on a card of the deck --------------------------------
source instance-net-pss-card.cir
let const.f1 = 0
set before = "$curplot"
run
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the card .pss with the node 1 left no plot"
  let const.fail_count = const.fail_count + 1
else
  let const.f1 = frequency[1]
end
if not (abs(const.f1 - 4.5e6) < 0.5e6)
  echo "ERROR: the card .pss with the node 1 has its first harmonic at $&const.f1 Hz, expected 4 to 5 MHz"
  let const.fail_count = const.fail_count + 1
end
remcirc

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of pss with a node it does not use failed"
  quit 1
end

echo "INFO: pss runs with a node of the netlist, with a name that is no node and with a net inside an instance"
quit 0
