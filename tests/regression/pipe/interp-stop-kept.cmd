* "option interp": the rows that a stop keeps back, in a run that does not
* go on the way it was stopped
*
* With "option interp" a computed step that is longer than the print step
* has several rows. A stop is met at one of them and the run stops with
* that row as its last one. The other rows of the computed step are kept
* back, and they are added when the run goes on or when the simulator ends
* it (interp-stop-after.cmd). Two things can come between
* (src/frontend/outitf.c):
*   the run is ended from outside while it is stopped, which 'remcirc',
*   'reset' and 'quit' do behind a 'step'. Its plot may have been
*   destroyed by then, so nothing is added to it: the rows that wait are
*   given up, and a plot that is still there keeps the rows it was stopped
*   with;
*   the variable interp is unset while the run is stopped, and another
*   analysis begins before the transient goes on, which reads the
*   variable. When this file was written that was the operating point
*   that a deck has in front of its transient, computed anew at each
*   'resume': the transient then went on with one row for each computed
*   timepoint, and the rows that waited came first, right behind the row
*   of the stop. Since issue 0135 a 'resume' leaves the operating point
*   alone, so the variable is not read again and the transient goes on
*   with the rows it began with (part 2: the 101 rows of the run that is
*   not stopped).
*
* 'destroy all' behind each part begins the numbers of the plots anew.
*   1  interp-longstep.cir, .tran 1n 100n 0 5n, computed steps of five
*      print steps: the run with the option that is not stopped (tran1),
*      then 'step 33' (tran2), which stops with 33 rows and four more kept
*      back, and 'remcirc'. The plot has its 33 rows, those of tran1.
*   2  interp-stop-op-longstep.cir, the same circuit with an operating
*      point in front of the transient: the run that is not stopped
*      (tran1), then a stop after 33 rows (tran2), 'unset interp' and
*      'resume'. The four rows that waited, 33 to 36 ns, are rows 34 to 37
*      of the plot as they are in tran1, the times rise from row to row,
*      and the last row is that of the stop time.
*   3  interp-longstep.cir: 'step 33', and 'destroy all' while four rows
*      wait. The run stays stopped to the end of this file, and the 'quit'
*      of the verdict ends it, with its plot gone. A write into the
*      vectors of a plot that is gone shows under a memory checker; here
*      the part can fail by the exit status of a crash only.
*   4  interp-longstep.cir: stops after 30 and after 99 rows. 'resume'
*      takes the run from the first stop to its last computed timepoint,
*      and the second stop is met in the rows of that one. The simulator
*      ends the run there, so the rows behind the stop are added: the plot
*      has the 101 rows of tran1. The request to stop of a run that has
*      ended that way reaches no other analysis (interp-stop-after.cmd,
*      part 6, has one behind such a run; doc/codex/issues/0130).
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- seeded, so that a run that leaves no plot fails below instead of
* --- passing: the numbers of rows, the largest difference from the run
* --- that was not stopped, in the times (d_t) and in the voltages and the
* --- current together (d_v), the smallest step from row to row (s_min)
* --- and the time of the last row (t_end)
let n_ref1 = -1
let n_a1 = -1
let n_b1 = -1
let d_t1 = 1
let d_v1 = 1
let n_ref2 = -1
let n_a2 = -1
let n_end2 = -1
let d_t2 = 1
let d_v2 = 1
let s_min2 = -1
let t_end2 = -1
let n_a3 = -1
let n_ref4 = -1
let n_a4 = -1
let n_end4 = -1
let d_t4 = 1
let d_v4 = 1

