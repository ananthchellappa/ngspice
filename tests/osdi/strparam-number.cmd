* a number or an expression in quotes on the card of a Verilog-A module
*
* The cards of a module keep their double quotes, so that a string
* parameter gets the text between them whole (strparam-quoted.cmd). What
* a deck puts in quotes need not be a text. A number, an expression in
* braces and an expression with temper may stand there too, and on the
* card of any other device the quotes around them are dropped before the
* card is parsed. This test holds that they mean on the card of a module
* what they meant before its quotes were kept:
*
*   tdue="1.5U"             the number, 1.5e-06
*   tdue="{tt}"             the value of the .param tt, 3e-06
*   tdue="{temper*1n+1u}"   worked out with the temperature of the circuit,
*                           27 C: 1.027e-06
*   label="{wd}"            the text of the .param wd, as label=wd is: the
*                           default mode has lower cased it with the card
*                           that defines it. lab is 3 V for "word" and 2 V
*                           for "Word"
*   tag="{wd}"              the same on an instance line
*
* It passes on a ngspice that drops the quotes of every card as well; the
* ways it fails are those of one that keeps the quotes and reads on as if
* they were not there: a number with a quote behind it is no number and
* leaves a word that is no parameter, an expression with temper has no
* parse tree and ends ngspice, and the text of a .param arrives with the
* blanks that numparam puts around a value, which is none of the texts
* the module knows.
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). The module prints its strings in a timer() event at tdue, 1 us for
* n4, and strparam-number.once holds the line of its tag for each mode.
*
* The deck is read in the default mode and with casemode=distinguish. Each
* run is named by its plot, tran1 and tran2: were a later analysis not
* run, the vectors of the current plot would be those of the run before.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far a slow transient is has no end, and what the
* module prints next would not be at the start of a line
set norefvalue
osdi strparam_hs.osdi

* defined before the first analysis, with values that fail: they keep them
* if an analysis leaves no vectors or a parameter cannot be read
let ran = 0
let c = 1

* --- the default mode ------------------------------------------------------
source strparam-number.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the deck was not read in the default case mode"
  quit 1
end
tran 0.5u 2u
let ran = length(tran1.time)
if ran < 2
  echo "ERROR: default mode: the transient did not run"
  quit 1
end
let c = 1
let c = abs(@m1[tdue] - 1.5e-6)
if c > 1e-12
  echo "ERROR: default mode: tdue of m1 is not the number between the quotes, it differs from 1.5e-06 by $&c"
  quit 1
end
let c = 1
let c = abs(@m2[tdue] - 3e-6)
if c > 1e-12
  echo "ERROR: default mode: tdue of m2 is not the value of the .param, it differs from 3e-06 by $&c"
  quit 1
end
let c = 1
let c = abs(@m3[tdue] - 1.027e-6)
if c > 1e-12
  echo "ERROR: default mode: tdue of m3 is not the expression at 27 C, it differs from 1.027e-06 by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(lab4) - 3))
if c > 1e-9
  echo "ERROR: default mode: the label of n4 is not the lower cased text of the .param, v(lab4) differs from 3 V by $&c"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
let c = 1
set casemode=distinguish
source strparam-number.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 0.5u 2u
let ran = length(tran2.time)
if ran < 2
  echo "ERROR: distinguish: the transient did not run"
  quit 1
end
let c = 1
let c = abs(@m1[tdue] - 1.5e-6)
if c > 1e-12
  echo "ERROR: distinguish: tdue of m1 is not the number between the quotes, it differs from 1.5e-06 by $&c"
  quit 1
end
let c = 1
let c = abs(@m2[tdue] - 3e-6)
if c > 1e-12
  echo "ERROR: distinguish: tdue of m2 is not the value of the .param, it differs from 3e-06 by $&c"
  quit 1
end
let c = 1
let c = abs(@m3[tdue] - 1.027e-6)
if c > 1e-12
  echo "ERROR: distinguish: tdue of m3 is not the expression at 27 C, it differs from 1.027e-06 by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(lab4) - 2))
if c > 1e-9
  echo "ERROR: distinguish: the label of n4 is not the text of the .param, v(lab4) differs from 2 V by $&c"
  quit 1
end

echo "INFO: a number, an expression and the text of a .param in quotes were read as on any other card, in two case modes"
quit 0
