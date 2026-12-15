* tran-temp-said.cmd: the commands of tran-temp-said.cli, which says what
* they are for. The two ends of the schedule are written with an exponent
* in every line of this file: the reader repeats each line, and the test
* counts the lines that hold both as they are printed.
set prompt = ""
set num_threads=1
source tran-temp-run.cir
let rows = 0
let first = -1000
let last = -1000
set before = "$curplot"
tran 10u 1m param=temp param_vec=[0 1.25e1 0.5m 1.405e2] param_step=5u
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the transient with the schedule left no plot"
  quit 1
end
let const.rows = length(time)
let const.first = v(t)[0]
let const.last = v(t)[length(time) - 1]
if not (const.rows > 100 and abs(const.first - 1.25e1) < 1e-9 and abs(const.last - 1.405e2) < 1e-9)
  echo "ERROR: the transient has $&const.rows rows, t begins at $&const.first and ends at $&const.last, expected more than 100 rows and the two ends of the schedule"
  quit 1
end
quit 0
