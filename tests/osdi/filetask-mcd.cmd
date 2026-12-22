* multichannel descriptors: a write to one, to two that are or-ed, and to
* one with the standard output beside it; and the file descriptors of the
* standard output, the standard error and the standard input
*
* $fopen with a name alone asks for a multichannel descriptor: one bit of
* an integer for each file, so that the descriptors of several files can
* be or-ed into one, and a write to that goes to each of them. Bit 0 is
* the standard output. $fopen with a type asks for a file descriptor,
* whose highest bit is set, and the first three of those are the standard
* input, output and error (Verilog-AMS LRM 2023, 9.5.1;
* doc/claude/specs/osdi-file-tasks.md). A text for the standard output or
* the standard error is printed as a text of a display task is, with the
* name of its instance: held until the point is accepted, or at once for
* $fdebug.
*
* filetask_compact.osdi is filetask.va. ft_mcd, n1 of filetask-mcd.cir, is
* 1 mS behind a sine in a circuit that is linear. In every evaluation it
* opens filetask-mcd-1.tmp and filetask-mcd-2.tmp without a type, m1 and
* m2, and writes, each line with the time in 16 digits:
*   M1  $fstrobe  to m1
*   MB  $fstrobe  to m1 | m2
*   MS  $fstrobe  to m2 | 1
*   SO  $fstrobe  to the file descriptor of the standard output
*   SE  $fstrobe  to that of the standard error
*   SI  $fstrobe  to that of the standard input
*   DO  $fdebug   to the descriptor 1, the standard output
*   DE  $fdebug   to the file descriptor of the standard error
*   MV  $strobe   m1 and m2
*
* What is held, for 'tran 1n 5n':
*   - filetask-mcd-1.tmp has the lines M1 and MB of each row of the plot,
*     in that order and with the time of the row, and no other line: the
*     line that the file had before the run is gone, since the first open
*     of a multichannel name in a run makes the file anew;
*   - filetask-mcd-2.tmp has MB and MS of each row, likewise;
*   - the run has printed "OSDI n1: MS", "OSDI n1: SO", "OSDI n1: SE" and
*     "OSDI n1: MV" once for each row, and those of the standard output
*     in the order of the module, MS SO MV, with the time of their row;
*   - every line of MV says m1=2 m2=4: the first two bits behind bit 0;
*   - "OSDI(debug) n1: DO" and "OSDI(debug) n1: DE" are there once for
*     every iteration of the run;
*   - filetask-mcd.absent: no line of SI, and no line of a file on the
*     standard output.
*
* The driver has the standard output and the standard error of the run in
* one file, so this test does not tell the two apart. The lines are
* counted in what the run has printed so far, see display-accept-tran.cmd:
* run by hand, the standard output has to be a file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-mcd-1.tmp filetask-mcd-2.tmp filetask-mcd-use.tmp
* a line in each file from before the run, which the run has to take away
echo STALE > filetask-mcd-1.tmp
echo STALE > filetask-mcd-2.tmp
foreach name filetask-mcd-1.tmp filetask-mcd-2.tmp
  fopen fh $name r
  if $fh < 0
    echo "ERROR: $name is not there before the run: this run does not show a file that is made anew"
    quit 1
  end
  fclose $fh
end
osdi filetask_compact.osdi
source filetask-mcd.cir

* defined before the analysis, each with a value that fails
let rows = -1
let totiter = -1
* per file: its lines, those that are not of its two tasks or out of
* their order, and those out of time
let nd = -1
let other = 1000
let wrong = 1000
* in what the run printed: the lines of MS, SO, MV and SE, of DO and DE,
* the lines of MV with the two descriptors, those of the standard output
* out of order or out of time
let cnt = vector(4) - 1000
let ndo = -1
let nde = -1
let nmv = -1
let ns = 0
let order = 1000
let late = 1000
let nall = 0

tran 1n 5n
let const.rows = length(tran1.time)
if not (const.rows > 10)
  echo "ERROR: the transient has $&const.rows rows, expected more than 10"
  quit 1
end
rusage totiter > filetask-mcd-use.tmp
fopen fh filetask-mcd-use.tmp r
fread line $fh len
fclose $fh
shell rm -f filetask-mcd-use.tmp
strstr found "$line" "Total iterations = "
if $found ne 0
  echo "ERROR: 'rusage totiter' did not report the iterations, its line is [$line]"
  quit 1
end
strslice num "$line" 19 12
let const.totiter = $num
if not (const.totiter > const.rows + 1.5)
  echo "ERROR: the run has $&const.totiter iterations for $&const.rows rows, expected more: this run does not tell an iteration from an accepted timepoint"
  quit 1
end

* --- the two files ---------------------------------------------------------
foreach file 1 2
  let const.nd = 0
  let const.other = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  set name = filetask-mcd-1.tmp
  set same = 1
  strcmp same "$file" "2"
  if $same eq 0
    set name = filetask-mcd-2.tmp
  end
  fopen fh $name r
  if $fh < 0
    echo "ERROR: file $file: $name cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
