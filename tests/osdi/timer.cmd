* @(timer(start, period)): events at times that are known beforehand
*
* A timer event needs no search: the loader asks for a timepoint at the
* next time the timer is due and runs the statement there. V(t..) is the
* time of the last event in microseconds, -1 before the first.
*
* The third timer starts at 0: its first event is at the first point of the
* transient, where no time has passed yet.
*
* The vectors are read by index, see cross-sine.cmd.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi timer_hs.osdi
source timer.cir

* --- no event in an operating point -----------------------------------------
op
let c = v(c3)
if abs(c) > 1e-9
  echo "ERROR: operating point, the timer that starts at 0 has counted $&c events, expected 0"
  quit 1
end

tran 5n 1u
let n = length(time)
let ix = vector(n)
let last = n - 1

* --- every 200 ns from 100 ns: 100, 300, 500, 700 and 900 ns ----------------
let c = v(c1)[last]
if abs(c - 5) > 1e-9
  echo "ERROR: periodic timer, $&c events, expected 5"
  quit 1
end
let i = vecmax(ix * (time le 90n))
let t = v(t1)[i]
if abs(t + 1) > 1e-12
  echo "ERROR: periodic timer, event time $&t us at 90 ns, expected -1: no event yet"
  quit 1
end
let k = 1
while k <= 5
  let j = vecmin(ix + n * (v(c1) lt (k - 0.5)))
  let want = 0.1 + (k - 1) * 0.2
  let off = v(t1)[j] - want
  if abs(off) > 1e-9
    echo "ERROR: periodic timer, event $&k is $&off us from $&want us, allowed 1e-9"
    quit 1
  end
  let off = time[j - 1] - v(t1)[j] * 1e-6
  if abs(off) > 1e-18
    echo "ERROR: periodic timer, event $&k is $&off s away from the timepoint before the count stepped"
    quit 1
  end
  let k = k + 1
end
* the level toggles at the event and its transition() starts there
let j = vecmin(ix + n * (v(c1) lt 0.5))
let y = v(o1)[j - 1]
if abs(y) > 1e-9
  echo "ERROR: periodic timer, the output is $&y at the first event: it moved before the event"
  quit 1
end
let level = (time[j] - time[j - 1]) / 1e-9
let y = v(o1)[j]
if abs(y - level) > 1e-9
  echo "ERROR: periodic timer, the output is $&y one timepoint after the first event, expected $&level: the edge does not start at the event"
  quit 1
end

* --- once at 250 ns ----------------------------------------------------------
let c = v(c2)[last]
if abs(c - 1) > 1e-9
  echo "ERROR: single timer, $&c events, expected 1"
  quit 1
end
let off = v(t2)[last] - 0.25
if abs(off) > 1e-9
  echo "ERROR: single timer, the event is $&off us from 0.25 us, allowed 1e-9"
  quit 1
end
let i = vecmax(ix * (time le 240n))
let c = v(c2)[i]
if abs(c) > 1e-9
  echo "ERROR: single timer, $&c events at 240 ns, expected 0"
  quit 1
end

* --- every 300 ns from 0: 0, 300, 600 and 900 ns -----------------------------
let c = v(c3)[1]
if abs(c - 1) > 1e-9
  echo "ERROR: timer from 0, $&c events at the second timepoint, expected 1: the event at time 0"
  quit 1
end
let t = v(t3)[1]
if abs(t) > 1e-12
  echo "ERROR: timer from 0, first event at $&t us, expected 0"
  quit 1
end
let c = v(c3)[last]
if abs(c - 4) > 1e-9
  echo "ERROR: timer from 0, $&c events, expected 4"
  quit 1
end
let off = v(t3)[last] - 0.9
if abs(off) > 1e-9
  echo "ERROR: timer from 0, the last event is $&off us from 0.9 us, allowed 1e-9"
  quit 1
end

echo "INFO: timer() events occurred at their times"
quit 0
