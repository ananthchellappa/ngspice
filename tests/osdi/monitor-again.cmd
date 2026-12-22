* what $monitor has shown is forgotten where an analysis begins and nowhere
* else: three analyses of one 'run', two transients in a row, a transient
* that is stopped and resumed, one whose instance 'alter' changes while it
* is stopped, one behind 'reset' and one of another circuit
*
* monitor-points.cmd says what the rule is, what monitor.va prints and how
* the lines of $monitor are held against those of $strobe. The loader
* remembers for each task of each instance the values that it showed last.
* That is forgotten where an analysis begins (OSDIanalysisStart()), so the
* first accepted point of every analysis shows each task again, and it is
* kept where a transient that was stopped goes on, also where the module
* is told a parameter anew ahead of that. It belongs to the instance and
* goes with it.
*
* n1 and n2 are mon_val, as in monitor-points.cmd. Seven parts, and the
* lines of $monitor in each. A transient 'tran 5n 70n 0 5n' has one line
* of the tasks 00, 05 and 06, as many of 01 as rows, 7 of 03 and 07 and 4
* of 04 for n1, and 3 of each of the three for n2:
*   0  'run' of monitor-cards.cir, which has an .op card and two .tran
*      cards: every task has its first line three times. 3 lines of 00,
*      05 and 06, and of the others one and twice those of a transient.
*      The end of an analysis is told from the line "No. of Data Rows".
*   1  monitor-val.cir, the same circuit, as a second circuit of the
*      session: a transient.
*   2  the transient again: the numbers of part 1, where a loader that
*      forgets nothing has no line of 00, 05 and 06 and one fewer of 03
*      and 07, as q is 0 at the end of a transient and at its start.
*   3  'stop after 12', the transient, 'resume': the numbers of part 1
*      and its rows. A loader that forgets at the resume has two lines of
*      00, 05 and 06.
*   4  the same with 'alter n1 k = 5' at the stop: the module is told
*      before the transient goes on, and 00 of n1, which shows k, has a
*      second line with the 5. Every other task has the numbers of part 1.
*   5  'reset', the transient: the numbers of part 1.
*   6  'remcirc', and the transient in the circuit of part 0, whose
*      instances have shown the lines of three analyses: the numbers of
*      part 1.
* In every part the lines of $monitor are those that the lines of $strobe
* give, line by line, and every $strobe has one line for each accepted
* point.
*
* The lines are counted in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi monitor_compact.osdi

* defined before the first analysis, each with a value that fails
let nsec = 7
* the accepted points of each part, and the rows at each of the two stops
let pts = vector(7) - 1000
let part = vector(2) - 1000
* for each part, instance and task, at 120 * part + 60 * instance + task:
* the lines of $strobe and of $monitor, and the lines of $monitor that the
* circuit gives, -1 where it gives no number
let ns = vector(840) - 1000
let nm = vector(840) - 1000
let wantm = vector(840) * 0 - 1
* for each part: lines of $monitor that the lines of $strobe do not give,
* and lines that they give and that have not come
let extra = vector(7) + 1000
let miss = vector(7) + 1000
* for each instance and task: a line of $monitor has been shown in this
* analysis, its value, and whether the line is due
let have = vector(120) * 0
let last = vector(120) * 0
let pend = vector(120) * 0
let npend = 0
let sec = -1
let nall = 0

source monitor-cards.cir
echo "MARK 0"
run
let const.pts[0] = length(op1.v(a)) + length(tran1.time) + length(tran2.time)

source monitor-val.cir
echo "MARK 1"
tran 5n 70n 0 5n
let const.pts[1] = length(tran3.time)
let r = const.pts[1]
if not (r > 15)
  echo "ERROR: the transient has $&r rows, expected more than 15"
  quit 1
end

echo "MARK 2"
tran 5n 70n 0 5n
let const.pts[2] = length(tran4.time)

stop after 12
echo "MARK 3"
tran 5n 70n 0 5n
let const.part[0] = length(tran5.time)
resume
let const.pts[3] = length(tran5.time)
delete all

stop after 12
echo "MARK 4"
tran 5n 70n 0 5n
let const.part[1] = length(tran6.time)
alter n1 k = 5
resume
let const.pts[4] = length(tran6.time)
delete all

reset
echo "MARK 5"
tran 5n 70n 0 5n
let const.pts[5] = length(tran7.time)

remcirc
echo "MARK 6"
tran 5n 70n 0 5n
let const.pts[6] = length(tran8.time)
echo "MARK 99"

let r1 = const.pts[1]
let i = 0
while i < 1.5
  let n = i + 3
  let c = const.part[i]
  let r = const.pts[n]
  if not (abs(c - 12) < 0.5)
    echo "ERROR: part $&n: the transient has $&c rows behind 'stop after 12', expected 12: it was not stopped there"
    quit 1
  end
  if not (abs(r - r1) < 0.5)
    echo "ERROR: part $&n: the transient that was resumed has $&r rows, and the one that was not stopped $&r1"
    quit 1
  end
  let i = i + 1
end

* --- the lines of $monitor that the circuit gives ---------------------------
let s = 1
while s < 6.5
  let const.wantm[120 * s + 0] = 1
  let const.wantm[120 * s + 60 + 0] = 1
  let const.wantm[120 * s + 1] = const.pts[s]
  let const.wantm[120 * s + 60 + 1] = const.pts[s]
  let const.wantm[120 * s + 3] = 7
  let const.wantm[120 * s + 60 + 3] = 3
  let const.wantm[120 * s + 4] = 4
  let const.wantm[120 * s + 60 + 4] = 3
  let const.wantm[120 * s + 5] = 1
  let const.wantm[120 * s + 60 + 5] = 1
  let const.wantm[120 * s + 6] = 1
  let const.wantm[120 * s + 60 + 6] = 1
  let const.wantm[120 * s + 7] = 7
  let const.wantm[120 * s + 60 + 7] = 3
  let s = s + 1
