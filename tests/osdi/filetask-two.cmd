* two instances write to one file: the lines of both at every accepted
* timepoint, one instance after the other in the order of the circuit, and
* the same bytes when two threads evaluate them
*
* filetask-tran.cmd says what the rule is and what ft_dio of filetask.va
* writes. n1 and n2 of filetask-two.cir are two of them, with the id 1 and
* 2, and both name filetask-two.tmp for their four tasks and
* filetask-two-dbg.tmp for $fdebug. The table of the files is by name: the
* two instances get one descriptor for a name, and the file is opened
* once. Each instance holds its texts until the timepoint is accepted,
* where they are written instance after instance; a line of $fdebug is
* written when it comes, by the thread that evaluates its instance.
*
* Two transients 'tran 1n 7n 0 1n': one with num_threads 1, and behind
* 'reset' one with num_threads 2 and osdi_threads_from 1, with which the
* loader gives the two instances to two threads in every load
* (threads-all.cmd shows that it does). What is held, for each of them:
*   - filetask-two.tmp has eight lines for each row of the plot and no
*     other: the four of one instance in the order of the module, then the
*     four of the other, the same instance first in every eight;
*   - the eight lines have the time and the voltage of their row;
*   - filetask-two-dbg.tmp has one line of each instance for every
*     iteration of the transient ('rusage totiter') and every line of it
*     is whole, an id and a time and nothing else: two threads do not
*     write into each other's line.
* And the first file of the second transient has the bytes of that of the
* first, line for line.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set norefvalue
shell rm -f filetask-two.tmp filetask-two-dbg.tmp filetask-two-one.tmp filetask-two-use.tmp
osdi filetask_compact.osdi
source filetask-two.cir

* defined before the first analysis, each with a value that fails
let rows = -1
let iters = -1
* per run: the lines of the first file, those of each task of each
* instance (8), the instance that comes first, lines that are none of the
* tasks, out of order, out of time or voltage
let nd = -1
let cnt = vector(8) - 1000
let first = -1
let other = 1000
let order = 1000
let wrong = 1000
* the lines of $fdebug of each instance, and those that are not whole
let ndg = vector(2) - 1000
let broken = 1000
* the lines of the two first files that differ, and how many each has
let differ = 1000
let none = 0
let ntwo = 0
let nall = 0

foreach threads 1 2
  set same = 1
  strcmp same "$threads" "2"
  if $same eq 0
    shell mv filetask-two.tmp filetask-two-one.tmp
    set num_threads = 2
    set osdi_threads_from = 1
    reset
  else
    set num_threads = 1
  end
  set before = "$curplot"
  tran 1n 7n 0 1n
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $threads threads: the analysis left no plot"
    quit 1
  end
  let const.rows = length(time)
  if not (const.rows > 10)
    echo "ERROR: $threads threads: the transient has $&const.rows rows, expected more than 10"
    quit 1
  end
  rusage totiter > filetask-two-use.tmp
  fopen fh filetask-two-use.tmp r
  fread line $fh len
  fclose $fh
  shell rm -f filetask-two-use.tmp
  strstr found "$line" "Total iterations = "
  if $found ne 0
    echo "ERROR: 'rusage totiter' did not report the iterations, its line is [$line]"
    quit 1
  end
  strslice num "$line" 19 12
  let const.iters = $num

* --- the file of the four tasks -------------------------------------------
  let const.nd = 0
  let const.cnt = vector(8) * 0
  let const.first = -1
  let const.other = 0
  let const.order = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  fopen fh filetask-two.tmp r
  if $fh < 0
    echo "ERROR: $threads threads: filetask-two.tmp cannot be read: the modules have not written their file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
* which task, 0 to 3 in the order of the module, and which instance
      let kind = 4
      strstr hit "$line" "FS "
      if $hit eq 0
        let kind = 0
      end
      strstr hit "$line" "FD "
      if $hit eq 0
        let kind = 1
      end
      strstr hit "$line" "FW "
      if $hit eq 0
        let kind = 2
      end
      strstr hit "$line" "FM "
      if $hit eq 0
        let kind = 3
      end
      let id = 0
      strslice tok "$line" 0 5
      strstr hit "$tok" "1"
      if $hit eq 3
        let id = 1
      end
      strstr hit "$tok" "2"
      if $hit eq 3
        let id = 2
      end
      if kind < 3.5 and id > 0.5
        let const.cnt[4 * (id - 1) + kind] = const.cnt[4 * (id - 1) + kind] + 1
      else
        let const.other = const.other + 1
      end
* the instance of the first line is the first one of every eight
      if const.first < 0
        let const.first = id
      end
      let slot = const.nd % 8
      let want = const.first
      if slot > 3.5
        let want = 3 - const.first
      end
      if not (abs(kind - slot % 4) < 0.5)
        let const.order = const.order + 1
      else
        if not (abs(id - want) < 0.5)
          let const.order = const.order + 1
        end
      end
