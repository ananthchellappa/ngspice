* blanks and a tab in a quoted text for a string parameter of a Verilog-A
* module arrive as written
*
* strparam-quoted.cmd and strparam-instance.cmd hold that the text between
* the double quotes arrives with its capitals and with the blank between
* two words. Here it has more white space than that: two blanks ahead of
* its first word, two and three between its words and two behind the
* last, or a tab between two words. The reader makes one blank of every
* run of blanks and tabs on a card; that is not to reach a text that
* stands in quotes on the model card or on the line of an instance of an
* OSDI model, in any case mode.
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). It compares label and tag with texts of other tests, so its outputs
* say nothing here. What tells is what it prints, in a timer() event at
* 1 us: each string as it arrived, between angle brackets, and
* strparam-blanks.once holds the lines. In strparam-blanks.cir
*   Nb, Nt  have the blanks and the tab in label, on the model card
*   Ni, Nj  have them in tag, on the instance line
*   Nl      is of a model whose card stands in a section of
*           strparam-blanks.lib
*   X1      is a subcircuit of that section, with an instance Ns
* and strparam-blanks-again.cir is the same deck with Nb2 for Nb and so
* on.
*
* Four runs, each beyond the event. The lines of a run have to be told
* from those of the others, or a run that prints the right text would
* stand in for one that does not; the name of the instance does that:
*   strparam-blanks.cir        in the default mode          nb
*   strparam-blanks-again.cir  after 'reset', which parses
*                              the copy that ngspice keeps
*                              of a deck                    nb2
*   strparam-blanks.cir        with casemode=preserve       Nb
*   strparam-blanks-again.cir  with casemode=distinguish    Nb2
* See strparam-quoted.cmd for how the mode is set here.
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

* defined before the first analysis, with a value that fails: it keeps it
* if an analysis leaves no vectors
let ran = 0

* --- the default mode ------------------------------------------------------
source strparam-blanks.cir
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

* --- the copy of the deck that 'reset' parses -------------------------------
let ran = 0
source strparam-blanks-again.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the second deck was not read in the default case mode"
  quit 1
end
reset
tran 0.5u 2u
let ran = length(tran2.time)
if ran < 2
  echo "ERROR: after reset: the transient did not run"
  quit 1
end

* --- casemode=preserve ------------------------------------------------------
let ran = 0
set casemode=preserve
source strparam-blanks.cir
set d = 99
strcmp d "$curcasemode" "preserve"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=preserve"
  quit 1
end
tran 0.5u 2u
let ran = length(tran3.time)
if ran < 2
  echo "ERROR: preserve: the transient did not run"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
set casemode=distinguish
source strparam-blanks-again.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the second deck was not read with casemode=distinguish"
  quit 1
end
tran 0.5u 2u
let ran = length(tran4.time)
if ran < 2
  echo "ERROR: distinguish: the transient did not run"
  quit 1
end

echo "INFO: four transients ran beyond the event; strparam-blanks.once holds what the module printed"
quit 0
