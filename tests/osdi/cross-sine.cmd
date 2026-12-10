* @(cross()): the event occurs at a timepoint just after the crossing
*
* cross_hs.osdi is cross.va compiled with hidden state (openvaf-r -s). The
* module says what it watches, V(in) - vth, and what its event does; when the
* event occurs is the simulator's part. It has to find the crossing, put a
* timepoint no more than time_tol after it and run the statement of the
* event there, once.
*
* cross-sine.cir has four detectors on a 1 MHz sine: rising crossings only,
* falling only, both, and both with the enable argument at 0. Every
* detector counts its events and keeps the time of the last one in V(t..),
* in microseconds, and V(in) - vth at that time in V(v..). time_tol is 1 ps,
* which is 1e-6 on the microsecond scale, and expr_tol is 1 mV.
*
* The first transient may not step further than 200 ns: five timepoints to
* a period, so that a crossing is found between two points that are far
* apart and one interpolation between them is off by nanoseconds. The second
* may not step further than 5 ns. Both have to give the same events, and
* the second has to start from fresh state.
*
* 'meas' is not used on the event times: it hands its result on with seven
* digits, which is 1 ps at 5 us. The checks read the vectors instead. The
* count of a detector steps at the timepoint after the event, so the first
* index at which it has reached k is one past the k-th event point, and the
* time and the expression of that event are in V(t..) and V(v..) there.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-sine.cir

* defined before the first analysis, so that it is not a vector of one plot
let run = 1

* --- no event in an operating point or in a DC sweep ------------------------
op
let c = v(cany)
if abs(c) > 1e-9
  echo "ERROR: operating point, the detector has counted $&c events, expected 0"
  quit 1
end
dc vin 0 1 0.05
let c = vecmax(abs(v(cany)))
if c > 1e-9
  echo "ERROR: DC sweep through the threshold, the detector has counted $&c events, expected 0"
  quit 1
end

* --- run 1: steps of 200 ns at most; run 2: 5 ns at most, from fresh state ---
while run <= 2
  if run = 1
    tran 10n 5.1u 0 200n
  else
    tran 10n 5.1u 0 5n
  end
  let n = length(time)
  let ix = vector(n)
  let last = n - 1

  * --- how many: 6 rising, 5 falling, 11 in all, none while disabled --------
  let c = v(cup)[last]
  if abs(c - 6) > 1e-9
    echo "ERROR: run $&run, $&c rising events, expected 6"
    quit 1
  end
  let c = v(cdn)[last]
  if abs(c - 5) > 1e-9
    echo "ERROR: run $&run, $&c falling events, expected 5"
    quit 1
  end
  let c = v(cany)[last]
  if abs(c - 11) > 1e-9
    echo "ERROR: run $&run, $&c events in either direction, expected 11"
    quit 1
  end
  let c = vecmax(abs(v(coff))) + vecmax(abs(v(toff)))
  if c > 1e-12
    echo "ERROR: run $&run, the detector with enable at 0 has had an event"
    quit 1
  end

  * --- rising only: each event at a timepoint 0 to 1 ps after its crossing,
  * --- with V(in) - vth between 0 and expr_tol there --------------------------
  let k = 1
  while k <= 6
    let j = vecmin(ix + n * (v(cup) lt (k - 0.5)))
    let te = v(tup)[j]
    let late = te - (0.0402153116276 + (k - 1))
    if late < -1e-10 or late > 1.0001e-6
      echo "ERROR: run $&run, rising event $&k is $&late us after its crossing, allowed 0 to 1e-6"
      quit 1
    end
    let off = time[j - 1] - te * 1e-6
    if abs(off) > 1e-18
      echo "ERROR: run $&run, rising event $&k is $&off s away from the timepoint before the count stepped"
      quit 1
    end
    let x = v(vup)[j]
    if x < 0 or x > 1e-3
      echo "ERROR: run $&run, V(in) - vth at rising event $&k is $&x, allowed 0 to 1 mV"
      quit 1
    end
    let k = k + 1
  end

  * --- falling only -----------------------------------------------------------
  let k = 1
  while k <= 5
    let j = vecmin(ix + n * (v(cdn) lt (k - 0.5)))
    let te = v(tdn)[j]
    let late = te - (0.4597846883724 + (k - 1))
    if late < -1e-10 or late > 1.0001e-6
      echo "ERROR: run $&run, falling event $&k is $&late us after its crossing, allowed 0 to 1e-6"
      quit 1
    end
    let x = v(vdn)[j]
    if x > 0 or x < -1e-3
      echo "ERROR: run $&run, V(in) - vth at falling event $&k is $&x, allowed -1 mV to 0"
      quit 1
    end
    let k = k + 1
  end

  * --- either direction: rising and falling in turn. What the statement
  * --- assigned is committed at the event point: the transition() of the
  * --- detector state starts its 1 ns edge there, so one timepoint later the
  * --- output has moved by the share of the edge that has passed. -----------
  let k = 1
  while k <= 11
    let j = vecmin(ix + n * (v(cany) lt (k - 0.5)))
    let te = v(tany)[j]
    let half = floor((k - 1) / 2)
    let rising = 1 - (k - 1 - 2 * half)
    if rising > 0.5
      let want = 0.0402153116276 + half
      let level = (time[j] - time[j - 1]) / 1e-9
    else
      let want = 0.4597846883724 + half
      let level = 1 - (time[j] - time[j - 1]) / 1e-9
    end
    let late = te - want
    if late < -1e-10 or late > 1.0001e-6
      echo "ERROR: run $&run, event $&k of 'any' is $&late us after its crossing, allowed 0 to 1e-6"
      quit 1
    end
    let y = v(oany)[j - 1]
    if abs(y - (1 - rising)) > 1e-9
      echo "ERROR: run $&run, the output is $&y at event $&k of 'any': it moved before the event"
      quit 1
    end
    let y = v(oany)[j]
    if abs(y - level) > 1e-9
      echo "ERROR: run $&run, the output is $&y one timepoint after event $&k of 'any', expected $&level: the edge does not start at the event"
      quit 1
    end
    let k = k + 1
  end

  let run = run + 1
end

echo "INFO: cross() events occurred within 1 ps after each crossing, at either step ceiling"
quit 0
