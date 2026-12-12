* a quoted text for an instance parameter of a Verilog-A module arrives as
* written
*
* tag of strparam.va is an instance parameter. An instance line gives it,
* or the model card, for all the instances of the model, and an instance
* line goes before the model card. Wherever it stands, the text between
* the double quotes arrives with its capitals and its blanks, in every
* case mode (strparam-quoted.cmd holds the same for a parameter of the
* model).
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). Its output tg is 1 V where tag is "Tag of Inst", 2 V where it is
* "Tag of Model", and 0 V for a text that the module does not know, as
* "tag" and "Tag" are. In strparam-instance.cir
*   Ni  has "Tag of Inst" on its line
*   Nd  has none, and its model has "Tag of Model"
*   Ne  is of that model and has "Tag of Inst" on its line
*
* The deck is read three times: in the default mode, there once more by
* 'reset', which parses the copy that ngspice keeps of a deck, and with
* casemode=distinguish (see strparam-quoted.cmd for how the mode is set
* here). The module prints tag in a timer() event at 1 us. The first and
* the last transient go beyond that, and strparam-instance.once holds the
* lines: in the default mode the instances are ni, nd and ne, with
* casemode=distinguish they are Ni, Nd and Ne, so each line is there once.
* The transient after 'reset' ends before the event.
*
* Each run is named by its plot, tran1 to tran3: were a later analysis not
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
source strparam-instance.cir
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
let c = vecmax(abs(tran1.v(tgi) - 1))
if c > 1e-9
  echo "ERROR: default mode: the tag of ni is not the text of its line, v(tgi) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(tgd) - 2))
if c > 1e-9
  echo "ERROR: default mode: the tag of nd is not the text of its model, v(tgd) differs from 2 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(tge) - 1))
if c > 1e-9
  echo "ERROR: default mode: the tag of ne is not the text of its line, v(tge) differs from 1 V by $&c"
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
let c = vecmax(abs(tran2.v(tgi) - 1))
if c > 1e-9
  echo "ERROR: after reset: the tag of ni is not the text of its line, v(tgi) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(tgd) - 2))
if c > 1e-9
  echo "ERROR: after reset: the tag of nd is not the text of its model, v(tgd) differs from 2 V by $&c"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
let c = 1
set casemode=distinguish
source strparam-instance.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 0.5u 2u
let ran = length(tran3.time)
if ran < 2
  echo "ERROR: distinguish: the transient did not run"
  quit 1
end
let c = vecmax(abs(tran3.v(tgi) - 1))
if c > 1e-9
  echo "ERROR: distinguish: the tag of Ni is not the text of its line, v(tgi) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(tgd) - 2))
if c > 1e-9
  echo "ERROR: distinguish: the tag of Nd is not the text of its model, v(tgd) differs from 2 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(tge) - 1))
if c > 1e-9
  echo "ERROR: distinguish: the tag of Ne is not the text of its line, v(tge) differs from 1 V by $&c"
  quit 1
end

echo "INFO: a quoted tag arrived as written from the instance line and from the model card, in two case modes and after reset"
quit 0
