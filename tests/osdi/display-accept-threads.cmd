* the lines of the display tasks of two instances that two threads evaluate:
* one block of each at each accepted timepoint, in the order of the circuit
*
* display-accept-tran.cmd says what the rule is and what disptask.va prints,
* display-accept-again.cmd what is held for two instances. Here num_threads
* is 2 and osdi_threads_from is 1: the loader gives the two instances of
* display-accept-two.cir to two threads in every load (threads-all.cmd shows
* that it does, for one instance), so a text is handed over by the thread
* that evaluates its instance. A loader that printed it there would print
* the lines of n1 and n2 in the order in which the threads came to them; the
* loader holds each text in the list of its instance, which no other thread
* touches, and prints the lists behind the load, on one thread and in the
* order of the circuit.
*
* Three transients 'tran 1n 7n 0 1n' with KLU: a first one, a second one
* behind it, and a third one behind 'reset'. What is held for each of them
* is what display-accept-again.cmd holds for the display tasks: as many
* lines of each task of each instance as the plot has rows, in blocks of
* eight with the same instance first, and one time in a block.
*
* $debug prints in every iteration, from the thread that evaluates, and so
* does every message of another level. The loader writes the name of the
* instance and the text of a message in one call, so a line is whole
* whichever thread has written it: each instance has one line of $debug
* for every iteration of its transient ('rusage totiter'). A loader that
* writes the name in one call and the text in the next lets two threads
* write the two names and then the two texts, "OSDI(debug) n1:
* OSDI(debug) n2: DG ..." and behind it a line "DG ..." without a name.
* Lines with two names and lines without one are counted, and there has
* to be none of either.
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
set num_threads = 2
set osdi_threads_from = 1
set norefvalue
osdi disptask_compact.osdi

* defined before the first analysis, each with a value that fails
let nsec = 6
let rows = vector(6) - 1000
* per section: the lines of each task of each instance (8), the whole
* lines of $debug of each instance (2), its lines with two names and those
* without one, the iterations of the transient, all display lines, the
* first instance of a block, the lines out of order and the lines out of
* time
let cnt = vector(48) - 1000
let ndg = vector(12) - 1000
let two = vector(6) + 1000
let bare = vector(6) + 1000
let iters = vector(6) - 1000
let itprev = 0
let nd = vector(6) * 0
let first = vector(6) - 1
let order = vector(6) + 1000
let wrong = vector(6) + 1000
let tblock = vector(6) - 1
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
    foreach solver klu
      source display-accept-two.cir
      option $solver
* the iterations that the circuit has made before a transient: none in a
* circuit that was read or reset just now
      let const.itprev = 0
      foreach round first second reset
        set same = 1
        strcmp same "$round" "reset"
        if $same eq 0
          reset
          option $solver
          let const.itprev = 0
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
* the iterations of this transient: 'rusage totiter' counts those of the
* circuit
        rusage totiter > display-accept-threads.tmp
        fopen fh display-accept-threads.tmp r
        fread line $fh len
        fclose $fh
        shell rm -f display-accept-threads.tmp
        strstr found "$line" "Total iterations = "
        if $found ne 0
          echo "ERROR: $solver, $round transient: 'rusage totiter' did not report the iterations, its line is [$line]"
          quit 1
        end
        strslice num "$line" 19 12
        let const.iters[const.sec] = $num - const.itprev
        let const.itprev = $num
      end
    end
  end
end
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(48) * 0
let const.ndg = vector(12) * 0
let const.two = vector(6) * 0
let const.bare = vector(6) * 0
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
* a text of $debug without the name of its instance
  strstr hit "$line" "DG "
  if $hit eq 0 and const.sec > -0.5 and const.sec < 5.5
    let const.bare[const.sec] = const.bare[const.sec] + 1
  end
  strstr hit "$line" "OSDI"
  if $hit eq 0 and const.sec > -0.5 and const.sec < 5.5
    let s = const.sec
* a line of $debug with a second name behind the first
    strstr hit "$line" "OSDI(debug) "
    if $hit eq 0
      strslice rest "$line" 4 400
      strstr hit "$rest" "OSDI"
      if $hit >= 0
        let const.two[s] = const.two[s] + 1
      end
    end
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
foreach solver klu
  foreach round first second reset
    let r = const.rows[s]
    let g1 = const.ndg[2 * s]
    let g2 = const.ndg[2 * s + 1]
    let lines = const.nd[s]
    let it = const.iters[s]
    let c2 = const.two[s]
    let c0 = const.bare[s]
    echo "INFO: $solver, $round transient: $&r rows, $&lines lines of the display tasks, $&it iterations, $&g1 and $&g2 whole lines of debug, $&c2 with two names and $&c0 without a name"
    if not (r > 10)
      echo "ERROR: $solver, $round transient: $&r rows, expected more than 10"
      quit 1
    end
    if not (it > r + 1.5)
      echo "ERROR: $solver, $round transient: $&it iterations for $&r rows, expected more: this run does not tell an iteration from an accepted timepoint"
      quit 1
    end
    if not (c2 + c0 < 0.5)
      echo "ERROR: $solver, $round transient: $&c2 lines of debug have the names of two instances and $&c0 texts of debug have none, expected no such line: two threads have written their names and then their texts"
      quit 1
    end
    if not (abs(g1 - it) + abs(g2 - it) < 0.5)
      echo "ERROR: $solver, $round transient: debug has printed $&g1 whole lines for n1 and $&g2 for n2 in $&it iterations, expected one of each in every iteration"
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
    let s = s + 1
  end
  let r = const.rows[s - 3]
  let c = const.rows[s - 1]
  if not (abs(r - c) < 0.5)
    echo "ERROR: $solver: the transient behind reset has $&c rows and the first one $&r, expected the same run"
    quit 1
  end
end

echo "INFO: one block of lines of each instance for each accepted timepoint, in the order of the circuit, and one whole line of debug of each instance for every iteration, with two threads that evaluate the two instances; the process had $&const.thr0 threads before the first transient and $&const.thr1 behind the last"
quit 0
