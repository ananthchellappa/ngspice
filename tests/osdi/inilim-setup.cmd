* $simparam("iniLim") is 0 where a module is set up, whatever analysis ran
* before, and 1 in the evaluation that starts the iterations of an analysis
*
* iniLim says that the iterations of a point start from nothing: the
* loader gives 1 for it in a load of the mode MODEINITJCT and 0 in every
* other one. A module can also ask for it where its set-up code runs: in
* the first value of a variable, and in an analog initial block. No
* iteration runs there, and the set-up of an analysis comes before the
* analysis has a mode: the mode of the circuit is then what the analysis
* before has left. A DC sweep leaves MODEINITJCT. A loader that takes the
* value of a set-up from the mode gives a module 1 behind a sweep and 0
* behind another analysis, so that one deck has two results by what ran
* in front of it (doc/codex/issues/0139).
*
* inilim.cir has n1, inilim of inilim_compact.osdi, which keeps nothing
* and has x as the first value of a variable, and n2, inilimkeep of
* inilimkeep_hs.osdi, which reads x in its analog initial block and keeps
* it: a timer assigns 3 to it at 2 ns of a transient. Such a module has
* its set-up code called once more where an analysis starts and where a
* DC sweep starts. Both are (2 + x) mS behind 1 kOhm, so the voltage at a
* and at b says what x is, and both print x and what the same call gives
* in the evaluation with $debug, which prints in every iteration.
*
* Eight analyses, with Sparse and with KLU, on one thread:
*   0  op                  3  dc v1 1 2 0.5     6  dc v1 1 2 0.5
*   1  dc v1 1 2 0.5       4  tran 0.5n 4n      7  run, the .dc card of
*   2  op                  5  tran 0.5n 4n         the deck, behind reset
* What is held for each of them:
*   - x of both modules is 0 at the first row: the set-up was given 0. A
*     loader that reads the mode has 1 for n1 in 2 and 4, behind a sweep,
*     and for n2 in 1, 2, 3, 6 and 7, where a sweep starts and behind one;
*   - x of n1 is 0 at the last row as well, and x of n2 is 0 there in an
*     op and a sweep and 3 in a transient: the module keeps it, and the
*     next analysis starts with what the set-up is given, not with the 3;
*   - of the lines of $debug of each module the first has "call=1", every
*     other one "call=0", and there is one of these at least: the
*     evaluations are given what the mode says, as before.
*
* The lines are counted in what the run has printed so far, see
* setup-once-tran.cmd: run by hand, the standard output has to be a file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi inilim_compact.osdi
osdi inilimkeep_hs.osdi

* defined before the first analysis, each with a value that fails
* per analysis: the rows, and x of n1 (a) and of n2 (b) at the first and
* at the last row
let rows = vector(16) - 1000
let afirst = vector(16) + 1000
let alast = vector(16) + 1000
let bfirst = vector(16) + 1000
let blast = vector(16) + 1000
* per analysis and module: the lines of $debug with call=1, with call=0
* and with neither, and whether the first line has call=1
let ones = vector(32) - 1000
let zeros = vector(32) - 1000
let other = vector(32) + 1000
let lead = vector(32) - 1000
let sec = -1
let nall = 0

foreach solver sparse klu
  source inilim.cir
  option $solver
  foreach kind op dc op dc tran tran dc run
    let const.sec = const.sec + 1
    echo "MARK $&const.sec"
    set before = "$curplot"
    set same = 1
    strcmp same "$kind" "op"
    if $same eq 0
      op
    end
    set same = 1
    strcmp same "$kind" "dc"
    if $same eq 0
      dc v1 1 2 0.5
    end
    set same = 1
    strcmp same "$kind" "tran"
    if $same eq 0
      tran 0.5n 4n
    end
    set same = 1
    strcmp same "$kind" "run"
    if $same eq 0
      reset
      option $solver
      run
    end
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver: the $kind that is analysis $&const.sec of this run left no plot"
      quit 1
    end
    let n = length(v(a))
    let const.rows[const.sec] = n
    let const.afirst[const.sec] = v(in)[0] / v(a)[0] - 3
    let const.alast[const.sec] = v(in)[n - 1] / v(a)[n - 1] - 3
    let const.bfirst[const.sec] = v(in)[0] / v(b)[0] - 3
    let const.blast[const.sec] = v(in)[n - 1] / v(b)[n - 1] - 3
  end
end
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the modules in the standard output of this run"
let const.ones = vector(32) * 0
let const.zeros = vector(32) * 0
let const.other = vector(32) * 0
let const.sec = -1
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the modules are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "MARK "
  if $hit eq 0
    strslice num "$line" 5 3
    let const.sec = $num
  end
  strstr hit "$line" "OSDI"
  if $hit eq 0 and const.sec > -0.5 and const.sec < 15.5
