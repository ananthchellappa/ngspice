* @(above()) in a transient: the event of the operating point, then the
* rising crossings
*
* In a transient above() is cross() for a rising crossing: the loader finds
* the crossing and puts a timepoint no more than time_tol after it (see
* cross-sine.cmd). Before that, the event occurs in the operating point if
* the expression is positive there.
*
* above-tran.cir has detectors on a 1 MHz sine around 0.5 V:
*   lo   threshold 0.6, below it at 0: six rising crossings by 5.1 us
*   hi   threshold 0.4, above it at 0: the event of the operating point,
*        and five rising crossings after it
*   ofl, ofh   the same two with enable = 0: no event
* and one on a level that sits exactly on its threshold until 100 ns and
* rises from there:
*   z    no event in the operating point, where the expression is zero and
*        not positive, and one when the level leaves the threshold. A
*        crossing has no "below" here; the event is the expression becoming
*        positive.
*
* Every detector counts its events and keeps the time of the last one in
* V(t..), in microseconds (-1 before the first), and V(in) - vth at that
* time in V(v..). time_tol is 1 ps, which is 1e-6 on that scale, and
* expr_tol is 1 mV. The vectors are read by index, see cross-sine.cmd: the
* count steps at the timepoint after the event.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi above_hs.osdi
source above-tran.cir

* defined before the first analysis, so that it is not a vector of one plot
let run = 1
* it stays 0 if an analysis leaves no vectors, and a check on a vector that
* does not exist would pass
let ran = 0

* --- run 1: steps of 200 ns at most; run 2: 5 ns at most ---------------------
while run <= 2
  if run = 1
    tran 10n 5.1u 0 200n
  else
    tran 10n 5.1u 0 5n
  end
  let ran = length(time)
  if ran < 2
    echo "ERROR: run $&run, the transient did not run"
    quit 1
  end
  let n = length(time)
  let ix = vector(n)
  let last = n - 1

  * --- lo: nothing at 0, six events, each 0 to 1 ps after its crossing -------
  let c = v(clo)[0]
  let t = v(tlo)[0]
  if abs(c) > 1e-9 or abs(t + 1) > 1e-12
    echo "ERROR: run $&run, lo: $&c events at t = 0, event time $&t us, expected 0 and -1"
    quit 1
  end
  let c = v(clo)[last]
  if abs(c - 6) > 1e-9
    echo "ERROR: run $&run, lo: $&c events, expected 6"
    quit 1
  end
  let k = 1
  while k <= 6
    let j = vecmin(ix + n * (v(clo) lt (k - 0.5)))
    let te = v(tlo)[j]
    let late = te - (0.0402153116276 + (k - 1))
    if late < -1e-10 or late > 1.0001e-6
      echo "ERROR: run $&run, lo: event $&k is $&late us after its crossing, allowed 0 to 1e-6"
      quit 1
    end
    let off = time[j - 1] - te * 1e-6
    if abs(off) > 1e-18
      echo "ERROR: run $&run, lo: event $&k is $&off s away from the timepoint before the count stepped"
      quit 1
    end
    let x = v(vlo)[j]
    if x < 0 or x > 1e-3
      echo "ERROR: run $&run, lo: V(in) - vth at event $&k is $&x, allowed 0 to 1 mV"
      quit 1
    end
    let k = k + 1
  end

  * --- hi: the event of the operating point is in the first point ------------
  let c = v(chi)[0]
  let y = v(lhi)[0]
  if abs(c - 1) > 1e-9 or abs(y - 1) > 1e-9
    echo "ERROR: run $&run, hi: $&c events and level $&y at t = 0, expected 1 and 1"
    quit 1
  end
  let t = v(thi)[0]
  let x = v(vhi)[0]
  if abs(t) > 1e-12 or abs(x - 0.1) > 1e-9
    echo "ERROR: run $&run, hi: the event of the operating point ran at $&t us with V(in) - vth = $&x, expected 0 and 0.1"
    quit 1
  end
  let c = v(chi)[last]
  if abs(c - 6) > 1e-9
    echo "ERROR: run $&run, hi: $&c events, expected 6"
    quit 1
  end
  let k = 2
  while k <= 6
    let j = vecmin(ix + n * (v(chi) lt (k - 0.5)))
    let te = v(thi)[j]
    let late = te - (0.9597846883724 + (k - 2))
    if late < -1e-10 or late > 1.0001e-6
      echo "ERROR: run $&run, hi: event $&k is $&late us after its crossing, allowed 0 to 1e-6"
      quit 1
    end
    let x = v(vhi)[j]
    if x < 0 or x > 1e-3
      echo "ERROR: run $&run, hi: V(in) - vth at event $&k is $&x, allowed 0 to 1 mV"
      quit 1
    end
    let k = k + 1
  end

  * --- enable = 0: nothing, in the operating point or after -------------------
  let c = vecmax(abs(v(cofl))) + vecmax(abs(v(cofh))) + vecmax(abs(v(lofl))) + vecmax(abs(v(lofh)))
  if c > 1e-12
    echo "ERROR: run $&run, a detector with enable at 0 has had an event"
    quit 1
  end

  * --- z: on the threshold is not above it; leaving it upwards is an event ---
  let c = v(cz)[0]
  if abs(c) > 1e-9
    echo "ERROR: run $&run, z: $&c events at t = 0, expected 0: an expression of zero is not positive"
    quit 1
  end
  let c = v(cz)[last]
  if abs(c - 1) > 1e-9
    echo "ERROR: run $&run, z: $&c events, expected 1"
    quit 1
  end
  let j = vecmin(ix + n * (v(cz) lt 0.5))
  let late = v(tz)[j] - 0.1
  if late < 1e-12 or late > 1.0001e-6
    echo "ERROR: run $&run, z: the event is $&late us after the level left the threshold, allowed 0 to 1e-6"
    quit 1
  end

  let run = run + 1
end

echo "INFO: above() events occurred in the operating point and within 1 ps after each rising crossing"
quit 0
