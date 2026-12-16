* The variable curaccuracy: the preset of accuracy that is in force
*
* A program that drives ngspice writes 'option accuracy=<word>' above a
* tran command and has to put the option back afterwards, so that a later
* transient of the same run is not changed. For that it has to read what
* is in force. The variable accuracy is not that: it is the word as a card
* or a command wrote it, it is not there for a deck without the option,
* and it keeps a word that was refused. curaccuracy is the word that
* 'option' without arguments lists as "accuracy = <word>", in small
* letters: conservative, moderate or liberal. It is read from the circuit
* at every read and cannot be written (doc/claude/specs/accuracy.md,
* section 6).
*
* Held here, each by a read that is compared with the word
* (accuracy-word.sp):
*
*   - no circuit is loaded: the variable is not defined, $?curaccuracy is
*     0, before the first circuit and after remcirc of the only one;
*   - a deck without the option: moderate;
*   - a card, a card in capital letters, a card with braces;
*   - the option command, set, and a word typed in capital letters;
*   - a word that is refused, typed and on a card: the word before it;
*   - reset: the word of the deck;
*   - two circuits, each its own, by setcirc;
*   - an option line of a command file that is read before the deck;
*   - it cannot be written: set, the option command and unset change
*     nothing; and nothing else answers for the name, not a card
*     ".options curaccuracy=liberal" and not the Option: line of a raw
*     file that is loaded;
*   - where a raw file has brought the name, 'set' without arguments has
*     a line of it with the word of the preset when a circuit is loaded;
*     when none is, it has no such line and says nothing about it
*     (accuracy-listed.sp).
*
* And what it is for: the word is kept, the option is set to liberal for
* one transient and set back to the word that was kept, and the transient
* behind that is the transient of the same deck without those lines: the
* same number of rows and the same number in every row of time and of
* v(out) (accuracy-equal.sp). Once for a deck with a card and once for a
* deck without. The transient under liberal is held to be another one
* first, and so are the two decks, so that an equality cannot hold by
* accident.
*
* It fails on a ngspice without the variable at the first read with a
* circuit: "a deck without the option: curaccuracy is '', not moderate".
*
* Every check is fail-fast with 'quit 1'.

set prompt = ""
set num_threads = 1
let acc_rows = 0
let acc_c = 0
let acc_def = -1
let acl_landed = -1
let acl_name = -1
let acl_word = -1
let acl_nosuch = -1

* --- no circuit is loaded: not defined
let const.acc_def = 1
let const.acc_def = $?curaccuracy
if not (const.acc_def < 0.5)
  echo "ERROR: no circuit is loaded and curaccuracy is defined"
  quit 1
end

* --- a deck without the option
circbyline accuracy read: no option
circbyline .include accuracy-rc.inc
circbyline .end
set acc_want = moderate
set acc_what = "a deck without the option"
source accuracy-word.sp
let const.acc_def = 0
let const.acc_def = $?curaccuracy
if not (0.5 < const.acc_def)
  echo "ERROR: a deck without the option: curaccuracy is not defined"
  quit 1
end

* --- the only circuit is removed: not defined again
remcirc
let const.acc_def = 1
let const.acc_def = $?curaccuracy
if not (const.acc_def < 0.5)
  echo "ERROR: the only circuit was removed and curaccuracy is defined"
  quit 1
end

* --- a raw file does not answer for the name
* The Option: line of a raw file becomes the environment of the plot that
* is loaded, and a variable that is not set is looked for there. The line
* below has a second name, which shows that it arrived.
echo "Title: hand built for accuracy-read.cmd" > acr_shadow.raw
echo "Date: Tue Aug 11 00:00:00  2026" >> acr_shadow.raw
echo "Plotname: Operating Point" >> acr_shadow.raw
echo "Option: acrlanded=yes curaccuracy=liberal" >> acr_shadow.raw
echo "Flags: real" >> acr_shadow.raw
echo "No. Variables: 2" >> acr_shadow.raw
echo "No. Points: 1" >> acr_shadow.raw
echo "Variables:" >> acr_shadow.raw
echo " 0 v(1) voltage" >> acr_shadow.raw
echo " 1 out voltage" >> acr_shadow.raw
echo "Values:" >> acr_shadow.raw
echo " 0 3.0" >> acr_shadow.raw
echo "1.0" >> acr_shadow.raw
load acr_shadow.raw
set acc_same = 99
strcmp acc_same "$acrlanded" "yes"
if $acc_same <> 0
  echo "ERROR: the test is broken, the Option: line of the raw file did not arrive"
  quit 1
