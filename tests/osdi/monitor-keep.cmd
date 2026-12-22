* $monitor in a module that keeps a variable and is evaluated once more
* where an event occurs: a line where the variable has changed, in each of
* the evaluations of one timepoint, and what was shown is forgotten where
* an analysis begins and kept behind a stop
*
* monitor-points.cmd says what the rule is and how the lines of $monitor
* are held against those of $strobe. An event that occurs at an accepted
* timepoint has its instance evaluated once more there, and a named event
* that its statement triggers once more again; each of these evaluations
* prints what its display tasks said (osdievent.c). The loader compares
* and remembers the values of a $monitor at each of them, as the contract
* of the entry says (src/osdi/osdi.h, osdi_monitor).
*
* monkeep_hs.osdi is monkeep.va, compiled with hidden state. n1 and n2 of
* monitor-keep.cir are mon_keep, 1 mS behind one source. The variable n is
* 0 where an analysis begins; at each time of a timer, every 20 ns for n1
* and every 25 ns for n2, the statement of the timer adds 1 to it and
* triggers an event whose statement adds 10. The tasks stand ahead of the
* two statements, so the two evaluations of such a timepoint show n as
* the point before left it and then one more, and the next timepoint 11
* more. With q = floor(V(a) / vq), 0.3 V for n1 and 0.5 V for n2:
*   50  the parameter k, under @(initial_step)
*   51  n
*   52  q
*
* Five parts, and the lines of $monitor in each:
*   0  tran 5n 70n 0 5n. The timer of n1 occurs at 20, 40 and 60 ns and
*      that of n2 at 25 and 50 ns. 51: n is 0 1 11 12 22 23 33 for n1,
*      7 lines, and 0 1 11 12 22 for n2, 5 lines; $strobe has a line for
*      each row and one more at each time of the timer. 52: q is
*      0 1 2 3 2 1 0 and 0 1 0, 7 lines and 3, with the lines of $strobe
*      of 51. 50: one line of $strobe and one of $monitor, at time 0.
*   1  the transient again: the same numbers. n starts from 0 again, and
*      50 is shown again.
*   2  'stop after 9', the transient, 'resume': the same numbers and the
*      rows of part 0.
*   3  dc vin 0.05 0.95 0.1, ten points: no timer. 50 has one line of
*      $strobe and one of $monitor, at the first point; 51 one line of
*      $monitor; 52 has 4 lines and 2.
*   4  op: one line of each task.
* In every part the lines of $monitor are those that the lines of $strobe
* give, line by line.
*
* The lines are counted in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi monkeep_hs.osdi
source monitor-keep.cir

* defined before the first analysis, each with a value that fails
let nsec = 5
* the accepted points of each part, and the rows at the stop
let pts = vector(5) - 1000
let part = -1000
* for each part, instance and task, at 120 * part + 60 * instance + task:
* the lines of $strobe and of $monitor, and the lines of each that the
* circuit gives
let ns = vector(600) - 1000
let nm = vector(600) - 1000
let wants = vector(600) * 0 - 1
let wantm = vector(600) * 0 - 1
* for each part: lines of $monitor that the lines of $strobe do not give,
* and lines that they give and that have not come
let extra = vector(5) + 1000
let miss = vector(5) + 1000
* for each instance and task: a line of $monitor has been shown in this
* analysis, its value, and whether the line is due
let have = vector(120) * 0
let last = vector(120) * 0
let pend = vector(120) * 0
let npend = 0
let sec = -1
let nall = 0

echo "MARK 0"
tran 5n 70n 0 5n
let const.pts[0] = length(tran1.time)
let r = const.pts[0]
if not (r > 15)
  echo "ERROR: the transient has $&r rows, expected more than 15"
  quit 1
end

echo "MARK 1"
tran 5n 70n 0 5n
let const.pts[1] = length(tran2.time)

stop after 9
echo "MARK 2"
tran 5n 70n 0 5n
let const.part = length(tran3.time)
resume
let const.pts[2] = length(tran3.time)
delete all
let c = const.part
if not (abs(c - 9) < 0.5)
  echo "ERROR: the transient has $&c rows behind 'stop after 9', expected 9: it was not stopped there"
  quit 1
end

* the plot of each of the two is the one in use behind it, if there is a
* new one: the number in its name goes by the plots that the run has had
echo "MARK 3"
set before = "$curplot"
dc vin 0.05 0.95 0.1
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the sweep left no plot"
  quit 1
end
let const.pts[3] = length(v(a))

