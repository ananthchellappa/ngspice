* a message that a module issues where it is set up is printed once for an
* operating point analysis
*
* The compiler puts a display task whose arguments do not depend on the
* solution into the code that sets the instance up, and what the value of
* a model parameter calls into the code that sets the model up. ngspice
* calls that code twice where an analysis begins: where the circuit is set
* up (OSDIsetup()) and in the temperature update behind it (OSDItemp()),
* whose result is what the analysis works with. A loader that prints what
* the module says in both calls prints every such message twice: every
* warning of a parameter check of a compact model is doubled. The loader
* keeps back what the first call says and prints it only where the set-up
* ends with an error; the second call prints.
*
* setupmsg_compact.osdi is setupmsg.va; its head lists the messages.
* setup-once.cir has three instances of two models. One 'op'.
*
* setup-once-op.once holds every message of the set-up of the two models
* and of the three instances, each a whole line that has to be there once:
* the display tasks, $debug, $info, $warning and $error, the text that
* cannot be formatted, and the line of the analog initial block. It holds
* the line of the evaluation as well, which is printed once for the one
* point. setup-once-op.expect holds the last line of the text that cannot
* be formatted, which the three instances print alike. A loader that frees
* that text, which is the format string of the module and no block of
* memory, does not live through the set-up.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi setupmsg_compact.osdi
source setup-once.cir

* defined before the analysis, each with a value that fails
let ran = 0
let c = 1

op
let ran = length(v(a))
if ran < 1
  echo "ERROR: the operating point analysis did not run"
  quit 1
end
let c = abs(v(a) - 5 / 6)
if not (c < 1e-9)
  echo "ERROR: the operating point is not 5/6 V at a (off by $&c)"
  quit 1
end

echo "INFO: the operating point analysis ran; setup-once-op.once holds the lines of the set-up"
quit 0
