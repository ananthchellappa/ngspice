* $simparam$str("cwd") is the working directory of ngspice when the
* circuit is set up, and follows the command cd in the next analysis
*
* simstr_compact.osdi is simstr.va compiled without '-s'. The output dir
* of its module simstr is 1 where the string "cwd" is the parameter
* dir_is, and 2 more where the parameter pdir is, whose default is
* $simparam$str("cwd") and is computed when the model is set up: 3 where
* the simulator says the directory that the deck names, in an evaluation
* and in the setup.
*
* The directory a test runs in is not known when it is written. So the
* circuits are given line by line, with 'circbyline', and the directory is
* put into the line of the instance: a command in backquotes is run by the
* shell and what it prints stands in its place, and 'pwd -P' prints the
* directory without symbolic links in it, which is what the C library
* tells ngspice. A directory with a blank in its name would arrive as two
* words: the test fails there.
*
*   1  the circuit names the directory the test runs in, and has 3
*   2  a transient of that circuit is stopped behind five timepoints,
*      and resumed after 'cd /'. It has 3 at every timepoint, those
*      behind the stop as well: the directory is read when a circuit is
*      set up and not in an evaluation, and a run that is resumed is not
*      set up again.
*   3  the same circuit has 0 in a new analysis: every setup of a circuit
*      reads the directory
*   4  a second circuit, which names "/", has 3
*
* On a ngspice that hands a module no strings the model ends the first
* analysis: "unknown $simparam_str" and the name.
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi simstr_compact.osdi
let c = 1

set here = `pwd -P`
set d = 99
strcmp d "$here" ""
if $d eq 0
  echo "ERROR: 'pwd -P' in backquotes gave nothing, the directory of the test is not known"
  quit 1
end

* --- 1: the directory the test runs in
circbyline * tests/osdi: the string cwd, the directory of the test
circbyline vin drive 0 dc 1
circbyline rd dir 0 1k
circbyline .model ms simstr
circbyline N1 drive 0 0 0 dir 0 0 ms iname="n1" dir_is="$here"
circbyline .end
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 1: the operating point analysis left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(dir) - 3)
if not (const.c < 1e-9)
  print v(dir)
  echo "ERROR: 1: expected v(dir) = 3: 1 for cwd in an evaluation and 2 for cwd as the default of a parameter, each the directory the test runs in, $here (off by $&const.c)"
  quit 1
end

* --- 2: a transient that is stopped, and resumed in another directory
stop after 5
set before = "$curplot"
tran 1u 20u
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 2: the transient left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(length(time) - 5)
if not (const.c < 0.5)
  echo "ERROR: 2: 'stop after 5' did not stop the transient behind five timepoints"
  quit 1
end
cd /
resume
let const.c = 1
let const.c = vecmax(abs(v(dir) - 3))
if not (const.c < 1e-9)
  print v(dir)
  echo "ERROR: 2: expected v(dir) = 3 at every timepoint of a transient that was resumed after 'cd /': the directory of the setup (off by $&const.c)"
  quit 1
end
if not (length(time) > 10)
  echo "ERROR: 2: the transient that was resumed has ten timepoints or fewer, it did not go on"
  quit 1
end
delete all

* --- 3: the same circuit, in a new analysis
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 3: the operating point analysis left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(dir))
if not (const.c < 1e-9)
  print v(dir)
  echo "ERROR: 3: expected v(dir) = 0 after 'cd /': cwd is no longer the directory that the circuit names (off by $&const.c)"
  quit 1
end

* --- 4: a circuit that names the new directory
circbyline * tests/osdi: the string cwd, the root directory
circbyline vin drive 0 dc 1
circbyline rd dir 0 1k
circbyline .model ms simstr
circbyline N1 drive 0 0 0 dir 0 0 ms iname="n1" dir_is="/"
circbyline .end
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 4: the operating point analysis left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(dir) - 3)
if not (const.c < 1e-9)
  print v(dir)
  echo "ERROR: 4: expected v(dir) = 3 after 'cd /' for a circuit that names /: 1 for cwd in an evaluation and 2 for cwd as the default of a parameter (off by $&const.c)"
  quit 1
end

echo "INFO: cwd was the directory of the test, and the root directory after cd, in an evaluation and as the default of a parameter"
quit 0
