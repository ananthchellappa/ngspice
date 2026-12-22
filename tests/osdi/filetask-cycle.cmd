* a module that opens its file, writes a line and closes the file in every
* evaluation: one line for each accepted timepoint and instance, and the
* whole file
*
* The statement of @(initial_step) of a compact model runs in every
* evaluation, and so does one under a condition that holds throughout: a
* model that opens, writes and closes there does it five times where a
* point takes five evaluations. $fclose belongs to the iteration as a text
* of $fstrobe does: the instance holds it, and it takes effect where the
* point is accepted, behind the lines of all the instances of that point.
* A close of an iteration that is not accepted does not happen. The next
* open of the name, in the first evaluation of the next point, gets the
* descriptor that the name has in the run and appends
* (doc/claude/specs/osdi-file-tasks.md).
*
* filetask_compact.osdi is filetask.va. ft_cycle is the branches of ft_dio
* behind a sine of 5 V at 50 MHz, whose transient rejects timepoints, and
* in every evaluation: fd = $fopen(fname, "w"), the line CY with its id,
* the time in 16 digits and the voltage across the module, $fclose(fd).
*
* Two decks, 'tran 1n 7n 0 1n' in each. What is held:
*   one  filetask-cycle.cir, one instance: filetask-cycle.tmp has one line
*        for each row of the plot and no other, the k-th with the time and
*        the voltage of row k. A loader that carried out every close had
*        the file opened anew with "w" in every evaluation, and would
*        leave the line of the last evaluation alone; one that wrote where
*        the text comes had a line for every iteration.
*   two  filetask-cycle-two.cir, two instances that name one file: two
*        lines for each row, one of each instance, the same instance first
*        at every row. A loader that closed the file where the first
*        instance is accepted would lose the line of the second.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-cycle.tmp
osdi filetask_compact.osdi

* defined before the first analysis, each with a value that fails
let rows = -1
let per = -1
* the lines of the file, those of each instance, the instance that comes
* first, lines that are none of CY, out of order, out of time or voltage
let nd = -1
let cnt = vector(2) - 1000
let first = -1
let other = 1000
let order = 1000
let wrong = 1000
let nall = 0

foreach deck one two
  shell rm -f filetask-cycle.tmp
  destroy all
  let const.per = 1
  set same = 1
  strcmp same "$deck" "two"
  if $same eq 0
    source filetask-cycle-two.cir
    let const.per = 2
  else
    source filetask-cycle.cir
  end
  set before = "$curplot"
  tran 1n 7n 0 1n
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $deck: the analysis left no plot"
    quit 1
  end
  let const.rows = length(time)
  if not (const.rows > 10)
    echo "ERROR: $deck: the transient has $&const.rows rows, expected more than 10"
    quit 1
  end

  let const.nd = 0
  let const.cnt = vector(2) * 0
  let const.first = -1
  let const.other = 0
  let const.order = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  fopen fh filetask-cycle.tmp r
  if $fh < 0
    echo "ERROR: $deck: filetask-cycle.tmp cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      let id = 0
      strstr hit "$line" "CY 1 "
      if $hit eq 0
        let id = 1
      end
      strstr hit "$line" "CY 2 "
      if $hit eq 0
        let id = 2
      end
      if id > 0.5
        let const.cnt[id - 1] = const.cnt[id - 1] + 1
      else
        let const.other = const.other + 1
      end
* the instance of the first line is the first one at every row
      if const.first < 0
        let const.first = id
      end
      let want = const.first
      if const.nd % const.per > 0.5
        let want = 3 - const.first
      end
      if not (abs(id - want) < 0.5)
        let const.order = const.order + 1
      end
* and the line is that of row k
      let k = floor(const.nd / const.per)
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

  let c1 = const.cnt[0]
  let c2 = const.cnt[1]
  echo "INFO: $deck: $&const.rows rows; filetask-cycle.tmp has $&const.nd lines, $&c1 of n1 and $&c2 of n2, $&const.other others"
  if not (abs(c1 - const.rows) < 0.5)
    echo "ERROR: $deck: n1 has $&c1 lines in the file for $&const.rows rows, expected one for each accepted timepoint"
    quit 1
  end
  if not (abs(c2 - (const.per - 1) * const.rows) < 0.5)
    echo "ERROR: $deck: n2 has $&c2 lines in the file for $&const.rows rows, expected one for each accepted timepoint of a deck that has it"
    quit 1
  end
  if not (const.other < 0.5)
    echo "ERROR: $deck: filetask-cycle.tmp has $&const.other lines that are not CY of n1 or n2"
    quit 1
  end
  if not (const.order < 0.5)
    echo "ERROR: $deck: $&const.order lines are not in the order of the circuit, the same instance first at every timepoint"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $deck: $&const.wrong lines have another time or another voltage than the row of the plot that they are the lines of"
    quit 1
  end
end

shell rm -f filetask-cycle.tmp
echo "INFO: a file that is opened, written and closed in every evaluation has one line for each accepted timepoint and instance"
quit 0
