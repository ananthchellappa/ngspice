* tran-infotimes-quiet.cmd: the commands of tran-infotimes-quiet.cli, which
* says what they are for. No line of this file has the name of the value
* that the device does not give, or the name of the second plot: the
* reader repeats each line, and the test looks for both in what is printed.
set prompt = ""
set num_threads=1
source tran-infotimes-quiet.cir
let rows = -1
let rowsb = -1
tran 1n 100n infotimes=[10n 25n 80n]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: the transient with the list leaves no variable infotimes_plot"
  quit 1
end
let const.rows = length(time)
let const.rowsb = length(@ms[qb]) + length(@ms[gm]) + length(v(d))
if not (const.rows eq 3 and const.rowsb eq 9)
  echo "ERROR: the second plot has $&const.rows rows, and a charge, a conductance and a node of it $&const.rowsb together, expected 3 and 9"
  quit 1
end
quit 0
