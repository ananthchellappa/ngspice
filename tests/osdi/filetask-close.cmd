* $fclose: a write behind it goes nowhere until the module opens the name
* again, and the open of a name that was closed appends
*
* A close belongs to the iteration, as a text of $fstrobe does: the
* instance holds it, and it takes effect where the point is accepted
* (doc/claude/specs/osdi-file-tasks.md). Inside one evaluation the order
* of the module holds: what it writes behind its own close is not written,
* unless it has opened the name again in between. A file that the module
* has closed stays closed for what is written to its descriptor, also at
* the points that follow, until the module opens the name again; that
* open gives the descriptor that the name has in the run, and the file is
* not made anew.
*
* filetask-close.cir has three instances behind a sine in a circuit that
* is linear:
*   n1  ft_close (filetask.va), again = 0. In every evaluation: it opens
*       filetask-close.tmp, writes C1, closes the file and writes C2.
*   n2  ft_close, again = 1: the same with filetask-close-again.tmp, and
*       then it opens the file once more and writes C3.
*   n3  ft_keep (filekeep.va, compiled with hidden state). It opens
*       filetask-close-keep.tmp under @(initial_step), keeps the
*       descriptor, and writes KP to it in every evaluation, and KV with
*       the descriptor to the standard output. Behind that statement it
*       closes the file under @(timer(2n)) and opens it again under
*       @(timer(4n)).
*
* What is held, for 'tran 0.5n 6n':
*   - filetask-close.tmp has the line C1 of each row of the plot, with
*     the time of the row, and no line C2;
*   - filetask-close-again.tmp has C1 and C3 of each row, and no C2;
*   - filetask-close-keep.tmp has the line KP of each row up to 2 ns, the
*     row at 2 ns included, whose line is written before the close, and
*     of each row behind 4 ns: not of the row at 4 ns, whose line is
*     written before the open, and of no row between the two. The lines
*     from before the close are there: the open at 4 ns appends;
*   - the transient has rows between 2 ns and 4 ns, or this would hold
*     nothing;
*   - every line KV has one and the same descriptor, which is not 0: the
*     open at 4 ns gives the descriptor that the name had.
*
* The lines of KV are read in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-close.tmp filetask-close-again.tmp filetask-close-keep.tmp
osdi filetask_compact.osdi
osdi filekeep_hs.osdi
source filetask-close.cir

* defined before the analysis, each with a value that fails
let rows = -1
* the rows up to the close, between the close and the open, the row of
* the open included, and behind the open
let nbefore = -1
let ngap = -1
let nafter = -1
* the lines of a file, those that are not its lines in their order, and
* those with another time than their row
let nd = -1
let other = 1000
let wrong = 1000
* the row that the next line of the third file is the line of
let row = 0
* the lines of KV, and those with another descriptor than the first
let nkv = -1
let fdiff = 1000
let nall = 0

tran 0.5n 6n
let const.rows = length(tran1.time)
if not (const.rows > 10)
  echo "ERROR: the transient has $&const.rows rows, expected more than 10"
  quit 1
end
let const.nbefore = 0
let const.ngap = 0
let const.nafter = 0
let k = 0
while k < const.rows - 0.5
  if tran1.time[k] < 2.0005e-9
    let const.nbefore = const.nbefore + 1
  else
    if tran1.time[k] < 4.0005e-9
      let const.ngap = const.ngap + 1
    else
      let const.nafter = const.nafter + 1
    end
  end
  let k = k + 1
end
echo "INFO: $&const.rows rows: $&const.nbefore up to 2 ns, $&const.ngap behind it up to 4 ns, $&const.nafter behind 4 ns"
if not (const.nbefore > 2.5)
  echo "ERROR: the transient has $&const.nbefore rows up to 2 ns, expected three or more"
  quit 1
end
if not (const.ngap > 2.5)
  echo "ERROR: the transient has $&const.ngap rows behind 2 ns and up to 4 ns, expected three or more: this run does not show a file that is closed"
  quit 1
end
if not (const.nafter > 2.5)
  echo "ERROR: the transient has $&const.nafter rows behind 4 ns, expected three or more"
  quit 1
end

* --- the files of n1 and n2 --------------------------------------------------
foreach name filetask-close.tmp filetask-close-again.tmp
  let per = 1
  set same = 1
  strcmp same "$name" "filetask-close-again.tmp"
  if $same eq 0
    let per = 2
  end
  let const.nd = 0
  let const.other = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  fopen fh $name r
  if $fh < 0
    echo "ERROR: $name cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
