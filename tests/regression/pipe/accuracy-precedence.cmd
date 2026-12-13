* The option accuracy beside other options: what wins, by every route
*
* A preset (accuracy-preset.cmd, doc/claude/specs/accuracy.md) changes
* three things of a transient: RELTOL, the method, and the largest time
* step when the .tran card gives none. This file holds what it does when
* the deck or the user has set one of them:
*
*   method   a method that was given stays: conservative with method=trap
*            is trapezoidal, liberal with method=gear is gear.
*   RELTOL   is scaled whatever was set. liberal with reltol=1e-4 is 1e-3;
*            with reltol=5e-2 it is 5e-2, because liberal never tightens
*            and its 1e-2 is a cap of the scaling only; conservative with
*            reltol=1e-2 is 1e-3.
*   tmax     a tmax on the .tran card stays, below or above what the
*            preset would have taken.
*   the variable nostepsizelimit, which drops the tstep limit today, drops
*            it under conservative too: the largest step is T/100.
*
* and that none of this depends on where the option stands or on the way
* it came:
*
*   - before or behind the other option on one card, and on a card of its
*     own before or behind the other card;
*   - on a card with an expression in braces. Such a card is not taken out
*     of the deck with the other option cards; the parser of the circuit
*     reads it (INPdoOpts). The cards it is compared with go the same way;
*   - typed with the option command, or with set, after the deck is loaded,
*     for a transient started by run and one started by the tran command.
*     The second runs on a copy of the options (CKTnewTask), which has to
*     carry the preset and the mark that a method was given;
*   - as an option line of a command file that is read before the deck, as
*     the init files are (accuracy-init.sp). Such a line is kept for every
*     circuit that is loaded later, so this part stands last.
*
* The last accuracy that is given is the one that holds: of two cards the
* later one, and of a card and the option command the command. (Two on one
* card are not held here. The reader of the option cards hands the options
* of a card on from the last to the first, any option, so there the first
* one holds.) A later accuracy=moderate brings
* the run of today back, and reset, which builds the circuit from the deck
* again, has the preset of the deck. A word that is none of the three is
* refused (tests/regression/exitstatus/accuracy-bad-word.cir has the
* message), the preset stays as it was and the run goes on. The words are
* taken in any case: the option command hands on what was typed.
*
* As in accuracy-preset.cmd a run with a preset is compared with the same
* deck with the options written out: the same number of rows, and the same
* number in every row of time and of v(out). The runs that are compared
* with are held to be different from each other first.
*
* It fails on a ngspice without the option at the first comparison: the
* deck with accuracy=conservative method=trap is run with the tolerance of
* today, "have not the same number of rows".

set prompt = ""
set num_threads = 1
let acc_rows = 0
let acc_c = 0
set acc_before = "$curplot"

* --- the runs that are compared with: the options written out
circbyline accuracy: no option, tran 5 200
circbyline .include accuracy-rc.inc
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set r_mod5 = "$curplot"

circbyline accuracy: reltol=1e-4 method=gear, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_cons5 = "$curplot"

circbyline accuracy: reltol=1e-4 method=trap, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=trap
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_ctrap5 = "$curplot"

circbyline accuracy: reltol=1e-3 method=gear, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-3 method=gear
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_c3 = "$curplot"

circbyline accuracy: reltol=1e-4 method=gear, tran 5 200 0 8
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 5 200 0 8
circbyline .end
run
source accuracy-ran.sp
set r_ctmax = "$curplot"

circbyline accuracy: reltol=1e-4 method=gear, tran 1 200 0 1
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 1 200 0 1
circbyline .end
run
source accuracy-ran.sp
set r_cons1 = "$curplot"

circbyline accuracy: reltol=1e-4 method=gear, tran 1 200 0 2
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 1 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_cons1n = "$curplot"

circbyline accuracy: reltol=1e-2, tran 1 200 0 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2
circbyline .tran 1 200 0 4
circbyline .end
run
source accuracy-ran.sp
set r_lib1 = "$curplot"

circbyline accuracy: reltol=1e-2 method=gear, tran 1 200 0 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2 method=gear
circbyline .tran 1 200 0 4
circbyline .end
run
source accuracy-ran.sp
set r_lgear1 = "$curplot"

circbyline accuracy: reltol=1e-3, tran 1 200 0 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-3
circbyline .tran 1 200 0 4
circbyline .end
run
source accuracy-ran.sp
set r_l3 = "$curplot"

circbyline accuracy: reltol=5e-2, tran 1 200 0 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=5e-2
circbyline .tran 1 200 0 4
circbyline .end
run
source accuracy-ran.sp
set r_l5e2 = "$curplot"

