* "option interp": a transient that a stop on a time has stopped is resumed
*
* With "option interp" a transient is written on the grid of its print
* step. "stop when time = 10n" names a point of that grid. The run has to
* stop with the row of 10 ns as its last row, and 'resume' has to take it
* to its end, or to its next stop. A stop does not change what the
* simulator computes, so the rows of the resumed run are those of a run
* that was not stopped, to the last digit.
*
* What went wrong (src/frontend/breakp.c, src/frontend/outitf.c):
*   the condition was met at the first row, at time 0, whatever the time
*   of the stop was, and again at every 'resume', which began the run
*   anew: the run could not be taken past its first row;
*   a computed step that is longer than the print step has several rows,
*   and all of them were written before the run stopped: the row of the
*   stop was not the last one;
*   the time of a row is a sum of print steps. It differs from the number
*   that names it by the rounding of the additions, at 96 ns on a grid of
*   1 ns by more than the stop allowed: such a stop was never met.
*
* Two circuits, each run with the option and not stopped (tran1), and then
* stopped and resumed (tran2). 'destroy all' behind each part begins the
* numbers of the plots anew.
*
* A stop on a time makes that time a breakpoint of the simulator, with the
* option and without it (src/spicelib/analysis/dctran.c): the run computes
* a timepoint there, and so other timepoints than a run without the stop.
* The run that is not stopped therefore has the same stop with a second
* condition that is never met, "stop when time = 30n when v(out) > 100":
* the breakpoint and no stop. In part 1 the time of the stop is a corner
* of the source, a breakpoint anyway, and the run that is not stopped has
* no stop at all.
*   1  interp-unset.cir, .tran 1n 20n, computed steps shorter than the
*      print step: a stop at 10 ns.
*   2  interp-longstep.cir, .tran 1n 100n 0 5n, computed steps of five
*      print steps: a stop at 30 ns.
*   3  interp-longstep.cir: stops at 32, 33 and 34 ns in one run, each
*      resumed.
*   4  interp-longstep.cir: a stop at 96 ns.
*   5  interp-unset.cir: 10.5 ns is the time of no row. The stop is not
*      met and the run goes to its end.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- seeded, so that a run that leaves no plot fails below instead of
* --- passing: the numbers of rows, the time of the last row at a stop,
* --- and the largest difference from the run that was not stopped, in the
* --- times (d_t) and in the voltages and the current together (d_v)
let n_ref1 = -1
let n_stop1 = -1
let t_stop1 = -1
let n_end1 = -1
let d_t1 = 1
let d_v1 = 1
let n_ref2 = -1
let n_stop2 = -1
let t_stop2 = -1
let n_end2 = -1
let d_t2 = 1
let d_v2 = 1
let n_ref3 = -1
let n_a3 = -1
let n_b3 = -1
let n_c3 = -1
let n_end3 = -1
let d_t3 = 1
let d_v3 = 1
let n_ref4 = -1
let n_stop4 = -1
let t_stop4 = -1
let n_end4 = -1
let d_t4 = 1
let d_v4 = 1
let n_ref5 = -1
let n_end5 = -1

* ======================================================================
* 1. interp-unset.cir, short steps: a stop at 10 ns
* ======================================================================
source interp-unset.cir
* --- the command 'option' needs a circuit; the variable it sets is that
* --- of the session and holds for the circuits that follow
option interp
run
let const.n_ref1 = length(tran1.time)
stop when time = 10n
run
let const.n_stop1 = length(tran2.time)
let const.t_stop1 = tran2.time[const.n_stop1 - 1]
if const.n_ref1 ne 21 or const.n_stop1 ne 11 or abs(const.t_stop1 - 10e-9) > 1e-18
  echo "ERROR: 1: 'stop when time = 10n' stopped the run with $&const.n_stop1 rows, the last at $&const.t_stop1 s, expected 11 rows, the last at 1e-08 s, of the $&const.n_ref1 rows (21) of the run that is not stopped"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end1 = length(tran2.time)
if const.n_end1 ne 21
  echo "ERROR: 1: after 'resume' the plot of the stopped run has $&const.n_end1 rows, expected 21: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t1 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v1 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t1 > 0 or const.d_v1 > 0
    echo "ERROR: 1: the resumed run differs from the run that was not stopped by $&const.d_t1 s in a time and by $&const.d_v1 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 2. interp-longstep.cir, long steps: a stop at 30 ns
