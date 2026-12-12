* a parameter array of one element of a Verilog-A module takes its value
* as a parameter that is no array does, and in brackets
*
* An array of one element is an array to the simulator: one parameter
* whose number of values is 1. Its one value was always read as that of
* any parameter, a=5, on the instance line and, for an array of the
* instance, on the model card that gives it for all the instances of the
* model: the value is one word of the card. That stays, beside the
* brackets, a=[5], which the array of the instance now takes in both
* places as a longer one does. Without brackets a longer array of the
* instance is refused on a model card, where the word behind its first
* value would be taken for the next parameter of the card
* (vecparam-refused.cmd); the array of one element has no such word.
*
* vecone_hs.osdi is vecone.va compiled with hidden state (openvaf-r -s).
* a is an array of one real of the instance and b one of the model. The
* outputs are the values: sa is a[0] and sb is b[0], in volts.
*
* Three decks are sent first, line by line, with circbyline, each with one
* card that is wrong:
*   a=5 6     on an instance line: two values for the one of a
*   a=[5 6]   on a model card, likewise
*   b=5       on a model card: the array of the model without brackets,
*             which a model card does not take, whatever the number of
*             its values; the message names the brackets
* A deck that is refused leaves a circuit that is not parsed: the
* transient behind it does not run, and the current plot stays the plot
* of the constants. The messages say "1 value", and vecparam-one.once
* holds each as one line; vecparam-one.absent holds that none says
* "values" behind the 1.
*
* vecparam-one.cir then has a on model cards and on instance lines:
* without brackets, beside the array of the model, from a .param, in
* double quotes and in brackets. It is read in the default mode and with
* casemode=distinguish (see strparam-quoted.cmd for how the mode is set
* here). The module prints its values at the first point of a transient,
* and vecparam-one.once holds the lines: in the default mode the
* instances are noa, nob and so on, with casemode=distinguish they are
* Noa, Nob and so on, so each line is there once. That its transient runs
* also shows that ngspice has lived through the three decks before it.
*
* Each run is named by its plot, tran1 and tran2: were the second
* analysis not run, the vectors of the current plot would be those of the
* first.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far a slow transient is has no end, and what the
* module prints next would not be at the start of a line
set norefvalue
osdi vecone_hs.osdi

* defined before the first analysis, with values that fail: they keep them
* if an analysis leaves no vectors
let ran = 0
let c = 1

* --- cards with the wrong values ---------------------------------------------
circbyline * tests/osdi: two values for the one of a
circbyline .model mi vecone
circbyline nitwo sa sb mi a=5 6
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: a=5 6 on an instance line was accepted, two values for an array of one"
  quit 1
end

circbyline * tests/osdi: two values for the one of a, on a model card
circbyline .model mtwo vecone a=[5 6]
circbyline ntwo sa sb mtwo
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: a=[5 6] on a model card was accepted, two values for an array of one"
  quit 1
end

circbyline * tests/osdi: the one value of b without brackets
circbyline .model mbone vecone b=5
circbyline nbone sa sb mbone
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: b=5 on a model card was accepted, an array of the model without brackets"
  quit 1
end

* --- the default mode --------------------------------------------------------
source vecparam-one.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the deck was not read in the default case mode"
  quit 1
end
tran 1u 2u
let ran = length(tran1.time)
if ran < 2
  echo "ERROR: default mode: the transient did not run, a card with a was refused"
  quit 1
end
foreach n saoa saob saoc saod saoe saof
  let c = 1
  let c = vecmax(abs(tran1.v($n) - 5))
  if c > 1e-9
    echo "ERROR: default mode: a is not the 5 of the model card, v($n) differs from 5 V by $&c"
    quit 1
  end
end
foreach n saog saoh saoi saoj
  let c = 1
  let c = vecmax(abs(tran1.v($n) - 3))
  if c > 1e-9
    echo "ERROR: default mode: a is not the 3 of the instance line, v($n) differs from 3 V by $&c"
    quit 1
  end
end
foreach n sbob sboc
  let c = 1
  let c = vecmax(abs(tran1.v($n) - 6))
  if c > 1e-9
    echo "ERROR: default mode: b beside a is not 6, v($n) differs from 6 V by $&c"
    quit 1
  end
end

* --- casemode=distinguish ----------------------------------------------------
let ran = 0
set casemode=distinguish
source vecparam-one.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 1u 2u
let ran = length(tran2.time)
if ran < 2
  echo "ERROR: distinguish: the transient did not run, a card with a was refused"
  quit 1
end
foreach n saoa saob saoc saod saoe saof
  let c = 1
  let c = vecmax(abs(tran2.v($n) - 5))
  if c > 1e-9
    echo "ERROR: distinguish: a is not the 5 of the model card, v($n) differs from 5 V by $&c"
    quit 1
  end
end
foreach n saog saoh saoi saoj
  let c = 1
  let c = vecmax(abs(tran2.v($n) - 3))
  if c > 1e-9
    echo "ERROR: distinguish: a is not the 3 of the instance line, v($n) differs from 3 V by $&c"
    quit 1
  end
end
foreach n sbob sboc
  let c = 1
  let c = vecmax(abs(tran2.v($n) - 6))
  if c > 1e-9
    echo "ERROR: distinguish: b beside a is not 6, v($n) differs from 6 V by $&c"
    quit 1
  end
end

echo "INFO: an array of one element arrived from model cards and instance lines, without brackets and with them, in two case modes, behind three refused decks"
quit 0
