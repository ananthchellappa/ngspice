* $monitor shows its text at the first accepted point of an analysis and then
* only where a value of its list has changed: an operating point, a DC
* sweep, the operating point of an ac analysis, a transient, an operating
* point that a transient has looked for, and a transient that rejects
* timepoints
*
* "The $monitor task ... shall display the output only if the variable or
* an expression in the argument list changes value compared with the last
* accepted step", $abstime itself left out (Verilog-AMS LRM 2023, 9.4.1).
* A library that has the entry osdi_monitor hands each call of the task to
* the loader with the number of the task and the values of its list as
* bytes; the loader holds the call as it holds a text of $strobe, compares
* the bytes with those of the last accepted point that reached the task,
* and prints the text or drops it (src/osdi/osdi.h; "The lines of
* $monitor" in src/osdi/osdicallbacks.c). What it remembers is forgotten
* where an analysis begins. A loader that does not set the entry prints
* the text of $monitor at every accepted point, as that of $strobe.
*
* monitor_compact.osdi is monitor.va. n1 and n2 of monitor-val.cir are
* mon_val, 1 mS behind one source, and each has eight tasks of $monitor in
* its analog block, every one with a $strobe of the same list in front of
* it: S and two digits is the line of $strobe, M and the same digits that
* of $monitor, and the number behind "k=" the value of the list that can
* change. With q = floor(V(a) / vq) and qt = floor($abstime / tq), which
* are 0.3 V and 20 ns for n1 and 0.5 V and 30 ns for n2:
*   00  the parameter k        04  qt
*   01  twice the time         05  $abstime alone, which is no value
*   02  the input              06  a text without arguments
*   03  q                      07  a string, q and q / 2
*
* So the lines of $monitor are known from those of $strobe: the first of a
* task in an analysis, and then each whose value is not that of the last
* one that $monitor has shown. That is held line by line for every task of
* the instances in each of six analyses, and beside it the numbers that
* the circuit gives:
*   0  op: one line of each task.
*   1  dc vin 0.05 0.95 0.1, ten points. The input is another one at each
*      point, 02: ten lines. q is 0 0 0 1 1 1 2 2 2 3 for n1 and five
*      times 0 and five times 1 for n2, 03 and 07: 4 lines and 2. The
*      time is 0 throughout, and the other tasks have one line.
*   2  ac dec 1 1k 10k: its operating point is the one accepted point,
*      one line of each task.
*   3  tran 5n 70n 0 5n. The source rises from 0.05 V to 0.95 V between
*      10 ns and 30 ns and falls again between 40 ns and 60 ns, at most
*      0.225 V in a step, so q goes 0 1 2 3 2 1 0 for n1 and 0 1 0 for n2,
*      03 and 07: 7 lines and 3; qt goes 0 1 2 3 for n1 and 0 1 2 for n2,
*      04: 4 lines and 3. The time is another one in every row, 01: as
*      many lines as rows. 00, 05 and 06 have one line. 02 has more than
*      three lines and fewer than rows, as the input stays for whole
*      steps.
*   4  op with 'optran 0 0 0 100n 10u 0': the operating point is found by
*      a transient, whose timepoints are accepted and are no points of
*      the analysis. Nothing is remembered of them: one line of each
*      task. monitor-points.expect has the two notes of that search.
*   5  tran 1n 30n 0 1n of monitor-reject.cir: n1 alone, with vq 0.05 V
*      and tq 2 ns, beside a diode with 1 pF behind 100 Ohm and a sine of
*      5 V at 50 MHz. The transient solves timepoints that it then
*      rejects ('rusage rejected' has one or more), and q is another
*      value at most of its points. A call of a timepoint that is
*      rejected is held against nothing and remembered nowhere: the lines
*      of $monitor are still those that the lines of $strobe give, which
*      are those of the rows. 00, 05 and 06 have one line and 01 as many
*      as rows.
* In each analysis every $strobe has one line for each accepted point.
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
source monitor-val.cir

* defined before the first analysis, each with a value that fails
let nsec = 6
* the accepted points of each analysis, and the timepoints that the last
* one has rejected
let pts = vector(6) - 1000
let rejected = -1
* for each analysis, instance and task, at 120 * analysis + 60 * instance
* + task: the lines of $strobe and of $monitor, and the lines of $monitor
* that the circuit gives, -1 where it gives no number
let ns = vector(720) - 1000
let nm = vector(720) - 1000
let wantm = vector(720) * 0 - 1
* for each analysis: lines of $monitor that the lines of $strobe do not
* give, and lines that they give and that have not come
let extra = vector(6) + 1000
let miss = vector(6) + 1000
* for each instance and task: a line of $monitor has been shown in this
* analysis, its value, and whether the line is due
let have = vector(120) * 0
let last = vector(120) * 0
let pend = vector(120) * 0
let npend = 0
let sec = -1
let nall = 0

echo "MARK 0"
op
let const.pts[0] = length(op1.v(a))

echo "MARK 1"
dc vin 0.05 0.95 0.1
let const.pts[1] = length(dc1.v(a))
let r = const.pts[1]
if not (abs(r - 10) < 0.5)
  echo "ERROR: the sweep has $&r rows, expected 10"
  quit 1
end

echo "MARK 2"
ac dec 1 1k 10k
let const.pts[2] = 0
if length(ac1.v(a)) > 1.5
  let const.pts[2] = 1
end

echo "MARK 3"
tran 5n 70n 0 5n
let const.pts[3] = length(tran1.time)
let r = const.pts[3]
if not (r > 15)
  echo "ERROR: the transient has $&r rows, expected more than 15"
  quit 1
end

optran 0 0 0 100n 10u 0
echo "MARK 4"
op
let const.pts[4] = length(op2.v(a))
optran 1 1 1 100n 10u 0

source monitor-reject.cir
echo "MARK 5"
tran 1n 30n 0 1n
let const.pts[5] = length(tran2.time)
rusage rejected > monitor-points.tmp
echo "MARK 99"
fopen fh monitor-points.tmp r
fread line $fh len
fclose $fh
shell rm -f monitor-points.tmp
strstr found "$line" "Rejected timepoints = "
if $found ne 0
  echo "ERROR: 'rusage rejected' did not report the rejected timepoints, its line is [$line]"
  quit 1
end
strslice num "$line" 22 12
let const.rejected = $num
if not (const.rejected > 0.5)
  echo "ERROR: the transient of monitor-reject.cir has rejected $&const.rejected timepoints, expected one or more: this run does not tell a rejected timepoint from an accepted one"
  quit 1
end

* --- the lines of $monitor that the circuit gives ---------------------------
let s = 0
while s < 4.5
  let k = 0
  while k < 7.5
    let const.wantm[120 * s + k] = 1
    let const.wantm[120 * s + 60 + k] = 1
    let k = k + 1
  end
  let s = s + 1
end
* the sweep
let const.wantm[120 + 2] = 10
let const.wantm[120 + 60 + 2] = 10
let const.wantm[120 + 3] = 4
let const.wantm[120 + 60 + 3] = 2
let const.wantm[120 + 7] = 4
let const.wantm[120 + 60 + 7] = 2
* the transient
let const.wantm[360 + 1] = const.pts[3]
let const.wantm[360 + 60 + 1] = const.pts[3]
let const.wantm[360 + 2] = -1
let const.wantm[360 + 60 + 2] = -1
let const.wantm[360 + 3] = 7
let const.wantm[360 + 60 + 3] = 3
let const.wantm[360 + 4] = 4
let const.wantm[360 + 60 + 4] = 3
let const.wantm[360 + 7] = 7
let const.wantm[360 + 60 + 7] = 3
* the transient that rejects timepoints: n1 alone
let const.wantm[600 + 0] = 1
let const.wantm[600 + 1] = const.pts[5]
let const.wantm[600 + 5] = 1
let const.wantm[600 + 6] = 1

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.ns = vector(720) * 0
let const.nm = vector(720) * 0
let const.extra = vector(6) * 0
let const.miss = vector(6) * 0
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
    if const.sec > -0.5 and const.sec < 5.5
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
  if $hit eq 0 and $pos > 0 and const.sec > -0.5 and const.sec < 5.5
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
foreach name op sweep ac tran op-optran tran-rejects
  let r = const.pts[s]
* the instances of the circuit: n1 alone in the last analysis
  let ninst = 2
  if s > 4.5
    let ninst = 1
  end
  let e = const.extra[s]
  let m = const.miss[s]
  let a = const.nm[120 * s + 3]
  let b = const.nm[120 * s + 60 + 3]
  echo "INFO: $name: $&r accepted points; q of n1 has $&a lines of monitor and q of n2 $&b; $&e lines of monitor too many and $&m too few"
  if not (r > 0.5)
    echo "ERROR: $name: the analysis has $&r accepted points"
    quit 1
  end
  if not (e < 0.5)
    echo "ERROR: $name: $&e lines of monitor stand where no value of the list has changed since the last line of that task, or have another value than the line of strobe in front of them"
    quit 1
  end
  if not (m < 0.5)
    echo "ERROR: $name: $&m lines of monitor are missing: the first of a task in the analysis, or one where the value of the list has changed"
    quit 1
  end
  let i = 0
  while i < ninst - 0.5
    let n = i + 1
    let k = 0
    while k < 7.5
      let at = 120 * s + 60 * i + k
      let c = const.ns[at]
      if not (abs(c - r) < 0.5)
        echo "ERROR: $name: strobe of task $&k of n$&n has printed $&c lines for $&r accepted points, expected one for each"
        quit 1
      end
      let c = const.nm[at]
      let w = const.wantm[at]
      if w > -0.5
        if not (abs(c - w) < 0.5)
          echo "ERROR: $name: monitor of task $&k of n$&n has printed $&c lines for $&r accepted points, expected $&w"
          quit 1
        end
      end
      let k = k + 1
    end
    let i = i + 1
  end
  let s = s + 1
end

* the input in the transient: it changes on the two ramps and stays elsewhere
let r = const.pts[3]
let c = const.nm[360 + 2]
if not (c > 3.5)
  echo "ERROR: tran: monitor of the input of n1 has printed $&c lines for $&r rows, expected more than 3"
  quit 1
end
if not (c < r - 0.5)
  echo "ERROR: tran: monitor of the input of n1 has printed $&c lines for $&r rows, expected fewer: the input stays for whole steps"
  quit 1
end

let c = const.nm[600 + 3]
echo "INFO: the transient of monitor-reject.cir has rejected $&const.rejected timepoints, and q of n1 has $&c lines of monitor there"

echo "INFO: monitor has printed the first line of each task in each analysis and then one where a value of its list had changed"
quit 0