* and the eight are those of row k
      let k = floor(const.nd / 8)
      let t = -1
      strslice tok "$line" 5 21
      let t = $tok
      let v = 1e30
      strslice tok "$line" 29 13
      let v = $tok
      let d = 1
      let e = 1
      if k < const.rows - 0.5
        let d = abs(t - time[k]) - 1e-12 * abs(t)
        let e = abs(v - v(a)[k]) - 1e-6 * abs(v)
      end
      if not (d < 1e-25)
        let const.wrong = const.wrong + 1
      else
        if not (e < 1e-9)
          let const.wrong = const.wrong + 1
        end
      end
      let const.nd = const.nd + 1
    end
  end
  fclose $fh

  echo "INFO: $threads threads: $&const.rows rows and $&const.iters iterations; filetask-two.tmp has $&const.nd lines, instance $&const.first first"
  let k = 0
  while k < 7.5
    let c = const.cnt[k]
    if not (abs(c - const.rows) < 0.5)
      echo "ERROR: $threads threads: task $&k (FS FD FW FM of n1, then of n2) has written $&c lines for $&const.rows rows, expected one for each accepted timepoint"
      quit 1
    end
    let k = k + 1
  end
  if not (const.other < 0.5)
    echo "ERROR: $threads threads: filetask-two.tmp has $&const.other lines that are none of the four tasks of n1 and n2"
    quit 1
  end
  if not (const.order < 0.5)
    echo "ERROR: $threads threads: $&const.order lines are not in the order of the circuit: the four of one instance, then the four of the other, the same one first at every timepoint"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $threads threads: $&const.wrong lines have another time or another voltage than the row of the plot that they are the lines of"
    quit 1
  end

* --- the file of $fdebug ---------------------------------------------------
  let const.ndg = vector(2) * 0
  let const.broken = 0
  let const.nall = 0
  set len = 0
  fopen fh filetask-two-dbg.tmp r
  if $fh < 0
    echo "ERROR: $threads threads: filetask-two-dbg.tmp cannot be read: the modules have not written the file of fdebug"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      let id = 0
      strstr hit "$line" "FG 1 "
      if $hit eq 0
        let id = 1
      end
      strstr hit "$line" "FG 2 "
      if $hit eq 0
        let id = 2
      end
* a whole line is "FG", the id and a time of 21 characters
      if id > 0.5 and $len eq 26
        let const.ndg[id - 1] = const.ndg[id - 1] + 1
      else
        let const.broken = const.broken + 1
      end
    end
  end
  fclose $fh
  let g1 = const.ndg[0]
  let g2 = const.ndg[1]
  echo "INFO: $threads threads: filetask-two-dbg.tmp has $&g1 lines of n1 and $&g2 of n2, and $&const.broken that are not whole"
  if not (abs(g1 - const.iters) < 0.5)
    echo "ERROR: $threads threads: fdebug of n1 has written $&g1 whole lines in $&const.iters iterations, expected one in every iteration"
    quit 1
  end
  if not (abs(g2 - const.iters) < 0.5)
    echo "ERROR: $threads threads: fdebug of n2 has written $&g2 whole lines in $&const.iters iterations, expected one in every iteration"
    quit 1
  end
  if not (const.broken < 0.5)
    echo "ERROR: $threads threads: filetask-two-dbg.tmp has $&const.broken lines that are not one whole line of fdebug: two threads have written into each other's line"
    quit 1
  end
end

* --- the two first files, line for line -------------------------------------
let const.differ = 0
let const.none = 0
let const.ntwo = 0
fopen f1 filetask-two-one.tmp r
fopen f2 filetask-two.tmp r
if $f1 < 0 or $f2 < 0
  echo "ERROR: the files of the two transients cannot be read"
  quit 1
end
set len1 = 0
set len2 = 0
let const.nall = 0
while ($len1 >= 0 or $len2 >= 0) and const.nall < 100000
  fread line1 $f1 len1
  fread line2 $f2 len2
  let const.nall = const.nall + 1
  if $len1 >= 0
    let const.none = const.none + 1
  end
  if $len2 >= 0
    let const.ntwo = const.ntwo + 1
  end
  set same = 1
  strcmp same "$line1" "$line2"
  if $same ne 0
    let const.differ = const.differ + 1
  end
end
fclose $f1
fclose $f2
if not (abs(const.none - const.ntwo) < 0.5)
  echo "ERROR: the file has $&const.none lines with one thread and $&const.ntwo with two"
  quit 1
end
if not (const.none > 80)
  echo "ERROR: the file has $&const.none lines with one thread, expected more than 80"
  quit 1
end
if not (const.differ < 0.5)
  echo "ERROR: $&const.differ lines of the file differ between one thread and two"
  quit 1
end

shell rm -f filetask-two.tmp filetask-two-dbg.tmp filetask-two-one.tmp
echo "INFO: two instances write one file, with one thread and with two: $&const.none lines, the same"
quit 0
