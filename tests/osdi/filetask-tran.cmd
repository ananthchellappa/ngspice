* $fstrobe, $fdisplay, $fwrite and $fmonitor write one line to their file
* for each accepted timepoint of a transient, and $fdebug one in every
* evaluation
*
* The file tasks of a module are display tasks with a file: the four that
* wait for an accepted iteration (Verilog-AMS LRM 2023, 9.4.6 and 9.5.2)
* and $fdebug, which writes in every iteration. A module hands the text of
* a task to the loader in the evaluation that made it, with the descriptor
* that $fopen gave it, and the loader evaluates in every iteration: of the
* operating point, of a timepoint, and of a timepoint that is solved and
* then rejected. doc/claude/specs/osdi-file-tasks.md says what the loader
* does with the files.
*
* filetask_compact.osdi is filetask.va. ft_dio, n1 of filetask-tran.cir, is
* 100 Ohm and a branch like a diode with 1 pF behind a sine of 5 V at
* 50 MHz. In every evaluation it opens filetask-tran.tmp with the type "w"
* and writes FS ($fstrobe), FD ($fdisplay), FW ($fwrite) and FM ($fmonitor)
* to it, each with its id, the time in 16 digits and the voltage across
* the module, and it opens filetask-tran-dbg.tmp and writes FG ($fdebug)
* with the time to that.
*
* What is held, for 'tran 1n 7n 0 1n':
*   - the run has rejected timepoints and more iterations than rows, or it
*     would not tell an evaluation from an accepted timepoint;
*   - filetask-tran.tmp has four lines for each row of the plot and no
*     other line, in the order of the module (FS FD FW FM), and the k-th
*     four have the time and the voltage of row k: one line of each task
*     for each accepted timepoint, time 0 included, and none for any other
*     time. The file is whole when the analysis has returned;
*   - filetask-tran-dbg.tmp has one line FG for every iteration of the run
*     and no other line;
*   - filetask-tran.absent: no text of a file task is on the standard
*     output or the standard error of the run.
*
* The files are written in the directory that the simulator runs in, which
* is the build directory of the test, and are read back from there.
*
* It fails on a ngspice that does not fill the three entries of the
* library (osdi_fopen, osdi_fclose, osdi_fwrite): $fopen is 0 there and no
* file is written.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-tran.tmp filetask-tran-dbg.tmp filetask-tran-use.tmp
osdi filetask_compact.osdi
source filetask-tran.cir

* defined before the analysis, each with a value that fails: they keep it
* if the analysis leaves no vectors, and a check on a vector that does not
* exist would pass
let rows = -1
let rejected = -1
let totiter = -1
* the lines of FS, FD, FW and FM, all lines of the file, and those of FG
let cnt = vector(4) - 1000
let nd = 0
let ndg = -1
* lines that are none of the four, lines out of the order of the module,
* and lines whose time or voltage is not that of their row
let other = 1000
let order = 1000
let wrong = 1000
let nall = 0

tran 1n 7n 0 1n
let const.rows = length(tran1.time)
if not (const.rows > 10)
  echo "ERROR: the transient has $&const.rows rows, expected more than 10"
  quit 1
end

rusage rejected > filetask-tran-use.tmp
fopen fh filetask-tran-use.tmp r
fread line $fh len
fclose $fh
strstr found "$line" "Rejected timepoints = "
if $found ne 0
  echo "ERROR: 'rusage rejected' did not report the rejected timepoints, its line is [$line]"
  quit 1
end
strslice num "$line" 22 12
let const.rejected = $num
rusage totiter > filetask-tran-use.tmp
fopen fh filetask-tran-use.tmp r
fread line $fh len
fclose $fh
shell rm -f filetask-tran-use.tmp
strstr found "$line" "Total iterations = "
if $found ne 0
  echo "ERROR: 'rusage totiter' did not report the iterations, its line is [$line]"
  quit 1
