* a text that a Verilog-A module limits to a list is accepted as written
*
* kind of strparam.va is limited to "NMOS" and "PMOS". A simulator that
* lower cases the text between the quotes hands the module "pmos", which
* is not on the list: the module refuses the model when it is set up, and
* no analysis runs. So a model could only be left at the default.
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). Its output sel is 1 V with kind "NMOS" and -1 V with kind "PMOS".
* strparam-list.cir has an instance of each.
*
* The deck is read in the default mode and with casemode=distinguish (see
* strparam-quoted.cmd for how the mode is set here). The module prints
* kind in a timer() event at 1 us, and strparam-list.once holds the lines:
* in the default mode the instances are np and nn, with
* casemode=distinguish they are Np and Nn, so each line is there once.
*
* Each run is named by its plot, tran1 and tran2: were the second analysis
* not run, the vectors of the current plot would be those of the first.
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
source strparam-list.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the deck was not read in the default case mode"
  quit 1
end
tran 0.5u 2u
let ran = length(tran1.time)
if ran < 2
  echo "ERROR: default mode: the transient did not run, a kind was refused"
  quit 1
end
let c = vecmax(abs(tran1.v(selp) + 1))
if c > 1e-9
  echo "ERROR: default mode: np is not on the branch of PMOS, v(selp) differs from -1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(seln) - 1))
if c > 1e-9
  echo "ERROR: default mode: nn is not on the branch of NMOS, v(seln) differs from 1 V by $&c"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
let c = 1
set casemode=distinguish
source strparam-list.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 0.5u 2u
let ran = length(tran2.time)
if ran < 2
  echo "ERROR: distinguish: the transient did not run, a kind was refused"
  quit 1
end
let c = vecmax(abs(tran2.v(selp) + 1))
if c > 1e-9
  echo "ERROR: distinguish: Np is not on the branch of PMOS, v(selp) differs from -1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(seln) - 1))
if c > 1e-9
  echo "ERROR: distinguish: Nn is not on the branch of NMOS, v(seln) differs from 1 V by $&c"
  quit 1
end

echo "INFO: both texts of the list were accepted in two case modes and selected their branch"
quit 0
