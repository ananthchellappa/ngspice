* idt(expr, ic, assert): the convergence test of the unknown has a floor at
* the rounding of the unknown, and not above it
*
* The loader tests the unknown x of idt(expr, ic, assert) once more, with
* a tolerance that is taken from the result of the call, x - r
* (idtref-conv-cubic.cmd; src/osdi/osdi.h, "Reference of a stored
* quantity"). The result is the difference of two numbers of the size of
* x. Where reltol |x - r| plus the absolute tolerance is less than the
* doubles at x are apart, such a test passes an iterate only if it is the
* one before it, bit for bit. The solution of a linear equation is not
* always that: ag0 x is rounded at its own size in the right-hand side,
* and an iterate can come out a few doubles beside the one it was computed
* from, for as long as it is asked. NIiter() asks 100 times and the
* timepoint is rejected. So the tolerance has a floor of 1e-14 |x|, 45 to
* 90 times what the doubles at x are apart: a difference of x below it is
* taken to be rounding, and an iteration that cannot be improved is
* accepted.
*
* The circuit has to be one in which no node holds the result at its own
* size. The result of hold0 is its node out, and NIconvTest() tests that
* node with the tolerance the loader takes for the unknown: it asks for
* the same repetition, with the floor and without it. With its unknown at
* 1e11, 3e12 or 1e13 hold0 has thousands of rejected timepoints on a
* loader that has the floor, the same number as on one that has no test
* of its own. idtref-ladder.cir is a hold whose result goes out in units
* of 0.1 uV (its header says how cubic of idtref.va is made one), so only
* the test of the loader sees the result.
* The input is steady, a reset every us sets the result back to 1, and it
* rises to 1.45 before the next one: 109 ramps. Every 10 us a large pulse
* adds 2e11 to the unknown, which is 2e11 in the first 10 us and 2.2e12 in
* the last: eleven sizes over more than three octaves, because what the
* rounding does to an iteration depends on the leading digits of the
* unknown as much as on its size. reltol is 1e-6, so the tolerance of the
* result is 2e-6 to 2.5e-6 and the doubles at the unknown are 3e-5 to 5e-4
* apart, 12 to 200 times that.
*
* Two runs of that circuit, and the first is the measure of the second.
*   run 1  the large pulses are 4e31 V, a 1e8th: the unknown stays below
*          3e4, where the doubles are 4e-12 apart.
*   run 2  the large pulses are the 4e39 V of the deck.
* What is held:
*   both runs reach 110 us;
*   run 2 has at most 2 times the timepoints of run 1, and at least half
*   of them, and at most 2 times the iterations;
*   the result is the integral of the input since the last reset, to
*   0.001 in run 1 and to 0.05 in run 2, at every timepoint of the 98
*   ramps that have no large pulse in them. A ramp is 0.45 high.
* With the floor run 2 has 0.97 times the timepoints and 0.95 times the
* iterations of run 1, and its result is the integral to 0.0040: the
* doubles at the unknown are up to 5e-4 apart, and a ramp has some ten
* timepoints. Without the floor (the loader of idtref-conv-cubic.cmd as
* it was first) run 2 has 27 times the timepoints and 454 times the
* iterations, 35441 timepoints are rejected against 50, and ramps do not
* rise at all: the result is 0.45 off. Neither side is close to a bound,
* and that holds with the large pulses at half and at twice the size,
* with the input at 2e27 V and at 1e28 V, and with a step ceiling of
* 20 ns: with the floor 0.92 to 0.99 times and a result within 0.014,
* without it 19 to 71 times the timepoints, 326 to 1192 times the
* iterations and a result that is 0.18 to 0.90 off.
*
* The deck names the trapezoidal rule. With Gear's method the loader
* without the floor solves run 2 as it solves run 1, in 0.90 times the
* timepoints: this test says nothing about that method.
*
* The floor must not be far above the rounding either. Where it is more
* than reltol |x - r|, the test of the loader asks less of the result than
* reltol does. With the floor of the truncation error, 1e-12 |x|
* (idtref-lte-floor.cmd), and the default reltol that begins where the
* unknown is 1e9 times the result, and iterations of an equation that is
* not linear are accepted unsolved again, which is what
* idtref-conv-cubic.cmd is there to hold. So a third run takes the circuit
* of that test, idtref-cubic.cir, whose follower is measured in an early
* window with its unknown at 1 to 2 and in a late one with the same input,
* and has the unknown at 1e10 in the late window in the place of 1e4:
*   run 3  at 10.5 us the input rises to 1e30 V within 1 ps, and the
*          reset holds the follower as soon as it is at the top, 1e10.
*          The edges of the input are 0.45 us long, not 0.1 us. The
*          windows are those of the deck.
* What is held is the check of idtref-conv-cubic.cmd, y against the cube
* root of the input: the late window has at most 2 times the rms error
* and at most 2 times the largest error of the early one. reltol is the
* default, so the tolerance of the result is 1e-3 to 2e-3. The floor is
* 1e-4 there and changes no decision: the late window has 1.06 and 1.00
* times the errors of the early one, what it has on a loader without a
* floor. With a floor of 1e-12 |x|, which is 1e-2, it has 3.7 and 5.5
* times, in the same 460 timepoints.
*
* Why the edges are longer: the error of the early window is the lag of
* the follower, and what a floor that is too large leaves unsolved has to
* show beside it. With the edges of the deck (lag 1.1e-3 rms, 6.6e-3 at
* most) a floor of 1e-12 |x| shows as 1.4 and 1.6 times with the unknown
* at 1e10, and as more than 2 times only from 2e10 on. That is where the
* spike of the boost is more than the transient gets over: from 4e30 V on
* about every second size of the boost ends in "Timestep too small" at
* 10.5 us, with the floor and without it, and which ones changes with the
* rounding of the build. With edges of 0.45 us the lag is 5.5e-4 rms and
* 1.7e-3 at most, and all 22 sizes of the boost from 3e28 V to 2e30 V that
* were tried run; from 1.5e29 V (unknown 5e9) on the floor of 1e-12 |x|
* fails the check, with 2.5 and 3.5 times or more.
*
* The iterations and the rejected timepoints are read from 'rusage', as
* teardown-memory.cmd reads the resident size: the report is written to a
* file and read back. The two counters are those of the circuit, not of
* one analysis, so run 2 has what was added behind run 1; a count of
* iterations below the timepoints says that this is no longer so.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-ladder.cir
* Defined before the first analysis, so that they are not vectors of one
* plot, and each with a value that fails: a 'let' whose right side cannot
* be evaluated leaves its vector as it was, and a check on a vector that
* does not exist would pass. The plots are named, tran1 and tran2: were
* the second analysis not run, the current plot would be that of the
* first.
let n1 = 0
let n2 = 1e30
let tend1 = 0
let tend2 = 0
let rej1 = -1
let rej2 = -1
let it1 = -1
let it2 = 1e30
let rejsum = -1
let itsum = -1
let off1 = 1e30
let off2 = 1e30
let uhi1 = 1e30
let ulo2 = 0
let uhi2 = 0
let nj1 = 0
let nj2 = 0
let n3 = 0
let tend3 = 0
let npe = 0
let npl = 0
let erre = 1e30
let errl = 1e30
let maxe = 1e30
let maxl = 1e30
let uhie = 1e30
let ulol = 0

* --- run 1: the unknown is small ---------------------------------------------
alter @vbig[pulse] = [ 0 4e31 1.3u 1n 1n 0.5u 10u ]
tran 10u 110u 0 10u
let n1 = length(tran1.time)
if n1 < 2
  echo "ERROR: run 1: the transient did not run"
  quit 1
end
let tend1 = tran1.time[n1 - 1]
if tend1 < 109.999e-6
  echo "ERROR: run 1: the transient ended at $&tend1 s, not at 110 us"
  quit 1
end
set line = ""
set found = -1
set num = "none"
rusage rejected > idtref-conv-floor.tmp
fopen fh idtref-conv-floor.tmp r
fread line $fh len
fclose $fh
strstr found "$line" "Rejected timepoints = "
if $found <> 0
  echo "ERROR: run 1: 'rusage rejected' did not report the rejected timepoints, its line is [$line]"
  quit 1
end
strslice num "$line" 22 12
let rejsum = $num
let rej1 = rejsum
set line = ""
set found = -1
set num = "none"
rusage traniter > idtref-conv-floor.tmp
fopen fh idtref-conv-floor.tmp r
fread line $fh len
fclose $fh
strstr found "$line" "Transient iterations = "
if $found <> 0
  echo "ERROR: run 1: 'rusage traniter' did not report the iterations, its line is [$line]"
  quit 1
end
strslice num "$line" 23 12
let itsum = $num
let it1 = itsum
* the timepoints of the ramps that are judged: the reset is over (it ends
* 0.1015 us into every us), and the us is not the one with the large pulse
* in it, which is the second of every ten, nor one of the first two
let ph = tran1.time - 1e-5 * floor(tran1.time / 1e-5)
let ph1 = tran1.time - 1e-6 * floor(tran1.time / 1e-6)
let judged = (ph1 gt 0.11u) and ((ph gt 2.05u) or (ph lt 1u)) and (tran1.time gt 2.05u)
let want = 1 + 5e5 * (ph1 - 0.1015e-6)
let nj1 = n1 * mean(judged)
let off1 = vecmax(abs(tran1.v(y) / 1e-7 - want) * judged)
let uhi1 = vecmax(abs(tran1.v(n1#implicit_equation_0)))
echo "INFO: run 1: $&n1 timepoints, $&rej1 rejected, $&it1 iterations; the result is within $&off1 of the integral at the $&nj1 timepoints of the ramps; the unknown is up to $&uhi1"
if uhi1 > 1e5
  echo "ERROR: run 1: the unknown is up to $&uhi1, expected less than 3e4; the circuit is not what this test assumes"
  quit 1
end
if n1 < 2000 or nj1 < 500
  echo "ERROR: run 1: $&n1 timepoints, $&nj1 of them in the ramps, expected about 4000 and 600; the circuit is not what this test assumes"
  quit 1
end
if it1 < n1
  echo "ERROR: run 1: $&it1 iterations for $&n1 timepoints; the counter was not read"
  quit 1
end
if off1 > 1e-3
  echo "ERROR: run 1: the result is up to $&off1 from the integral of the input, allowed 0.001; it is no measure for run 2"
  quit 1
end

* --- run 2: the unknown is 2e11 to 2.2e12 -------------------------------------
alter @vbig[pulse] = [ 0 4e39 1.3u 1n 1n 0.5u 10u ]
tran 10u 110u 0 10u
let n2 = length(tran2.time)
if n2 > 1e29
  echo "ERROR: run 2: the transient did not run"
  quit 1
end
let tend2 = tran2.time[n2 - 1]
if tend2 < 109.999e-6
  echo "ERROR: run 2: the transient ended at $&tend2 s, not at 110 us"
  quit 1
end
set line = ""
set found = -1
set num = "none"
let rejsum = -1
rusage rejected > idtref-conv-floor.tmp
fopen fh idtref-conv-floor.tmp r
fread line $fh len
fclose $fh
strstr found "$line" "Rejected timepoints = "
if $found <> 0
  echo "ERROR: run 2: 'rusage rejected' did not report the rejected timepoints, its line is [$line]"
  quit 1
end
strslice num "$line" 22 12
let rejsum = $num
let rej2 = rejsum - rej1
set line = ""
set found = -1
set num = "none"
let itsum = -1
rusage traniter > idtref-conv-floor.tmp
fopen fh idtref-conv-floor.tmp r
fread line $fh len
fclose $fh
strstr found "$line" "Transient iterations = "
if $found <> 0
  echo "ERROR: run 2: 'rusage traniter' did not report the iterations, its line is [$line]"
  quit 1
end
strslice num "$line" 23 12
let itsum = $num
let it2 = itsum - it1
let ph = tran2.time - 1e-5 * floor(tran2.time / 1e-5)
let ph1 = tran2.time - 1e-6 * floor(tran2.time / 1e-6)
let judged = (ph1 gt 0.11u) and ((ph gt 2.05u) or (ph lt 1u)) and (tran2.time gt 2.05u)
let want = 1 + 5e5 * (ph1 - 0.1015e-6)
let nj2 = n2 * mean(judged)
let off2 = vecmax(abs(tran2.v(y) / 1e-7 - want) * judged)
let ulo2 = vecmin(abs(tran2.v(n1#implicit_equation_0)) + 1e30 * (1 - judged))
let uhi2 = vecmax(abs(tran2.v(n1#implicit_equation_0)))
echo "INFO: run 2: $&n2 timepoints, $&rej2 rejected, $&it2 iterations; the result is within $&off2 of the integral at the $&nj2 timepoints of the ramps; the unknown is $&ulo2 to $&uhi2 there"
if ulo2 < 1e11 or uhi2 < 2e12
  echo "ERROR: run 2: the unknown is $&ulo2 to $&uhi2 in the ramps, expected 2e11 to 2.2e12; the circuit is not what this test assumes"
  quit 1
end
if it2 < n2
  echo "ERROR: run 2: $&it2 iterations for $&n2 timepoints; the counter of 'rusage' is not what this test assumes, the sum over the runs of a circuit"
  quit 1
end

* --- run 2 against run 1 -------------------------------------------------------
let rn = n2 / n1
let ri = it2 / it1
echo "INFO: run 2 against run 1: $&rn times the timepoints and $&ri times the iterations (allowed: at most 2 times each, and at least half the timepoints)"
if it2 > 2 * it1
  echo "ERROR: run 2 took $&it2 iterations and run 1 $&it1, $&ri times; allowed 2 times. $&rej2 timepoints were rejected, $&rej1 in run 1: the convergence test of the unknown asks for more than the rounding of the unknown allows"
  quit 1
end
if n2 > 2 * n1
  echo "ERROR: run 2 has $&n2 timepoints and run 1 $&n1, $&rn times; allowed 2 times"
  quit 1
end
if n2 < 0.5 * n1
  echo "ERROR: run 2 has $&n2 timepoints and run 1 $&n1, $&rn times; expected at least half, the two have the same sources"
  quit 1
end
if nj2 < 500
  echo "ERROR: run 2: $&nj2 timepoints in the ramps, expected about 700; the result was not judged"
  quit 1
end
if off2 > 0.05
  echo "ERROR: run 2: the result is up to $&off2 from the integral of the input, allowed 0.05; a ramp is 0.45 high"
  quit 1
end

echo "INFO: with its unknown at 2e11 to 2.2e12 the hold was solved in the timepoints and the iterations of the unknown at 3e4, and its result is the integral"

* --- run 3: the cubic follower, its unknown at 1e10 in the late window --------
* The plot is named here as well, tran3. The three sources are those of
* idtref-cubic.cir with other corners: the boost of 1e12 V that rises in
* 0.1 us is one of 1e30 V that rises in 1 ps, and the reset begins when
* it is at the top, not 0.4 us later: with a follower that is left at 1e8
* for those 0.4 us the transient has 139049 timepoints, where that of the
* deck has 1064. The input has edges of 0.45 us and is at the top for
* 0.55 us, in the place of 0.1 us and 0.9 us.
source idtref-cubic.cir
alter @vin[pulse] = [ 1 8 1u 0.45u 0.45u 0.55u 2u ]
alter @vboost[pwl] = [ 0 0 10.5u 0 10.500001u 1e30 11.2u 1e30 11.3u 0 ]
alter @vrst[pwl] = [ 0 0 10.5000009u 0 10.500001u 1 11.6u 1 11.601u 0 ]
tran 10u 22.1u 0 25n
let n3 = length(tran3.time)
if n3 < 2
  echo "ERROR: run 3: the transient did not run"
  quit 1
end
let tend3 = tran3.time[n3 - 1]
if tend3 < 22.0999e-6
  echo "ERROR: run 3: the transient ended at $&tend3 s, not at 22.1 us"
  quit 1
end
let unk = tran3.v(n1#implicit_equation_0)
* y, and what it is off the cube root of the input by
let dv = abs(tran3.v(y) / 1e-7 - tran3.v(in)^(1/3))
* the early window: the first 10 us
let win = (tran3.time gt 0) and (tran3.time le 10u)
let npe = n3 * mean(win)
let erre = sqrt(n3 * mean(dv * dv * win) / npe)
let maxe = vecmax(dv * win)
let uhie = vecmax(abs(unk) * win)
echo "INFO: run 3: early window, 0 to 10 us: $&npe timepoints, rms error $&erre, largest $&maxe; the unknown is up to $&uhie"
* the late window: 12 us to 22 us
let win = (tran3.time gt 12u) and (tran3.time le 22u)
let npl = n3 * mean(win)
let errl = sqrt(n3 * mean(dv * dv * win) / npl)
let maxl = vecmax(dv * win)
let ulol = vecmin(abs(unk) + 1e30 * (1 - win))
echo "INFO: run 3: late window, 12 us to 22 us: $&npl timepoints, rms error $&errl, largest $&maxl; the unknown is at least $&ulol"
if uhie > 3
  echo "ERROR: run 3: the unknown is up to $&uhie in the early window, expected the size of y, below 3; the circuit is not what this test assumes"
  quit 1
end
if ulol < 5e9
  echo "ERROR: run 3: the unknown is $&ulol in the late window, expected 1e10; the circuit is not what this test assumes"
  quit 1
end
if npe < 400 or npl < 0.9 * npe or npl > 1.1 * npe
  echo "ERROR: run 3: $&npe timepoints in the early window and $&npl in the late one, expected more than 400 and the same number to 10 %: the time step is not held by its ceiling in both"
  quit 1
end
if erre > 1e-3 or maxe > 3e-3
  echo "ERROR: run 3: the early window has an rms error of $&erre and a largest error of $&maxe, expected 5.5e-4 and 1.7e-3, the lag of the follower with edges of 0.45 us: it is no measure for the late one"
  quit 1
end
let rerr = errl / erre
let rmax = maxl / maxe
echo "INFO: run 3: late against early: $&rerr times the rms error and $&rmax times the largest error (allowed: at most 2 times each)"
if errl > 2 * erre
  echo "ERROR: run 3: the rms error is $&errl in the late window and $&erre in the early one, $&rerr times; allowed 2 times: the floor of the convergence test of the unknown is above the tolerance of the result"
  quit 1
end
if maxl > 2 * maxe
  echo "ERROR: run 3: the largest error is $&maxl in the late window and $&maxe in the early one, $&rmax times; allowed 2 times: the floor of the convergence test of the unknown is above the tolerance of the result"
  quit 1
end

echo "INFO: with its unknown at 1e10 the follower was solved as well as with its unknown at 1"
quit 0
