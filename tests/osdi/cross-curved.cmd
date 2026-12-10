* @(cross()): a timepoint that looks close enough to the crossing, and is not
*
* Whether a timepoint is within time_tol behind a crossing is judged from
* solved points, and the first judgement is a line from the timepoint before
* the crossing to the one behind it. Where the expression bends, that line
* is wrong: it has the mean slope of the whole step, and what counts is the
* slope at the crossing.
*
* cross-curved.cir: a sine that passes its threshold 2.97 ps before 249 ns,
* near its top, where it is 47 nV above the threshold. A corner in another
* source puts a timepoint at 249 ns. The step that ends there is tens of
* nanoseconds long and starts where the sine is steep, so the line across it
* says the crossing was a quarter of a picosecond ago. time_tol is 1 ps. A
* loader that takes the word of that line lets the event occur at 249 ns,
* three tolerances late, and says nothing.
*
* The first transient runs with the detector switched off (enable = 0), to
* show that the step control alone leaves the timepoints this test is built
* on: if it ever does not, the test fails and says so. The second runs with
* the detector on.
*
* The vectors are read by index, see cross-sine.cmd.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-curved.cir
* defined before the first analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass
let ran = 0

* --- the detector is off: is the trap there? ---------------------------------
tran 10n 400n 0 100n
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let n = length(time)
let ix = vector(n)
let i = vecmax(ix * (time le 249.0000001n))
if abs(time[i] - 249n) > 1e-18
  echo "ERROR: this test needs a timepoint at 249 ns, and there is none"
  quit 1
end
let a = 0.8999920573424548 - v(in)[i - 1]
let c = v(in)[i] - 0.8999920573424548
let guess = (time[i] - time[i - 1]) * c / (a + c)
if a < 0 or c < 0 or guess > 0.4e-12
  echo "ERROR: this test needs a step that ends at 249 ns with the crossing in it, and a line across it that puts the crossing less than 0.4 ps before its end; the line says $&guess s"
  quit 1
end
let c = vecmax(abs(v(cnt)))
if c > 1e-9
  echo "ERROR: the detector has had an event with enable at 0"
  quit 1
end

* --- the detector is on -------------------------------------------------------
altermod det en = 1
tran 10n 400n 0 100n
let n = length(time)
let ix = vector(n)
let c = v(cnt)[n - 1]
if abs(c - 1) > 1e-9
  echo "ERROR: $&c events, expected 1"
  quit 1
end
let j = vecmin(ix + n * (v(cnt) lt 0.5))
let late = v(tev)[j] - 2.4899702808671832e-07
if late < -1e-18 or late > 1.0001e-12
  echo "ERROR: the event is $&late s after its crossing, allowed 0 to 1e-12"
  quit 1
end

echo "INFO: an event near the top of a sine occurred within time_tol after its crossing"
quit 0
