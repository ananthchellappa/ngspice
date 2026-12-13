* The option accuracy: a preset is the options it stands for, written out
*
* .options accuracy=conservative|moderate|liberal is a preset of the
* transient analysis (doc/claude/specs/accuracy.md). With r the RELTOL as
* it is set, 1e-3 here, and T = tstop - tstart:
*
*   conservative  RELTOL 0.1 r, method gear, and without a tmax on the
*                 .tran card the largest time step is min(tstep, T/100)
*   moderate      nothing: the run of a deck without the option
*   liberal       RELTOL 10 r but no more than 1e-2, and without a tmax on
*                 the card the largest time step is T/50, whatever tstep is
*
* So a deck with a preset has to take the steps of the same deck with
* these options and that tmax written out, and to have its values: the
* same number of rows, and the same number in every row of time and of
* v(out). Nothing is allowed for rounding. 0.1 times the 1e-3 of the
* default is the number that reltol=1e-4 is read as, and the transient is
* 200 s long, so that T/50 and T/100 are 4 and 2 (accuracy-rc.inc).
*
* Two .tran cards are used, because each shows one half of the rule of
* the largest time step:
*
*   .tran 5 200   tstep is above T/50. Today the largest step is T/50 = 4.
*                 conservative has T/100 = 2, liberal 4.
*   .tran 1 200   tstep is below T/100. Today the largest step is tstep.
*                 conservative keeps tstep = 1, liberal has T/50 = 4.
*
* and a third one, .tran 5 250 50 and .tran 1 250 50, has a tstart: T is
* 200 there too, and 250/100 and 250/50 would be other steps.
*
* The runs with the options written out come first. Before a preset is
* compared with them they are compared with each other: every one of them
* has another number of rows than the run without options, the
* conservative one another number than the same run with the largest step
* of today, and the liberal one another number than the same run with the
* tstep limit. A preset that did nothing, or half of what it stands for,
* would otherwise pass.
*
* The last part starts the transient with the tran command. Such an
* analysis runs on a copy of the options of the circuit (CKTnewTask), and
* a preset that the copy left out would be lost there.
*
* It fails on a ngspice without the option: an option card with a word
* that is no option is read without a message, the run is the one of
* today, and the first comparison of a conservative deck ends with
* "have not the same number of rows".
*
* Every check is fail-fast with 'quit 1'. accuracy-ran.sp holds that each
* analysis left a plot of its own, accuracy-equal.sp and accuracy-differ.sp
* compare two plots; the names of the plots are kept in variables.

set prompt = ""
set num_threads = 1
let acc_rows = 0
let acc_c = 0
set acc_before = "$curplot"

* --- the runs of today: no option
circbyline accuracy: no option, tran 5 200
circbyline .include accuracy-rc.inc
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set r_mod5 = "$curplot"

circbyline accuracy: no option, tran 1 200
circbyline .include accuracy-rc.inc
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set r_mod1 = "$curplot"

* --- conservative, written out
circbyline accuracy: reltol=1e-4 method=gear, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_cons5 = "$curplot"

circbyline accuracy: reltol=1e-4 method=gear, tran 1 200 0 1
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 1 200 0 1
circbyline .end
run
source accuracy-ran.sp
set r_cons1 = "$curplot"

circbyline accuracy: reltol=1e-4 method=gear, tran 5 250 50 2
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 5 250 50 2
circbyline .end
run
source accuracy-ran.sp
set r_conss = "$curplot"

* --- liberal, written out
circbyline accuracy: reltol=1e-2, tran 5 200 0 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2
circbyline .tran 5 200 0 4
circbyline .end
run
source accuracy-ran.sp
set r_lib5 = "$curplot"

circbyline accuracy: reltol=1e-2, tran 1 200 0 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2
circbyline .tran 1 200 0 4
circbyline .end
run
source accuracy-ran.sp
set r_lib1 = "$curplot"

