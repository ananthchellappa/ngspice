* the second plot of a transient with a list of times, with a Verilog-A instance, from one run to the next and in a file
*
* A transient with a list of times, infotimes=[...], keeps the values of
* the circuit and of its devices at each time that it reaches as one row
* of the plot 'Infotimes Snapshot' (doc/claude/specs/tran-infotimes.md,
* sections 5.5 to 5.7 and 5.15). The job of the analysis owns the plot of
* its run, and asks the instances that the circuit has then.
*
* infotimes-runs.cir has one instance of iv_meter (infovals_compact.osdi)
* behind 1 kOhm and beside 10 pF, with the output variables vab and gt,
* the integers bin and tk, and the net n inside. The line of every run
* has the list 10, 25 and 80 ns and names the instance and the capacitor:
*
* M. In memory: three rows, six values of devices, four of n1 and two of
*    c1. gt is 1 mS, tk 300, and bin is vab in steps of 0.25 V, 1, 2 and
*    2. These rows are what the parts below are held against.
* P. Stopped behind 30 ns: the plot has the rows of 10 and 25 ns, with
*    the numbers of M. Resumed: the same plot has three rows, each with
*    the numbers of the row of its run, bit for bit; the third is within
*    1e-4 of M, since a run that was stopped takes other steps.
* L. A second line with the list 40 and 60 ns: a plot of its own with two
*    rows at these times, and the plot before it keeps its three.
* Z. 'reset' and the line of M again: the numbers of M.
* A. 'alter n1 w = 2': gt is 2 mS in every row. 'altermod mm g = 3m' and
*    'altermod mm bins = 10' on top: gt is 6 mS, and bin is vab in steps
*    of 0.1 V, 2 in every row, where steps of 0.25 V give 0.
* F. 'reset', and the card of the deck run into a file, 'run <file>',
*    binary and in letters. No plot is left in memory and no variable.
*    The file has two plots, the second one 'Infotimes Snapshot', whose
*    header says 11 variables and 3 points. In the binary file the
*    numbers behind that header are 11 * 3 * 8 bytes; in the file in
*    letters it has 11 lines of variables and 33 of values. The output
*    variables have the same name in both plots of the file, v(@n1[vab])
*    and v(@n1[bin]). Loaded again, the second plot has three rows with
*    the numbers of M within 1e-12, and each row has the numbers of the
*    row of the transient of the same file, bit for bit.
*
* It fails on a ngspice that keeps the values of the first row for the
* rows behind it, that begins a new plot where a run goes on, or whose
* header of the second plot in a file is not what the file has.
*
* See transition-ramp.cmd for how this directory asserts. The commands
* that a shell runs need grep, sed, awk, tail, cut and wc.

set prompt = ""
set num_threads = 1
set noinit
set norefvalue
osdi infovals_compact.osdi
source infotimes-runs.cir

* defined with values that fail
let rows = -1
let rowsb = -1
let nvals = -1
let off = 1
let diff = 1
let hits = -1
let plots = -1
let nvar = -1
let npts = -1
let block = -1
let nlv = -1
let nll = -1
let names = -1
let rt = vector(4)
let ra = vector(4)
let rn = vector(4)
let r1 = vector(4)
let r2 = vector(4)
let r3 = vector(4)
let r4 = vector(4)
let r5 = vector(4)
let it = vector(4)
let ia = vector(4)
let in = vector(4)
let i1 = vector(4)
let i2 = vector(4)
let i3 = vector(4)
let i4 = vector(4)

* --- M. in memory
save all @n1[vab] @n1[gt] @n1[bin] @n1[tk]
unset infotimes_plot
set before = "$curplot"
tran 1n 100n infotimes=[10n 25n 80n] infodevices=[n1 c1]
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: M: the transient with the list left no plot"
  quit 1
end
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: M: the transient with the list leaves no variable infotimes_plot"
  quit 1
end
shell rm -f infotimes-runs.tmp
display > infotimes-runs.tmp
set c1 = "`grep -c '@' infotimes-runs.tmp`"
set c2 = "`grep -c '@n1' infotimes-runs.tmp`"
let const.nvals = -1
let const.nvals = $c1 + 10 * $c2
let const.rows = -1
let const.rows = length(time)
if not (const.rows eq 3 and const.nvals eq 46)
  display
  echo "ERROR: M: the second plot has $&const.rows rows, and its values of devices, with those of n1 ten fold more, are $&const.nvals; expected 3 and 46: two of c1 and four of n1"
  quit 1
