* the values of an array parameter of a Verilog-A module are read in
* brackets on an instance line and on a model card
*
* A parameter array of a module is one parameter with as many values as
* the array has elements. An array of the model stands in brackets on the
* model card, c=[1 2 3 4]. An array of the instance could not: its line
* took the values without brackets, k=0.5 4, or in double quotes, and a
* model card, which gives a parameter of the instance for all the
* instances of the model, took them in double quotes, k="2 3". k=[0.5 4]
* was refused in both places, and the deck with it.
*
* vecparam_hs.osdi is vecparam.va compiled with hidden state (openvaf-r
* -s). c, four reals, and n, three integers, are arrays of its model, and
* k, two reals, is one of the instance; im is an integer of the model and
* ii one of the instance. Each output weighs the values by their place:
*   sc  c[0] + 10 c[1] + 100 c[2] + 1000 c[3]   4321 V for 1 2 3 4
*   sn  n[0] + 10 n[1] + 100 n[2]                321 V for 1 2 3
*   sk  k[0] + 10 k[1]                           40.5 V for 0.5 4, 32 V
*                                                for 2 3
*   si  im + 10 ii                               77 V as the module is
*                                                written, 37 V with ii=3,
*                                                74 V with im=4
* Two values that changed places show, and so does an array that did not
* arrive: the module has other values for it.
*
* vecparam-instance.cir has k on instance lines: in brackets with blanks,
* with commas, alone and with other parameters before and behind it, and
* beside these the same values without brackets and in double quotes.
* vecparam-model.cir has it on model cards: in brackets likewise, between
* other parameters and arrays of the model, and beside these in double
* quotes, once between two arrays of the model that are in double quotes
* too; two of its instances have k on their own line as well, which goes
* before the model card. vecparam-routes.cir has cards that are not one
* line of the deck file and values that are not written as numbers: a
* model card and an instance line that are continued with '+' inside the
* brackets, a section of a library, the names of .param values with
* braces and without, expressions, and two subcircuits that hand their
* parameters to an array, one on its model card and one on its instance
* line.
*
* Each deck is read in the default mode and with casemode=distinguish (see
* strparam-quoted.cmd for how the mode is set here). The module prints
* its values at the first point of a transient, and vecparam-brackets.once
* holds the lines: in the default mode the instances are nia, nma and so
* on, with casemode=distinguish they are Nia, Nma and so on, so each line
* is there once. vecparam-brackets.absent holds that no word of an array
* is taken for the name of a parameter.
*
* Each run is named by its plot, tran1 to tran6: were a later analysis not
* run, the vectors of the current plot would be those of the run before.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far a slow transient is has no end, and what the
* module prints next would not be at the start of a line
set norefvalue
osdi vecparam_hs.osdi

* defined before the first analysis, with values that fail: they keep them
* if an analysis leaves no vectors
let ran = 0
let c = 1

* --- the default mode: instance lines ---------------------------------------
source vecparam-instance.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the deck was not read in the default case mode"
  quit 1
end
tran 1u 2u
let ran = length(tran1.time)
if ran < 2
  echo "ERROR: default mode, instance lines: the transient did not run, a line with k was refused"
  quit 1
end
foreach n skia skib skic skid skie skif skig skih skii skij skik
  let c = 1
  let c = vecmax(abs(tran1.v($n) - 40.5))
  if c > 1e-9
    echo "ERROR: default mode, instance lines: k is not 0.5 and 4, v($n) differs from 40.5 V by $&c"
    quit 1
  end
end
foreach n siia siib siic siig siij
  let c = 1
  let c = vecmax(abs(tran1.v($n) - 77))
  if c > 1e-9
    echo "ERROR: default mode, instance lines: ii is not as the module has it, v($n) differs from 77 V by $&c"
    quit 1
  end
end
foreach n siid siie siif siih siii siik
  let c = 1
  let c = vecmax(abs(tran1.v($n) - 37))
  if c > 1e-9
    echo "ERROR: default mode, instance lines: ii beside k is not 3, v($n) differs from 37 V by $&c"
    quit 1
  end
end

* --- the default mode: model cards ------------------------------------------
let ran = 0
source vecparam-model.cir
tran 1u 2u
let ran = length(tran2.time)
if ran < 2
  echo "ERROR: default mode, model cards: the transient did not run, a card with k was refused"
  quit 1
end
foreach n skma skmb skmc skmd skme skmh skmi
  let c = 1
  let c = vecmax(abs(tran2.v($n) - 32))
  if c > 1e-9
    echo "ERROR: default mode, model cards: k is not the 2 and 3 of the model card, v($n) differs from 32 V by $&c"
    quit 1
  end
