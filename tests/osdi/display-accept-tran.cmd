* $strobe, $display, $write and $monitor print one line for each accepted
* timepoint of a transient, and $debug one in every iteration
*
* "All the display tasks, except $debug, shall not display output unless an
* iteration has been accepted" (Verilog-AMS LRM 2023, 9.4.6). A module hands
* the text of a task to the loader in the evaluation that made it, and the
* loader evaluates in every iteration: of the operating point, of a
* timepoint, and of a timepoint that is solved and then rejected. A loader
* that prints every text when it comes prints several lines for each row of
* the plot, and lines for times that are no row of it.
*
* disptask_compact.osdi is disptask.va. dispdio, n1 of display-accept.cir,
* is 100 Ohm and a branch like a diode with 1 pF behind a sine of 5 V at
* 50 MHz, and has one task of each kind in its analog block: TS ($strobe),
* DS ($display), WS ($write) and MS ($monitor), each with the time in 16
* digits, and DG ($debug) with the time, the sum of analysis-values.cmd
* (analysis("dc") + 2 "ac" + 4 "noise" + 8 "tran" + 16 "static") and
* analysis("ic").
*
* What is held, for 'tran 1n 7n 0 1n':
*   - the run has rejected timepoints and more iterations than rows, or it
*     would not tell the two loaders apart;
*   - each of the four tasks has printed as many lines as the plot has
*     rows, in the order of the module (TS DS WS MS), and the time of the
*     k-th such line is the time of row k: one line for each accepted
*     timepoint, time 0 included, and none for any other time;
*   - $debug has printed one line for every iteration of the run;
*   - display-accept-tran.once: the lines of time 0 and of the first step
*     are there once, and one line of $debug has the sum 24 and
*     analysis("ic"), that of the first load of the first timepoint, which
*     is no accepted iteration and is told "static" and "ic" beside "tran";
*   - display-accept-tran.absent: no line of $debug has another sum than
*     that one and 8, "tran" alone, in whichever iteration.
*
* The lines are counted in what the run has printed so far: the standard
* output of the run, /proc/self/fd/1, which the driver has in a file and
* 'ngspice -p' writes line by line. Run by hand, the standard output has
* to be a file as well: the test would wait for a terminal or a pipe.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far an analysis is has no end
set norefvalue
osdi disptask_compact.osdi
source display-accept.cir

* defined before the analysis, each with a value that fails: they keep it
* if the analysis leaves no vectors, and a check on a vector that does not
* exist would pass
let rows = -1
let rejected = -1
let totiter = -1
* the lines of TS, DS, WS and MS, of DG, and of all four tasks
let cnt = vector(4) - 1000
let ndg = -1
let nd = 0
* lines out of the order of the module, and lines whose time is not that
* of their row
let order = 1000
let wrong = 1000
let nall = 0

tran 1n 7n 0 1n
let const.rows = length(tran1.time)
if not (const.rows > 10)
  echo "ERROR: the transient has $&const.rows rows, expected more than 10"
  quit 1
end

rusage rejected > display-accept-tran.tmp
fopen fh display-accept-tran.tmp r
fread line $fh len
fclose $fh
strstr found "$line" "Rejected timepoints = "
if $found ne 0
  echo "ERROR: 'rusage rejected' did not report the rejected timepoints, its line is [$line]"
  quit 1
end
strslice num "$line" 22 12
let const.rejected = $num
rusage totiter > display-accept-tran.tmp
fopen fh display-accept-tran.tmp r
fread line $fh len
fclose $fh
shell rm -f display-accept-tran.tmp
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

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(4) * 0
let const.ndg = 0
let const.order = 0
let const.wrong = 0
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "OSDI(debug) n1: DG "
  if $hit eq 0
    let const.ndg = const.ndg + 1
  end
  strstr hit "$line" "OSDI n1: "
  if $hit eq 0
* which task: 0 to 3 in the order of the module, 4 for none of them
    let kind = 4
    strstr hit "$line" "OSDI n1: TS "
    if $hit eq 0
      let kind = 0
    end
    strstr hit "$line" "OSDI n1: DS "
    if $hit eq 0
      let kind = 1
    end
    strstr hit "$line" "OSDI n1: WS "
    if $hit eq 0
      let kind = 2
    end
    strstr hit "$line" "OSDI n1: MS "
    if $hit eq 0
      let kind = 3
    end
    if kind < 3.5
      let const.cnt[kind] = const.cnt[kind] + 1
    end
* the four lines of one evaluation follow each other
    if not (abs(kind - const.nd % 4) < 0.5)
      let const.order = const.order + 1
    end
* and the evaluation is that of row k
    let k = floor(const.nd / 4)
    let t = -1
    strslice tok "$line" 12 21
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

let nts = const.cnt[0]
let nds = const.cnt[1]
let nws = const.cnt[2]
let nms = const.cnt[3]
echo "INFO: $&const.rows rows, $&const.rejected rejected timepoints and $&const.totiter iterations, with these lines: $&nts of strobe, $&nds of display, $&nws of write, $&nms of monitor, $&const.ndg of debug"
if not (abs(nts - const.rows) < 0.5)
  echo "ERROR: strobe has printed $&nts lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nds - const.rows) < 0.5)
  echo "ERROR: display has printed $&nds lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nws - const.rows) < 0.5)
  echo "ERROR: write has printed $&nws lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(nms - const.rows) < 0.5)
  echo "ERROR: monitor has printed $&nms lines for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (const.order < 0.5)
  echo "ERROR: $&const.order lines of the four tasks are not in the order of the module, TS DS WS MS for each evaluation"
  quit 1
end
if not (const.wrong < 0.5)
  echo "ERROR: $&const.wrong lines of the four tasks have another time than the row of the plot that they are the lines of"
  quit 1
end
if not (abs(const.ndg - const.totiter) < 0.5)
  echo "ERROR: debug has printed $&const.ndg lines in $&const.totiter iterations, expected one in every iteration"
  quit 1
end

echo "INFO: one line of each display task for each of $&const.rows accepted timepoints, and $&const.ndg lines of debug"
quit 0
