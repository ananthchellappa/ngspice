* @(cross()) on a node with a time constant and a diode on it
*
* The crossings of cross-sine.cmd are those of a source: the simulator knows
* V(in) at any time it asks for. Here the watched node is charged through a
* resistor and clamped by a diode, so every candidate timepoint is a Newton
* solution, the truncation error turns steps down for its own reasons, and
* the event has to come out right all the same: once per crossing, and not
* once more for every step that was solved and then discarded.
*
* Two references. The first is the run itself: the two timepoints that
* enclose a crossing are the event point and the accepted point before it,
* and the line between them puts the crossing 0 to 1 ps (time_tol) before
* the event. The second is another run of the same circuit with steps a
* hundred times shorter. Its events cannot be a picosecond from those of
* the first, because the two runs integrate the node with different errors,
* but they have to be the same events at nearly the same times.
*
* The vectors are read by index, see cross-sine.cmd.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-lte.cir

* defined before the first analysis, so that they are not vectors of one plot
let te1 = vector(6)
let run = 1
while run <= 2
  if run = 1
    tran 2n 3u
  else
    tran 2n 3u 0 20p
  end
  let n = length(time)
  let ix = vector(n)

  * --- three rising and three falling crossings in 3 us ---------------------
  let d = v(x) - 0.4
  let crossings = (n - 1) * mean((d[0,n-2] * d[1,n-1]) lt 0)
  if abs(crossings - 6) > 1e-6
    echo "ERROR: run $&run, V(x) crosses 0.4 V $&crossings times in 3 us, expected 6; the circuit is not what this test assumes"
    quit 1
  end
  let c = v(cnt)[n - 1]
  if abs(c - 6) > 1e-9
    echo "ERROR: run $&run, $&c events for 6 crossings"
    quit 1
  end

  * --- every event at a timepoint, 0 to 1 ps after its crossing -------------
  let k = 1
  while k <= 6
    let j = vecmin(ix + n * (v(cnt) lt (k - 0.5)))
    let te = v(tev)[j] * 1e-6
    let off = time[j - 1] - te
    if abs(off) > 1e-18
      echo "ERROR: run $&run, event $&k is $&off s away from the timepoint before the count stepped"
      quit 1
    end
    let x0 = v(x)[j - 2] - 0.4
    let x1 = v(x)[j - 1] - 0.4
    if x0 * x1 > 0
      echo "ERROR: run $&run, V(x) does not cross 0.4 V in the step that ends at event $&k"
      quit 1
    end
    let late = (time[j - 1] - time[j - 2]) * x1 / (x1 - x0)
    if late < 0 or late > 1.0001e-12
      echo "ERROR: run $&run, event $&k is $&late s after the crossing, allowed 0 to 1e-12"
      quit 1
    end
    if abs(x1) > 1e-3
      echo "ERROR: run $&run, V(x) - vth is $&x1 at event $&k, allowed 1 mV"
      quit 1
    end
    if run = 1
      let te1[k - 1] = te
    else
      let apart = te - te1[k - 1]
      if abs(apart) > 0.1e-9
        echo "ERROR: event $&k is $&apart s later with steps of 20 ps than without the ceiling, allowed 0.1 ns"
        quit 1
      end
    end
    let k = k + 1
  end
  let run = run + 1
end

echo "INFO: cross() events on a computed node occurred once each, within 1 ps after the crossing"
quit 0
