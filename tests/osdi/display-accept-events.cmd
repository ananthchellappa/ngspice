* a display task prints once for each accepted point where the instance is
* evaluated once more for its events, and the lines of a point at which the
* run stops or ends are printed before the run says so
*
* display-accept-tran.cmd says what the rule is. dispev of disptask.va has
*   EU  $strobe in the analog block, with the time and the input;
*   EA  $strobe in the statement of @(above(V(in) - vth)), vth 0.5 V;
*   ET  $strobe in the statement of @(timer(tdue)), and $finish behind it
*       where the parameter fin is 1.
* An event occurs behind the solution of a point, and the loader evaluates
* the instance once more for its statement: at an operating point and at a
* point of a sweep in OSDIopEvents(), at a timepoint in CKTaccept(). The
* text of EU is made in that evaluation as in every other one. The lines
* of a point are those of its last evaluation, once: EU and then the line
* of the event.
*
* n1 has its timer at 2 ns and n2 at 1 s. Nine analyses, and the lines
* that each instance has to print:
*   0  op, 1 V                    EU 1, EA 1
*   1  dc vin 0 1 0.25            EU one for each row, EA 1 (at 0.75 V)
*   2  dc vin 1 0 -0.25           EU one for each row, EA 1 (first point)
*   3  tran 0.1n 4n               EU one for each row, EA 1 (time 0), ET 1
*                                 of n1
*   4  the same with 'stop after 12': EU 12, one for each row, EA 1, and
*      no line behind the line that reports the breakpoint
*   5  resume                     EU one for each further row, ET 1 of n1
*   6  tran 0.1n 4n, n1 with fin=1 (display-accept-finish.cir): EU one for
*      each row, EA 1, ET 1 of n1 before the note of the event, and no line
*      behind the note that the transient ends
*   7  tran 0.1n 4n uic, the input an initial condition
*      (display-accept-events-uic.cir): EU one for time 0, which is no row
*      of the plot, and one for each row; EA 1 (time 0); ET 1 of n1
*   8  dc vin 1 0 -0.25 under ngbehavior=hs, where CKTop() finds every
*      point: as 2
* In the transients 3 and 6 the k-th line of EU of each instance has the
* time of row k. A line of EA or ET follows a line of the same instance.
*
* Which place prints a point. An operating point analysis prints where
* CKTop() returns. A transient and a sweep go through CKTop() as well, for
* time 0 and for a first point, and print where they accept the point
* themselves, so CKTop() must leave their lines alone. 3 and 6 do not see
* whether it does: the event of time 0 has occurred inside CKTop(), no
* evaluation follows, and a line that was printed there is gone at the
* accept. 7 sees it. With uic nothing is solved at time 0, the event of
* above() occurs where time 0 is accepted and the instance is evaluated
* once more there: a loader whose CKTop() prints for a transient prints the
* line of time 0 twice, ahead of that evaluation and behind it. So in 7 the
* first line of EU of each instance has the time 0, the line k behind it
* the time of row k - 1, and there is no line more.
* display-accept-events.once has the lines that come once in the run.
*
* The lines are counted in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi disptask_compact.osdi
source display-accept-events.cir

* defined before the first analysis, each with a value that fails
let nsec = 9
* per section: the lines of EU wanted, and for each instance (2) the lines
* of EU, EA and ET; lines of an event behind another instance, lines of EU
* with another time than their row, lines behind the report of the end
let want = vector(9) - 1000
let cnt = vector(54) - 2000
let stray = vector(9) + 1000
let wrong = vector(9) + 1000
let late = vector(9) + 1000
let before = vector(9) - 1000
let t3 = vector(1000) - 1
let t6 = vector(1000) - 1
let t7 = vector(1000) - 1
let tend7 = -1
let sec = -1
let nall = 0
let prev = -1
let ended = 0
* the lines of EA of each instance and of ET of n1 that each analysis has
* to print
let wantea = vector(9) * 0 + 1
let wantea[5] = 0
let wantet = vector(9) * 0
let wantet[3] = 1
let wantet[5] = 1
let wantet[6] = 1
let wantet[7] = 1