end
foreach n skmf skmg
  let c = 1
  let c = vecmax(abs(tran2.v($n) - 40.5))
  if c > 1e-9
    echo "ERROR: default mode, model cards: k is not the 0.5 and 4 of the instance line, v($n) differs from 40.5 V by $&c"
    quit 1
  end
end
foreach n scmc scmd scmi
  let c = 1
  let c = vecmax(abs(tran2.v($n) - 4321))
  if c > 1e-9
    echo "ERROR: default mode, model cards: c beside k is not 1 2 3 4, v($n) differs from 4321 V by $&c"
    quit 1
  end
end
let c = 1
let c = vecmax(abs(tran2.v(snmd) - 321))
if c > 1e-9
  echo "ERROR: default mode, model cards: n behind k is not 1 2 3, v(snmd) differs from 321 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(snmi) - 123))
if c > 1e-9
  echo "ERROR: default mode, model cards: n in quotes behind k is not 3 2 1, v(snmi) differs from 123 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(simc) - 74))
if c > 1e-9
  echo "ERROR: default mode, model cards: im before k is not 4, v(simc) differs from 74 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(simh) - 37))
if c > 1e-9
  echo "ERROR: default mode, model cards: ii of the second instance is not 3, v(simh) differs from 37 V by $&c"
  quit 1
end

* --- the default mode: continued cards, a library, .param, subcircuits ------
let ran = 0
source vecparam-routes.cir
tran 1u 2u
let ran = length(tran3.time)
if ran < 2
  echo "ERROR: default mode, routes: the transient did not run, a card with k was refused"
  quit 1
end
foreach n skra skla skrp
  let c = 1
  let c = vecmax(abs(tran3.v($n) - 32))
  if c > 1e-9
    echo "ERROR: default mode, routes: k is not the 2 and 3 of the model card, v($n) differs from 32 V by $&c"
    quit 1
  end
end
foreach n skrb sklb skrq skrr skxb
  let c = 1
  let c = vecmax(abs(tran3.v($n) - 40.5))
  if c > 1e-9
    echo "ERROR: default mode, routes: k is not the 0.5 and 4 of the instance line, v($n) differs from 40.5 V by $&c"
    quit 1
  end
end
let c = 1
let c = vecmax(abs(tran3.v(skrs) - 31))
if c > 1e-9
  echo "ERROR: default mode, routes: k is not the 1 and 3 of the two expressions, v(skrs) differs from 31 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(skxa) - 9))
if c > 1e-9
  echo "ERROR: default mode, routes: k is not the 4 and 0.5 of the subcircuit's parameters, v(skxa) differs from 9 V by $&c"
  quit 1
end
foreach n scra scla
  let c = 1
  let c = vecmax(abs(tran3.v($n) - 4321))
  if c > 1e-9
    echo "ERROR: default mode, routes: c beside k is not 1 2 3 4, v($n) differs from 4321 V by $&c"
    quit 1
  end
end
let c = 1
let c = vecmax(abs(tran3.v(scrp) - 3240.5))
if c > 1e-9
  echo "ERROR: default mode, routes: c is not the 0.5 4 2 3 of the .param values, v(scrp) differs from 3240.5 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran3.v(snra) - 321))
if c > 1e-9
  echo "ERROR: default mode, routes: n of the continued card is not 1 2 3, v(snra) differs from 321 V by $&c"
  quit 1
end
foreach n sirb sixb
  let c = 1
  let c = vecmax(abs(tran3.v($n) - 37))
  if c > 1e-9
    echo "ERROR: default mode, routes: ii behind k is not 3, v($n) differs from 37 V by $&c"
    quit 1
  end
end

* --- casemode=distinguish: instance lines -----------------------------------
let ran = 0
set casemode=distinguish
source vecparam-instance.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 1u 2u
let ran = length(tran4.time)
if ran < 2
  echo "ERROR: distinguish, instance lines: the transient did not run, a line with k was refused"
  quit 1
end
foreach n skia skib skic skid skie skif skig skih skii skij skik
  let c = 1
  let c = vecmax(abs(tran4.v($n) - 40.5))
  if c > 1e-9
    echo "ERROR: distinguish, instance lines: k is not 0.5 and 4, v($n) differs from 40.5 V by $&c"
    quit 1
  end
end
foreach n siia siib siic siig siij
  let c = 1
  let c = vecmax(abs(tran4.v($n) - 77))
  if c > 1e-9
    echo "ERROR: distinguish, instance lines: ii is not as the module has it, v($n) differs from 77 V by $&c"
    quit 1
  end
