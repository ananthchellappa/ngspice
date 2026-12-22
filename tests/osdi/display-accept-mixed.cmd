* a display task prints the lines of the operating point, once, in a
* circuit with XSPICE event-driven instances, whose operating point is found
* by analog and event-driven passes in turn
*
* display-accept-tran.cmd says what the rule is and what disptask.va prints,
* display-accept-points.cmd where a point is accepted. A circuit with
* event-driven instances has its operating point found by EVTop(): an
* event-driven pass, an analog pass, and so on until no output of the
* event-driven part changes. The first analog pass is a whole search,
* CKTop(); the later ones start from the solution of the pass before. Only
* the pass that this ends with is the operating point, and the loader
* prints where EVTop() returns: the lines of that pass, once, and nothing
* of a pass before it.
*
* n1 of display-accept-mixed.cir is dispdio between a and c. The
* event-driven part holds c at 0.2 V in the first analog pass, where n1 has
* 0.5 V across it, and at 0 V from the second on: 0.678 V at the operating
* point. The line of $strobe has that voltage.
*
* Thirteen analyses, and the lines of each task that each has to print:
*    0  op                                 1, with the voltage of op1
*    1  ac                                 1, with that of its operating
*                                          point, op2 (keepopinfo)
*    2  noise                              1, with that of op3
*    3  sens, DC                           1, with that of op1
*    4  tran 1n 4n                         one for each row, with the time
*                                          and the voltage of the row
*    5  dc vin 0.1 0.7 0.1                 one for each row, with the
*                                          voltage of the row
*    6  op under 'option noopalter'        1, with the voltage of its plot
*    7  op of display-accept-mixed-fail.cir     none
*    8  op of display-accept-mixed-nopoint.cir  none
*    9  op of display-accept-points.cir    1
*   10  op of display-accept-mixed.cir     1, with the voltage of its plot
*   11  the same behind 'reset'            1, likewise
*   12  the same with KLU                  1, likewise
* 4 and 5: a transient and a sweep accept their points themselves, the
* operating point of the transient as its timepoint 0, and print there.
* 6: with noopalter the first analog pass is the last one, and its
* solution is the result. The test holds that it is another one than that
* of 0, by more than 0.1 V: so the lines of 0 to 3 are not those of the
* first pass, which a loader that prints where the first CKTop() returns
* prints, "v=4.998775e-01".
* 7: every analog pass converges and the passes do not end; 8: the first
* analog pass has no solution. Both analyses fail, and what the tasks said
* in their passes belongs to no point: none of it is printed, and $debug
* has printed in every iteration. display-accept-mixed.expect has the lines
* that say how the two have failed.
* 9: a circuit without event-driven instances behind the two that failed
* prints where CKTop() returns, as ever. 10 to 12: more operating points
* of the mixed circuit in the session, the last with the other solver.
*
* The lines are counted in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue

* tests/bin/spinit, which this directory runs with, loads no code models,
* so the one that is needed is loaded here from the build tree. The tests
* run with the build directory tests/osdi as working directory, in a build
* in the source tree and in one outside it, so the .cm files sit two
* levels up. Not to find it is a failure: the test is run in a build with
* XSPICE only (Makefile.am), so the file exists.
set cmdir = "../../src/xspice/icm"
set silent_fileio
let have_cm = 0
fopen fh "$cmdir/digital/digital.cm"
if $fh >= 0
  fclose $fh
  let have_cm = 1
end
unset silent_fileio
if have_cm < 1
  echo "ERROR: there is no digital.cm under $cmdir"
  quit 1
end
codemodel $cmdir/digital/digital.cm

osdi disptask_compact.osdi

* defined before the first analysis, each with a value that fails
let nsec = 13
* per section: the lines wanted, the voltage across n1 at its one point,
* the lines of each task (4), of $debug, all lines of the four tasks,
* those out of order, the lines of $strobe with another time or voltage
* than their point, and the voltage of the first such line
let want = vector(13) - 1000
let ref = vector(13) + 1000
let cnt = vector(52) - 2000
let ndg = vector(13) - 1000
let nd = vector(13) * 0
let order = vector(13) + 1000
let wrong = vector(13) + 1000
let seen = vector(13) - 1000
* the rows of the transient and of the sweep
let tt = vector(400) - 1
let tv = vector(400) + 1000
let dv = vector(20) + 1000
* the largest distance of a line of $strobe from the voltage of its point
let dev = 0
let sec = -1
let nall = 0