end
let const.off = 1
let const.off = abs(time[0] - 10n) + abs(time[1] - 25n) + abs(time[2] - 80n) + vecmax(abs(@n1[vab] - v(a))) + abs(v(a)[0] - 0.327) / 1e6 + abs(v(a)[1] - 0.631) / 1e6 + abs(v(a)[2] - 0.591) / 1e6 + vecmax(abs(@n1[gt] - 1m)) + vecmax(abs(@n1[tk] - 300)) + abs(@n1[bin][0] - 1) + abs(@n1[bin][1] - 2) + abs(@n1[bin][2] - 2) + vecmax(abs(n1#n - v(a) / 2))
if not (const.off < 1e-9)
  print time v(a) n1#n @n1[vab] @n1[gt] @n1[bin] @n1[tk]
  echo "ERROR: M: expected in the rows at 10, 25 and 80 ns: vab the voltage of a, 0.327, 0.631 and 0.591 V within 1 mV, gt 1 mS, tk 300, bin 1, 2 and 2, the net n of n1 at half of a (off by $&const.off together, the three voltages counted a millionth)"
  quit 1
end
let const.rt = time
let const.ra = v(a)
let const.rn = n1#n
let const.r1 = @n1[vab]
let const.r2 = @n1[gt]
let const.r3 = @n1[bin]
let const.r4 = @n1[tk]
let const.r5 = @c1[i]

* --- P. stopped and resumed
stop when time > 30n
unset infotimes_plot
set before = "$curplot"
tran 1n 100n infotimes=[10n 25n 80n] infodevices=[n1 c1]
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: P: the transient that is stopped left no plot"
  quit 1
end
if $?infotimes_plot
  set tp = "$curplot"
  set first = "$infotimes_plot"
else
  echo "ERROR: P: the transient that is stopped behind 30 ns leaves no variable infotimes_plot"
  quit 1
end
setplot $first
let const.rows = -1
let const.rows = length(time) + 10 * length(@n1[bin])
let const.diff = 1
let const.diff = abs(time[0] - const.rt[0]) + abs(time[1] - const.rt[1]) + abs(v(a)[0] - const.ra[0]) + abs(v(a)[1] - const.ra[1]) + abs(@n1[vab][0] - const.r1[0]) + abs(@n1[vab][1] - const.r1[1]) + abs(@n1[bin][0] - const.r3[0]) + abs(@n1[bin][1] - const.r3[1])
if not (const.rows eq 22 and const.diff eq 0)
  echo "ERROR: P: stopped behind 30 ns, the scale and bin of the second plot have $&const.rows rows, the second ten fold, expected 22; its time, a, vab and bin are $&const.diff away from the first two rows of the run that was not stopped together, expected no difference"
  quit 1
end
setplot $tp
delete all
save all @n1[vab] @n1[gt] @n1[bin] @n1[tk]
resume
set kept = 5
if $?infotimes_plot
  strcmp kept "$infotimes_plot" "$first"
end
setplot $first
let const.rowsb = -1
let const.rowsb = length(time) + 10 * length(@n1[bin])
let const.off = 1
let const.off = abs(time[2] - 80n) / 1n + vecmax(abs(v(a) - const.ra)) + vecmax(abs(@n1[vab] - const.r1)) + vecmax(abs(@n1[bin] - const.r3)) + vecmax(abs(@n1[gt] - const.r2)) + vecmax(abs(@n1[tk] - const.r4))
if not ($kept eq 0 and const.rowsb eq 33 and const.off < 1e-4)
  echo "ERROR: P: resumed, the scale and bin of the second plot have $&const.rowsb rows, the second ten fold, expected 33, in the plot of before the stop (the names differ by $kept, expected 0); its third row is expected at 80 ns, and a and the four values of n1 within 1e-4 of the run that was not stopped (off by $&const.off together)"
  quit 1
end
let const.it = time
let const.ia = v(a)
let const.in = n1#n
let const.i1 = @n1[vab]
let const.i2 = @n1[gt]
let const.i3 = @n1[bin]
let const.i4 = @n1[tk]
setplot $tp
let const.hits = 0
foreach k 0 1 2
  let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(a) eq const.ia[$k]) * (n1#n eq const.in[$k]) * (@n1[vab] eq const.i1[$k]) * (@n1[gt] eq const.i2[$k]) * (@n1[bin] eq const.i3[$k]) * (@n1[tk] eq const.i4[$k]))
end
if not (const.hits eq 3)
  echo "ERROR: P: resumed, $&const.hits of the 3 rows of the second plot have the numbers of a row of the run for a, the net n and the four values of n1, expected 3"
  quit 1
end

* --- L. a second line with another list
unset infotimes_plot
tran 1n 100n infotimes=[40n 60n] infodevices=[n1 c1]
set other = 0
if $?infotimes_plot
  strcmp other "$infotimes_plot" "$first"
  setplot $infotimes_plot
else
  echo "ERROR: L: the second line leaves no variable infotimes_plot"
  quit 1
end
let const.rows = -1
let const.rows = length(time) + 10 * length(@n1[bin])
let const.off = 1
let const.off = abs(time[0] - 40n) + abs(time[1] - 60n) + vecmax(abs(@n1[bin] - floor(4 * @n1[vab])))
setplot $first
let const.rowsb = -1
let const.rowsb = length(time) + 10 * length(@n1[bin])
if not ($other ne 0 and const.rows eq 22 and const.off < 1e-18 and const.rowsb eq 33)
  echo "ERROR: L: the plot of the second line has the name of the first ($other, expected not 0), or its scale and bin have $&const.rows rows, the second ten fold, expected 22, $&const.off away from 40 and 60 ns and from vab in steps of 0.25 V; the plot of the first line has $&const.rowsb, expected 33"
  quit 1
end

* --- Z. reset
reset
unset infotimes_plot
tran 1n 100n infotimes=[10n 25n 80n] infodevices=[n1 c1]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: Z: the line behind 'reset' leaves no variable infotimes_plot"
  quit 1
end
let const.rows = -1
let const.rows = length(time) + 10 * length(@n1[bin])
let const.diff = 1
let const.diff = vecmax(abs(time - const.rt)) + vecmax(abs(v(a) - const.ra)) + vecmax(abs(n1#n - const.rn)) + vecmax(abs(@n1[vab] - const.r1)) + vecmax(abs(@n1[gt] - const.r2)) + vecmax(abs(@n1[bin] - const.r3)) + vecmax(abs(@n1[tk] - const.r4)) + vecmax(abs(@c1[i] - const.r5))
if not (const.rows eq 33 and const.diff eq 0)
  echo "ERROR: Z: behind 'reset' the scale and bin of the second plot have $&const.rows rows, the second ten fold, expected 33; its time, a, the net n and the values of n1 and c1 are $&const.diff away from those of the run before together, expected no difference"
  quit 1
end

* --- A. a parameter of the instance and two of the model changed
alter n1 w = 2
unset infotimes_plot
tran 1n 100n infotimes=[10n 25n 80n] infodevices=[n1 c1]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: A: the line behind 'alter' leaves no variable infotimes_plot"
  quit 1
end
let const.rows = -1
let const.rows = length(time) + 10 * length(@n1[gt])
let const.off = 1
let const.off = vecmax(abs(@n1[gt] - 2m)) + vecmax(abs(@n1[vab] - v(a))) + vecmax(abs(@n1[bin] - floor(4 * @n1[vab])))
if not (const.rows eq 33 and const.off < 1e-9)
  print time v(a) @n1[vab] @n1[gt] @n1[bin]
  echo "ERROR: A: behind 'alter n1 w = 2' the scale and gt have $&const.rows rows, the second ten fold, expected 33; gt is expected at 2 mS in every row, vab at the voltage of a and bin at vab in steps of 0.25 V (off by $&const.off together)"
  quit 1
end
altermod mm g = 3m
altermod mm bins = 10
unset infotimes_plot
tran 1n 100n infotimes=[10n 25n 80n] infodevices=[n1 c1]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: A: the line behind 'altermod' leaves no variable infotimes_plot"
  quit 1
end
let const.rows = -1
let const.rows = length(time) + 10 * length(@n1[gt])
let const.off = 1
let const.off = vecmax(abs(@n1[gt] - 6m)) + vecmax(abs(@n1[vab] - v(a))) + vecmax(abs(@n1[bin] - floor(10 * @n1[vab]))) + vecmax(abs(@n1[bin] - 2))
if not (const.rows eq 33 and const.off < 1e-9)
  print time v(a) @n1[vab] @n1[gt] @n1[bin]
  echo "ERROR: A: behind 'altermod mm g = 3m' and 'altermod mm bins = 10' the scale and gt have $&const.rows rows, the second ten fold, expected 33; gt is expected at 6 mS in every row, vab at the voltage of a, which stays below 0.25 V, and bin at vab in steps of 0.1 V, 2 in every row (off by $&const.off together)"
  quit 1
end

* --- F. into a file
reset
save all @n1[vab] @n1[gt] @n1[bin] @n1[tk]
foreach kind binary ascii
  set filetype = $kind
  shell rm -f infotimes-runs.raw
  unset infotimes_plot
  run infotimes-runs.raw
  set c1 = "`grep -a -c '^Plotname:' infotimes-runs.raw`"
  set c2 = "`grep -a '^Plotname:' infotimes-runs.raw | tail -n 1 | grep -c 'Infotimes Snapshot'`"
  set c3 = "`grep -a -A3 '^Plotname: Infotimes Snapshot' infotimes-runs.raw | sed -n 's/^No. Variables: *//p'`"
  set c4 = "`grep -a -A3 '^Plotname: Infotimes Snapshot' infotimes-runs.raw | sed -n 's/^No. Points: *//p'`"
  set c5 = "`grep -a -c -F -e 'v(@n1[vab])' -e 'v(@n1[bin])' infotimes-runs.raw`"
  let const.plots = -1
  let const.plots = $c1 + 10 * $c2
  let const.nvar = -1
  let const.nvar = $c3
  let const.npts = -1
  let const.npts = $c4
  let const.names = -1
  let const.names = $c5
  if $?infotimes_plot or not (const.plots eq 12 and const.nvar eq 11 and const.npts eq 3 and const.names eq 4)
    echo "ERROR: F, $kind: the file has $&const.plots plots, the last one counted ten fold more if it is the second plot of the run, expected 12; its header says $&const.nvar variables and $&const.npts points, expected 11 and 3; vab and bin of n1 stand in $&const.names lines of the file as v(@n1[vab]) and v(@n1[bin]), expected 4, both in both plots; or the run into a file leaves the variable"
    quit 1
  end

* what stands behind the header of the second plot
  set letters = 5
  strcmp letters "$kind" "binary"
  if $letters eq 0
    set c1 = "`grep -a -b '^Binary:' infotimes-runs.raw | tail -n 1 | cut -d: -f1`"
    set c2 = "`wc -c < infotimes-runs.raw`"
    let const.block = -1
    let const.block = $c2 - $c1 - 8
    if not (const.block eq 264)
      echo "ERROR: F, binary: $&const.block bytes stand behind the header of the second plot, expected 264: 3 rows of 11 numbers"
      quit 1
    end
  else
    set c1 = "`awk 'p && /^Values:/ {p = 0} p {n++} /^Plotname: Infotimes Snapshot/ {s = 1} s && /^Variables:/ {p = 1} END {print n + 0}' infotimes-runs.raw`"
    set c2 = "`awk 'f && NF {n++} /^Plotname: Infotimes Snapshot/ {s = 1} s && /^Values:/ {f = 1} END {print n + 0}' infotimes-runs.raw`"
    let const.nlv = -1
    let const.nlv = $c1
    let const.nll = -1
    let const.nll = $c2
    if not (const.nlv eq 11 and const.nll eq 33)
      echo "ERROR: F, ascii: the second plot has $&const.nlv lines of variables and $&const.nll lines of values, expected 11 and 33"
      quit 1
    end
  end

* loaded again
  set before = "$curplot"
  load infotimes-runs.raw
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $kind: the file is not loaded"
    quit 1
  end
  set named = 5
  strcmp named "$curplotname" "Infotimes Snapshot"
  let const.rows = -1
  let const.rows = length(time)
  let const.off = 1
  let const.off = vecmax(abs(time - const.rt)) / 1n + vecmax(abs(v(a) - const.ra)) + vecmax(abs(v(n1#n) - const.rn)) + vecmax(abs(v(@n1[vab]) - const.r1)) + vecmax(abs(@n1[gt] - const.r2)) + vecmax(abs(v(@n1[bin]) - const.r3)) + vecmax(abs(v(@n1[tk]) - const.r4)) / 300 + vecmax(abs(i(@c1[i]) - const.r5))
  if not ($named eq 0 and const.rows eq 3 and const.off < 1e-12)
    echo "ERROR: F, $kind: loaded, the last plot of the file is expected as the second plot of the run with 3 rows; it has $&const.rows, and its time, a, the net n and the values of n1 and c1 are $&const.off away from those of the run in memory together, expected less than 1e-12"
    quit 1
  end
  let const.it = time
  let const.ia = v(a)
  let const.in = v(n1#n)
  let const.i1 = v(@n1[vab])
  let const.i2 = @n1[gt]
  let const.i3 = v(@n1[bin])
  let const.i4 = v(@n1[tk])
  setplot previous
  set run = 5
  strcmp run "$curplotname" "Transient Analysis"
  let const.hits = 0
  foreach k 0 1 2
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(a) eq const.ia[$k]) * (v(n1#n) eq const.in[$k]) * (v(@n1[vab]) eq const.i1[$k]) * (@n1[gt] eq const.i2[$k]) * (v(@n1[bin]) eq const.i3[$k]) * (v(@n1[tk]) eq const.i4[$k]))
  end
  if not ($run eq 0 and const.hits eq 3)
    echo "ERROR: F, $kind: loaded, $&const.hits of the 3 rows of the second plot have the numbers of a row of the transient of the same file for a, the net n and the four values of n1, expected 3"
    quit 1
  end
end

shell rm -f infotimes-runs.raw infotimes-runs.tmp
echo "INFO: the plot of a list of times follows a Verilog-A instance from one run to the next, and is in a file what it is in memory"
quit 0
