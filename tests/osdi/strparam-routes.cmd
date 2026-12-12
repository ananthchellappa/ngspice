* a quoted text for a string parameter of a Verilog-A module arrives as
* written from a library section and from a line that is continued with
* two backslashes
*
* strparam-quoted.cmd and strparam-instance.cmd hold the rule for a card
* that is one line of the deck file: the text between the double quotes
* arrives with its capitals and its blanks, in every case mode. Here the
* card comes another way. The default mode lower cases a card while it
* reads it, and the capitals are given back from what the card was before
* that. A card that is copied out of a library section, and one that is
* put together from a line ending in two backslashes and the line behind
* it, has to take that along, or its text stays in lower case and nothing
* says so.
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). Its output lab is 1 V where label is "MixedCase PMOS", its output tg
* is 1 V where tag is "Tag of Inst", and each is 0 V for a text that the
* module does not know, as "mixedcase pmos" and "tag of inst" are. In
* strparam-routes.cir
*   Nl  is of a model whose card stands in the section Corner of
*       strparam-routes.lib, with the label
*   X1  is the subcircuit Cell of the section Cells, which the section
*       Corner names; its instance line Ns has the tag
*   Nc  is of a model whose card ends in two backslashes and has the
*       label on the next line; its own line ends in two backslashes and
*       has the tag on the next line
*
* The deck is read three times: in the default mode, there once more by
* 'reset', which parses the copy that ngspice keeps of a deck, and with
* casemode=distinguish (see strparam-quoted.cmd for how the mode is set
* here). The module prints its strings in a timer() event at 1 us. The
* first and the last transient go beyond that, and strparam-routes.once
* holds the lines: in the default mode the instances are nl, n.x1.ns and
* nc, with casemode=distinguish they are Nl, N.X1.Ns and Nc, so each line
* is there once. The transient after 'reset' ends before the event.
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
source strparam-routes.cir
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
let c = vecmax(abs(tran1.v(labl) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of nl is not the text of the model card in the library, v(labl) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(tgs) - 1))
if c > 1e-9
  echo "ERROR: default mode: the tag of ns is not the text of its line in the library, v(tgs) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(labc) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of nc is not the text of the continued model card, v(labc) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(tgc) - 1))
if c > 1e-9
  echo "ERROR: default mode: the tag of nc is not the text of its continued line, v(tgc) differs from 1 V by $&c"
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
let c = vecmax(abs(tran2.v(labl) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of nl is not the text of the model card in the library, v(labl) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(tgs) - 1))
if c > 1e-9
  echo "ERROR: after reset: the tag of ns is not the text of its line in the library, v(tgs) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(labc) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of nc is not the text of the continued model card, v(labc) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(tgc) - 1))
if c > 1e-9
  echo "ERROR: after reset: the tag of nc is not the text of its continued line, v(tgc) differs from 1 V by $&c"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
let c = 1
set casemode=distinguish
source strparam-routes.cir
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
let c = vecmax(abs(tran3.v(labl) - 1))
if c > 1e-9
  echo "ERROR: distinguish: the label of Nl is not the text of the model card in the library, v(labl) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(tgs) - 1))
if c > 1e-9
  echo "ERROR: distinguish: the tag of Ns is not the text of its line in the library, v(tgs) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(labc) - 1))
if c > 1e-9
  echo "ERROR: distinguish: the label of Nc is not the text of the continued model card, v(labc) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(tgc) - 1))
if c > 1e-9
  echo "ERROR: distinguish: the tag of Nc is not the text of its continued line, v(tgc) differs from 1 V by $&c"
  quit 1
end

echo "INFO: a quoted text arrived as written from a library section and from a line continued with two backslashes, in two case modes and after reset"
quit 0
