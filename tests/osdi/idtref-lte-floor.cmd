* A result that sits at 0 while its unknown is at 1e4: the tolerance of the
* stored quantity has a floor
*
* A loader that takes the tolerance of the truncation error from q - r, the
* stored quantity minus its reference (src/osdi/osdi.h, "Reference of a
* stored quantity"), takes it from the difference of two numbers of the
* size of q. Where the result is 0 that difference is the rounding of q and
* nothing else, so the tolerance must not go below a small multiple of that
* rounding: the loader keeps it above 1e-12 |q|.
*
* idtref-floor.cir is the hold of the long-run suite of the compiler. Its
* output rises by 1.001 V in every period of 10 us, a reset sets it back,
* and then the input is zero for 5.9 us: the output sits at 0 and the
* stored quantity does not move but for its rounding. One large swing in
* the first period puts the unknown at 10010 V; the ten periods behind it
* are judged, once with the default reltol and once with 1e-6.
*
* What that suite measured with a prototype of such a loader, in this
* circuit after 10000 resets:
*   a floor of 1e-12 |q| or 1e-16 |q|   the timepoints of the stretches at
*                  0 are exactly those of a loader that takes the tolerance
*                  from q: 119 in ten periods
*   a floor of 1e-17 |q|   127 there with reltol 1e-3, 130 with 1e-6: a
*                  tolerance below the rounding of q rejects points, and
*                  short steps follow every rejected point
*   no floor       reltol 1e-3: "Timestep too small"; reltol 1e-6: the run
*                  does not end
* So this test holds, for each reltol:
*   the transient reaches its end;
*   the output is within 1e-8 V of 0 at the timepoints that lie behind a
*   reset and before the input rises again;
*   those timepoints are no more than 194. A loader that takes the
*   tolerance from q has 191, with both reltol, and the 2 % above that are
*   the allowance of that suite. Nothing moves there, so the steps are the
*   ones that double from a corner of a source up to the next one, and a
*   tolerance that is above the rounding of q does not shorten one of
*   them: 7 % more, as with the floor of 1e-17 |q|, would be 204;
*   the timepoints of the ten periods are no more than 1418, twice the 709
*   of that loader. This bound is a coarse one on purpose. Where the input
*   rises and the result leaves 0, the tolerance is the floor itself, and
*   a loader with a proper floor rejects points there: the prototype had
*   1.2 times the timepoints with reltol 1e-6.
* The run with the default reltol comes first: without a floor it ends
* with an error there, and the run that would not end is not started.
*
* This test passes in a loader that does not know the reference. It is
* the control for the one that does.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-floor.cir
* Defined before the first analysis, so that they are not vectors of one
* plot, and set before each run to a value that fails: a 'let' whose right
* side cannot be evaluated leaves its vector as it was, and a check on a
* vector that does not exist would pass.
let ran = 0
let tend = 0
let uend = 0
let nlate = 1e30
let nzero = -1
let vzero = 1e30
let run = 1
while run <= 2
  let ran = 0
  let tend = 0
  let uend = 0
  let nlate = 1e30
  let nzero = -1
  let vzero = 1e30
  if run = 1
    echo "INFO: run 1, reltol 1e-3"
  else
    echo "INFO: run 2, reltol 1e-6"
    option reltol=1e-6
  end
  tran 10u 110u 0 10u
  let ran = length(time)
  if ran < 2
    echo "ERROR: run $&run: the transient did not run"
    quit 1
  end
  let n = length(time)
  let tend = time[n - 1]
  if tend < 109.999e-6
    echo "ERROR: run $&run: the transient ended at $&tend s, not at 110 us"
    quit 1
  end
  let uend = v(n1#implicit_equation_0)[n - 1]
  if uend < 1e4
    echo "ERROR: run $&run: the unknown is $&uend V at the end, expected more than 1e4 V; the circuit is not what this test assumes"
    quit 1
  end

  * the ten periods behind the first one, and in them the timepoints at
  * which the reset is over and the input has not risen again: later than
  * 5.05 us or earlier than 1.5 us in a period, the reset not active, the
  * input exactly zero
  let late = time gt 10.0000001u
  let ph = time - 1e-5 * floor(time / 1e-5)
  let zero = late and (v(rst) le 0.5) and (v(in) eq 0) and ((ph gt 5.05u) or (ph lt 1.5u))
  let nlate = n * mean(late)
  let nzero = n * mean(zero)
  let vzero = vecmax(abs(v(out)) * zero)
  echo "INFO: run $&run: $&nlate timepoints in the ten periods, $&nzero of them where the output sits at 0, within $&vzero V of 0 there; the unknown is $&uend V"
  if nzero < 100
    echo "ERROR: run $&run: $&nzero timepoints where the output sits at 0, expected 191; the circuit is not what this test assumes"
    quit 1
  end
  if vzero > 1e-8
    echo "ERROR: run $&run: the output is up to $&vzero V from 0 behind the resets, allowed 1e-8 V"
    quit 1
  end
  if nzero > 194
    echo "ERROR: run $&run: $&nzero timepoints where the output sits at 0 and nothing moves, allowed 194; a tolerance below the rounding of the stored quantity rejects points there"
    quit 1
  end
  if nlate > 1418
    echo "ERROR: run $&run: $&nlate timepoints in the ten periods, allowed 1418"
    quit 1
  end
  let run = run + 1
end

echo "INFO: a result at 0 with its unknown at 1e4 was solved to the end, with the timepoints of a tolerance above the rounding of the unknown"
quit 0
