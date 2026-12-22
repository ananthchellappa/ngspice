* $monitor in a loop and under a condition: each call of a task in one
* evaluation is remembered by itself, two tasks with one list do not share
* what they showed, and a task that a point does not reach keeps what it
* showed last
*
* monitor-points.cmd says what the rule is and how the lines of $monitor
* are held against those of $strobe. A task of $monitor is known to the
* loader by its number in the module, and where one evaluation calls it
* more than once, by how many calls of it came before in that evaluation
* (src/osdi/osdi.h, osdi_monitor): the instance, that number and that
* count are what a remembered value belongs to. A task that an accepted
* point does not reach changes nothing of what is remembered.
*
* n1 and n2 of monitor-site.cir are mon_site of monitor.va, 1 mS behind
* one source. With q = floor(V(a) / vq), vq 0.3 V for n1 and 0.5 V for n2:
*   08, 09  q, in two tasks with one list
*   10 ...  one task in a loop of nrep turns, 3 for n1 and 2 for n2, that
*           shows floor(V(a) / (vq * (j + 1))) in turn j
*   20 ...  one task in a loop of q + 1 turns that shows k in every turn
*   30      k, where the input is above vth, 0.65 V for n1 and 0.7 V for n2
*   31      q, in the same place
*
* 0  tran 5n 100n 0 5n. The source rises from 0.05 V to 0.95 V between
*    10 ns and 30 ns, falls again between 40 ns and 60 ns and rises once
*    more between 70 ns and 90 ns, at most 0.225 V in a step. The lines of
*    $monitor, for n1 and for n2:
*      08, 09, 10  q is 0 1 2 3 2 1 0 1 2 3 and 0 1 0 1: 10 and 4, each
*                  of the two tasks with one list by itself
*      11          the quantum is 0.6 V and 1 V: 0 1 0 1, 4, and 0, 1
*      12          0.9 V for n1: 0 1 0 1, 4. n2 has no third turn
*      20 to 23    k in the turns that q + 1 reaches: one line of each
*                  turn that is ever reached, 4 turns of n1 and 2 of n2,
*                  whichever points reach it; none of a fifth turn
*      30          one line: the second rise comes back to the task with
*                  the value that it showed in the first
*      31          n1 is at q = 2 where it comes above 0.65 V and where it
*                  falls below 0.9 V: 2 3 2 and, back at the task with 2,
*                  3: 4 lines. n2 is at q = 1 wherever it is above 0.7 V:
*                  1 line
* 1  dc vin 0.05 0.95 0.1, ten points: q is 0 0 0 1 1 1 2 2 2 3 and five
*    times 0 and five times 1.
*      08, 09, 10  4 and 2          20 to 23  one for each turn reached
*      11          2 and 1          30        1
*      12          2, none          31        2 (q is 2 2 3) and 1
* In both analyses the lines of $monitor are those that the lines of
* $strobe give, line by line, and a $strobe that every point reaches has
* one line for each accepted point.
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
source monitor-site.cir

* defined before the first analysis, each with a value that fails
let nsec = 2
* the accepted points of each analysis
let pts = vector(2) - 1000
* for each analysis, instance and task, at 120 * analysis + 60 * instance
* + task: the lines of $strobe and of $monitor, and the lines of $monitor
* that the circuit gives
let ns = vector(240) - 1000
let nm = vector(240) - 1000
let wantm = vector(240) * 0 - 1
* the lines of $strobe: -1 for one at every accepted point, -2 for two or
* more and fewer than that, and a number
let wants = vector(240) * 0 - 1
* for each analysis: lines of $monitor that the lines of $strobe do not
* give, and lines that they give and that have not come
let extra = vector(2) + 1000
let miss = vector(2) + 1000
* for each instance and task: a line of $monitor has been shown in this
* analysis, its value, and whether the line is due
let have = vector(120) * 0
let last = vector(120) * 0
let pend = vector(120) * 0
let npend = 0
let sec = -1
let nall = 0

echo "MARK 0"
tran 5n 100n 0 5n
let const.pts[0] = length(tran1.time)
let r = const.pts[0]
if not (r > 20)
  echo "ERROR: the transient has $&r rows, expected more than 20"
  quit 1
end

echo "MARK 1"
dc vin 0.05 0.95 0.1
let const.pts[1] = length(dc1.v(a))
let r = const.pts[1]
if not (abs(r - 10) < 0.5)
  echo "ERROR: the sweep has $&r rows, expected 10"
  quit 1
end
echo "MARK 99"

