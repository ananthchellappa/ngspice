* "option interp": a stopped run that is ended on the command line that
* took it on
*
* With "option interp" a computed step that is longer than the print step
* has several rows. A stop is met at one of them, the run stops with that
* row as its last one, and the other rows of the computed step are kept
* back (interp-stop-kept.cmd). A run that is ended from outside while it
* is stopped gives these rows up, and its plot keeps the rows it was
* stopped with: 'remcirc' and 'reset' end the run of the circuit they
* remove, behind a 'step'.
*
* The command that ends the run may stand on the command line of the
* 'step' that took the run on, behind a semicolon. Nothing is typed
* between the two then, and the simulator has handed over a computed
* point just before. It is an end from outside all the same: the command
* that removes the circuit says so to the output writer (com_remcirc() in
* src/frontend/runcoms2.c, OUTendPlot() in src/frontend/outitf.c).
*
* interp-longstep.cir, .tran 1n 100n 0 5n, computed steps of five print
* steps. The run with the option that is not stopped is tran1.
*   1  'step 30' (tran2), then the one line 'step 3 ; remcirc'. The plot
*      has 33 rows, the first 33 of tran1.
*   2  the circuit again: 'step 30' (tran3), then the one line
*      'step 3 ; reset', which builds the circuit anew and removes the one
*      whose run is stopped. The plot has 33 rows, the first 33 of tran1.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- seeded, so that a run that leaves no plot fails below instead of
* --- passing: the numbers of rows and the largest difference from the run
* --- that was not stopped, in the times (d_t) and in the voltages and the
* --- current together (d_v)
let n_ref = -1
let n_a1 = -1
let n_b1 = -1
let d_t1 = 1
let d_v1 = 1
let n_a2 = -1
let n_b2 = -1
let d_t2 = 1
let d_v2 = 1

* ======================================================================
* 1. 'step 30', then 'step 3 ; remcirc' on one line
* ======================================================================
source interp-longstep.cir
* --- the command 'option' needs a circuit; the variable it sets is that
* --- of the session and holds for the circuits that follow
option interp
run
let const.n_ref = length(tran1.time)
step 30
let const.n_a1 = length(tran2.time)
step 3 ; remcirc
let const.n_b1 = length(tran2.time)
if const.n_ref ne 101 or const.n_a1 ne 30 or const.n_b1 ne 33
  echo "ERROR: 1: 'step 30' stopped the run with $&const.n_a1 rows, and behind the one line 'step 3 ; remcirc' its plot has $&const.n_b1, expected 30 and 33 of the $&const.n_ref rows (101) of the run that is not stopped: the end of a stopped run from outside adds nothing to its plot, on the command line of the 'step' either"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t1 = vecmax(abs(tran2.time - tran1.time[0, 32]))
  let const.d_v1 = vecmax(abs(tran2.v(in) - tran1.v(in)[0, 32])) + vecmax(abs(tran2.v(out) - tran1.v(out)[0, 32])) + vecmax(abs(tran2.v1#branch - tran1.v1#branch[0, 32]))
  if const.d_t1 > 0 or const.d_v1 > 0
    echo "ERROR: 1: the 33 rows of the run that 'step 3 ; remcirc' ended differ from the first 33 of the run that was not stopped by $&const.d_t1 s in a time and by $&const.d_v1 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end

* ======================================================================
* 2. 'step 30', then 'step 3 ; reset' on one line
* ======================================================================
source interp-longstep.cir
step 30
let const.n_a2 = length(tran3.time)
step 3 ; reset
let const.n_b2 = length(tran3.time)
if const.n_ref ne 101 or const.n_a2 ne 30 or const.n_b2 ne 33
  echo "ERROR: 2: 'step 30' stopped the run with $&const.n_a2 rows, and behind the one line 'step 3 ; reset' its plot has $&const.n_b2, expected 30 and 33 of the $&const.n_ref rows (101) of the run that is not stopped: the end of a stopped run from outside adds nothing to its plot, on the command line of the 'step' either"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t2 = vecmax(abs(tran3.time - tran1.time[0, 32]))
  let const.d_v2 = vecmax(abs(tran3.v(in) - tran1.v(in)[0, 32])) + vecmax(abs(tran3.v(out) - tran1.v(out)[0, 32])) + vecmax(abs(tran3.v1#branch - tran1.v1#branch[0, 32]))
  if const.d_t2 > 0 or const.d_v2 > 0
    echo "ERROR: 2: the 33 rows of the run that 'step 3 ; reset' ended differ from the first 33 of the run that was not stopped by $&const.d_t2 s in a time and by $&const.d_v2 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end

unset interp

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a stopped run with the option interp that is ended on the command line that took it on failed"
  quit 1
else
  echo "INFO: with the option interp a stopped run that 'remcirc' or 'reset' ends on the command line of its 'step' keeps the rows it was stopped with"
  quit 0
end
