* the lines of the display tasks of two instances, one block of each at each
* accepted timepoint, in every run: twice in one session, behind reset, with
* KLU and with Sparse
*
* display-accept-tran.cmd says what the rule is and what disptask.va prints.
* display-accept-two.cir has two instances of dispdio, n1 and n2, behind one
* sine. The loader holds the texts of the last evaluation of each instance
* and prints them when the timepoint is accepted, instance after instance in
* the order of the circuit. What it holds belongs to one evaluation of one
* run: nothing of it may be left for the next analysis, or lost in it, and
* 'reset' builds the instances anew.
*
* Six transients 'tran 1n 7n 0 1n': for each of KLU and Sparse a first one,
* a second one behind it, and a third one behind 'reset'. What is held, for
* each of them:
*   - each of TS, DS, WS and MS of n1 and of n2 has printed as many lines
*     as the plot has rows;
*   - the lines come in blocks of eight: the four of one instance in the
*     order of the module, then the four of the other, the same instance
*     first in every block of the run;
*   - the eight lines of a block have one time, the first block has time 0
*     and every block a later time than the one before;
*   - $debug of each instance has printed more lines than the plot has
*     rows, one for every iteration;
*   - the transient behind 'reset' has as many rows as the first one.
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

* defined before the first analysis, each with a value that fails
let nsec = 6
let rows = vector(6) - 1000
* per section: the lines of each task of each instance (8), those of $debug
* of each instance (2), all display lines, the first instance of a block,
* the lines out of order and the lines out of time
let cnt = vector(48) - 1000
let ndg = vector(12) - 1000
let nd = vector(6) * 0
let first = vector(6) - 1
let order = vector(6) + 1000
let wrong = vector(6) + 1000
let tblock = vector(6) - 1
let sec = -1
let nall = 0

foreach solver klu sparse
  source display-accept-two.cir
  option $solver
  foreach round first second reset
    set same = 1
    strcmp same "$round" "reset"
    if $same eq 0
      reset
      option $solver
    end
    let const.sec = const.sec + 1
    echo "MARK $&const.sec"
    set before = "$curplot"
    tran 1n 7n 0 1n
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $round transient: the analysis left no plot"
      quit 1
    end
    let const.rows[const.sec] = length(time)
  end
end
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(48) * 0
let const.ndg = vector(12) * 0
let const.order = vector(6) * 0
let const.wrong = vector(6) * 0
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
  if $hit eq 0 and const.sec > -0.5 and const.sec < 5.5
    let s = const.sec
    strstr hit "$line" "OSDI(debug) n1: DG "
    if $hit eq 0
      let const.ndg[2 * s] = const.ndg[2 * s] + 1
    end
    strstr hit "$line" "OSDI(debug) n2: DG "
    if $hit eq 0
      let const.ndg[2 * s + 1] = const.ndg[2 * s + 1] + 1
    end
    let inst = -1
    strstr hit "$line" "OSDI n1: "
    if $hit eq 0
      let inst = 0
    end
    strstr hit "$line" "OSDI n2: "
    if $hit eq 0
      let inst = 1
    end
    if inst > -0.5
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
        let const.cnt[8 * s + 4 * inst + kind] = const.cnt[8 * s + 4 * inst + kind] + 1
      end
      let j = const.nd[s]
      if j < 0.5
        let const.first[s] = inst
      end
* the place of the line in its block of eight
      let p = j % 8
      let wantinst = (const.first[s] + floor(p / 4)) % 2
      if not (abs(kind - p % 4) + abs(inst - wantinst) < 0.5)
        let const.order[s] = const.order[s] + 1
      end
* the time of the block: 0 for the first, later for each next one
      let t = -1
      strslice tok "$line" 12 21
      let t = $tok
      if p < 0.5
        let d = 1
        if j < 0.5
          let d = abs(t)
        else
          let d = const.tblock[s] * (1 + 1e-12) - t
        end
        let const.tblock[s] = t
      else
        let d = abs(t - const.tblock[s])
      end
      if not (d < 1e-25)
        let const.wrong[s] = const.wrong[s] + 1
      end
      let const.nd[s] = j + 1
    end
  end
end
fclose $fh

let s = 0
foreach solver klu sparse
  foreach round first second reset
    let r = const.rows[s]
    let g1 = const.ndg[2 * s]
    let g2 = const.ndg[2 * s + 1]
    let lines = const.nd[s]
    echo "INFO: $solver, $round transient: $&r rows, $&lines lines of the display tasks, $&g1 and $&g2 lines of debug"
    if not (r > 10)
      echo "ERROR: $solver, $round transient: $&r rows, expected more than 10"
      quit 1
    end
    let i = 0
    while i < 7.5
      let c = const.cnt[8 * s + i]
      if not (abs(c - r) < 0.5)
        let n = floor(i / 4) + 1
        let k = i % 4
        echo "ERROR: $solver, $round transient: task $&k (0 strobe, 1 display, 2 write, 3 monitor) of n$&n has printed $&c lines for $&r rows, expected one for each accepted timepoint"
        quit 1
      end
      let i = i + 1
    end
    let c = const.order[s]
    if not (c < 0.5)
      echo "ERROR: $solver, $round transient: $&c lines are not in their place, expected at each timepoint TS DS WS MS of one instance and then of the other"
      quit 1
    end
    let c = const.wrong[s]
    if not (c < 0.5)
      echo "ERROR: $solver, $round transient: $&c lines have another time than their block of eight, or a block is not later than the one before it"
      quit 1
    end
    if not (g1 > r + 1.5)
      echo "ERROR: $solver, $round transient: debug of n1 has printed $&g1 lines for $&r rows, expected more, one in every iteration"
      quit 1
    end
    if not (abs(g1 - g2) < 0.5)
      echo "ERROR: $solver, $round transient: debug has printed $&g1 lines for n1 and $&g2 for n2, expected one of each in every iteration"
      quit 1
    end
    let s = s + 1
  end
  let r = const.rows[s - 3]
  let c = const.rows[s - 1]
  if not (abs(r - c) < 0.5)
    echo "ERROR: $solver: the transient behind reset has $&c rows and the first one $&r, expected the same run"
    quit 1
  end
end

echo "INFO: one block of lines of each instance for each accepted timepoint, in two transients of one session and one behind reset, with KLU and with Sparse"
quit 0