echo "MARK 4"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point analysis left no plot"
  quit 1
end
let const.pts[4] = length(v(a))
echo "MARK 99"

* --- the lines that the circuit gives ---------------------------------------
* the three transients: a line of $strobe for each row and one more at
* each time of the timer, 3 for n1 and 2 for n2
let s = 0
while s < 2.5
  let r = const.pts[s]
  let const.wants[120 * s + 50] = 1
  let const.wants[120 * s + 51] = r + 3
  let const.wants[120 * s + 52] = r + 3
  let const.wantm[120 * s + 50] = 1
  let const.wantm[120 * s + 51] = 7
  let const.wantm[120 * s + 52] = 7
  let const.wants[120 * s + 60 + 50] = 1
  let const.wants[120 * s + 60 + 51] = r + 2
  let const.wants[120 * s + 60 + 52] = r + 2
  let const.wantm[120 * s + 60 + 50] = 1
  let const.wantm[120 * s + 60 + 51] = 5
  let const.wantm[120 * s + 60 + 52] = 3
  let s = s + 1
end
* the sweep and the operating point
let s = 3
while s < 4.5
  let r = const.pts[s]
  let i = 0
  while i < 1.5
    let const.wants[120 * s + 60 * i + 50] = 1
    let const.wants[120 * s + 60 * i + 51] = r
    let const.wants[120 * s + 60 * i + 52] = r
    let const.wantm[120 * s + 60 * i + 50] = 1
    let const.wantm[120 * s + 60 * i + 51] = 1
    let const.wantm[120 * s + 60 * i + 52] = 1
    let i = i + 1
  end
  let s = s + 1
end
let const.wantm[360 + 52] = 4
let const.wantm[360 + 60 + 52] = 2

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.ns = vector(600) * 0
let const.nm = vector(600) * 0
let const.extra = vector(5) * 0
let const.miss = vector(5) * 0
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
* an analysis is over: a line of $monitor that is still due has not come,
* and nothing is remembered for the next one
    if const.sec > -0.5 and const.sec < 4.5
      let const.miss[const.sec] = const.miss[const.sec] + const.npend
    end
    let const.npend = 0
    let const.pend = vector(120) * 0
    let const.have = vector(120) * 0
    strslice num "$line" 5 3
    let const.sec = $num
  end
  strstr hit "$line" "OSDI n"
  strstr pos "$line" " k="
  if $hit eq 0 and $pos > 0 and const.sec > -0.5 and const.sec < 4.5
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

let r0 = const.pts[0]
let s = 0
foreach name tran again resume sweep op
  let r = const.pts[s]
  let e = const.extra[s]
  let m = const.miss[s]
  let a = const.nm[120 * s + 51]
  let b = const.nm[120 * s + 60 + 51]
  echo "INFO: $&s $name: $&r accepted points; n of n1 has $&a lines of monitor and n of n2 $&b; $&e lines of monitor too many and $&m too few"
  if not (r > 0.5)
    echo "ERROR: $&s $name: the analysis has $&r accepted points"
    quit 1
  end
  if s < 2.5
    if not (abs(r - r0) < 0.5)
      echo "ERROR: $&s $name: the transient has $&r rows, and the first one $&r0"
      quit 1
    end
  end
  if not (e < 0.5)
    echo "ERROR: $&s $name: $&e lines of monitor stand where no value of the list has changed since the last line of that task, or have another value than the line of strobe in front of them"
    quit 1
  end
  if not (m < 0.5)
    echo "ERROR: $&s $name: $&m lines of monitor are missing: the first of a task in the analysis, or one where the value of the list has changed"
    quit 1
  end
  let i = 0
  while i < 1.5
    let n = i + 1
    foreach k 50 51 52
      let at = 120 * s + 60 * i + $k
      let c = const.ns[at]
      let w = const.wants[at]
      if not (abs(c - w) < 0.5)
        echo "ERROR: $&s $name: strobe of task $k of n$&n has printed $&c lines for $&r accepted points, expected $&w"
        quit 1
      end
      let c = const.nm[at]
      let w = const.wantm[at]
      if not (abs(c - w) < 0.5)
        echo "ERROR: $&s $name: monitor of task $k of n$&n has printed $&c lines for $&r accepted points, expected $&w"
        quit 1
      end
    end
    let i = i + 1
  end
  let s = s + 1
end

echo "INFO: monitor has printed a line where the kept variable had changed, in each evaluation of a timepoint with an event, and nothing twice behind a resume"
quit 0