source display-accept-mixed.cir
option keepopinfo

echo "MARK 0"
op
let const.want[0] = length(op1.v(a))
let const.ref[0] = op1.v(a) - op1.v(c)

echo "MARK 1"
ac lin 1 1k 1k
let const.want[1] = length(op2.v(a))
let const.ref[1] = op2.v(a) - op2.v(c)

echo "MARK 2"
noise v(a) vin lin 1 1k 1k
let const.want[2] = length(op3.v(a))
let const.ref[2] = op3.v(a) - op3.v(c)

echo "MARK 3"
set before = "$curplot"
sens v(a)
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 3 sens: the analysis left no plot"
  quit 1
end
let const.want[3] = 1
let const.ref[3] = op1.v(a) - op1.v(c)

echo "MARK 4"
set before = "$curplot"
tran 1n 4n
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 4 tran: the analysis left no plot"
  quit 1
end
let const.want[4] = length(time)
let const.tt = time
let const.tv = v(a) - v(c)
let w = const.want[4]
if not (w > 10.5)
  echo "ERROR: 4 tran: the transient has $&w rows, expected more than 10"
  quit 1
end

echo "MARK 5"
set before = "$curplot"
dc vin 0.1 0.7 0.1
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 5 sweep: the analysis left no plot"
  quit 1
end
let const.want[5] = length(v(a))
let const.dv = v(a) - v(c)
let w = const.want[5]
if not (w > 6.5)
  echo "ERROR: 5 sweep: the sweep has $&w rows, expected 7"
  quit 1
end

option noopalter
echo "MARK 6"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 6 op-noalter: the analysis left no plot"
  quit 1
end
let const.want[6] = length(v(a))
let const.ref[6] = v(a) - v(c)
* the first analog pass is not the operating point of this circuit
let d = abs(const.ref[6] - const.ref[0])
if not (d > 0.1)
  let x = const.ref[0]
  let f = const.ref[6]
  echo "ERROR: the operating point has $&x V across n1 and the first analog pass $&f V, expected more than 0.1 V between them: this circuit does not tell the first pass from the operating point"
  quit 1
end

source display-accept-mixed-fail.cir
echo "MARK 7"
op
let const.want[7] = 0

* the search by a transient off
optran 1 1 1 0 0 0
source display-accept-mixed-nopoint.cir
echo "MARK 8"
op
let const.want[8] = 0

source display-accept-points.cir
echo "MARK 9"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 9 op-plain: the analysis left no plot"
  quit 1
end
let const.want[9] = length(v(a))
let const.ref[9] = v(a)

source display-accept-mixed.cir
echo "MARK 10"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 10 op-again: the analysis left no plot"
  quit 1
end
let const.want[10] = length(v(a))
let const.ref[10] = v(a) - v(c)

reset
echo "MARK 11"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 11 op-reset: the analysis left no plot"
  quit 1
end
let const.want[11] = length(v(a))
let const.ref[11] = v(a) - v(c)

source display-accept-mixed.cir
option klu
echo "MARK 12"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 12 op-klu: the analysis left no plot"
  quit 1
end
let const.want[12] = length(v(a))
let const.ref[12] = v(a) - v(c)
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(52) * 0
let const.ndg = vector(13) * 0
let const.order = vector(13) * 0
let const.wrong = vector(13) * 0
let const.sec = -1
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 200000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "MARK "
  if $hit eq 0
    strslice num "$line" 5 3
    let const.sec = $num
  end
  strstr hit "$line" "OSDI"
  if $hit eq 0 and const.sec > -0.5 and const.sec < 12.5
    let s = const.sec
    strstr hit "$line" "OSDI(debug) n1: DG "
    if $hit eq 0
      let const.ndg[s] = const.ndg[s] + 1
    end
    strstr hit "$line" "OSDI n1: "
    if $hit eq 0
