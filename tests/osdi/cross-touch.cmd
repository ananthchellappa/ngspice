* @(cross()), @(above()): an expression that is exactly zero at a timepoint
* has not crossed
*
* A crossing is a change of sign, and zero is not a sign. The loader keeps,
* for every event, the sign its expression had when it was last not zero.
* At a timepoint where the expression has the other sign, it has crossed in
* that direction. At a timepoint where it is exactly zero nothing happens.
* An expression that has been zero since the analysis began has no sign
* yet, and the first one it takes counts as a crossing in that direction.
*
* What follows from that, and what cross-touch.cir holds with a comparator
* that a rising crossing sets and a falling one resets (threshold 1 V; the
* corners of the sources are timepoints, and they are exactly on it):
*   a  through the threshold and back: one rising, one falling
*   b  a peak on the threshold: no event. Arriving is not crossing.
*   g  a dip to the threshold: no event
*   h  up to the threshold, half a microsecond on it, and on upwards: the
*      rising event when it leaves, not when it arrives
*   n  the same, and back down: no event
*   i  down to the threshold, stays, on downwards: falling when it leaves
*   j  starts on the threshold and rises: rising when it leaves
*   k  starts on the threshold and falls: falling when it leaves
*   p  a ramp with a corner exactly on the threshold: one rising event,
*      within time_tol behind the corner
*   x  on the threshold until 0.3 us, then rising, with no timepoint where
*      it leaves: the rising event within time_tol behind 0.3 us
* Rising and falling events come in turn, so the comparator ends in the
* state of the sign its input last had. above() is cross() for a rising
* crossing here; in the operating point it occurs if the expression is
* positive (g, i).
*
* Twice: steps of 100 ns at most, and of 5 ns at most.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi edge_hs.osdi
source cross-touch.cir

* defined before the first analysis, so that they are not vectors of one plot
let run = 1
* it stays 0 if an analysis leaves no vectors, and a check on a vector that
* does not exist would pass
let ran = 0

