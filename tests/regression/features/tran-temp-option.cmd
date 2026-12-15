* tran-temp-option.cmd: the commands of tran-temp-option.cli, which says
* what they are for. No line of this file may hold both the temperature
* of part A and the digits of the time of its stop: the reader repeats
* each line, and the test counts the lines that hold both.
set prompt = ""
set num_threads=1
source tran-temp-run.cir
let fails = 0
let tiny = 1e-10
let nstop = -1
let nrow = -1
let tlast = -1
let tval = -1000
let err = 1
let va60 = 2*(1 + 1m*33)/(2 + 1m*33)
let vc60 = 2*(1 + 3m*33)/(2 + 3m*33)
let va77 = 2*(1 + 1m*50.5)/(2 + 1m*50.5)
let vc77 = 2*(1 + 3m*50.5)/(2 + 3m*50.5)
let va88 = 2*(1 + 1m*61.5)/(2 + 1m*61.5)
let vc88 = 2*(1 + 3m*61.5)/(2 + 3m*61.5)
let va110 = 2*(1 + 1m*83)/(2 + 1m*83)
let vc110 = 2*(1 + 3m*83)/(2 + 3m*83)
let va52 = 2*(1 + 1m*25)/(2 + 1m*25)

* --- A: no schedule
stop when time > 1m
set before = "$curplot"
tran 10u 2m
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: A: the transient left no plot"
  quit 1
end
let const.nstop = length(time)
let const.tlast = time[length(time) - 1]
if not (const.tlast > 1m and const.tlast < 1.01m)
  echo "ERROR: A: the transient is at $&const.tlast s, expected a stop just behind 1 ms"
  quit 1
end
option temp = 77.5
delete all
stop when time > 1.5m
resume
delete all
resume
let const.nrow = length(time)
let const.tlast = time[length(time) - 1]
if not (const.nrow > (const.nstop + 10) and abs(const.tlast - 2m) < 1e-12)
  echo "ERROR: A: resumed twice, the transient has $&const.nrow rows, $&const.nstop of them from before the first stop, and is at $&const.tlast s, expected its end at 2 ms"
  quit 1
end
let idx = vector(length(time))
let m0 = idx lt const.nstop
let m1 = idx ge const.nstop
let const.err = 1
let const.err = vecmax(abs(v(t) - 27)*m0) + vecmax(abs(v(a) - 1)*m0) + vecmax(abs(v(c) - 1)*m0)
if not (const.err < 1e-9)
  echo "ERROR: A: the rows up to the stop are off by $&const.err together from the values of 27 degrees"
  let const.fails = const.fails + 1
end
let const.err = 1
let const.err = vecmax(abs(v(t) - 77.5)*m1) + vecmax(abs(v(a) - const.va77)*m1) + vecmax(abs(v(c) - const.vc77)*m1)
if not (const.err < 1e-9)
  echo "ERROR: A: the rows behind the stop are off by $&const.err together from the values of the temperature that 'option temp' gave"
  let const.fails = const.fails + 1
end
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
let const.err = 1
if $same ne 0
  let const.err = abs(v(t) - 77.5) + abs(v(a) - const.va77) + abs(v(c) - const.vc77)
end
if not (const.err < 1e-9)
  echo "ERROR: A: an operating point behind the transient is off by $&const.err together from the values of the temperature that 'option temp' gave"
  let const.fails = const.fails + 1
end

* --- B: a schedule
option temp = 27
stop when time > 1m
set before = "$curplot"
tran 10u 2m param=temp param_vec=[0.5m 60 1.5m 110]
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: B: the transient with the schedule left no plot"
  quit 1
end
let const.tlast = time[length(time) - 1]
let const.tval = v(t)[length(time) - 1]
if not (const.tlast > 1m and const.tlast < 1.01m and abs(const.tval - 60) < 1e-9)
  echo "ERROR: B: the transient is at $&const.tlast s with t at $&const.tval, expected a stop just behind 1 ms and 60 degrees"
  quit 1
end
option temp = 88.5
delete all
resume
let const.tlast = time[length(time) - 1]
if not (abs(const.tlast - 2m) < 1e-12)
  echo "ERROR: B: resumed, the transient is at $&const.tlast s, expected its end at 2 ms"
  quit 1
end
let m0 = time lt (0.5m + const.tiny)
let m1 = (time gt (0.5m + const.tiny)) * (time lt (1.5m + const.tiny))
let m2 = time gt (1.5m + const.tiny)
let const.err = 1
let const.err = vecmax(abs(v(t) - (27*m0 + 60*m1 + 110*m2))) + vecmax(abs(v(a) - (m0 + const.va60*m1 + const.va110*m2))) + vecmax(abs(v(c) - (m0 + const.vc60*m1 + const.vc110*m2)))
if not (const.err < 1e-9)
  echo "ERROR: B: t, a and c are off by $&const.err together from the values of the schedule: 27 degrees up to 0.5 ms, 60 up to 1.5 ms, 110 behind it"
  let const.fails = const.fails + 1
end
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
let const.err = 1
if $same ne 0
  let const.err = abs(v(t) - 88.5) + abs(v(a) - const.va88) + abs(v(c) - const.vc88)
end
if not (const.err < 1e-9)
  echo "ERROR: B: an operating point behind the transient is off by $&const.err together from the values of 88.5 degrees, which 'option temp' gave the circuit"
  let const.fails = const.fails + 1
end

* --- C: no expression of temper in a model or an instance
remcirc
source tran-temp-tc.cir
option temp = 27
stop when time > 0.6m
set before = "$curplot"
tran 10u 1m
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: C: the transient left no plot"
  quit 1
end
let const.nstop = length(time)
let const.tlast = time[length(time) - 1]
if not (const.tlast > 0.6m and const.tlast < 0.61m)
  echo "ERROR: C: the transient is at $&const.tlast s, expected a stop just behind 0.6 ms"
  quit 1
end
option temp = 52
delete all
resume
let const.nrow = length(time)
let const.tlast = time[length(time) - 1]
if not (const.nrow > (const.nstop + 10) and abs(const.tlast - 1m) < 1e-12)
  echo "ERROR: C: resumed, the transient has $&const.nrow rows, $&const.nstop of them from before the stop, and is at $&const.tlast s, expected its end at 1 ms"
  quit 1
end
let idx = vector(length(time))
let m0 = idx lt const.nstop
let m1 = idx ge const.nstop
let const.err = 1
let const.err = vecmax(abs(v(t) - 27)*m0) + vecmax(abs(v(a) - 1)*m0)
if not (const.err < 1e-9)
  echo "ERROR: C: the rows up to the stop are off by $&const.err together from the values of 27 degrees"
  let const.fails = const.fails + 1
end
let const.err = 1
let const.err = vecmax(abs(v(t) - 52)*m1) + vecmax(abs(v(a) - const.va52)*m1)
if not (const.err < 1e-9)
  echo "ERROR: C: the rows behind the stop are off by $&const.err together from the values of the 52 degrees that 'option temp' gave: the resistor with tc1 did not follow"
  let const.fails = const.fails + 1
end

if const.fails eq 0
  quit 0
else
  echo "ERROR: $&const.fails checks failed"
  quit 1
end
