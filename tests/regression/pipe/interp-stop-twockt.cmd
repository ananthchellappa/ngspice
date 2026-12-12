* "option interp": two circuits, each with a transient that is stopped
*
* What the output writer keeps of a run for the interpolation belongs to
* that run (runDesc in src/frontend/outitf.h): the values and the time of
* the computed point before, and the next point of the grid. A run that
* ends frees its own, and a run that goes on finds what it left, whatever
* the runs of other circuits have done since.
*
* The front end keeps one run in progress. The start of a run takes the
* state of the stopped run of every other circuit away ("Warning: losing
* old state for circuit ..."), with the option and without it. Such a
* circuit can be removed, which ends its run, or 'resume' runs it anew,
* in a new plot ("Note: run starting"); the plot of the stopped run stays
* as it was. So two circuits are not resumed in turn, and part 2 holds
* what there is in its place.
*
* 'destroy all' behind part 1 begins the numbers of the plots anew.
*   1  interp-longstep.cir is stopped by 'step 33' (tran1).
*      interp-unset.cir is loaded, run to its end (tran2) and stopped by
*      'step 10' (tran3). The first circuit is removed, which ends its
*      run, and the second is resumed: tran3 ends with the rows of tran2.
*      The rows right behind the stop are interpolated from the computed
*      point before it, which the run has kept.
*   2  both circuits again, each run to its end (tran1, tran2). The first
*      is stopped by 'step 33' (tran3), the second by 'step 10' (tran4).
*      Back to the first and 'resume': it is run anew (tran5), with the
*      rows of tran1. Back to the second and 'resume': it is run anew
*      (tran6), with the rows of tran2. tran3 and tran4 keep the rows they
*      were stopped with.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- seeded, so that a run that leaves no plot fails below instead of
* --- passing: the numbers of rows and the largest difference from the run
* --- that was not stopped, in the times (d_t) and in the voltages and the
* --- current together (d_v)
let n_a1 = -1
let n_ref1 = -1
let n_b1 = -1
let n_end1 = -1
let d_t1 = 1
let d_v1 = 1
let n_refa2 = -1
let n_refb2 = -1
let n_a2 = -1
let n_b2 = -1
let n_newa2 = -1
let n_newb2 = -1
let n_keepa2 = -1
let n_keepb2 = -1
let d_ta2 = 1
let d_va2 = 1
let d_tb2 = 1
let d_vb2 = 1

* ======================================================================
* 1. two circuits stopped, the older one removed, the newer one resumed.
*    The newer circuit is number 1 for 'setcirc', the older number 2.
* ======================================================================
source interp-longstep.cir
* --- the command 'option' needs a circuit; the variable it sets is that
* --- of the session and holds for the circuits that follow
option interp
step 33
let const.n_a1 = length(tran1.time)
source interp-unset.cir
run
let const.n_ref1 = length(tran2.time)
step 10
let const.n_b1 = length(tran3.time)
setcirc 2
remcirc
setcirc 1
resume
let const.n_end1 = length(tran3.time)
if const.n_a1 ne 33 or const.n_ref1 ne 21 or const.n_b1 ne 10 or const.n_end1 ne 21
  echo "ERROR: 1: 'step 33' stopped the first circuit with $&const.n_a1 rows and 'step 10' the second with $&const.n_b1; with the first circuit removed, the resumed run of the second has $&const.n_end1 rows, expected 33, 10 and the 21 rows of its run that is not stopped ($&const.n_ref1)"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t1 = vecmax(abs(tran3.time - tran2.time))
  let const.d_v1 = vecmax(abs(tran3.v(in) - tran2.v(in))) + vecmax(abs(tran3.v(out) - tran2.v(out))) + vecmax(abs(tran3.v1#branch - tran2.v1#branch))
  if const.d_t1 > 0 or const.d_v1 > 0
    echo "ERROR: 1: the run that was resumed behind the end of the other circuit's run differs from its run that was not stopped by $&const.d_t1 s in a time and by $&const.d_v1 in v(in), v(out) and the current of v1 together, expected no difference: the rows behind the stop are not interpolated from the computed timepoint that this run has kept"
    let const.fail_count = const.fail_count + 1
  end
end
remcirc
destroy all

* ======================================================================
* 2. two circuits stopped, and 'resume' for each in turn: each is run
*    anew
* ======================================================================
source interp-longstep.cir
run
let const.n_refa2 = length(tran1.time)
source interp-unset.cir
run
let const.n_refb2 = length(tran2.time)
setcirc 2
step 33
let const.n_a2 = length(tran3.time)
setcirc 1
step 10
let const.n_b2 = length(tran4.time)
setcirc 2
resume
let const.n_newa2 = length(tran5.time)
setcirc 1
resume
let const.n_newb2 = length(tran6.time)
let const.n_keepa2 = length(tran3.time)
let const.n_keepb2 = length(tran4.time)
if const.n_a2 ne 33 or const.n_b2 ne 10 or const.n_keepa2 ne 33 or const.n_keepb2 ne 10
  echo "ERROR: 2: 'step 33' stopped the first circuit with $&const.n_a2 rows and 'step 10' the second with $&const.n_b2, and behind a 'resume' for each the two plots have $&const.n_keepa2 and $&const.n_keepb2, expected 33 and 10 both times: 'resume' for a circuit whose stopped run another circuit's run has taken out of progress runs it anew and leaves the plot of the stopped run as it was"
  let const.fail_count = const.fail_count + 1
end
if const.n_refa2 ne 101 or const.n_newa2 ne 101
  echo "ERROR: 2: the first circuit, run anew by 'resume', has $&const.n_newa2 rows, expected the 101 of its run that is not stopped ($&const.n_refa2)"
  let const.fail_count = const.fail_count + 1
else
  let const.d_ta2 = vecmax(abs(tran5.time - tran1.time))
  let const.d_va2 = vecmax(abs(tran5.v(in) - tran1.v(in))) + vecmax(abs(tran5.v(out) - tran1.v(out))) + vecmax(abs(tran5.v1#branch - tran1.v1#branch))
  if const.d_ta2 > 0 or const.d_va2 > 0
    echo "ERROR: 2: the first circuit, run anew by 'resume', differs from its run that was not stopped by $&const.d_ta2 s in a time and by $&const.d_va2 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
if const.n_refb2 ne 21 or const.n_newb2 ne 21
  echo "ERROR: 2: the second circuit, run anew by 'resume', has $&const.n_newb2 rows, expected the 21 of its run that is not stopped ($&const.n_refb2)"
  let const.fail_count = const.fail_count + 1
else
  let const.d_tb2 = vecmax(abs(tran6.time - tran2.time))
  let const.d_vb2 = vecmax(abs(tran6.v(in) - tran2.v(in))) + vecmax(abs(tran6.v(out) - tran2.v(out))) + vecmax(abs(tran6.v1#branch - tran2.v1#branch))
  if const.d_tb2 > 0 or const.d_vb2 > 0
    echo "ERROR: 2: the second circuit, run anew by 'resume', differs from its run that was not stopped by $&const.d_tb2 s in a time and by $&const.d_vb2 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end

unset interp

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of two circuits with a stopped transient and the option interp failed"
  quit 1
else
  echo "INFO: with the option interp a stopped run keeps what it needs for the interpolation when the stopped run of another circuit is ended, and a circuit whose run is out of progress is run anew by 'resume'"
  quit 0
end