echo "MARK 0"
op
let const.want[0] = length(v(in))

echo "MARK 1"
dc vin 0 1 0.25
let const.want[1] = length(v(in))

echo "MARK 2"
dc vin 1 0 -0.25
let const.want[2] = length(v(in))

echo "MARK 3"
tran 0.1n 4n
let const.want[3] = length(time)
let const.t3 = time

source display-accept-events.cir
stop after 12
echo "MARK 4"
tran 0.1n 4n
let const.want[4] = length(time)
echo "MARK 5"
resume
let const.want[5] = length(time) - const.want[4]
delete all

source display-accept-finish.cir
echo "MARK 6"
tran 0.1n 4n
let const.want[6] = length(time)
let const.t6 = time

* time 0 is accepted and is no row of the plot: one point more than rows
source display-accept-events-uic.cir
echo "MARK 7"
tran 0.1n 4n uic
let const.want[7] = length(time) + 1
let const.t7 = time
let const.tend7 = time[length(time) - 1]

set ngbehavior = hs
source display-accept-events.cir
echo "MARK 8"
dc vin 1 0 -0.25
let const.want[8] = length(v(in))
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(54) * 0
let const.stray = vector(9) * 0
let const.wrong = vector(9) * 0
let const.late = vector(9) * 0
let const.before = vector(9) * 0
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
    let const.prev = -1
    let const.ended = 0
  end
* the lines that report that a run has stopped or has ended: the breakpoint,
* "<n> : condition met: stop after 12", and "Note: [dollar]finish: the
* transient ends at ..."
  strstr hit "$line" "condition met: stop"
  if $hit > 0 and $hit < 8
    let const.ended = 1
  end
  strstr hit "$line" "finish: the transient ends"
  if $hit eq 7
    let const.ended = 1
  end
* the note of the event that called it, "Note: n1: [dollar]finish in the
* statement of an event at ...": the lines of ET of n1 so far
  strstr hit "$line" "finish in the statement of an event"
  if $hit eq 11 and const.sec > -0.5 and const.sec < 8.5
    let const.before[const.sec] = const.cnt[6 * const.sec + 2]
  end
  strstr hit "$line" "OSDI n"
  if $hit eq 0 and const.sec > -0.5 and const.sec < 8.5
    let s = const.sec
    strslice ins "$line" 6 1
    let inst = $ins - 1
    let kind = 3
    strstr hit "$line" "EU "
    if $hit eq 9
      let kind = 0
    end
    strstr hit "$line" "EA "
    if $hit eq 9
      let kind = 1
    end
    strstr hit "$line" "ET "
    if $hit eq 9
      let kind = 2
    end
    if kind < 2.5 and inst > -0.5 and inst < 1.5
* the transients 3 and 6: the k-th line of EU of the instance is row k
      if kind < 0.5 and (abs(s - 3) < 0.5 or abs(s - 6) < 0.5)
        let k = const.cnt[6 * s + 3 * inst]
        let t = -1
        strslice tok "$line" 12 21
        let t = $tok
        let d = 1
        if k < const.want[s] - 0.5
          if s < 4.5
            let d = abs(t - const.t3[k]) - 1e-12 * abs(t)
          else
            let d = abs(t - const.t6[k]) - 1e-12 * abs(t)
          end
        end
        if not (d < 1e-25)
          let const.wrong[s] = const.wrong[s] + 1
        end
      end
* the transient 7, with uic: the first line of EU of the instance is time
* 0, which is no row, and the line k behind it is row k - 1
      if kind < 0.5 and abs(s - 7) < 0.5
        let k = const.cnt[6 * s + 3 * inst]
        let t = -1
        strslice tok "$line" 12 21
        let t = $tok
        let d = 1
        if k < 0.5
          let d = abs(t)
        else
          if k < const.want[s] - 0.5
            let d = abs(t - const.t7[k - 1]) - 1e-12 * abs(t)
          end
        end
        if not (d < 1e-25)
          let const.wrong[s] = const.wrong[s] + 1
        end
      end
      let const.cnt[6 * s + 3 * inst + kind] = const.cnt[6 * s + 3 * inst + kind] + 1