* ======================================================================
source interp-longstep.cir
stop when time = 30n when v(out) > 100
run
let const.n_ref2 = length(tran1.time)
delete all
stop when time = 30n
run
let const.n_stop2 = length(tran2.time)
let const.t_stop2 = tran2.time[const.n_stop2 - 1]
if const.n_ref2 ne 101 or const.n_stop2 ne 31 or abs(const.t_stop2 - 30e-9) > 1e-18
  echo "ERROR: 2: 'stop when time = 30n' stopped the run with $&const.n_stop2 rows, the last at $&const.t_stop2 s, expected 31 rows, the last at 3e-08 s, of the $&const.n_ref2 rows (101) of the run that is not stopped"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end2 = length(tran2.time)
if const.n_end2 ne 101
  echo "ERROR: 2: after 'resume' the plot of the stopped run has $&const.n_end2 rows, expected 101: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t2 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v2 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t2 > 0 or const.d_v2 > 0
    echo "ERROR: 2: the resumed run differs from the run that was not stopped by $&const.d_t2 s in a time and by $&const.d_v2 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 3. interp-longstep.cir: stops at 32, 33 and 34 ns in one run
* ======================================================================
source interp-longstep.cir
stop when time = 32n when v(out) > 100
stop when time = 33n when v(out) > 100
stop when time = 34n when v(out) > 100
run
let const.n_ref3 = length(tran1.time)
delete all
stop when time = 32n
stop when time = 33n
stop when time = 34n
run
let const.n_a3 = length(tran2.time)
resume
let const.n_b3 = length(tran2.time)
resume
let const.n_c3 = length(tran2.time)
if const.n_ref3 ne 101 or const.n_a3 ne 33 or const.n_b3 ne 34 or const.n_c3 ne 35
  echo "ERROR: 3: with stops at 32, 33 and 34 ns the run stopped with $&const.n_a3 rows, after 'resume' with $&const.n_b3 and after the next with $&const.n_c3, expected 33, 34 and 35"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end3 = length(tran2.time)
if const.n_end3 ne 101
  echo "ERROR: 3: after the third 'resume' the plot of the stopped run has $&const.n_end3 rows, expected 101: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t3 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v3 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t3 > 0 or const.d_v3 > 0
    echo "ERROR: 3: the run that was resumed three times differs from the run that was not stopped by $&const.d_t3 s in a time and by $&const.d_v3 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 4. interp-longstep.cir: a stop at 96 ns, a time that 96 additions of
*    the print step do not give to the last digit
* ======================================================================
source interp-longstep.cir
stop when time = 96n when v(out) > 100
run
let const.n_ref4 = length(tran1.time)
delete all
stop when time = 96n
run
let const.n_stop4 = length(tran2.time)
let const.t_stop4 = tran2.time[const.n_stop4 - 1]
if const.n_ref4 ne 101 or const.n_stop4 ne 97 or abs(const.t_stop4 - 96e-9) > 1e-18
  echo "ERROR: 4: 'stop when time = 96n' stopped the run with $&const.n_stop4 rows, the last at $&const.t_stop4 s, expected 97 rows, the last at 9.6e-08 s, of the $&const.n_ref4 rows (101) of the run that is not stopped"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end4 = length(tran2.time)
if const.n_end4 ne 101
  echo "ERROR: 4: after 'resume' the plot of the stopped run has $&const.n_end4 rows, expected 101: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t4 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v4 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t4 > 0 or const.d_v4 > 0
    echo "ERROR: 4: the resumed run differs from the run that was not stopped by $&const.d_t4 s in a time and by $&const.d_v4 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 5. interp-unset.cir: 10.5 ns is no point of the grid
* ======================================================================
source interp-unset.cir
run
let const.n_ref5 = length(tran1.time)
stop when time = 10.5n
run
let const.n_end5 = length(tran2.time)
if const.n_ref5 ne 21 or const.n_end5 ne 21
  echo "ERROR: 5: with 'stop when time = 10.5n' the run has $&const.n_end5 rows, expected the 21 of the run that is not stopped: no row has that time"
  let const.fail_count = const.fail_count + 1
end
delete all
destroy all

unset interp

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a transient with the option interp that a stop on a time has stopped failed"
  quit 1
else
  echo "INFO: with the option interp a stop on a time of the grid stops the run with the row of that time, and the resumed run has the rows of the run that was not stopped"
  quit 0
end
