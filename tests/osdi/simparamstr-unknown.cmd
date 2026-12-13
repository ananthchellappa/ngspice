* a module that asks $simparam$str for a string that ngspice does not
* have ends its analysis, and the next circuit is solved
*
* simstr_compact.osdi is simstr.va compiled without '-s'. Its module
* simnone asks for the string "no_such_string" in every evaluation.
* $simparam$str takes no value for a string that the simulator does not
* have, as $simparam does: the compiler refuses a second argument. So the
* module itself ends the evaluation, as with $fatal, and says
*   unknown $simparam_strno_such_string
* which is the text of the compiler, without a blank in front of the name
* and without an end of line of its own. simparamstr-unknown.expect holds
* it, and two lines of ngspice behind it: the one that names the task and
* the one of the front end.
*
* simparamstr-unknown.cir: the operating point analysis has no values.
* 'optran 1 0 0 0 0 0' is why it ends with the error of its first load:
* see fatal-load.cmd.
*
* ngspice goes on: simparamstr-analyses.cir, whose module asks for the
* strings that ngspice has, is solved behind it, and the test ends with
* the exit status 0, which the driver asks for. On a ngspice that hands a
* module no strings that second analysis is ended as the first one is.
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi simstr_compact.osdi

* defined before the first analysis. ran is 0: the first check below has
* to find it still 0. c fails if no analysis writes it.
let ran = 0
let c = 1

* --- a string that ngspice does not have
source simparamstr-unknown.cir
optran 1 0 0 0 0 0
set before = "$curplot"
op
* The analysis has begun its plot, which a circuit that was not read
* would not have, and has no point in it. Nothing can be read from a
* vector without values: the 'let' below is refused, with a warning and an
* error on the standard error, and ran stays 0.
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point analysis of the module that asks for a string which ngspice does not have did not begin: it left no plot"
  quit 1
end
let ran = length(v(a))
if not (ran < 0.5)
  echo "ERROR: the operating point analysis has $&ran values; the module that asked for a string which ngspice does not have did not end it"
  quit 1
end

* --- the strings that ngspice has, in the same session
setplot const
source simparamstr-analyses.cir
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point analysis of the next circuit left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(typ) - 1) + abs(v(nam) - 1)
if not (const.c < 1e-9)
  print v(typ) v(nam)
  echo "ERROR: the next circuit: expected v(typ) = 1 and v(nam) = 1, for op and Operating Point (off by $&const.c)"
  quit 1
end

echo "INFO: a string that ngspice does not have ended the analysis of the module that asked, and the next circuit was solved"
quit 0