end
* the three analyses of the run: an operating point and two transients
let const.wantm[0] = 3
let const.wantm[60 + 0] = 3
let const.wantm[1] = const.pts[0]
let const.wantm[60 + 1] = const.pts[0]
let const.wantm[3] = 15
let const.wantm[60 + 3] = 7
let const.wantm[4] = 9
let const.wantm[60 + 4] = 7
let const.wantm[5] = 3
let const.wantm[60 + 5] = 3
let const.wantm[6] = 3
let const.wantm[60 + 6] = 3
let const.wantm[7] = 15
let const.wantm[60 + 7] = 7
* k of n1 is 5 behind the stop of part 4
let const.wantm[480 + 0] = 2

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.ns = vector(840) * 0
let const.nm = vector(840) * 0
let const.extra = vector(7) * 0
let const.miss = vector(7) * 0
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  set over = 1
  strstr hit "$line" "MARK "
  if $hit eq 0
    set over = 0
  end
  strstr hit "$line" "No. of Data Rows"
  if $hit eq 0
    set over = 0
  end
  if $over eq 0
* an analysis is over: a line of $monitor that is still due has not come,
* and nothing is remembered for the next one
    if const.sec > -0.5 and const.sec < 6.5
      let const.miss[const.sec] = const.miss[const.sec] + const.npend
    end
    let const.npend = 0
    let const.pend = vector(120) * 0
    let const.have = vector(120) * 0
  end
  strstr hit "$line" "MARK "
  if $hit eq 0
    strslice num "$line" 5 3
    let const.sec = $num
  end
  strstr hit "$line" "OSDI n"
  strstr pos "$line" " k="
  if $hit eq 0 and $pos > 0 and const.sec > -0.5 and const.sec < 6.5
    strslice c1 "$line" 6 1
    strslice kind "$line" 9 1
    strslice c2 "$line" 10 2
    let p = $pos + 3
    strslice tok "$line" $&p 30
    let v = $tok
    let g = ($c1 - 1) * 60 + $c2
    let at = 120 * const.sec + g
    set other = 1
    strcmp other "$kind" "S"
    if $other eq 0
* a line of $strobe: its $monitor is due if this is the first line of the
* task in the analysis or the value is not that of the last line shown
      if const.pend[g] > 0.5
        let const.miss[const.sec] = const.miss[const.sec] + 1
        let const.npend = const.npend - 1
      end
      let const.ns[at] = const.ns[at] + 1
      if const.have[g] < 0.5 or abs(v - const.last[g]) > 0
        let const.have[g] = 1
        let const.last[g] = v
        let const.pend[g] = 1
        let const.npend = const.npend + 1
      else
        let const.pend[g] = 0
      end
    end
    set other = 1
    strcmp other "$kind" "M"
    if $other eq 0
* a line of $monitor: it is the one that is due, with the value of the
* line of $strobe in front of it
      let const.nm[at] = const.nm[at] + 1
      if const.pend[g] > 0.5
        let const.npend = const.npend - 1
        if not (abs(v - const.last[g]) < 1e-300)
          let const.extra[const.sec] = const.extra[const.sec] + 1
        end
      else
        let const.extra[const.sec] = const.extra[const.sec] + 1
      end
      let const.pend[g] = 0
    end
  end
end
fclose $fh

let s = 0
foreach name run second-circuit again resume alter-resume reset remcirc
  let r = const.pts[s]
  let e = const.extra[s]
  let m = const.miss[s]
  let a = const.nm[120 * s]
  let b = const.nm[120 * s + 3]
  echo "INFO: $&s $name: $&r accepted points; of n1, k has $&a lines of monitor and q $&b; $&e lines of monitor too many and $&m too few"
  if not (r > 15)
    echo "ERROR: $&s $name: the part has $&r accepted points, expected more than 15"
    quit 1
  end
  let r1 = const.pts[1]
  if s > 0.5
    if not (abs(r - r1) < 0.5)
      echo "ERROR: $&s $name: the transient has $&r rows, and that of part 1 $&r1"
      quit 1
    end
  end
  if not (e < 0.5)
    echo "ERROR: $&s $name: $&e lines of monitor stand where no value of the list has changed since the last line of that task in the analysis, or have another value than the line of strobe in front of them"
    quit 1
  end
  if not (m < 0.5)
    echo "ERROR: $&s $name: $&m lines of monitor are missing: the first of a task in an analysis, or one where the value of the list has changed"
    quit 1
  end
  let i = 0
  while i < 1.5
    let n = i + 1
    let k = 0
    while k < 7.5
      let at = 120 * s + 60 * i + k
      let c = const.ns[at]
      if not (abs(c - r) < 0.5)
        echo "ERROR: $&s $name: strobe of task $&k of n$&n has printed $&c lines for $&r accepted points, expected one for each"
        quit 1
      end
      let c = const.nm[at]
      let w = const.wantm[at]
      if w > -0.5
        if not (abs(c - w) < 0.5)
          echo "ERROR: $&s $name: monitor of task $&k of n$&n has printed $&c lines for $&r accepted points, expected $&w"
          quit 1
        end
      end
      let k = k + 1
    end
    let i = i + 1
  end
  let s = s + 1
end

echo "INFO: monitor has printed its first lines again in each analysis and nothing twice behind a resume"
quit 0