* ======================================================================
* 1. interp-longstep.cir: 'step 33', then 'remcirc'
* ======================================================================
source interp-longstep.cir
* --- the command 'option' needs a circuit; the variable it sets is that
* --- of the session and holds for the circuits that follow
option interp
run
let const.n_ref1 = length(tran1.time)
step 33
let const.n_a1 = length(tran2.time)
remcirc
let const.n_b1 = length(tran2.time)
if const.n_ref1 ne 101 or const.n_a1 ne 33 or const.n_b1 ne 33
  echo "ERROR: 1: 'step 33' stopped the run with $&const.n_a1 rows, and behind 'remcirc' its plot has $&const.n_b1, expected 33 and 33 of the $&const.n_ref1 rows (101) of the run that is not stopped: the end of a stopped run from outside adds nothing to its plot"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t1 = vecmax(abs(tran2.time - tran1.time[0, 32]))
  let const.d_v1 = vecmax(abs(tran2.v(in) - tran1.v(in)[0, 32])) + vecmax(abs(tran2.v(out) - tran1.v(out)[0, 32])) + vecmax(abs(tran2.v1#branch - tran1.v1#branch[0, 32]))
  if const.d_t1 > 0 or const.d_v1 > 0
    echo "ERROR: 1: the 33 rows of the stopped run differ from the first 33 of the run that was not stopped by $&const.d_t1 s in a time and by $&const.d_v1 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
destroy all

* ======================================================================
* 2. interp-stop-op-longstep.cir, an operating point in front of the
*    transient: a stop after 33 rows, 'unset interp', 'resume'. The plots
*    of the first run are op1 and tran1, that of the stopped transient is
*    tran2.
* ======================================================================
source interp-stop-op-longstep.cir
run
let const.n_ref2 = length(tran1.time)
stop after 33
run
let const.n_a2 = length(tran2.time)
unset interp
resume
let const.n_end2 = length(tran2.time)
if const.n_ref2 ne 101 or const.n_a2 ne 33 or const.n_end2 < 38
  echo "ERROR: 2: 'stop after 33' stopped the run with $&const.n_a2 rows, and behind 'unset interp' and 'resume' its plot has $&const.n_end2, expected 33 of the $&const.n_ref2 rows (101) of the run that is not stopped, and then the four rows that waited and the timepoints that were computed since, 38 rows or more"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t2 = vecmax(abs(tran2.time[0, 36] - tran1.time[0, 36]))
  let const.d_v2 = vecmax(abs(tran2.v(in)[0, 36] - tran1.v(in)[0, 36])) + vecmax(abs(tran2.v(out)[0, 36] - tran1.v(out)[0, 36])) + vecmax(abs(tran2.v1#branch[0, 36] - tran1.v1#branch[0, 36]))
  if const.d_t2 > 0 or const.d_v2 > 0
    echo "ERROR: 2: the first 37 rows, with the four that waited behind the stop, differ from those of the run that was not stopped by $&const.d_t2 s in a time and by $&const.d_v2 in v(in), v(out) and the current of v1 together, expected no difference: the rows that waited do not come right behind the row of the stop"
    let const.fail_count = const.fail_count + 1
  end
  let const.s_min2 = vecmin(tran2.time[1, const.n_end2 - 1] - tran2.time[0, const.n_end2 - 2])
  let const.t_end2 = tran2.time[const.n_end2 - 1]
  if const.s_min2 <= 0 or abs(const.t_end2 - 100e-9) > 1e-18
    echo "ERROR: 2: the smallest step from row to row of the time is $&const.s_min2 s and the last row is at $&const.t_end2 s, expected a step above 0 and the last row at 1e-07 s: the rows are not in the order of their times"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 3. interp-longstep.cir: 'step 33' and 'destroy all'. The run is ended
*    by the 'quit' at the end of this file.
* ======================================================================
source interp-longstep.cir
option interp
step 33
let const.n_a3 = length(tran1.time)
if const.n_a3 ne 33
  echo "ERROR: 3: 'step 33' stopped the run with $&const.n_a3 rows, expected 33, with four more kept back"
  let const.fail_count = const.fail_count + 1
end
destroy all

* ======================================================================
* 4. interp-longstep.cir: stops after 30 and after 99 rows, the second in
*    the rows of the last computed step of the resumed run
* ======================================================================
source interp-longstep.cir
run
let const.n_ref4 = length(tran1.time)
stop after 30
stop after 99
run
let const.n_a4 = length(tran2.time)
resume
let const.n_end4 = length(tran2.time)
if const.n_ref4 ne 101 or const.n_a4 ne 30 or const.n_end4 ne 101
  echo "ERROR: 4: with stops after 30 and 99 rows the run stopped with $&const.n_a4 rows, and the resumed run that the simulator ends has $&const.n_end4, expected 30 and the 101 of the run that is not stopped ($&const.n_ref4): the rows behind the second stop are lost"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t4 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v4 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t4 > 0 or const.d_v4 > 0
    echo "ERROR: 4: the resumed run with a stop in its last rows differs from the run that was not stopped by $&const.d_t4 s in a time and by $&const.d_v4 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

unset interp

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the rows that a stop keeps back with the option interp failed"
  quit 1
else
  echo "INFO: with the option interp the rows that a stop keeps back are given up when the stopped run is ended from outside, and come first when it goes on without the option"
  quit 0
end