end
let const.acc_def = 1
let const.acc_def = $?curaccuracy
if not (const.acc_def < 0.5)
  echo "ERROR: no circuit is loaded and a raw file defines curaccuracy"
  quit 1
end
* 'set' without arguments lists the names of that environment and reads
* each (accuracy-listed.sp). A name that is not defined is no line of the
* listing, and the command says nothing about it.
set acc_want = none
set acc_what = "no circuit is loaded and a raw file names curaccuracy"
source accuracy-listed.sp
circbyline accuracy read: no option, the plot of a raw file is current
circbyline .include accuracy-rc.inc
circbyline .end
set acc_want = moderate
set acc_what = "a deck without the option and a raw file that says liberal"
source accuracy-word.sp
* and with a circuit the listing has the name, with the word of the preset
source accuracy-listed.sp

* --- a card
circbyline accuracy read: a card liberal
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal
circbyline .end
set acc_want = liberal
set acc_what = "a card accuracy=liberal"
source accuracy-word.sp

circbyline accuracy read: a card in capital letters
circbyline .include accuracy-rc.inc
circbyline .OPTIONS ACCURACY=CONSERVATIVE
circbyline .end
set acc_want = conservative
set acc_what = "a card ACCURACY=CONSERVATIVE"
source accuracy-word.sp

circbyline accuracy read: a card with braces
circbyline .include accuracy-rc.inc
circbyline .param g=1e-12
circbyline .options gmin={g} accuracy=liberal
circbyline .end
set acc_want = liberal
set acc_what = "a card with braces, accuracy=liberal"
source accuracy-word.sp

* --- the option command, set, capital letters
circbyline accuracy read: the option command
circbyline .include accuracy-rc.inc
circbyline .end
option accuracy=conservative
set acc_want = conservative
set acc_what = "option accuracy=conservative"
source accuracy-word.sp
option accuracy=moderate
set acc_want = moderate
set acc_what = "option accuracy=conservative, then option accuracy=moderate"
source accuracy-word.sp
set accuracy=liberal
set acc_want = liberal
set acc_what = "set accuracy=liberal"
source accuracy-word.sp
option ACCURACY=Conservative
set acc_want = conservative
set acc_what = "option ACCURACY=Conservative"
source accuracy-word.sp
set accuracy=LIBERAL
set acc_want = liberal
set acc_what = "set accuracy=LIBERAL"
source accuracy-word.sp

* --- a word that is refused: the word before it
option accuracy=fast
set acc_want = liberal
set acc_what = "option accuracy=liberal, then option accuracy=fast"
source accuracy-word.sp

circbyline accuracy read: a card conservative, a word that is refused
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
option accuracy=fast
set acc_want = conservative
set acc_what = "a card accuracy=conservative, then option accuracy=fast"
source accuracy-word.sp

circbyline accuracy read: a word that is refused, on a card
circbyline .include accuracy-rc.inc
circbyline .options accuracy=fast
circbyline .end
set acc_want = moderate
set acc_what = "a card accuracy=fast"
source accuracy-word.sp

* --- reset: the word of the deck
circbyline accuracy read: a card conservative, reset
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
option accuracy=liberal
set acc_want = liberal
set acc_what = "a card accuracy=conservative, then option accuracy=liberal"
source accuracy-word.sp
reset
set acc_want = conservative
set acc_what = "a card accuracy=conservative, option accuracy=liberal and reset"
source accuracy-word.sp

circbyline accuracy read: no option, reset
circbyline .include accuracy-rc.inc
circbyline .end
option accuracy=liberal
reset
set acc_want = moderate
set acc_what = "a deck without the option, option accuracy=liberal and reset"
source accuracy-word.sp