* the first file has M1 and MB of each row, the second MB and MS
      let kind = 4
      strstr hit "$line" "M1 "
      if $hit eq 0
        let kind = 4 * ($file - 1)
      end
      strstr hit "$line" "MB "
      if $hit eq 0
        let kind = 2 - $file
      end
      strstr hit "$line" "MS "
      if $hit eq 0
        let kind = 7 - 3 * $file
      end
      if not (abs(kind - const.nd % 2) < 0.5)
        let const.other = const.other + 1
      end
      let k = floor(const.nd / 2)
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
  echo "INFO: file $file: $&const.nd lines for $&const.rows rows"
  if not (abs(const.nd - 2 * const.rows) < 0.5)
    echo "ERROR: file $file: the file has $&const.nd lines for $&const.rows rows, expected two for each accepted timepoint and none from before the run"
    quit 1
  end
  if not (const.other < 0.5)
    echo "ERROR: file $file: $&const.other lines are not the two of the file in their order (M1 MB in the first file, MB MS in the second)"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: file $file: $&const.wrong lines have another time than the row of the plot that they are the lines of"
    quit 1
  end
end

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(4) * 0
let const.ndo = 0
let const.nde = 0
let const.nmv = 0
let const.order = 0
let const.late = 0
let const.nall = 0
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "OSDI(debug) n1: DO "
  if $hit eq 0
    let const.ndo = const.ndo + 1
  end
  strstr hit "$line" "OSDI(debug) n1: DE "
  if $hit eq 0
    let const.nde = const.nde + 1
  end
  strstr hit "$line" "OSDI n1: SE "
  if $hit eq 0
    let const.cnt[3] = const.cnt[3] + 1
  end
* the three of the standard output, 0 to 2 in the order of the module
  let kind = 4
  strstr hit "$line" "OSDI n1: MS "
  if $hit eq 0
    let kind = 0
  end
  strstr hit "$line" "OSDI n1: SO "
  if $hit eq 0
    let kind = 1
  end
  strstr hit "$line" "OSDI n1: MV "
  if $hit eq 0
    let kind = 2
    strstr hit "$line" "m1=2 m2=4"
    if $hit eq 34 and $len eq 43
      let const.nmv = const.nmv + 1
    end
  end
  if kind < 3.5
    let const.cnt[kind] = const.cnt[kind] + 1
    if not (abs(kind - const.ns % 3) < 0.5)
      let const.order = const.order + 1
    end
    let k = floor(const.ns / 3)
    let t = -1
    strslice tok "$line" 12 21
    let t = $tok
    let d = 1
    if k < const.rows - 0.5
      let d = abs(t - tran1.time[k]) - 1e-12 * abs(t)
    end
    if not (d < 1e-25)
      let const.late = const.late + 1
    end
    let const.ns = const.ns + 1
  end
end
fclose $fh

let nms = const.cnt[0]
let nso = const.cnt[1]
let nv = const.cnt[2]
let nse = const.cnt[3]
echo "INFO: $&const.rows rows and $&const.totiter iterations, with these lines: $&nms of MS, $&nso of SO, $&nv of MV, $&nse of SE, $&const.ndo of DO, $&const.nde of DE"
if not (abs(nms - const.rows) < 0.5)
  echo "ERROR: the write to a file and the standard output (m2 | 1) has printed $&nms lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nso - const.rows) < 0.5)
  echo "ERROR: the write to the file descriptor of the standard output has printed $&nso lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nse - const.rows) < 0.5)
  echo "ERROR: the write to the file descriptor of the standard error has printed $&nse lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nv - const.rows) < 0.5)
  echo "ERROR: strobe has printed $&nv lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(const.nmv - const.rows) < 0.5)
  echo "ERROR: $&const.nmv of $&const.rows lines of MV say m1=2 m2=4, expected all: the two files have the first two bits behind bit 0"
  quit 1
end
if not (const.order < 0.5)
  echo "ERROR: $&const.order lines of the standard output are not in the order of the module, MS SO MV for each accepted timepoint"
  quit 1
end
if not (const.late < 0.5)
  echo "ERROR: $&const.late lines of the standard output have another time than the row of the plot that they are the lines of"
  quit 1
end
if not (abs(const.ndo - const.totiter) < 0.5)
  echo "ERROR: fdebug to the standard output has printed $&const.ndo lines in $&const.totiter iterations, expected one in every iteration"
  quit 1
end
if not (abs(const.nde - const.totiter) < 0.5)
  echo "ERROR: fdebug to the standard error has printed $&const.nde lines in $&const.totiter iterations, expected one in every iteration"
  quit 1
end

shell rm -f filetask-mcd-1.tmp filetask-mcd-2.tmp
echo "INFO: two multichannel files, the standard output beside one, and the descriptors of the standard streams"
quit 0
