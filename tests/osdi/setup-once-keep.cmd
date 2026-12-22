* a message that a module with hidden state issues where it is set up is
* printed once where an analysis begins
*
* setup-once-op.cmd says what the rule is. A module that keeps a variable
* from one timepoint to the next (hidden state, compiled with -s) has the
* code that sets it up called a third time where an analysis starts, and
* again where a DC sweep starts and where the inner one of two sweeps
* starts over: the call that puts its variables back to their first
* values. It tells the module nothing new, since the temperature update
* ahead of it had the same parameters and the same temperature, and what
* the module says in it is not printed, as what it says in the first of
* the two calls of the set-up is not. A loader that prints it has one line
* more of every message for each such call.
*
* setupkeep_hs.osdi is setupkeep.va; its head lists the messages: MF from
* the set-up of the model, HF, HK, HP, HT and HN from the set-up of the
* instance, HV from every evaluation, with the variable n that a timer
* counts up. setup-once-keep.cir has one instance, n1 of the model mk, and
* an .op and a .tran card. Five parts, and the lines of each message of
* the set-up that each has to print:
*   0  op                               1
*   1  tran 1n 3n                       1
*   2  dc v1 0 1 0.5                    1
*   3  dc v1 0 1 0.5 temp 20 30 10      4: where it begins, at the two
*                                       points of the sweep of the
*                                       temperature, and for the 27 degrees
*                                       that it puts back
*   4  run, the two cards of the deck   1: the circuit is set up once for
*                                       the run
* A loader that prints the call that puts the variables back has 2, 2, 3,
* 7 and 3, and one that prints both calls of the set-up as well 3, 3, 4, 8
* and 4.
* The line of the evaluation (HV) is printed once for each row: 1, the
* rows of the transient, 3, 6, and 1 and the rows of the transient.
* setup-once-keep.expect holds that the module has hidden state: a line of
* HV with n at 2, which a module that keeps nothing never prints. Without
* hidden state no such call is made and the test holds nothing.
* setup-once-keep.once holds the lines of HT with the two temperatures of
* the sweep, each once: at the second one the inner sweep starts over
* behind the temperature update.
*
* The lines are counted in what the run has printed so far, see
* setup-once-tran.cmd: run by hand, the standard output has to be a file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi setupkeep_hs.osdi
source setup-once-keep.cir

* defined before the first analysis, each with a value that fails
* per part: the rows, the lines of each message (7) of each name (2: n1,
* mk) and the lines of the module that are none of these
let rows = vector(5) - 1000
let cnt = vector(70) - 1000
let other = vector(5) + 1000
let sec = -1
let nall = 0

echo "MARK 0"
op
let const.rows[0] = length(v(a))

echo "MARK 1"
tran 1n 3n
let const.rows[1] = length(time)

echo "MARK 2"
dc v1 0 1 0.5
let const.rows[2] = length(v(a))

echo "MARK 3"
dc v1 0 1 0.5 temp 20 30 10
let const.rows[3] = length(v(a))

* the operating point analysis of the run has one row, and the transient,
* which is the plot in use behind the run, the others
echo "MARK 4"
run
let const.rows[4] = length(time) + 1
echo "MARK 99"

let r = const.rows[0]
if not (abs(r - 1) < 0.5)
  echo "ERROR: 0: the operating point analysis has $&r rows, expected 1"
  quit 1
end
let r = const.rows[1]
if not (r > 10)
  echo "ERROR: 1: the transient has $&r rows, expected more than 10"
  quit 1
end
let r = const.rows[2]
if not (abs(r - 3) < 0.5)
  echo "ERROR: 2: the sweep of the source has $&r rows, expected 3"
  quit 1
end
let r = const.rows[3]
if not (abs(r - 6) < 0.5)
  echo "ERROR: 3: the sweep of the source inside the sweep of the temperature has $&r rows, expected 6"
  quit 1
end
let r = const.rows[4]
if not (abs(r - const.rows[1] - 1) < 0.5)
  echo "ERROR: 4: the run of the two cards has $&r rows, expected one more than the $&const.rows[1] of the transient"
  quit 1
end

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(70) * 0
let const.other = vector(5) * 0
let const.sec = -1
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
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
  if $hit eq 0 and const.sec > -0.5 and const.sec < 4.5
    let s = const.sec
* whose line: 0 the instance, 1 the model, -1 neither
    let i = -1
    let k = 0
    foreach name n1 mk
      strstr hit "$line" " $name: "
      if $hit > 0
        let i = k
      end
      let k = k + 1
    end
* which message: 0 to 6 in the order of the list, -1 none of them
    let t = -1
    let k = 0
    foreach tag MF HF HK HP HT HN HV
      strstr hit "$line" ": $tag "
      if $hit > 0
        let t = k
      end
      let k = k + 1
    end
    if i > -0.5 and t > -0.5
      let j = 14 * s + 7 * i + t
      let const.cnt[j] = const.cnt[j] + 1
    else
      let const.other[s] = const.other[s] + 1
    end
  end
end
fclose $fh

let s = 0
foreach tellings 1 1 1 4 1
  let r = const.rows[s]
  let i = 0
  foreach name n1 mk
    let t = 0
    foreach tag MF HF HK HP HT HN HV
* the instance: every message of its set-up once for each telling and the
* line of the evaluation for each row; the model: the message of its
* set-up once for each telling
      let need = $tellings
      if i > 0.5
        if t > 0.5
          let need = 0
        end
      else
        if t < 0.5
          let need = 0
        end
        if t > 5.5
          let need = r
        end
      end
      let got = const.cnt[14 * s + 7 * i + t]
      if not (abs(got - need) < 0.5)
        echo "ERROR: part $&s: $tag of $name has printed $&got lines, expected $&need: a message of the set-up once where the analysis begins and once for each later telling ($tellings in all), and not where the variables of the module are put back; the line of the evaluation (HV) once for each of $&r rows"
        quit 1
      end
      let t = t + 1
    end
    let i = i + 1
  end
  let c = const.other[s]
  if not (c < 0.5)
    echo "ERROR: part $&s: the module has printed $&c lines that are none of its messages"
    quit 1
  end
  echo "INFO: part $&s: $&r rows, each message of the set-up $tellings times"
  let s = s + 1
end

echo "INFO: a module with hidden state has printed each message of its set-up once where an analysis began, where a sweep began and for a run of two cards, and once for each temperature that it was told"
quit 0
