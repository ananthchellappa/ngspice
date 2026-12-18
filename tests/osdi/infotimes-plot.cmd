* the second plot of a transient with a list of times, in a circuit with a Verilog-A instance
*
* A transient with a list of times, infotimes=[...], keeps the values of
* the circuit and of its devices at each time that it reaches as one row
* of the plot 'Infotimes Snapshot' (doc/claude/specs/tran-infotimes.md,
* section 5). The values of a device are those that its table has and
* that the device only gives. For an instance of a Verilog-A module
* these are its output variables, which are asked of it as 'save' asks:
* no part of the plot is written for such a module alone.
*
* pk_chain of pkept_compact.osdi has two output variables, fv and nv,
* 0.02 and 0.06 in infotimes-plot.cir. The transient is run with both
* saved and with the list 10, 25 and 80 ns:
*
*   - the run ends at 100 ns, and the plot in use is the one of the run;
*   - the variable infotimes_plot names a plot with three rows, in which
*     the nodes, a value of the resistor and the two output variables
*     have three rows each;
*   - in each row the node a and the two output variables have the
*     number of the row of the run at that time, bit for bit, and the
*     output variables are 0.02 and 0.06.
*
* The instance can be named: with infodevices=[n1] on the same line
* (section 5.12 there) the plot has the two output variables, in three rows
* with the numbers of the plot before, and no value of the resistor.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set noinit
osdi pkept_compact.osdi
source infotimes-plot.cir

* defined with values that fail
let last = -1
let rows = -1
let rowsn = -1
let hits = -1
let off = 1
let rowsd = -1
let diff = 1
let it = vector(4)
let ia = vector(4)
let ib = vector(4)
let ic = vector(4)

save all @n1[fv] @n1[nv]
set before = "$curplot"
tran 1n 100n infotimes=[10n 25n 80n]
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the transient with the list left no plot"
  quit 1
end
set named = 5
strcmp named "$curplotname" "Transient Analysis"
let const.last = time[length(time) - 1]
if $named ne 0 or not (abs(const.last - 100n) < 1e-18)
  echo "ERROR: the transient ends at $&const.last s, expected 100 ns, or the plot in use behind it is not its own"
  quit 1
end

if $?infotimes_plot
  set tp = "$curplot"
else
  echo "ERROR: the transient with the list leaves no variable infotimes_plot"
  quit 1
end
setplot $infotimes_plot
let const.rows = length(time)
let const.rowsn = length(v(in)) + length(v(a)) + length(v(b)) + length(@r1[i]) + length(@n1[fv]) + length(@n1[nv])
let const.off = abs(@n1[fv][0] - 0.02) + abs(@n1[nv][0] - 0.06) + abs(@n1[fv][2] - 0.02) + abs(@n1[nv][2] - 0.06)
let const.it = time
let const.ia = v(a)
let const.ib = @n1[fv]
let const.ic = @n1[nv]
if not (const.rows eq 3 and const.rowsn eq 18 and const.off < 1e-12)
  echo "ERROR: the second plot has $&const.rows rows, and three nodes, a value of r1 and the two output variables of n1 have $&const.rowsn rows together, expected 3 and 18; the output variables are $&const.off away from 0.02 and 0.06 in the first and the last row together, expected less than 1e-12"
  quit 1
end

setplot $tp
let const.hits = 0
foreach k 0 1 2
  let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(a) eq const.ia[$k]) * (@n1[fv] eq const.ib[$k]) * (@n1[nv] eq const.ic[$k]))
end
if not (const.hits eq 3)
  echo "ERROR: $&const.hits of the 3 rows of the second plot have the numbers of a row of the run for a and for the two output variables, expected 3"
  quit 1
end

* the instance is named. A value that is no vector of the plot is asked
* of its device when it is read, and is one number
set before = "$curplot"
tran 1n 100n infotimes=[10n 25n 80n] infodevices=[n1]
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the transient with the name of the instance in infodevices left no plot"
  quit 1
end
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: the transient with the name of the instance in infodevices leaves no variable infotimes_plot"
  quit 1
end
let const.rowsd = length(time) + length(@n1[fv]) + length(@n1[nv]) + 100 * length(@r1[i])
let const.diff = vecmax(abs(@n1[fv] - const.ib)) + vecmax(abs(@n1[nv] - const.ic)) + vecmax(abs(v(a) - const.ia))
if not (const.rowsd eq 109 and const.diff eq 0)
  echo "ERROR: with infodevices=[n1] the scale and the two output variables of n1 have, with a value of r1 a hundred fold, $&const.rowsd rows together, expected 109: three each, and for r1 the one number of a value that is no vector of the plot; the output variables and the node a are $&const.diff away from the plot without the word together, expected no difference"
  quit 1
end

quit 0
