* $fatal and $finish in the code that sets an instance up end the analysis,
* and the line of ngspice behind them names the task
*
* fatalat_compact.osdi is fatalat.va compiled without hidden state. With
* setup=1 its module calls $fatal, with setup=2 $finish, in a statement that
* depends on that parameter alone. The compiler puts such a statement into
* setup_instance, which the loader calls when the circuit is set up, before
* anything is solved: the task is called once, and the flags that
* setup_instance hands back say which one it was.
*
* The analysis that asked for the set-up does not run. The module has
* printed its own line, the loader names the instance, and ngspice says
* why there is no analysis:
*   doAnalyses: a Verilog-A module ended the analysis with $fatal detected in routine "OSDI setup_instance"
* and the same with $finish for that task. fatal-setup.once holds these
* lines, each a whole line that is printed once; fatal-setup.absent holds
* that ngspice does not call the task of a module an error of its own that
* cannot occur.
*
* fatal-setup.cir: $fatal. The operating point analysis leaves no plot.
*   With the parameter set to 0 by altermod the same circuit is set up and
*   solved: 1 V over the conductance of 1 mS.
* fatal-setup-finish.cir: $finish, likewise.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi fatalat_compact.osdi

* defined before the first analysis, with values that fail: they keep them
* if an analysis leaves no vectors
let ran = 0
let c = 1

* ---- fatal-setup.cir ------------------------------------------------------
source fatal-setup.cir
op
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: fatal-setup: the operating point analysis left a plot; the fatal task in the set-up of the instance did not end it"
  quit 1
end

altermod mf setup = 0
op
let ran = length(v(a))
if ran < 1
  echo "ERROR: fatal-setup: with setup=0 the operating point analysis did not run"
  quit 1
end
let c = abs(v(a) - 1) + abs(vin#branch + 1e-3)
if c > 1e-9
  echo "ERROR: fatal-setup: with setup=0 the operating point is not 1 V and -1 mA (off by $&c)"
  quit 1
end

* ---- fatal-setup-finish.cir -----------------------------------------------
source fatal-setup-finish.cir
setplot const
let ran = 0
let c = 1
op
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: fatal-setup-finish: the operating point analysis left a plot; the finish task in the set-up of the instance did not end it"
  quit 1
end

altermod mq setup = 0
op
let ran = length(v(a))
if ran < 1
  echo "ERROR: fatal-setup-finish: with setup=0 the operating point analysis did not run"
  quit 1
end
let c = abs(v(a) - 1) + abs(vin#branch + 1e-3)
if c > 1e-9
  echo "ERROR: fatal-setup-finish: with setup=0 the operating point is not 1 V and -1 mA (off by $&c)"
  quit 1
end

echo "INFO: the fatal and the finish task in the set-up of an instance ended the analysis, and the circuit ran without them"
quit 0
