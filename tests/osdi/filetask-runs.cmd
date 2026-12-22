* the files of a run: a second analysis card of the run appends, and a new
* run makes the file anew
*
* The table of the files of the modules is for one run: the 'run' command
* with all the analysis cards of the deck, or one analysis command
* (doc/claude/specs/osdi-file-tasks.md). The first open of a name in a run
* with the type "w", or without a type, makes the file anew. Where the
* run goes on to its next card the name is known: an open of it gives the
* descriptor again and the lines are appended. The next run knows no
* name.
*
* filetask-runs.cir has two transient cards, n1 of ft_dio (filetask.va),
* which opens filetask-runs.tmp in every evaluation and writes FS, FD, FW
* and FM for each accepted timepoint, and n2 of ft_keep (filekeep.va,
* compiled with hidden state), which opens filetask-runs-keep.tmp under
* @(initial_step), keeps the descriptor in a variable and writes KP with
* the time and its input for each accepted timepoint. Every analysis
* starts the variables of a module with hidden state over, so n2 opens its
* file once more where the second card begins.
*
* Three parts. What is held:
*   run    'run': the two cards make the plots tran1 and tran2.
*          filetask-runs.tmp has four lines for each row of tran1 and
*          behind them four for each row of tran2, each with the time and
*          the voltage of its row, and filetask-runs-keep.tmp one line for
*          each row of tran1 and then of tran2.
*   again  'tran 1n 3n 0 1n' twice, tran3 and tran4: both files have the
*          lines of tran4 and no line of tran3 or of the 'run' before.
*   reset  'reset' and the transient once more, tran5: the lines of tran5
*          alone.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-runs.tmp filetask-runs-dbg.tmp filetask-runs-keep.tmp
osdi filetask_compact.osdi
osdi filekeep_hs.osdi
source filetask-runs.cir

* defined before the first analysis, each with a value that fails: the
* rows of the first and of the second plot of a part, and their times and
* voltages
let ra = -1
let rb = -1
let ta = vector(2) - 1
let va = vector(2) + 1e30
let tb = vector(2) - 1
let vb = vector(2) + 1e30
* the lines of a file, those that are not of its tasks, out of order, out
* of time or voltage
let nd = -1
let other = 1000
let order = 1000
let wrong = 1000
let nall = 0

foreach part run again reset
  let const.ra = -1
  let const.rb = 0
  set same = 1
  strcmp same "$part" "run"
  if $same eq 0
    run
    let const.ra = length(tran1.time)
    let const.rb = -1
    let const.rb = length(tran2.time)
    let const.ta = tran1.time
    let const.va = tran1.v(a)
    let const.tb = tran2.time
    let const.vb = tran2.v(a)
  end
  strcmp same "$part" "again"
  if $same eq 0
    tran 1n 3n 0 1n
    tran 1n 3n 0 1n
    let const.ra = length(tran4.time)
    let const.ta = tran4.time
    let const.va = tran4.v(a)
  end
  strcmp same "$part" "reset"
  if $same eq 0
    reset
    tran 1n 3n 0 1n
    let const.ra = length(tran5.time)
    let const.ta = tran5.time
    let const.va = tran5.v(a)
  end
  if not (const.ra > 5)
    echo "ERROR: $part: the first transient of the part has $&const.ra rows, expected more than 5"
    quit 1
  end
  if not (const.rb > -0.5)
    echo "ERROR: $part: the second transient card has left no plot"
    quit 1
  end

* --- the file of the four tasks of n1 --------------------------------------
  let const.nd = 0
  let const.other = 0
  let const.order = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  fopen fh filetask-runs.tmp r
  if $fh < 0
    echo "ERROR: $part: filetask-runs.tmp cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      let kind = 4
      strstr hit "$line" "FS 1 "
      if $hit eq 0
        let kind = 0
      end
      strstr hit "$line" "FD 1 "
      if $hit eq 0
        let kind = 1
      end
      strstr hit "$line" "FW 1 "
      if $hit eq 0
        let kind = 2
      end
      strstr hit "$line" "FM 1 "
      if $hit eq 0
        let kind = 3
      end
      if kind > 3.5
        let const.other = const.other + 1
      end
      if not (abs(kind - const.nd % 4) < 0.5)
        let const.order = const.order + 1
      end
* the row of the line: one of the first plot, then one of the second
      let k = floor(const.nd / 4)
      let t = -1
      strslice tok "$line" 5 21
      let t = $tok
      let v = 1e30
      strslice tok "$line" 29 13
      let v = $tok
      let d = 1
      let e = 1
      if k < const.ra - 0.5
        let d = abs(t - const.ta[k]) - 1e-12 * abs(t)
        let e = abs(v - const.va[k]) - 1e-6 * abs(v)
      else
        if k < const.ra + const.rb - 0.5
          let d = abs(t - const.tb[k - const.ra]) - 1e-12 * abs(t)
          let e = abs(v - const.vb[k - const.ra]) - 1e-6 * abs(v)
        end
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
  echo "INFO: $part: $&const.ra and $&const.rb rows; filetask-runs.tmp has $&const.nd lines"
  if not (abs(const.nd - 4 * (const.ra + const.rb)) < 0.5)
    echo "ERROR: $part: filetask-runs.tmp has $&const.nd lines for $&const.ra and $&const.rb rows, expected four for each row of this run and none of a run before"
    quit 1
  end
  if not (const.other < 0.5)
    echo "ERROR: $part: filetask-runs.tmp has $&const.other lines that are none of the four tasks"
    quit 1
  end
  if not (const.order < 0.5)
    echo "ERROR: $part: $&const.order lines of filetask-runs.tmp are not in the order of the module, FS FD FW FM"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $part: $&const.wrong lines of filetask-runs.tmp have another time or another voltage than their row: the rows of the first plot of the run, then those of the second"
    quit 1
  end

* --- the file of n2, which keeps its descriptor ----------------------------
  let const.nd = 0
  let const.other = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  fopen fh filetask-runs-keep.tmp r
  if $fh < 0
    echo "ERROR: $part: filetask-runs-keep.tmp cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      strstr hit "$line" "KP "
      if $hit ne 0
        let const.other = const.other + 1
      end
      let k = const.nd
      let t = -1
      strslice tok "$line" 3 21
      let t = $tok
      let v = 1e30
      strslice tok "$line" 28 13
      let v = $tok
      let d = 1
      let e = 1
      if k < const.ra - 0.5
        let d = abs(t - const.ta[k]) - 1e-12 * abs(t)
        let e = abs(v - const.va[k]) - 1e-6 * abs(v)
      else
        if k < const.ra + const.rb - 0.5
          let d = abs(t - const.tb[k - const.ra]) - 1e-12 * abs(t)
          let e = abs(v - const.vb[k - const.ra]) - 1e-6 * abs(v)
        end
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
  echo "INFO: $part: filetask-runs-keep.tmp has $&const.nd lines"
  if not (abs(const.nd - (const.ra + const.rb)) < 0.5)
    echo "ERROR: $part: filetask-runs-keep.tmp has $&const.nd lines for $&const.ra and $&const.rb rows, expected one for each row of this run and none of a run before"
    quit 1
  end
  if not (const.other < 0.5)
    echo "ERROR: $part: filetask-runs-keep.tmp has $&const.other lines that are not KP"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $part: $&const.wrong lines of filetask-runs-keep.tmp have another time or another input than their row"
    quit 1
  end
end

shell rm -f filetask-runs.tmp filetask-runs-dbg.tmp filetask-runs-keep.tmp
echo "INFO: the second card of a run appends to the files of the first, and a new run makes them anew"
quit 0