circbyline accuracy: reltol=1e-2, tran 1 250 50 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2
circbyline .tran 1 250 50 4
circbyline .end
run
source accuracy-ran.sp
set r_libs = "$curplot"

* --- the runs that are compared with are not each other
set acc_a = "$r_cons5"
set acc_b = "$r_mod5"
set acc_what = "tran 5 200: conservative written out, and no option"
source accuracy-differ.sp
set acc_a = "$r_cons1"
set acc_b = "$r_mod1"
set acc_what = "tran 1 200: conservative written out, and no option"
source accuracy-differ.sp
set acc_a = "$r_lib5"
set acc_b = "$r_mod5"
set acc_what = "tran 5 200: liberal written out, and no option"
source accuracy-differ.sp
set acc_a = "$r_lib1"
set acc_b = "$r_mod1"
set acc_what = "tran 1 200: liberal written out, and no option"
source accuracy-differ.sp

* conservative written out, but with the largest step of today, T/50
circbyline accuracy: reltol=1e-4 method=gear, tran 5 200 0 4
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-4 method=gear
circbyline .tran 5 200 0 4
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$r_cons5"
set acc_b = "$curplot"
set acc_what = "tran 5 200, reltol=1e-4 method=gear: a largest step of 2, and of 4"
source accuracy-differ.sp

* liberal written out, but with the tstep limit of today
circbyline accuracy: reltol=1e-2, tran 1 200
circbyline .include accuracy-rc.inc
circbyline .options reltol=1e-2
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$r_lib1"
set acc_b = "$curplot"
set acc_what = "tran 1 200, reltol=1e-2: a largest step of 4, and of tstep"
source accuracy-differ.sp

* --- moderate is the run of today
circbyline accuracy: moderate, tran 5 200
circbyline .include accuracy-rc.inc
circbyline .options accuracy=moderate
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_mod5"
set acc_what = "tran 5 200: accuracy=moderate, and no option"
source accuracy-equal.sp

circbyline accuracy: moderate, tran 1 200
circbyline .include accuracy-rc.inc
circbyline .options accuracy=moderate
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_mod1"
set acc_what = "tran 1 200: accuracy=moderate, and no option"
source accuracy-equal.sp

* --- conservative
circbyline accuracy: conservative, tran 5 200
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "tran 5 200: accuracy=conservative, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp

circbyline accuracy: conservative, tran 1 200
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons1"
set acc_what = "tran 1 200: accuracy=conservative, and reltol=1e-4 method=gear with tmax 1"
source accuracy-equal.sp

circbyline accuracy: conservative, tran 5 250 50
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .tran 5 250 50
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_conss"
set acc_what = "tran 5 250 50: accuracy=conservative, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp

* --- liberal
circbyline accuracy: liberal, tran 5 200
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib5"
set acc_what = "tran 5 200: accuracy=liberal, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: liberal, tran 1 200
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib1"
set acc_what = "tran 1 200: accuracy=liberal, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: liberal, tran 1 250 50
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal
circbyline .tran 1 250 50
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_libs"
set acc_what = "tran 1 250 50: accuracy=liberal, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

* --- the transient started with the tran command
circbyline accuracy: conservative, the tran command
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
tran 5 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons5"
set acc_what = "the command tran 5 200: accuracy=conservative, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp
tran 1 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons1"
set acc_what = "the command tran 1 200: accuracy=conservative, and reltol=1e-4 method=gear with tmax 1"
source accuracy-equal.sp

circbyline accuracy: liberal, the tran command
circbyline .include accuracy-rc.inc
circbyline .options accuracy=liberal
circbyline .end
tran 1 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib1"
set acc_what = "the command tran 1 200: accuracy=liberal, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: moderate, the tran command
circbyline .include accuracy-rc.inc
circbyline .options accuracy=moderate
circbyline .end
tran 1 200
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_mod1"
set acc_what = "the command tran 1 200: accuracy=moderate, and no option"
source accuracy-equal.sp

quit 0