* which task: 0 to 3 in the order of the module, 4 for none of them
      let kind = 4
      strstr hit "$line" "TS "
      if $hit eq 9
        let kind = 0
      end
      strstr hit "$line" "DS "
      if $hit eq 9
        let kind = 1
      end
      strstr hit "$line" "WS "
      if $hit eq 9
        let kind = 2
      end
      strstr hit "$line" "MS "
      if $hit eq 9
        let kind = 3
      end
      if kind < 3.5
        let const.cnt[4 * s + kind] = const.cnt[4 * s + kind] + 1
      end
      let j = const.nd[s]
      if not (abs(kind - j % 4) < 0.5)
        let const.order[s] = const.order[s] + 1
      end
* $strobe: the time and the voltage of the line are those of its point
      if kind < 0.5
        let k = floor(j / 4)
        let t = -1
        strslice tok "$line" 12 21
        let t = $tok
        let x = -1000
        strslice tok "$line" 36 14
        let x = $tok
* v: the voltage of the point of this line, 1000 where there is no such
* point; dt: how far the time of the line is from the time of that point
        let v = 1000
        let dt = abs(t)
        if abs(s - 4) < 0.5
          let dt = 1
          if k < const.want[4] - 0.5
            let v = const.tv[k]
            let dt = abs(t - const.tt[k]) - 1e-12 * abs(t)
          end
        else
          if abs(s - 5) < 0.5
            if k < const.want[5] - 0.5
              let v = const.dv[k]
            end
          else
            if k < 0.5
              let v = const.ref[s]
            end
          end
        end
        let d = abs(x - v)
        if not (d < 1e-5 + 1e-5 * abs(v) and dt < 1e-25)
          let const.wrong[s] = const.wrong[s] + 1
          if const.wrong[s] < 1.5
            let const.seen[s] = x
          end
        else
          if d > const.dev
            let const.dev = d
          end
        end
      end
      let const.nd[s] = j + 1
    end
  end
end
fclose $fh

let f = const.ref[6]
let s = 0
foreach name op ac noise sens tran sweep op-noalter op-noend op-nopoint op-plain op-again op-reset op-klu
  let w = const.want[s]
  let g = const.ndg[s]
  let c0 = const.cnt[4 * s]
  let c1 = const.cnt[4 * s + 1]
  let c2 = const.cnt[4 * s + 2]
  let c3 = const.cnt[4 * s + 3]
  echo "INFO: $&s $name: $&w wanted, lines: $&c0 of strobe, $&c1 of display, $&c2 of write, $&c3 of monitor, $&g of debug"
  if abs(s - 7) < 0.5 or abs(s - 8) < 0.5
* the two analyses that fail
    let c = const.nd[s]
    if not (abs(w) < 0.5)
      echo "ERROR: $&s $name: the operating point analysis was not run"
      quit 1
    end
    if not (c < 0.5)
      echo "ERROR: $&s $name: the four tasks have printed $&c lines in an operating point analysis that failed, expected none: no point was accepted"
      quit 1
    end
    if not (g > 1.5)
      echo "ERROR: $&s $name: debug has printed $&g lines, expected one in every iteration of the passes"
      quit 1
    end
  else
    if not (w > 0.5)
      echo "ERROR: $&s $name: the analysis left nothing to count by"
      quit 1
    end
    if not (abs(c0 - w) + abs(c1 - w) + abs(c2 - w) + abs(c3 - w) < 0.5)
      echo "ERROR: $&s $name: the four tasks have printed $&c0, $&c1, $&c2 and $&c3 lines, expected $&w of each: one for each point that the analysis accepts"
      quit 1
    end
    let c = const.wrong[s]
    if not (c < 0.5)
      let x = const.seen[s]
      let v = const.ref[0]
      echo "ERROR: $&s $name: $&c lines of strobe have another time or voltage than the point that they are the lines of; the first of them has $&x V. The operating point of display-accept-mixed.cir has $&v V across n1 and its first analog pass $&f V"
      quit 1
    end
    let c = const.order[s]
    if not (c < 0.5)
      echo "ERROR: $&s $name: $&c lines of the four tasks are not in the order of the module, TS DS WS MS for each evaluation"
      quit 1
    end
    if not (g > w + 0.5)
      echo "ERROR: $&s $name: debug has printed $&g lines for $&w points, expected more, one in every iteration"
      quit 1
    end
  end
  let s = s + 1
end

let x = const.ref[0]
echo "INFO: the lines of the operating point, once, in a circuit with event-driven instances: $&x V across n1 where the first analog pass has $&f V; none in an analysis that fails; the largest distance of a line from its point is $&const.dev V"
quit 0