* --- two circuits, each its own
* setcirc counts from the circuit that was loaded last.
circbyline accuracy read: the first of two, a card conservative
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
circbyline accuracy read: the second of two, no option
circbyline .include accuracy-rc.inc
circbyline .end
option accuracy=liberal
set acc_want = liberal
set acc_what = "the second of two circuits, option accuracy=liberal"
source accuracy-word.sp
setcirc 2
set acc_want = conservative
set acc_what = "the first of two circuits, a card accuracy=conservative"
source accuracy-word.sp
option accuracy=moderate
set acc_want = moderate
set acc_what = "the first of two circuits, option accuracy=moderate"
source accuracy-word.sp
setcirc 1
set acc_want = liberal
set acc_what = "the second of two circuits, after an option command for the first"
source accuracy-word.sp
setcirc 2
set acc_want = moderate
set acc_what = "the first of two circuits again"
source accuracy-word.sp

* --- it cannot be written, and a card does not answer for the name
circbyline accuracy read: not written
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
set curaccuracy=liberal
set acc_want = conservative
set acc_what = "a card accuracy=conservative, then set curaccuracy=liberal"
source accuracy-word.sp
option curaccuracy=liberal
set acc_want = conservative
set acc_what = "a card accuracy=conservative, then option curaccuracy=liberal"
source accuracy-word.sp
unset curaccuracy
set acc_want = conservative
set acc_what = "a card accuracy=conservative, then unset curaccuracy"
source accuracy-word.sp

circbyline accuracy read: a card that names the variable
circbyline .include accuracy-rc.inc
circbyline .options curaccuracy=liberal
circbyline .end
set acc_want = moderate
set acc_what = "a card curaccuracy=liberal"
source accuracy-word.sp

* --- what it is for: liberal for one transient, and the option put back
set acc_before = "$curplot"

* the transients that are compared with: each deck by itself
circbyline accuracy read: a card conservative, by itself
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
tran 1 200
source accuracy-ran.sp
set r_card = "$curplot"

circbyline accuracy read: no option, by itself
circbyline .include accuracy-rc.inc
circbyline .end
tran 1 200
source accuracy-ran.sp
set r_none = "$curplot"

set acc_a = "$r_card"
set acc_b = "$r_none"
set acc_what = "tran 1 200: a card accuracy=conservative, and no option"
source accuracy-differ.sp

* the deck with a card
circbyline accuracy read: a card conservative, liberal for one transient
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
set acc_kept = none
set acc_kept = $curaccuracy
option accuracy=liberal
tran 1 200
source accuracy-ran.sp
set r_card_lib = "$curplot"
option accuracy=$acc_kept
set acc_want = conservative
set acc_what = "a card accuracy=conservative, a transient under liberal, and the option put back"
source accuracy-word.sp
tran 1 200
source accuracy-ran.sp
set r_card_back = "$curplot"

set acc_a = "$r_card_lib"
set acc_b = "$r_card"
set acc_what = "a card accuracy=conservative, tran 1 200: under option accuracy=liberal, and by itself"
source accuracy-differ.sp
set acc_a = "$r_card_back"
set acc_b = "$r_card"
set acc_what = "a card accuracy=conservative, tran 1 200: behind a transient under liberal with the option put back, and by itself"
source accuracy-equal.sp

* the deck without the option
circbyline accuracy read: no option, liberal for one transient
circbyline .include accuracy-rc.inc
circbyline .end
set acc_kept = none
set acc_kept = $curaccuracy
option accuracy=liberal
tran 1 200
source accuracy-ran.sp
set r_none_lib = "$curplot"
option accuracy=$acc_kept
set acc_want = moderate
set acc_what = "a deck without the option, a transient under liberal, and the option put back"
source accuracy-word.sp
tran 1 200
source accuracy-ran.sp
set r_none_back = "$curplot"

set acc_a = "$r_none_lib"
set acc_b = "$r_none"
set acc_what = "no option, tran 1 200: under option accuracy=liberal, and by itself"
source accuracy-differ.sp
set acc_a = "$r_none_back"
set acc_b = "$r_none"
set acc_what = "no option, tran 1 200: behind a transient under liberal with the option put back, and by itself"
source accuracy-equal.sp

* --- an option line of a command file that is read before the deck
* Such a line is kept for every circuit that is loaded later, so this part
* stands last.
source accuracy-init.sp
circbyline accuracy read: the command file, no option card
circbyline .include accuracy-rc.inc
circbyline .end
set acc_want = conservative
set acc_what = "option accuracy=conservative in a command file, a deck without the option"
source accuracy-word.sp

quit 0