* C1 of each row, and behind it C3 in the file of n2
      let kind = 4
      strstr hit "$line" "C1 "
      if $hit eq 0
        let kind = 0
      end
      strstr hit "$line" "C3 "
      if $hit eq 0
        let kind = 1
      end
      if not (abs(kind - const.nd % per) < 0.5)
        let const.other = const.other + 1
      end
      let k = floor(const.nd / per)
      let t = -1
      strslice tok "$line" 3 21
      let t = $tok
      let d = 1
      if k < const.rows - 0.5
        let d = abs(t - tran1.time[k]) - 1e-12 * abs(t)
      end
      if not (d < 1e-25)
        let const.wrong = const.wrong + 1
      end
      let const.nd = const.nd + 1
    end
  end
  fclose $fh
  echo "INFO: $name has $&const.nd lines for $&const.rows rows"
  if not (abs(const.nd - per * const.rows) < 0.5)
    echo "ERROR: $name has $&const.nd lines for $&const.rows rows, expected $&per for each accepted timepoint: what is written before the close, and behind an open that follows it"
    quit 1
  end
  if not (const.other < 0.5)
    echo "ERROR: $name has $&const.other lines that are not C1, or C1 and C3, of each row: a line C2 is written behind the close"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $name has $&const.wrong lines with another time than the row of the plot that they are the lines of"
    quit 1
  end
end

* --- the file of n3 ----------------------------------------------------------
let const.nd = 0
let const.other = 0
let const.wrong = 0
let const.row = 0
let const.nall = 0
set len = 0
fopen fh filetask-close-keep.tmp r
if $fh < 0
  echo "ERROR: filetask-close-keep.tmp cannot be read: the module has not written its file"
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
* the row of this line: the next one, or the first one behind the gap
    if abs(const.row - const.nbefore) < 0.5
      let const.row = const.nbefore + const.ngap
    end
    let t = -1
    strslice tok "$line" 3 21
    let t = $tok
    let d = 1
    if const.row < const.rows - 0.5
      let d = abs(t - tran1.time[const.row]) - 1e-12 * abs(t)
    end
    if not (d < 1e-25)
      let const.wrong = const.wrong + 1
    end
    let const.row = const.row + 1
    let const.nd = const.nd + 1
  end
end
fclose $fh
echo "INFO: filetask-close-keep.tmp has $&const.nd lines"
if not (abs(const.nd - (const.nbefore + const.nafter)) < 0.5)
  echo "ERROR: filetask-close-keep.tmp has $&const.nd lines, expected $&const.nbefore of the rows up to the close at 2 ns and $&const.nafter of the rows behind the open at 4 ns"
  quit 1
end
if not (const.other < 0.5)
  echo "ERROR: filetask-close-keep.tmp has $&const.other lines that are not KP"
  quit 1
end
if not (const.wrong < 0.5)
  echo "ERROR: filetask-close-keep.tmp has $&const.wrong lines with another time than their row: the rows up to 2 ns, then those behind 4 ns"
  quit 1
end

* --- the descriptor that n3 has ----------------------------------------------
let const.nkv = 0
let const.fdiff = 0
let const.nall = 0
set fdfirst = ""
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "OSDI n3: KV "
  if $hit eq 0
    strslice tok "$line" 34 20
    if const.nkv < 0.5
      set fdfirst = "$tok"
    end
    set same = 1
    strcmp same "$tok" "$fdfirst"
    if $same ne 0
      let const.fdiff = const.fdiff + 1
    end
    let const.nkv = const.nkv + 1
  end
end
fclose $fh
echo "INFO: $&const.nkv lines KV, the first with $fdfirst, $&const.fdiff with another descriptor"
if not (abs(const.nkv - const.rows) < 0.5)
  echo "ERROR: n3 has printed $&const.nkv lines KV for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (const.fdiff < 0.5)
  echo "ERROR: $&const.fdiff lines KV have another descriptor than the first, $fdfirst: the open of a name that was closed gives the descriptor that the name has"
  quit 1
end

shell rm -f filetask-close.tmp filetask-close-again.tmp filetask-close-keep.tmp
echo "INFO: a file that is closed is not written to until its name is opened again, and then appended to"
quit 0