* the line of an event follows a line of its instance
      if kind > 0.5 and not (abs(inst - const.prev) < 0.5)
        let const.stray[s] = const.stray[s] + 1
      end
      let const.prev = inst
      if const.ended > 0.5
        let const.late[s] = const.late[s] + 1
      end
    end
  end
end
fclose $fh

let s = 0
foreach name op sweep-up sweep-down tran tran-stop tran-resume tran-finish tran-uic sweep-down-hs
  let w = const.want[s]
  let u1 = const.cnt[6 * s]
  let a1 = const.cnt[6 * s + 1]
  let e1 = const.cnt[6 * s + 2]
  let u2 = const.cnt[6 * s + 3]
  let a2 = const.cnt[6 * s + 4]
  let e2 = const.cnt[6 * s + 5]
  let wa = -1000
  let we = -1000
  let wa = const.wantea[s]
  let we = const.wantet[s]
  echo "INFO: $&s $name: $&w points, lines of n1: $&u1 EU, $&a1 EA, $&e1 ET, of n2: $&u2 EU, $&a2 EA, $&e2 ET"
  if not (w > 0.5)
    echo "ERROR: $&s $name: the analysis left no rows to count by"
    quit 1
  end
  if not (abs(u1 - w) + abs(u2 - w) < 0.5)
    echo "ERROR: $&s $name: the task of the analog block has printed $&u1 lines for n1 and $&u2 for n2, expected $&w of each: one for each point that the analysis accepts"
    quit 1
  end
  if not (abs(a1 - wa) + abs(a2 - wa) < 0.5)
    echo "ERROR: $&s $name: the statement of above() has printed $&a1 lines for n1 and $&a2 for n2, expected $&wa of each"
    quit 1
  end
  if not (abs(e1 - we) + abs(e2) < 0.5)
    echo "ERROR: $&s $name: the statement of timer() has printed $&e1 lines for n1 and $&e2 for n2, expected $&we and 0"
    quit 1
  end
  let c = const.stray[s]
  if not (c < 0.5)
    echo "ERROR: $&s $name: $&c lines of an event do not follow a line of their own instance"
    quit 1
  end
  let c = const.wrong[s]
  if not (c < 0.5)
    echo "ERROR: $&s $name: $&c lines of the analog block have another time than the row of the plot that they are the lines of"
    quit 1
  end
  let c = const.late[s]
  if not (c < 0.5)
    echo "ERROR: $&s $name: $&c lines of the module come behind the line that reports that the run has stopped or ended"
    quit 1
  end
  let s = s + 1
end
if not (const.want[4] > 11.5 and const.want[4] < 12.5)
  let w = const.want[4]
  echo "ERROR: the transient with 'stop after 12' has $&w rows at the breakpoint, expected 12"
  quit 1
end
if not (const.want[5] > 0.5)
  let w = const.want[5]
  echo "ERROR: resume has added $&w rows to the 12 of the breakpoint, expected the rest of the transient"
  quit 1
end
if not (const.want[6] < const.want[3] - 0.5)
  let w = const.want[6]
  let c = const.want[3]
  echo "ERROR: the transient with finish in the statement of the timer has $&w rows and the one without has $&c, expected it to end at 2 ns"
  quit 1
end
if not (const.tend7 > 3.9e-9)
  let c = const.tend7
  echo "ERROR: the transient with uic ends at $&c s, expected 4 ns: it has not run on display-accept-events-uic.cir"
  quit 1
end
if not (const.t7[0] > 0)
  let c = const.t7[0]
  echo "ERROR: the first row of the transient with uic has the time $&c s, expected a time behind 0: time 0 is counted as a point that is no row"
  quit 1
end
let c = const.before[6]
if not (abs(c - 1) < 0.5)
  echo "ERROR: $&c lines of the statement of the timer come before the note of its finish, expected its one line"
  quit 1
end

echo "INFO: one line of each display task for each accepted point where events occur, and the lines of the last point before the report that the run has stopped or ended"
quit 0
