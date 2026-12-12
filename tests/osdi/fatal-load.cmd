* $fatal in an evaluation ends the operating point analysis that has no
* other method left, and the line of ngspice behind it names the task
*
* fatalat_compact.osdi: see fatal-setup.cmd. With load=1 its module calls
* $fatal where V(a,b) is above vth, in a statement that depends on the
* solution and so runs in every evaluation. The loader returns an error
* from the load of that iteration.
*
* An iteration that returns an error is one that has not converged. The
* search for an operating point then goes on with its other methods, gmin
* stepping, source stepping and a transient, and the error of the analysis
* is the one of the last method. 'optran 1 0 0 0 0 0' takes those methods
* away: the search is its first iteration, and the analysis ends with the
* error of that load:
*   doAnalyses: a Verilog-A module ended the analysis with $fatal
* fatal-load.once holds that line, the line of the module and the line of
* the front end, each a whole line that is printed once; fatal-load.absent
* holds that ngspice does not call the task of a module an error of its own
* that cannot occur.
*
* fatal-load.cir: the source holds V(a) at 1 V, above the 0.5 V of vth. The
*   operating point analysis has no values. With the source at 0.25 V the
*   same circuit is solved: 0.25 V over the conductance of 1 mS.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi fatalat_compact.osdi

* defined before the first analysis. c fails if no analysis writes it. ran
* is 0: the first check below has to find it still 0, the second not
let ran = 0
let c = 1

* ---- fatal-load.cir -------------------------------------------------------
source fatal-load.cir
optran 1 0 0 0 0 0
op
* The analysis has begun its plot and has no point in it. Nothing can be
* read from a vector without values: the 'let' below is refused, with a
* warning and an error on the standard error, and ran stays 0.
let ran = length(v(a))
if ran <> 0
  echo "ERROR: fatal-load: the operating point analysis has $&ran values; the fatal task in its evaluation did not end it"
  quit 1
end

setplot const
alter vin dc = 0.25
op
let ran = length(v(a))
if ran < 1
  echo "ERROR: fatal-load: with the source at 0.25 V the operating point analysis did not run"
  quit 1
end
let c = abs(v(a) - 0.25) + abs(vin#branch + 0.25e-3)
if c > 1e-9
  echo "ERROR: fatal-load: with the source at 0.25 V the operating point is not 0.25 V and -0.25 mA (off by $&c)"
  quit 1
end

echo "INFO: the fatal task in an evaluation ended the operating point analysis, and the circuit ran below its threshold"
quit 0
