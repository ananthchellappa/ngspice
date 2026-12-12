* a quoted text on the model card of a Verilog-A module arrives as written
*
* A string parameter of a module gets the text between the double quotes
* with its capitals and its blanks, in every case mode (a run of blanks
* or a tab arrives as one blank, see issue 0090). The default mode
* lower cases a deck while it reads it, and a model card is cut into words
* at its blanks; neither is to reach a text that stands in quotes behind a
* parameter of an OSDI model.
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). Its output lab is 1 V where label is "MixedCase PMOS", the text
* that strparam-quoted.cir gives to the model of Nq, and 0 V for a text
* that the module does not know, as "mixedcase" and "MixedCase" are.
*
* The second instance holds what was not changed. A value without quotes
* is an expression: a number, or the name of a .param, and here the .param
* wd holds the text "Word". What the model gets is the value of the
* .param, which the default mode has lower cased with the card that
* defines it. lab is 3 V for "word" and 2 V for "Word". (A word without
* quotes that is not the name of a .param is an undefined parameter, and
* the deck is not loaded; that has not changed either and is not run
* here, because ngspice then asks whether to go on.)
*
* The deck is read four times: in the default mode, there once more by
* 'reset', which parses the copy that ngspice keeps of a deck, with
* casemode=preserve and with casemode=distinguish. The mode is taken when
* a deck is read, so 'set casemode' before 'source' is what -D casemode=
* on the command line is, and curcasemode says which mode the deck was
* read in.
*
* The module prints its strings in a timer() event at 1 us. The first and
* the last transient go beyond that, and strparam-quoted.once holds the
* lines: in the default mode the instances are nq and nu, with
* casemode=distinguish they are Nq and Nu, so each line is there once.
* The other two transients end before the event.
*
* Each run is named by its plot, tran1 to tran4: were a later analysis not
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
* if an analysis leaves no vectors
let ran = 0
let c = 1

* --- the default mode ------------------------------------------------------
source strparam-quoted.cir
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
let c = vecmax(abs(tran1.v(labq) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of nq is not the text between the quotes, v(labq) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(labu) - 3))
if c > 1e-9
  echo "ERROR: default mode: the label of nu is not the lower cased text of the .param, v(labu) differs from 3 V by $&c"
  quit 1
end

* --- the copy of the deck that 'reset' parses -------------------------------
let ran = 0
let c = 1
reset
tran 0.1u 0.5u
let ran = length(tran2.time)
if ran < 2
  echo "ERROR: after reset: the transient did not run"
  quit 1
end
let c = vecmax(abs(tran2.v(labq) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of nq is not the text between the quotes, v(labq) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(labu) - 3))
if c > 1e-9
  echo "ERROR: after reset: the label of nu is not the lower cased text of the .param, v(labu) differs from 3 V by $&c"
  quit 1
end

* --- casemode=preserve ------------------------------------------------------
let ran = 0
let c = 1
set casemode=preserve
source strparam-quoted.cir
set d = 99
strcmp d "$curcasemode" "preserve"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=preserve"
  quit 1
end
tran 0.1u 0.5u
let ran = length(tran3.time)
if ran < 2
  echo "ERROR: preserve: the transient did not run"
  quit 1
end
let c = vecmax(abs(tran3.v(labq) - 1))
if c > 1e-9
  echo "ERROR: preserve: the label of Nq is not the text between the quotes, v(labq) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(labu) - 2))
if c > 1e-9
  echo "ERROR: preserve: the label of Nu is not the text of the .param, v(labu) differs from 2 V by $&c"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
let c = 1
set casemode=distinguish
source strparam-quoted.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 0.5u 2u
let ran = length(tran4.time)
if ran < 2
  echo "ERROR: distinguish: the transient did not run"
  quit 1
end
let c = vecmax(abs(tran4.v(labq) - 1))
if c > 1e-9
  echo "ERROR: distinguish: the label of Nq is not the text between the quotes, v(labq) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran4.v(labu) - 2))
if c > 1e-9
  echo "ERROR: distinguish: the label of Nu is not the text of the .param, v(labu) differs from 2 V by $&c"
  quit 1
end

echo "INFO: a quoted text arrived as written in three case modes and after reset; a text from a .param as before"
quit 0