while run <= 2
  if run = 1
    tran 10n 3u 0 100n
  else
    tran 10n 3u 0 5n
  end
  let ran = length(time)
  if ran < 2
    echo "ERROR: run $&run, the transient did not run"
    quit 1
  end
  let last = length(time) - 1

  * --- a: through the threshold and back --------------------------------------
  let bad = abs(v(cra)[last] - 1) + abs(v(cfa)[last] - 1) + abs(v(c0a)[last] - 2) + abs(v(caa)[last] - 1) + abs(v(oa)[last])
  if bad > 1e-9
    echo "ERROR: run $&run, a: not one rising and one falling event, two in either direction, one of above(), and the comparator reset"
    quit 1
  end
  let late = v(ra)[last] - 0.5
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, a: the rising event is $&late us after its crossing, allowed 0 to 1e-6"
    quit 1
  end
  let late = v(fa)[last] - 1.5
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, a: the falling event is $&late us after its crossing, allowed 0 to 1e-6"
    quit 1
  end

  * --- b: a peak on the threshold ----------------------------------------------
  let r = v(crb)[last]
  let f = v(cfb)[last]
  let bad = abs(r) + abs(f) + abs(v(c0b)[last]) + abs(v(cab)[last]) + abs(v(ob)[last])
  if bad > 1e-9
    echo "ERROR: run $&run, b, a peak on the threshold: $&r rising and $&f falling events, expected none, and the comparator reset"
    quit 1
  end

  * --- g: a dip to the threshold -----------------------------------------------
  let r = v(crg)[last]
  let f = v(cfg)[last]
  let bad = abs(r) + abs(f) + abs(v(c0g)[last]) + abs(v(cag)[last] - 1) + abs(v(og)[last] - 1)
  if bad > 1e-9
    echo "ERROR: run $&run, g, a dip to the threshold: $&r rising and $&f falling events, expected none, one above() event from the operating point, and the comparator set"
    quit 1
  end

  * --- h: up to the threshold, stays, rises on ---------------------------------
  let bad = abs(v(crh)[last] - 1) + abs(v(cfh)[last]) + abs(v(c0h)[last] - 1) + abs(v(cah)[last] - 1) + abs(v(oh)[last] - 1)
  if bad > 1e-9
    echo "ERROR: run $&run, h: not one rising event, in either count, and the comparator set"
    quit 1
  end
  let late = v(rh)[last] - 1.5
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, h: the rising event is $&late us after the input left the threshold, allowed 0 to 1e-6"
    quit 1
  end

  * --- n: up to the threshold, stays, back down --------------------------------
  let r = v(crn)[last]
  let f = v(cfn)[last]
  let bad = abs(r) + abs(f) + abs(v(c0n)[last]) + abs(v(can)[last]) + abs(v(on)[last])
  if bad > 1e-9
    echo "ERROR: run $&run, n, up to the threshold and back: $&r rising and $&f falling events, expected none, and the comparator reset"
    quit 1
  end

  * --- i: down to the threshold, stays, falls on -------------------------------
  let bad = abs(v(cri)[last]) + abs(v(cfi)[last] - 1) + abs(v(c0i)[last] - 1) + abs(v(cai)[last] - 1) + abs(v(oi)[last])
  if bad > 1e-9
    echo "ERROR: run $&run, i: not one falling event, in either count, one above() event from the operating point, and the comparator reset"
    quit 1
  end
  let late = v(fi)[last] - 1.5
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, i: the falling event is $&late us after the input left the threshold, allowed 0 to 1e-6"
    quit 1
  end

  * --- j: starts on the threshold, rises ---------------------------------------
  let bad = abs(v(caj)[0]) + abs(v(oj)[0] - 1)
  if bad > 1e-9
    echo "ERROR: run $&run, j, t = 0: an above() event for an expression that is zero, or the comparator not set"
    quit 1
  end
  let bad = abs(v(crj)[last] - 1) + abs(v(cfj)[last]) + abs(v(c0j)[last] - 1) + abs(v(caj)[last] - 1) + abs(v(oj)[last] - 1)
  if bad > 1e-9
    echo "ERROR: run $&run, j: not one rising event, in every count, and the comparator set"
    quit 1
  end
  let late = v(rj)[last] - 1
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, j: the rising event is $&late us after the input left the threshold, allowed 0 to 1e-6"
    quit 1
  end

  * --- k: starts on the threshold, falls ---------------------------------------
  let f = v(cfk)[last]
  let y = v(ok)[last]
  let bad = abs(v(crk)[last]) + abs(f - 1) + abs(v(c0k)[last] - 1) + abs(v(cak)[last]) + abs(y)
  if bad > 1e-9
    echo "ERROR: run $&run, k, starts on the threshold and falls: $&f falling events, expected 1, and the comparator at $&y, expected reset"
    quit 1
  end
  let late = v(fk)[last] - 1
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, k: the falling event is $&late us after the input left the threshold, allowed 0 to 1e-6"
    quit 1
  end

  * --- p: a corner of a ramp exactly on the threshold --------------------------
  let bad = abs(v(crp)[last] - 1) + abs(v(cfp)[last]) + abs(v(c0p)[last] - 1) + abs(v(cap)[last] - 1) + abs(v(op)[last] - 1)
  if bad > 1e-9
    echo "ERROR: run $&run, p: not one rising event, in every count, and the comparator set"
    quit 1
  end
  let late = v(rp)[last] - 1
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, p: the rising event is $&late us after the corner on the threshold, allowed 0 to 1e-6"
    quit 1
  end

  * --- x: leaves the threshold between two timepoints --------------------------
  let bad = abs(v(crx)[last] - 1) + abs(v(cfx)[last]) + abs(v(c0x)[last] - 1) + abs(v(cax)[last] - 1) + abs(v(ox)[last] - 1)
  if bad > 1e-9
    echo "ERROR: run $&run, x: not one rising event, in every count, and the comparator set"
    quit 1
  end
  let late = v(rx)[last] - 0.3
  if late < -1e-10 or late > 1.0001e-6
    echo "ERROR: run $&run, x: the rising event is $&late us after the input left the threshold, allowed 0 to 1e-6"
    quit 1
  end

  let run = run + 1
end

echo "INFO: an expression that is exactly zero at a timepoint had not crossed; rising and falling events came in turn"
quit 0