circbyline accuracy: reltol=1e-2, tran 1 200 0 0.5
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2
circbyline .tran 1 200 0 0.5
circbyline .end
run
source accuracy-ran.sp
set r_ltmax = "$curplot"

* the same two conservative decks on a card with braces
circbyline accuracy: braces, reltol=1e-4 method=gear, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline .param g=1e-12
circbyline .options gmin={g} reltol=1e-4 method=gear
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_cons5b = "$curplot"

circbyline accuracy: braces, reltol=1e-4 method=trap, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline .param g=1e-12
circbyline .options gmin={g} reltol=1e-4 method=trap
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_ctrap5b = "$curplot"

* --- the runs that are compared with are not each other
set acc_a = "$r_mod5"
set acc_b = "$r_cons5"
set acc_what = "tran 5 200: no option, and conservative written out"
source accuracy-differ.sp
set acc_a = "$r_ctrap5"
set acc_b = "$r_cons5"
set acc_what = "tran 5 200 0 2, reltol=1e-4: trap, and gear"
source accuracy-differ.sp
set acc_a = "$r_c3"
set acc_b = "$r_cons5"
set acc_what = "tran 5 200 0 2, method=gear: reltol=1e-3, and 1e-4"
source accuracy-differ.sp
set acc_a = "$r_ctmax"
set acc_b = "$r_cons5"
set acc_what = "tran 5 200, reltol=1e-4 method=gear: tmax 8, and 2"
source accuracy-differ.sp
set acc_a = "$r_cons1n"
set acc_b = "$r_cons1"
set acc_what = "tran 1 200, reltol=1e-4 method=gear: tmax 2, and 1"
source accuracy-differ.sp
set acc_a = "$r_lgear1"
set acc_b = "$r_lib1"
set acc_what = "tran 1 200 0 4, reltol=1e-2: gear, and trap"
source accuracy-differ.sp
set acc_a = "$r_l3"
set acc_b = "$r_lib1"
set acc_what = "tran 1 200 0 4: reltol=1e-3, and 1e-2"
source accuracy-differ.sp
set acc_a = "$r_l5e2"
set acc_b = "$r_lib1"
set acc_what = "tran 1 200 0 4: reltol=5e-2, and 1e-2"
source accuracy-differ.sp
set acc_a = "$r_ltmax"
set acc_b = "$r_lib1"
set acc_what = "tran 1 200, reltol=1e-2: tmax 0.5, and 4"
source accuracy-differ.sp
set acc_a = "$r_ctrap5b"
set acc_b = "$r_cons5b"
set acc_what = "braces, tran 5 200 0 2, reltol=1e-4: trap, and gear"
source accuracy-differ.sp

* --- a method that was given stays
circbyline accuracy: conservative method=trap
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative method=trap
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "accuracy=conservative method=trap, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

circbyline accuracy: method=trap conservative
circbyline .include accuracy-rc.inc
circbyline .options method=trap accuracy=conservative
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "method=trap accuracy=conservative, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

circbyline accuracy: conservative, and method=trap on the card behind
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .options method=trap
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "a card accuracy=conservative before a card method=trap, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

circbyline accuracy: method=trap, and conservative on the card behind
circbyline .include accuracy-rc.inc
circbyline .options method=trap
circbyline .options accuracy=conservative
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "a card method=trap before a card accuracy=conservative, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

circbyline accuracy: liberal method=gear
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal method=gear
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lgear1"
set acc_what = "accuracy=liberal method=gear, and reltol=1e-2 method=gear with tmax 4"
source accuracy-equal.sp

* --- RELTOL is scaled whatever was set
circbyline accuracy: liberal reltol=1e-4
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal reltol=1e-4
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_l3"
set acc_what = "accuracy=liberal reltol=1e-4, and reltol=1e-3 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: reltol=1e-4 liberal
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 accuracy=liberal
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_l3"
set acc_what = "reltol=1e-4 accuracy=liberal, and reltol=1e-3 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: liberal reltol=5e-2
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal reltol=5e-2
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_l5e2"
set acc_what = "accuracy=liberal reltol=5e-2, and reltol=5e-2 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: reltol=5e-2 liberal
circbyline .include accuracy-rc.inc
circbyline .options reltol=5e-2 accuracy=liberal
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_l5e2"
set acc_what = "reltol=5e-2 accuracy=liberal, and reltol=5e-2 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: reltol=1e-2 conservative
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2 accuracy=conservative
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_c3"
set acc_what = "reltol=1e-2 accuracy=conservative, and reltol=1e-3 method=gear with tmax 2"
source accuracy-equal.sp

* --- a tmax on the card stays
circbyline accuracy: liberal, tran 1 200 0 0.5
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal
circbyline .tran 1 200 0 0.5
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ltmax"
set acc_what = "tran 1 200 0 0.5: accuracy=liberal, and reltol=1e-2"
source accuracy-equal.sp