* whose line: 0 that of n1, 1 that of n2, -1 neither
    let i = -1
    strstr hit "$line" " n1: LE "
    if $hit > 0
      let i = 0
    end
    strstr hit "$line" " n2: KE "
    if $hit > 0
      let i = 1
    end
    if i > -0.5
      let j = 2 * const.sec + i
      let one = 0
      strstr hit "$line" " call=1 "
      if $hit > 0
        let one = 1
      end
      let zero = 0
      strstr hit "$line" " call=0 "
      if $hit > 0
        let zero = 1
      end
      if const.ones[j] + const.zeros[j] + const.other[j] < 0.5
        let const.lead[j] = one
      end
      let const.ones[j] = const.ones[j] + one
      let const.zeros[j] = const.zeros[j] + zero
      let const.other[j] = const.other[j] + 1 - one - zero
    end
  end
end
fclose $fh

* what each set-up was given, for the reader of a run that fails below
let s = 0
foreach solver sparse klu
  let k = 0
  foreach kind op dc op dc tran tran dc run
    let xa = floor(const.afirst[s] * 1e6 + 0.5) / 1e6
    let xb = floor(const.bfirst[s] * 1e6 + 0.5) / 1e6
    echo "INFO: $solver, analysis $&k ($kind): iniLim at the set-up of n1, which keeps nothing: $&xa, of n2, which keeps x: $&xb"
    let s = s + 1
    let k = k + 1
  end
end

let s = 0
foreach solver sparse klu
  let k = 0
  foreach kind op dc op dc tran tran dc run
    let r = const.rows[s]
    if not (r > 0.5)
      echo "ERROR: $solver, analysis $&k ($kind): the plot has $&r rows, expected one or more"
      quit 1
    end
* 3 at the last row of a transient: what the timer of n2 has assigned
    let kept = 0
    set same = 1
    strcmp same "$kind" "tran"
    if $same eq 0
      let kept = 3
    end
    let x = const.afirst[s]
    if not (abs(x) < 1e-6)
      echo "ERROR: $solver, analysis $&k ($kind): n1, which keeps nothing, has x = $&x at the first row, expected 0: where a module is set up, the first value of its variable is given 0 for iniLim, whatever the analysis before has left in the mode of the circuit"
      quit 1
    end
    let x = const.bfirst[s]
    if not (abs(x) < 1e-6)
      echo "ERROR: $solver, analysis $&k ($kind): n2, which keeps x, has x = $&x at the first row, expected 0: where a module is set up, and where it is set up again at the start of an analysis or of a sweep, its analog initial block is given 0 for iniLim, whatever mode the circuit is in"
      quit 1
    end
    let x = const.alast[s]
    if not (abs(x) < 1e-6)
      echo "ERROR: $solver, analysis $&k ($kind): n1, which keeps nothing, has x = $&x at the last row, expected 0, as at the first row"
      quit 1
    end
    let x = const.blast[s]
    if not (abs(x - kept) < 1e-6)
      echo "ERROR: $solver, analysis $&k ($kind): n2 has x = $&x at the last row, expected $&kept: what its set-up was given, and behind 2 ns of a transient the 3 of its timer, which it keeps"
      quit 1
    end
    let i = 0
    foreach name n1 n2
      let j = 2 * s + i
      let c1 = const.ones[j]
      let c0 = const.zeros[j]
      let cx = const.other[j]
      let first = const.lead[j]
      if not (abs(first - 1) < 0.5)
        echo "ERROR: $solver, analysis $&k ($kind): the first evaluation of $name was not given 1 for iniLim: it starts the iterations of the analysis from nothing (MODEINITJCT)"
        quit 1
      end
      if not (abs(c1 - 1) < 0.5)
        echo "ERROR: $solver, analysis $&k ($kind): $&c1 evaluations of $name were given 1 for iniLim, expected 1, the first one"
        quit 1
      end
      if not (c0 > 0.5)
        echo "ERROR: $solver, analysis $&k ($kind): $&c0 evaluations of $name were given 0 for iniLim, expected every one behind the first"
        quit 1
      end
      if not (cx < 0.5)
        echo "ERROR: $solver, analysis $&k ($kind): $&cx evaluations of $name were given neither 0 nor 1 for iniLim"
        quit 1
      end
      let i = i + 1
    end
    let za = const.zeros[2 * s]
    let zb = const.zeros[2 * s + 1]
    echo "INFO: $solver, analysis $&k ($kind): $&r rows, both set-ups given 0, the first evaluation of each module given 1 and those behind it 0, $&za of n1 and $&zb of n2"
    let s = s + 1
    let k = k + 1
  end
end

echo "INFO: a module is given 0 for iniLim where it is set up, in the first value of a variable and in an analog initial block, for an op, a sweep and a transient behind each other, with Sparse and with KLU, and its evaluations are given what the mode says"
quit 0
