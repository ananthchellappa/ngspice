* a quoted text for a string parameter of a Verilog-A module arrives as
* written where it has an = in it
*
* The reader puts braces around the value behind every = of a card, so
* that the value is computed as an expression (inp_fix_param_values()).
* A value in double quotes is a text and is left alone. An = inside the
* text assigns nothing: the next assignment of the card stands behind the
* closing quote. A reader that looks for it inside the text takes a word
* behind such an = for an expression, "tag=abc" for the parameter abc,
* which numparam does not know, and the deck is not run; where the word
* is the name of a .param the text is changed and nothing says so; and
* what stands in brackets or angle brackets behind such an = is rewritten
* as a vector or a complex value (doc/codex/issues/0140).
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). Its module prints the label of its model and the tag of its
* instance at the time tdue of its model, each between angle brackets.
* strparam-equals.cir says which instance holds what. All its models but
* three have tdue=1n. The card of Mn has tdue=per behind a text with an =
* in it, and that of Ml has tdue=per*2: an assignment behind the closing
* quote is what it was, its value is computed. per is 3 ns, so in a
* transient of 4 ns Nn prints and Nl does not, and @mn[tdue] and
* @ml[tdue] are read back.
*
* A model card may give a parameter without an = in front of its value,
* label "text". An = of such a text assigns nothing either (Mx, My). The
* card of Me has such a text that ends with an =, and tdue=per behind it:
* the quote behind that = closes a text. A reader that takes every quote
* behind an = for the opening one passes over the card up to the next
* quote, and tdue=per is not computed: @me[tdue] is read back.
*
* The deck is read in the default mode and with casemode=distinguish (see
* strparam-quoted.cmd for how the mode is set here), and
* strparam-equals-reset.cir is read in the default mode and then parsed
* once more by 'reset' from the copy that ngspice keeps of a deck, before
* its only transient. strparam-equals.once holds the lines: in the
* default mode the instances are nw, nb and so on, with
* casemode=distinguish they are Nw, Nb and so on, and those of the second
* deck have names of their own, so each line is there once.
* strparam-equals.absent holds the messages of a reader that computes
* what stands in a text, and the lines of Nl.
*
* Each run is named by its plot, tran1 to tran3, and by a node that only
* its deck has: were a deck not loaded, the transient would be one of the
* circuit before it.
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
source strparam-equals.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the deck was not read in the default case mode"
  quit 1
end
tran 1n 4n
let ran = length(tran1.v(tgq))
if not (ran > 1)
  echo "ERROR: default mode: the transient of strparam-equals.cir did not run"
  quit 1
end
let c = abs(@mn[tdue] - 3e-9)
if not (c < 1e-15)
  echo "ERROR: default mode: tdue=per behind a text with an = in it is not 3 ns, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@ml[tdue] - 6e-9)
if not (c < 1e-15)
  echo "ERROR: default mode: tdue=per*2 behind a text with an = in it is not 6 ns, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@me[tdue] - 3e-9)
if not (c < 1e-15)
  echo "ERROR: default mode: tdue=per behind a text that ends with an = is not 3 ns, it is off by $&c"
  quit 1
end

* --- the copy of a deck that 'reset' parses ---------------------------------
let ran = 0
let c = 1
source strparam-equals-reset.cir
reset
tran 1n 4n
let ran = length(tran2.v(tgrp))
if not (ran > 1)
  echo "ERROR: after reset: the transient of strparam-equals-reset.cir did not run"
  quit 1
end
let c = abs(@mrp[tdue] - 3e-9)
if not (c < 1e-15)
  echo "ERROR: after reset: tdue=per behind a text with an = in it is not 3 ns, it is off by $&c"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
let c = 1
set casemode=distinguish
source strparam-equals.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 1n 4n
let ran = length(tran3.v(tgq))
if not (ran > 1)
  echo "ERROR: distinguish: the transient of strparam-equals.cir did not run"
  quit 1
end
let c = abs(@Mn[tdue] - 3e-9)
if not (c < 1e-15)
  echo "ERROR: distinguish: tdue=per behind a text with an = in it is not 3 ns, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@Ml[tdue] - 6e-9)
if not (c < 1e-15)
  echo "ERROR: distinguish: tdue=per*2 behind a text with an = in it is not 6 ns, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@Me[tdue] - 3e-9)
if not (c < 1e-15)
  echo "ERROR: distinguish: tdue=per behind a text that ends with an = is not 3 ns, it is off by $&c"
  quit 1
end

echo "INFO: a quoted text with an = in it arrived as written in two case modes and after reset, and the assignment behind it was computed"
quit 0