circbyline accuracy: conservative, tran 5 200 0 8
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .tran 5 200 0 8
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctmax"
set acc_what = "tran 5 200 0 8: accuracy=conservative, and reltol=1e-4 method=gear"
source accuracy-equal.sp

* --- nostepsizelimit drops the tstep limit under conservative too
set nostepsizelimit
circbyline accuracy: conservative, nostepsizelimit, tran 1 200
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons1n"
set acc_what = "nostepsizelimit, tran 1 200: accuracy=conservative, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp
unset nostepsizelimit
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons1"
set acc_what = "nostepsizelimit unset, tran 1 200: accuracy=conservative, and reltol=1e-4 method=gear with tmax 1"
source accuracy-equal.sp

* --- a card with braces
circbyline accuracy: braces, conservative
circbyline .include accuracy-rc.inc
circbyline .param g=1e-12
circbyline .options accuracy=conservative gmin={g}
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5b"
set acc_what = "braces: accuracy=conservative, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp

circbyline accuracy: braces, method=trap conservative
circbyline .include accuracy-rc.inc
circbyline .param g=1e-12
circbyline .options gmin={g} method=trap accuracy=conservative
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5b"
set acc_what = "braces: method=trap accuracy=conservative, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

circbyline accuracy: conservative, and method=trap on a card with braces
circbyline .include accuracy-rc.inc
circbyline .param g=1e-12
circbyline .options accuracy=conservative
circbyline .options gmin={g} method=trap
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5b"
set acc_what = "a card accuracy=conservative and a card with braces method=trap, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

* --- the option command, after the deck is loaded
circbyline accuracy: the option command
circbyline .include accuracy-rc.inc
circbyline .tran 5 200
circbyline .end
option accuracy=conservative
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "option accuracy=conservative and run, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp
tran 5 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "option accuracy=conservative and tran 5 200, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp
option method=trap
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "option accuracy=conservative, option method=trap and run, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp
tran 5 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "option accuracy=conservative, option method=trap and tran 5 200, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

circbyline accuracy: a card method=trap, the option command
circbyline .include accuracy-rc.inc
circbyline .options method=trap
circbyline .end
option accuracy=conservative
tran 5 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "a card method=trap, option accuracy=conservative and tran 5 200, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

circbyline accuracy: the option command, both on one line
circbyline .include accuracy-rc.inc
circbyline .end
option method=trap accuracy=conservative
tran 5 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "option method=trap accuracy=conservative and tran 5 200, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

* --- set
circbyline accuracy: set
circbyline .include accuracy-rc.inc
circbyline .tran 1 200
circbyline .end
set accuracy=liberal
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib1"
set acc_what = "set accuracy=liberal and run, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

* --- the words in any case
circbyline accuracy: the option command, capital letters
circbyline .include accuracy-rc.inc
circbyline .tran 1 200
circbyline .end
option ACCURACY=Liberal
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib1"
set acc_what = "option ACCURACY=Liberal and run, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

* --- the accuracy of the later card holds
circbyline accuracy: a card liberal, then a card conservative
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal
circbyline .options accuracy=conservative
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "a card accuracy=liberal before a card accuracy=conservative, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp

circbyline accuracy: a card conservative, then a card liberal
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .options accuracy=liberal
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib1"
set acc_what = "a card accuracy=conservative before a card accuracy=liberal, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

* --- a later moderate, a reset, and a word that is none of the three
circbyline accuracy: conservative, then the option command
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .tran 5 200
circbyline .end
option accuracy=fast
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "a card accuracy=conservative and option accuracy=fast, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp
option accuracy=moderate
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_mod5"
set acc_what = "a card accuracy=conservative and option accuracy=moderate, and no option"
source accuracy-equal.sp
reset
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "a card accuracy=conservative, option accuracy=moderate and reset, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp

circbyline accuracy: a word that is none of the three, on a card
circbyline .include accuracy-rc.inc
circbyline .options accuracy=fast
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_mod5"
set acc_what = "a card accuracy=fast, and no option"
source accuracy-equal.sp

* --- an option line of a command file that is read before the deck
source accuracy-init.sp
circbyline accuracy: the command file, no option card
circbyline .include accuracy-rc.inc
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "option accuracy=conservative in a command file, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp

circbyline accuracy: the command file, a card method=trap
circbyline .include accuracy-rc.inc
circbyline .options method=trap
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_ctrap5"
set acc_what = "option accuracy=conservative in a command file and a card method=trap, and reltol=1e-4 method=trap with tmax 2"
source accuracy-equal.sp

quit 0
