* $monitor of two instances that two threads evaluate, with KLU and with
* Sparse: the lines of each instance are those of one thread
*
* monitor-points.cmd says what the rule is, what monitor.va prints and how
* the lines of $monitor are held against those of $strobe. A call of
* $monitor comes from the thread that evaluates its instance, as a text of
* $strobe does (display-accept-threads.cmd). The loader holds it in the
* list of that instance and nowhere else, and what it remembers of the
* values that a task showed belongs to the instance too: it compares where
* the point is accepted, on one thread and in the order of the circuit.
*
* n1 and n2 are mon_val of monitor-val.cir. Four transients
* 'tran 5n 36n 0 5n', each in a circuit read anew:
*   0  KLU, num_threads 1       2  KLU, num_threads 2
*   1  Sparse, num_threads 1    3  Sparse, num_threads 2
* With num_threads 2, osdi_threads_from is 1: the loader gives the two
* instances to two threads in every load (threads-all.cmd shows that it
* does, for one instance). The source rises from 0.05 V at 10 ns to
* 0.95 V at 30 ns, so q is 0 1 2 3 for n1 and 0 1 for n2, and the time
* passes 20 ns and 30 ns. The lines of $monitor in each transient: one of
* the tasks 00, 05 and 06, as many of 01 as rows, 4 of 03 and 07 for n1
* and 2 for n2, and 2 of 04 for both. In each of the four the lines of
* $monitor are those that the lines of $strobe give, line by line, every
* $strobe has one line for each row, and the four have the same rows.
* monitor-threads.expect has the lines that name the two solvers.
*
* The threads of the process are counted before the first transient and
* behind the last, and the INFO line says both: in a build with OpenMP the
* second number is one more. threads-all.cmd asserts on that; this test
* asserts on the lines.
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
let nsec = 4
* the rows of each transient
let pts = vector(4) - 1000
* for each transient, instance and task, at 120 * transient + 60 * instance
* + task: the lines of $strobe and of $monitor, and the lines of $monitor
* that the circuit gives, -1 where it gives no number
let ns = vector(480) - 1000
let nm = vector(480) - 1000
let wantm = vector(480) * 0 - 1
* for each transient: lines of $monitor that the lines of $strobe do not
* give, and lines that they give and that have not come
let extra = vector(4) + 1000
let miss = vector(4) + 1000
* for each instance and task: a line of $monitor has been shown in this
* analysis, its value, and whether the line is due
let have = vector(120) * 0
let last = vector(120) * 0
let pend = vector(120) * 0
let npend = 0
let sec = -1
let nall = 0

* the threads of this process, -1 where they cannot be counted
let thr0 = -1
let thr1 = -1
foreach when before behind
  set at = -1
  set len = 0
  fopen fh /proc/self/status r
  if $fh >= 0
    while $len >= 0 and $at < 0
      fread line $fh len
      strstr at "$line" "Threads:"
    end
    fclose $fh
  end
  if $at >= 0
    strslice count "$line" 9 20
    let const.thr1 = $count
  end
  set same = 1
  strcmp same "$when" "before"
  if $same eq 0
    let const.thr0 = const.thr1
    let const.thr1 = -1
    foreach threads 1 2
      set num_threads = $threads
      if $threads eq 2
        set osdi_threads_from = 1
      end
      foreach solver klu sparse
        source monitor-val.cir
        option $solver
        let const.sec = const.sec + 1
        echo "MARK $&const.sec"
        set before = "$curplot"
        tran 5n 36n 0 5n
        set same = 0
        strcmp same "$curplot" "$before"
        if $same eq 0
          echo "ERROR: $solver, $threads threads: the analysis left no plot"
          quit 1
        end
        let const.pts[const.sec] = length(time)
      end
    end
    echo "MARK 99"
  end
end
set num_threads = 1
unset osdi_threads_from

* --- the lines of $monitor that the circuit gives ---------------------------
let s = 0
while s < 3.5
  let const.wantm[120 * s + 0] = 1
  let const.wantm[120 * s + 60 + 0] = 1
  let const.wantm[120 * s + 1] = const.pts[s]
  let const.wantm[120 * s + 60 + 1] = const.pts[s]
  let const.wantm[120 * s + 3] = 4
  let const.wantm[120 * s + 60 + 3] = 2
  let const.wantm[120 * s + 4] = 2
  let const.wantm[120 * s + 60 + 4] = 2
  let const.wantm[120 * s + 5] = 1
  let const.wantm[120 * s + 60 + 5] = 1
  let const.wantm[120 * s + 6] = 1
  let const.wantm[120 * s + 60 + 6] = 1
  let const.wantm[120 * s + 7] = 4
  let const.wantm[120 * s + 60 + 7] = 2
  let s = s + 1
end

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.ns = vector(480) * 0
let const.nm = vector(480) * 0
let const.extra = vector(4) * 0
let const.miss = vector(4) * 0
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
    if const.sec > -0.5 and const.sec < 3.5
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
  if $hit eq 0 and $pos > 0 and const.sec > -0.5 and const.sec < 3.5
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

echo "INFO: the process has $&const.thr0 threads before the first transient and $&const.thr1 behind the last"
let r0 = const.pts[0]
let s = 0
foreach name klu-1 sparse-1 klu-2 sparse-2
  let r = const.pts[s]
  let e = const.extra[s]
  let m = const.miss[s]
  let a = const.nm[120 * s + 3]
  let b = const.nm[120 * s + 60 + 3]
  echo "INFO: $name: $&r rows; q of n1 has $&a lines of monitor and q of n2 $&b; $&e lines of monitor too many and $&m too few"
  if not (r > 8)
    echo "ERROR: $name: the transient has $&r rows, expected more than 8"
    quit 1
  end
  if not (abs(r - r0) < 0.5)
    echo "ERROR: $name: the transient has $&r rows, and the first one $&r0"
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
  while i < 1.5
    let n = i + 1
    let k = 0
    while k < 7.5
      let at = 120 * s + 60 * i + k
      let c = const.ns[at]
      if not (abs(c - r) < 0.5)
        echo "ERROR: $name: strobe of task $&k of n$&n has printed $&c lines for $&r rows, expected one for each"
        quit 1
      end
      let c = const.nm[at]
      let w = const.wantm[at]
      if w > -0.5
        if not (abs(c - w) < 0.5)
          echo "ERROR: $name: monitor of task $&k of n$&n has printed $&c lines for $&r rows, expected $&w"
          quit 1
        end
      end
      let k = k + 1
    end
    let i = i + 1
  end
  let s = s + 1
end

echo "INFO: monitor has printed the same lines for each instance with KLU and with Sparse, on one thread and on two"
quit 0
