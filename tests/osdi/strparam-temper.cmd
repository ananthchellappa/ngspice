* a quoted text for a string parameter of a Verilog-A module arrives as
* written where it has the word temper in it
*
* The reader prepares every expression in braces that has the word temper:
* it takes the braces, so that numparam leaves the expression alone, and
* the expression is worked out with the temperature of the circuit when
* that is known (inp_temper_compat(), inp_parse_temper()). In a text
* between double quotes the word is a word. A reader that takes it for a
* part of an expression wherever it finds it goes back from the word to an
* opening brace that is not there, leaves the card, and ngspice ends with
* a segmentation fault or with a message of malloc that names a number of
* bytes near 2^64 (doc/codex/issues/0141). One that only stops at the
* beginning of the card and then drops the quotes of every text with the
* word, as it does for an expression in quotes, hands the words of the
* text to the parser as parameters of the card.
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). Its module prints the label of its model and the tag of its
* instance at the time tdue of its model, each between angle brackets.
* strparam-temper.cir says which instance holds what: the word between
* blanks, with capitals, behind a blank at the beginning and in front of
* one at the end of the text, and with two blanks on either side, which
* arrive as two.
*
* An expression in braces with temper that stands on the same card as
* such a text is still worked out: tdue of Me, Mq and Mr is temper*1n
* plus 1 us, 1.1 us and 1.2 us, read back at 27 degrees, and m of Ni and
* Nj is 2 and 3. On the cards of Mq and Mr the expression stands in
* quotes of its own, which it loses as before, while the text beside it
* keeps its quotes.
*
* An expression in braces that has no temper in it and stands in front of
* such a text on its card is none of the temper code's: tdue={tt} of Mp
* and m={mult} of Np are numparam's, 1.3 us and 2. A reader that goes back
* from the word to the nearest opening brace, whether it is still open at
* the word or not, takes that expression for one with temper and its
* braces with it, and numparam never sees it.
*
* The deck is read in the default mode and with casemode=distinguish (see
* strparam-quoted.cmd for how the mode is set here), and
* strparam-temper-reset.cir is read in the default mode and then parsed
* once more by 'reset' from the copy that ngspice keeps of a deck, before
* its only transient: for that copy the expressions with temper are
* looked for on every card, also in a deck that has none.
* strparam-temper.once holds the lines: in the default mode the instances
* are nb, nc and so on, with casemode=distinguish they are Nb, Nc and so
* on, and those of the second deck have names of their own, so each line
* is there once. strparam-temper.absent holds the messages of a reader
* that takes a word of a text for a parameter or for an expression.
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
source strparam-temper.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the deck was not read in the default case mode"
  quit 1
end
tran 0.5u 2u
let ran = length(tran1.v(tgj))
if not (ran > 1)
  echo "ERROR: default mode: the transient of strparam-temper.cir did not run"
  quit 1
end
let c = abs(@me[tdue] - 1.027e-6)
if not (c < 1e-12)
  echo "ERROR: default mode: tdue={temper*1n+1u} behind a text with the word temper is not 1.027 us, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@mq[tdue] - 1.127e-6)
if not (c < 1e-12)
  echo "ERROR: default mode: the quoted expression behind a text with the word temper is not 1.127 us, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@mr[tdue] - 1.227e-6)
if not (c < 1e-12)
  echo "ERROR: default mode: the quoted expression in front of a text with the word temper is not 1.227 us, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@ni[m] - 2) + abs(@nj[m] - 3)
if not (c < 1e-12)
  echo "ERROR: default mode: m of the two instance lines with an expression and a text is not 2 and 3, off by $&c together"
  quit 1
end
let c = 1
let c = abs(@mp[tdue] - 1.3e-6) + abs(@np[m] - 2)
if not (c < 1e-12)
  echo "ERROR: default mode: tdue={tt} and m={mult} in front of a text with the word temper are not 1.3 us and 2, off by $&c together"
  quit 1
end

* --- the copy of a deck that 'reset' parses ---------------------------------
let ran = 0
let c = 1
source strparam-temper-reset.cir
reset
tran 0.5u 2u
let ran = length(tran2.v(tgri))
if not (ran > 1)
  echo "ERROR: after reset: the transient of strparam-temper-reset.cir did not run"
  quit 1
end
let c = abs(@mre[tdue] - 1.027e-6)
if not (c < 1e-12)
  echo "ERROR: after reset: tdue={temper*1n+1u} behind a text with the word temper is not 1.027 us, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@nri[m] - 4)
if not (c < 1e-12)
  echo "ERROR: after reset: m behind a text with the word temper is not 4, it is off by $&c"
  quit 1
end

* --- casemode=distinguish ---------------------------------------------------
let ran = 0
let c = 1
set casemode=distinguish
source strparam-temper.cir
set d = 99
strcmp d "$curcasemode" "distinguish"
if $d <> 0
  echo "ERROR: the deck was not read with casemode=distinguish"
  quit 1
end
tran 0.5u 2u
let ran = length(tran3.v(tgj))
if not (ran > 1)
  echo "ERROR: distinguish: the transient of strparam-temper.cir did not run"
  quit 1
end
let c = abs(@Me[tdue] - 1.027e-6)
if not (c < 1e-12)
  echo "ERROR: distinguish: tdue={temper*1n+1u} behind a text with the word temper is not 1.027 us, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@Mq[tdue] - 1.127e-6)
if not (c < 1e-12)
  echo "ERROR: distinguish: the quoted expression behind a text with the word temper is not 1.127 us, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@Mr[tdue] - 1.227e-6)
if not (c < 1e-12)
  echo "ERROR: distinguish: the quoted expression in front of a text with the word temper is not 1.227 us, it is off by $&c"
  quit 1
end
let c = 1
let c = abs(@Ni[m] - 2) + abs(@Nj[m] - 3)
if not (c < 1e-12)
  echo "ERROR: distinguish: m of the two instance lines with an expression and a text is not 2 and 3, off by $&c together"
  quit 1
end
let c = 1
let c = abs(@Mp[tdue] - 1.3e-6) + abs(@Np[m] - 2)
if not (c < 1e-12)
  echo "ERROR: distinguish: tdue={tt} and m={mult} in front of a text with the word temper are not 1.3 us and 2, off by $&c together"
  quit 1
end

echo "INFO: a quoted text with the word temper in it arrived as written in two case modes and after reset, and the expressions beside it were worked out"
quit 0