end
foreach n siid siie siif siih siii siik
  let c = 1
  let c = vecmax(abs(tran4.v($n) - 37))
  if c > 1e-9
    echo "ERROR: distinguish, instance lines: ii beside k is not 3, v($n) differs from 37 V by $&c"
    quit 1
  end
end

* --- casemode=distinguish: model cards --------------------------------------
let ran = 0
source vecparam-model.cir
tran 1u 2u
let ran = length(tran5.time)
if ran < 2
  echo "ERROR: distinguish, model cards: the transient did not run, a card with k was refused"
  quit 1
end
foreach n skma skmb skmc skmd skme skmh skmi
  let c = 1
  let c = vecmax(abs(tran5.v($n) - 32))
  if c > 1e-9
    echo "ERROR: distinguish, model cards: k is not the 2 and 3 of the model card, v($n) differs from 32 V by $&c"
    quit 1
  end
end
foreach n skmf skmg
  let c = 1
  let c = vecmax(abs(tran5.v($n) - 40.5))
  if c > 1e-9
    echo "ERROR: distinguish, model cards: k is not the 0.5 and 4 of the instance line, v($n) differs from 40.5 V by $&c"
    quit 1
  end
end
foreach n scmc scmd scmi
  let c = 1
  let c = vecmax(abs(tran5.v($n) - 4321))
  if c > 1e-9
    echo "ERROR: distinguish, model cards: c beside k is not 1 2 3 4, v($n) differs from 4321 V by $&c"
    quit 1
  end
end
let c = 1
let c = vecmax(abs(tran5.v(snmd) - 321))
if c > 1e-9
  echo "ERROR: distinguish, model cards: n behind k is not 1 2 3, v(snmd) differs from 321 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran5.v(snmi) - 123))
if c > 1e-9
  echo "ERROR: distinguish, model cards: n in quotes behind k is not 3 2 1, v(snmi) differs from 123 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran5.v(simc) - 74))
if c > 1e-9
  echo "ERROR: distinguish, model cards: im before k is not 4, v(simc) differs from 74 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran5.v(simh) - 37))
if c > 1e-9
  echo "ERROR: distinguish, model cards: ii of the second instance is not 3, v(simh) differs from 37 V by $&c"
  quit 1
end

* --- casemode=distinguish: continued cards, a library, .param, subcircuits --
let ran = 0
source vecparam-routes.cir
tran 1u 2u
let ran = length(tran6.time)
if ran < 2
  echo "ERROR: distinguish, routes: the transient did not run, a card with k was refused"
  quit 1
end
foreach n skra skla skrp
  let c = 1
  let c = vecmax(abs(tran6.v($n) - 32))
  if c > 1e-9
    echo "ERROR: distinguish, routes: k is not the 2 and 3 of the model card, v($n) differs from 32 V by $&c"
    quit 1
  end
end
foreach n skrb sklb skrq skrr skxb
  let c = 1
  let c = vecmax(abs(tran6.v($n) - 40.5))
  if c > 1e-9
    echo "ERROR: distinguish, routes: k is not the 0.5 and 4 of the instance line, v($n) differs from 40.5 V by $&c"
    quit 1
  end
end
let c = 1
let c = vecmax(abs(tran6.v(skrs) - 31))
if c > 1e-9
  echo "ERROR: distinguish, routes: k is not the 1 and 3 of the two expressions, v(skrs) differs from 31 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran6.v(skxa) - 9))
if c > 1e-9
  echo "ERROR: distinguish, routes: k is not the 4 and 0.5 of the subcircuit's parameters, v(skxa) differs from 9 V by $&c"
  quit 1
end
foreach n scra scla
  let c = 1
  let c = vecmax(abs(tran6.v($n) - 4321))
  if c > 1e-9
    echo "ERROR: distinguish, routes: c beside k is not 1 2 3 4, v($n) differs from 4321 V by $&c"
    quit 1
  end
end
let c = 1
let c = vecmax(abs(tran6.v(scrp) - 3240.5))
if c > 1e-9
  echo "ERROR: distinguish, routes: c is not the 0.5 4 2 3 of the .param values, v(scrp) differs from 3240.5 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran6.v(snra) - 321))
if c > 1e-9
  echo "ERROR: distinguish, routes: n of the continued card is not 1 2 3, v(snra) differs from 321 V by $&c"
  quit 1
end
foreach n sirb sixb
  let c = 1
  let c = vecmax(abs(tran6.v($n) - 37))
  if c > 1e-9
    echo "ERROR: distinguish, routes: ii behind k is not 3, v($n) differs from 37 V by $&c"
    quit 1
  end
end

echo "INFO: an array in brackets arrived from instance lines and model cards, continued, from a library, from parameters and in subcircuits, in two case modes"
quit 0