end
strslice num "$line" 19 12
let const.totiter = $num
if not (const.rejected > 0.5)
  echo "ERROR: the transient has rejected $&const.rejected timepoints, expected one or more: this run does not tell a rejected timepoint from an accepted one"
  quit 1
end
if not (const.totiter > const.rows + 1.5)
  echo "ERROR: the run has $&const.totiter iterations for $&const.rows rows, expected more: this run does not tell an iteration from an accepted timepoint"
  quit 1
end

* --- the file of the four tasks ---------------------------------------------
let const.cnt = vector(4) * 0
let const.other = 0
let const.order = 0
let const.wrong = 0
set len = 0
fopen fh filetask-tran.tmp r
if $fh < 0
  echo "ERROR: filetask-tran.tmp cannot be read: the module has not written its file"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  if $len >= 0
* which task: 0 to 3 in the order of the module, 4 for none of them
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
    if kind < 3.5
      let const.cnt[kind] = const.cnt[kind] + 1
    else
      let const.other = const.other + 1
    end
* the four lines of one evaluation follow each other
    if not (abs(kind - const.nd % 4) < 0.5)
      let const.order = const.order + 1
    end
* and the evaluation is that of row k: its time and its voltage
    let k = floor(const.nd / 4)
    let t = -1
    strslice tok "$line" 5 21
    let t = $tok
    let v = 1e30
    strslice tok "$line" 29 13
    let v = $tok
    let d = 1
    let e = 1
    if k < const.rows - 0.5
      let d = abs(t - tran1.time[k]) - 1e-12 * abs(t)
      let e = abs(v - tran1.v(a)[k]) - 1e-6 * abs(v)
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

let nfs = const.cnt[0]
let nfd = const.cnt[1]
let nfw = const.cnt[2]
let nfm = const.cnt[3]
echo "INFO: $&const.rows rows, $&const.rejected rejected timepoints and $&const.totiter iterations; filetask-tran.tmp has these lines: $&nfs of fstrobe, $&nfd of fdisplay, $&nfw of fwrite, $&nfm of fmonitor, $&const.other others"
if not (abs(nfs - const.rows) < 0.5)
  echo "ERROR: fstrobe has written $&nfs lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nfd - const.rows) < 0.5)
  echo "ERROR: fdisplay has written $&nfd lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nfw - const.rows) < 0.5)
  echo "ERROR: fwrite has written $&nfw lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nfm - const.rows) < 0.5)
  echo "ERROR: fmonitor has written $&nfm lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (const.other < 0.5)
  echo "ERROR: filetask-tran.tmp has $&const.other lines that are none of the four tasks"
  quit 1
end
if not (const.order < 0.5)
  echo "ERROR: $&const.order lines of the four tasks are not in the order of the module, FS FD FW FM for each evaluation"
  quit 1
end
if not (const.wrong < 0.5)
  echo "ERROR: $&const.wrong lines of the four tasks have another time or another voltage than the row of the plot that they are the lines of"
  quit 1
end

* --- the file of $fdebug ------------------------------------------------------
let const.ndg = 0
let const.other = 0
let const.nall = 0
set len = 0
fopen fh filetask-tran-dbg.tmp r
if $fh < 0
  echo "ERROR: filetask-tran-dbg.tmp cannot be read: the module has not written the file of fdebug"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  if $len >= 0
    strstr hit "$line" "FG 1 "
    if $hit eq 0
      let const.ndg = const.ndg + 1
    else
      let const.other = const.other + 1
    end
  end
end
fclose $fh
if not (abs(const.ndg - const.totiter) < 0.5)
  echo "ERROR: fdebug has written $&const.ndg lines in $&const.totiter iterations, expected one in every iteration"
  quit 1
end
if not (const.other < 0.5)
  echo "ERROR: filetask-tran-dbg.tmp has $&const.other lines that are not of fdebug"
  quit 1
end

echo "INFO: one line of each file task for each of $&const.rows accepted timepoints, and $&const.ndg lines of fdebug"
shell rm -f filetask-tran.tmp filetask-tran-dbg.tmp
quit 0
