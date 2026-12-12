* a comment on a card of a Verilog-A module does not give a quoted text
* its letters
*
* The default mode lower cases a card while it reads it, and the text
* between the double quotes that a card gives to a string parameter of an
* OSDI model gets its capitals back from what the card was before that
* (strparam-quoted.cmd). That text still has the comments of the card. A
* comment that stands ahead of the value and quotes the same words in
* other letters is not the value: taken for it, it hands the module the
* letters of the comment.
*
* strparam_hs.osdi is strparam.va compiled with hidden state (openvaf-r
* -s). Its output lab is 1 V where label is "MixedCase PMOS" and 0 V for
* "mixedcase pmos"; its output tg is 1 V where tag is "Tag of Inst" and
* 0 V for "tag of inst"; its output sel is -1 V where kind is "PMOS", and
* kind is limited to a list that has no "pmos": the module refuses such a
* model, and no analysis runs.
*
* Every card of strparam-comment.cir is written over several lines, with
* the value on the last, and ahead of it a comment that quotes its words
* in small letters:
*   Ns  ; on the first line of the model card
*   Nd  $ there
*   Nc  // there
*   Nm  ; on a line that continues the model card
*   Nx  a comment line between the lines of the model card
*   Ni  ; on the first line of the instance line, ahead of tag
* The comment line of Nx never was in the text that the capitals come
* from: the reader drops such a line before it puts the lines of a card
* together. Nx holds that.
* strparam-comment-list.cir has the one card with kind, because a model
* that is refused takes every other check with it.
*
* Each deck is read in the default mode and parsed once more by 'reset',
* from the copy that ngspice keeps of a deck. casemode=preserve and
* casemode=distinguish do not lower case a card and have nothing to give
* back. The module prints its strings in a timer() event at 1 us. The
* first transient of each deck goes beyond that, and
* strparam-comment.once holds the lines; the one after 'reset' ends
* before the event.
*
* The last deck is sent line by line, with circbyline, as a program that
* drives ngspice sends it: Nq and Nr.
*
* Each run is named by its plot, tran1 to tran5: were a later analysis not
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
source strparam-comment.cir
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
let c = vecmax(abs(tran1.v(labs) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of ns is not the text behind the ; comment, v(labs) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(labd) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of nd is not the text behind the dollar comment, v(labd) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(labc) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of nc is not the text behind the // comment, v(labc) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(labm) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of nm is not the text behind the comment of the line before, v(labm) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(labx) - 1))
if c > 1e-9
  echo "ERROR: default mode: the label of nx is not the text behind the comment line, v(labx) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(tgi) - 1))
if c > 1e-9
  echo "ERROR: default mode: the tag of ni is not the text behind the ; comment, v(tgi) differs from 1 V by $&c"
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
let c = vecmax(abs(tran2.v(labs) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of ns is not the text behind the ; comment, v(labs) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(labd) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of nd is not the text behind the dollar comment, v(labd) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(labc) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of nc is not the text behind the // comment, v(labc) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(labm) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of nm is not the text behind the comment of the line before, v(labm) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(labx) - 1))
if c > 1e-9
  echo "ERROR: after reset: the label of nx is not the text behind the comment line, v(labx) differs from 1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(tgi) - 1))
if c > 1e-9
  echo "ERROR: after reset: the tag of ni is not the text behind the ; comment, v(tgi) differs from 1 V by $&c"
  quit 1
end

* --- a text that the module limits to a list --------------------------------
let ran = 0
let c = 1
source strparam-comment-list.cir
set d = 99
strcmp d "$curcasemode" "fold"
if $d <> 0
  echo "ERROR: the deck with the list was not read in the default case mode"
  quit 1
end
tran 0.5u 2u
let ran = length(tran3.time)
if ran < 2
  echo "ERROR: list: the transient did not run, kind was refused"
  quit 1
end
let c = vecmax(abs(tran3.v(selp) + 1))
if c > 1e-9
  echo "ERROR: list: np is not on the branch of PMOS, v(selp) differs from -1 V by $&c"
  quit 1
end

let ran = 0
let c = 1
reset
tran 0.1u 0.5u
let ran = length(tran4.time)
if ran < 2
  echo "ERROR: list, after reset: the transient did not run, kind was refused"
  quit 1
end
let c = vecmax(abs(tran4.v(selp) + 1))
if c > 1e-9
  echo "ERROR: list, after reset: np is not on the branch of PMOS, v(selp) differs from -1 V by $&c"
  quit 1
end

* --- a deck that is sent line by line ---------------------------------------
* The lines of such a deck come without the newline that a line of a file
* ends in. The lines of a card have to stay apart all the same: a comment
* ends where its line ends, and what the next line of the card gives is no
* part of it. Nq has a comment without quotes ahead of its value, Nr one
* that quotes the value in small letters. Both are comments that start
* with // or with $: a semicolon ends a command of this file, so a comment
* that starts with one never reaches the deck from here.
let ran = 0
let c = 1
circbyline * tests/osdi: a deck sent line by line
circbyline .model Mq strparam   // the kind follows on the next line
circbyline + kind="PMOS"
circbyline .model Mr strparam   $ "mixedcase pmos" in small letters
circbyline + label="MixedCase PMOS"
circbyline Nq selq labq tgq Mq
circbyline Nr selr labr tgr Mr
circbyline .end
tran 0.5u 2u
let ran = length(tran5.time)
if ran < 2
  echo "ERROR: by line: the transient did not run, kind was refused"
  quit 1
end
let c = vecmax(abs(tran5.v(selq) + 1))
if c > 1e-9
  echo "ERROR: by line: nq is not on the branch of PMOS, v(selq) differs from -1 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran5.v(labr) - 1))
if c > 1e-9
  echo "ERROR: by line: the label of nr is not the text behind the ; comment, v(labr) differs from 1 V by $&c"
  quit 1
end

echo "INFO: a text behind a comment arrived as written, in the default mode, after reset and in a deck sent line by line"
quit 0
