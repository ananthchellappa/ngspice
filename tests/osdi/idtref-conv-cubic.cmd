* idt(expr, ic, assert): the unknown of the integral converges to the
* tolerance of its result
*
* The convergence test of a node accepts an iteration when the unknown has
* moved by less than reltol times its size. The unknown of
* idt(expr, ic, assert) is a running integral that a reset does not set
* back (idtref.va): when it has grown far above the result, that tolerance
* is larger than the result itself, and an iteration is accepted that has
* not solved the equation. The module names a reference r for the node
* (MODULEFLAG_REACT_REF, react_ref_off; src/osdi/osdi.h, "Reference of a
* stored quantity"), and for an internal node whose stored quantity is its
* unknown, r is the reference of the unknown x as well: "only q - r and
* x - r are meaningful as sizes". The loader therefore tests such a node
* once more, with |x - r| in the place of |x|.
*
* It shows where no other unknown sees the result at its own size, and
* where the equation is not linear, so that one iteration does not solve
* it. cubic of idtref.va is a follower, tau y' = u - y^3 with tau = 1 ns,
* whose result goes out through a node in units of 0.1 uV, below the
* absolute tolerance of a voltage. idtref-cubic.cir moves its input from 1
* to 8 and back with edges of 0.1 us, five times in 10 us, and y follows
* the cube root of the input. Two windows of 10 us with the same input, 12
* us apart: in the early one the unknown is y itself, 1 to 2, and in the
* late one it is 10000 to 10001. A step ceiling of 25 ns holds the
* timepoints in both, 457 and 460, so the time step is not what tells them
* apart.
*
* What is measured is y against the cube root of the input at the same
* timepoint. The follower lags a little, which is the error of the early
* window: 1.1e-3 rms and 6.6e-3 at most. The check is the one of the
* long-run suite of the compiler: the late window has at most 2 times the
* rms error and at most 2 times the largest error of the early one. A
* loader that tests the unknown at its own size has 1.1e-2 and 9.0e-2 in
* the late window, 10 and 14 times. With 'option reltol=1e-7', where
* reltol times the unknown is what reltol times the result is by default,
* that loader has 1.15e-3 and 6.6e-3 there, 1.05 and 1.00 times: the
* tolerance of the unknown is all that is wrong in the late window.
*
* A loader that takes the tolerance of the truncation error from q - r and
* leaves the convergence test as it is fails this test as well: the steps
* are the ceiling.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source idtref-cubic.cir
* Defined before the analysis, so that they are not vectors of its plot,
* and each with a value that fails: a 'let' whose right side cannot be
* evaluated leaves its vector as it was, and a check on a vector that does
* not exist would pass.
let ran = 0
let tend = 0
let np1 = 0
let np2 = 0
let err1 = 1e30
let err2 = 1e30
let max1 = 1e30
let max2 = 1e30
let uhi1 = 1e30
let ulo2 = 0
tran 10u 22.1u 0 25n
let ran = length(time)
if ran < 2
  echo "ERROR: the transient did not run"
  quit 1
end
let n = length(time)
let tend = time[n - 1]
if tend < 22.0999e-6
  echo "ERROR: the transient ended at $&tend s, not at 22.1 us"
  quit 1
end
let unk = v(n1#implicit_equation_0)
* y, and what it is off the cube root of the input by
let dv = abs(v(y) / 1e-7 - v(in)^(1/3))

* --- the early window: the first 10 us -------------------------------------
let win = (time gt 0) and (time le 10u)
let np1 = n * mean(win)
let err1 = sqrt(n * mean(dv * dv * win) / np1)
let max1 = vecmax(dv * win)
let ulo1 = vecmin(abs(unk) + 1e30 * (1 - win))
let uhi1 = vecmax(abs(unk) * win)
echo "INFO: early window, 0 to 10 us: $&np1 timepoints, rms error $&err1, largest $&max1; the unknown is $&ulo1 to $&uhi1"

* --- the late window: 12 us to 22 us ---------------------------------------
let win = (time gt 12u) and (time le 22u)
let np2 = n * mean(win)
let err2 = sqrt(n * mean(dv * dv * win) / np2)
let max2 = vecmax(dv * win)
let ulo2 = vecmin(abs(unk) + 1e30 * (1 - win))
let uhi2 = vecmax(abs(unk) * win)
echo "INFO: late window, 12 us to 22 us: $&np2 timepoints, rms error $&err2, largest $&max2; the unknown is $&ulo2 to $&uhi2"

* --- the circuit is what this test assumes ---------------------------------
if uhi1 > 3
  echo "ERROR: the unknown is up to $&uhi1 in the early window, expected the size of y, below 3"
  quit 1
end
if ulo2 < 1000
  echo "ERROR: the unknown is $&ulo2 in the late window, expected more than 1000 times the swing of y, which is 1"
  quit 1
end
if np1 < 400 or np2 < 0.9 * np1 or np2 > 1.1 * np1
  echo "ERROR: $&np1 timepoints in the early window and $&np2 in the late one, expected more than 400 and the same number to 10 %: the time step is not held by its ceiling in both"
  quit 1
end
if err1 > 5e-3 or max1 > 2e-2
  echo "ERROR: the early window has an rms error of $&err1 and a largest error of $&max1, expected less than 5e-3 and 2e-2: it is no measure for the late one"
  quit 1
end

* --- late against early ----------------------------------------------------
let rerr = err2 / err1
let rmax = max2 / max1
echo "INFO: late against early: $&rerr times the rms error and $&rmax times the largest error (allowed: at most 2 times each)"
if err2 > 2 * err1
  echo "ERROR: the rms error is $&err2 in the late window and $&err1 in the early one, $&rerr times; allowed 2 times"
  quit 1
end
if max2 > 2 * max1
  echo "ERROR: the largest error is $&max2 in the late window and $&max1 in the early one, $&rmax times; allowed 2 times"
  quit 1
end

echo "INFO: the follower was solved as well with its unknown at 1e4 as with its unknown at 1"
quit 0
