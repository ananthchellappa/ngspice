* The option accuracy and a code model: TRTOL is 1 with every preset
*
* A circuit with a code model of XSPICE (an 'A' device) is run with
* TRTOL = 1 whatever is set: CKTdoJob() brings it down from the 7 of the
* default at the start of every analysis, "Reducing trtol to 1 for xspice
* 'A' devices", and only the variable xtrtol puts another value in its
* place. A preset of the option accuracy (accuracy-preset.cmd,
* doc/claude/specs/accuracy.md) leaves TRTOL alone, so that rule has to
* hold under each of them.
*
* The circuit is accuracy-rc.inc with a gain block behind it. As in
* accuracy-preset.cmd a deck with a preset is compared with the same deck
* with the options written out, row by row and without anything allowed
* for rounding. Both are run with TRTOL = 1 if the rule holds. That the
* comparison can tell is held first: the decks with the options written
* out are run once more with 'set xtrtol = 7', which is the TRTOL they
* would have without the rule, and each has another number of rows then.
*
* It fails on a ngspice without the option: the deck with
* accuracy=conservative is run with the tolerance of today, "have not the
* same number of rows".

set prompt = ""
set num_threads = 1

* Without XSPICE there is no code model and no such rule. The pipe suite
* is not gated on --enable-xspice, so the test gates itself.
let have_xspice = 0
if $?xspice_enabled
  let have_xspice = 1
end
if have_xspice < 1
  echo "INFO: ngspice built without XSPICE - no code model, no rule for TRTOL"
  quit 0
end

* tests/bin/spinit, which the pipe suite uses, loads no code models, so
* the one that is needed is loaded here from the build tree. The tests run
* with the build directory tests/regression/pipe as working directory, in
* a build in the source tree and in one outside it, so the .cm files sit
* three levels up. Not to find it is a failure, not a skip: XSPICE is
* enabled, so the file exists, and a 'quit 0' here would make a pass of a
* test that has checked nothing.
set cmdir = "../../../src/xspice/icm"
set silent_fileio
let have_cm = 0
fopen fh "$cmdir/analog/analog.cm"
if $fh >= 0
  fclose $fh
  let have_cm = 1
end
unset silent_fileio
if have_cm < 1
  echo "ERROR: XSPICE is enabled but there is no analog.cm under $cmdir"
  quit 1
end
codemodel $cmdir/analog/analog.cm

let acc_rows = 0
let acc_c = 0
set acc_before = "$curplot"

* --- the options written out, TRTOL by the rule
circbyline accuracy: code model, no option, tran 5 200
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set r_mod = "$curplot"

circbyline accuracy: code model, reltol=1e-4 method=gear, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .options reltol=1e-4 method=gear
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set r_cons = "$curplot"

circbyline accuracy: code model, reltol=1e-2, tran 1 200 0 4
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .options reltol=1e-2
circbyline .tran 1 200 0 4
circbyline .end
run
source accuracy-ran.sp
set r_lib = "$curplot"

* --- the same three with the TRTOL of the default: not the same runs
set xtrtol = 7
circbyline accuracy: code model, xtrtol=7, no option, tran 5 200
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_mod"
set acc_what = "code model, no option: TRTOL 7, and the TRTOL of the rule"
source accuracy-differ.sp

circbyline accuracy: code model, xtrtol=7, reltol=1e-4 method=gear, tran 5 200 0 2
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .options reltol=1e-4 method=gear
circbyline .tran 5 200 0 2
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons"
set acc_what = "code model, conservative written out: TRTOL 7, and the TRTOL of the rule"
source accuracy-differ.sp

circbyline accuracy: code model, xtrtol=7, reltol=1e-2, tran 1 200 0 4
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .options reltol=1e-2
circbyline .tran 1 200 0 4
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib"
set acc_what = "code model, liberal written out: TRTOL 7, and the TRTOL of the rule"
source accuracy-differ.sp
unset xtrtol

* --- the presets
circbyline accuracy: code model, conservative, tran 5 200
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .options accuracy=conservative
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_cons"
set acc_what = "code model: accuracy=conservative, and reltol=1e-4 method=gear with tmax 2"
source accuracy-equal.sp

circbyline accuracy: code model, liberal, tran 1 200
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .options accuracy=liberal
circbyline .tran 1 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_lib"
set acc_what = "code model: accuracy=liberal, and reltol=1e-2 with tmax 4"
source accuracy-equal.sp

circbyline accuracy: code model, moderate, tran 5 200
circbyline .include accuracy-rc.inc
circbyline a1 out buf gblk
circbyline rb buf 0 1k
circbyline .model gblk gain(gain=1)
circbyline .options accuracy=moderate
circbyline .tran 5 200
circbyline .end
run
source accuracy-ran.sp
set acc_a = "$curplot"
set acc_b = "$r_mod"
set acc_what = "code model: accuracy=moderate, and no option"
source accuracy-equal.sp

quit 0