* --- the lines that the circuit gives: the transient -----------------------
* n1
let const.wantm[8] = 10
let const.wantm[9] = 10
let const.wantm[10] = 10
let const.wantm[11] = 4
let const.wantm[12] = 4
let const.wantm[20] = 1
let const.wantm[21] = 1
let const.wantm[22] = 1
let const.wantm[23] = 1
let const.wantm[24] = 0
let const.wantm[30] = 1
let const.wantm[31] = 4
let const.wants[21] = -2
let const.wants[22] = -2
let const.wants[23] = -2
let const.wants[24] = 0
let const.wants[30] = -2
let const.wants[31] = -2
* n2
let const.wantm[60 + 8] = 4
let const.wantm[60 + 9] = 4
let const.wantm[60 + 10] = 4
let const.wantm[60 + 11] = 1
let const.wantm[60 + 12] = 0
let const.wantm[60 + 20] = 1
let const.wantm[60 + 21] = 1
let const.wantm[60 + 22] = 0
let const.wantm[60 + 23] = 0
let const.wantm[60 + 24] = 0
let const.wantm[60 + 30] = 1
let const.wantm[60 + 31] = 1
let const.wants[60 + 12] = 0
let const.wants[60 + 21] = -2
let const.wants[60 + 22] = 0
let const.wants[60 + 23] = 0
let const.wants[60 + 24] = 0
let const.wants[60 + 30] = -2
let const.wants[60 + 31] = -2
* --- and the sweep ---------------------------------------------------------
* n1
let const.wantm[120 + 8] = 4
let const.wantm[120 + 9] = 4
let const.wantm[120 + 10] = 4
let const.wantm[120 + 11] = 2
let const.wantm[120 + 12] = 2
let const.wantm[120 + 20] = 1
let const.wantm[120 + 21] = 1
let const.wantm[120 + 22] = 1
let const.wantm[120 + 23] = 1
let const.wantm[120 + 24] = 0
let const.wantm[120 + 30] = 1
let const.wantm[120 + 31] = 2
let const.wants[120 + 21] = 7
let const.wants[120 + 22] = 4
let const.wants[120 + 23] = 1
let const.wants[120 + 24] = 0
let const.wants[120 + 30] = 3
let const.wants[120 + 31] = 3
* n2
let const.wantm[180 + 8] = 2
let const.wantm[180 + 9] = 2
let const.wantm[180 + 10] = 2
let const.wantm[180 + 11] = 1
let const.wantm[180 + 12] = 0
let const.wantm[180 + 20] = 1
let const.wantm[180 + 21] = 1
let const.wantm[180 + 22] = 0
let const.wantm[180 + 23] = 0
let const.wantm[180 + 24] = 0
let const.wantm[180 + 30] = 1
let const.wantm[180 + 31] = 1
let const.wants[180 + 12] = 0
let const.wants[180 + 21] = 5
let const.wants[180 + 22] = 0
let const.wants[180 + 23] = 0
let const.wants[180 + 24] = 0
let const.wants[180 + 30] = 3
let const.wants[180 + 31] = 3

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.ns = vector(240) * 0
let const.nm = vector(240) * 0
let const.extra = vector(2) * 0
let const.miss = vector(2) * 0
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
    if const.sec > -0.5 and const.sec < 1.5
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
  if $hit eq 0 and $pos > 0 and const.sec > -0.5 and const.sec < 1.5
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
foreach name tran sweep
  let r = const.pts[s]
  let e = const.extra[s]
  let m = const.miss[s]
  let a = const.nm[120 * s + 8]
  let b = const.nm[120 * s + 31]
  echo "INFO: $name: $&r accepted points; of n1, task 08 has $&a lines of monitor and task 31 $&b; $&e lines of monitor too many and $&m too few"
  if not (e < 0.5)
    echo "ERROR: $name: $&e lines of monitor stand where no value of the list has changed since the last line of that task and turn, or have another value than the line of strobe in front of them"
    quit 1
  end
  if not (m < 0.5)
    echo "ERROR: $name: $&m lines of monitor are missing: the first of a task and turn in the analysis, or one where the value of the list has changed"
    quit 1
  end
  let i = 0
  while i < 1.5
    let n = i + 1
    foreach k 8 9 10 11 12 20 21 22 23 24 30 31
      let at = 120 * s + 60 * i + $k
      let c = const.ns[at]
      let w = const.wants[at]
      if w < -1.5
        if not (c > 1.5 and c < r - 0.5)
          echo "ERROR: $name: strobe of task $k of n$&n has printed $&c lines for $&r accepted points, expected two or more and fewer than one for each point"
          quit 1
        end
      else
        if w < -0.5
          let w = r
        end
        if not (abs(c - w) < 0.5)
          echo "ERROR: $name: strobe of task $k of n$&n has printed $&c lines for $&r accepted points, expected $&w"
          quit 1
        end
      end
      let c = const.nm[at]
      let w = const.wantm[at]
      if not (abs(c - w) < 0.5)
        echo "ERROR: $name: monitor of task $k of n$&n has printed $&c lines for $&r accepted points, expected $&w"
        quit 1
      end
    end
    let i = i + 1
  end
  let s = s + 1
end

echo "INFO: monitor has printed one line for each turn of a loop and each task where its own value had changed, and none for a task that came back with the value it showed last"
quit 0
