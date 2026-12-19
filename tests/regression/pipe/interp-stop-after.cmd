* "option interp": a transient that 'stop after N' has stopped is resumed
*
* With "option interp" a transient is written on the grid of its print
* step, and "stop after N" counts the rows of that grid. The run has to
* stop with N rows, and 'resume' has to take it to its next stop and to
* its end. A stop does not change what the simulator computes, so the rows
* of the resumed run are those of a run that was not stopped, to the last
* digit.
*
* What went wrong (src/frontend/outitf.c):
*   a computed timepoint between two points of the grid has no row, and
*   the stop was asked for it all the same, with the number of rows that
*   had met it: the first timepoint of the resumed run stopped it again,
*   with the same rows, at every 'resume';
*   a computed step that is longer than the print step has several rows,
*   and all of them were written before the run stopped, 31 or 32 rows
*   for N = 30;
*   where a resumed run did go on, its first rows were interpolated from
*   zeros and not from the computed timepoint before the stop: the values
*   that the writer keeps of that timepoint were made anew at 'resume'.
*
* Three circuits, each run with the option and not stopped (tran1), and
* then stopped once, twice or three times and resumed each time (tran2).
* 'destroy all' behind each part begins the numbers of the plots anew.
*   1  interp-unset.cir, .tran 1n 20n, computed steps shorter than the
*      print step: stops after 10 and after 15 rows. The first timepoint
*      behind each stop has no row.
*   2  interp-longstep.cir, .tran 1n 100n 0 5n, computed steps of five
*      print steps: stops after 30 and after 64 rows, each in the middle
*      of the rows of a computed step.
*   3  interp-longstep.cir with the currents of the resistor and of the
*      capacitor saved (save @r1[i] @c1[i]), which the writer asks the
*      devices for: stops after 33, 34 and 36 rows, all of them rows of
*      one computed step. A saved value of a device that the circuit does
*      not have (@r9[resistance]) is a vector without values, and stays
*      one when rows are kept back behind a stop.
*   4  interp-stop-op.cir, the circuit of part 1 with an operating point
*      in front of the transient: a stop after 10 rows. When this part
*      was written, 'resume' went through the analyses of the deck again,
*      so the operating point was computed anew and its plot ended while
*      the transient was stopped. That end freed the values the writer
*      keeps of the transient. Since issue 0135 a 'resume' leaves the
*      operating point alone; the part holds that the resumed transient
*      has the rows of the one that is not stopped.
*   5  interp-unset.cir into a rawfile ('run <file>'): a stop after 10
*      rows. A resumed run appends its rows to the file, with the option
*      and without it, and does not bring the header up to date, so the
*      file is not loaded here: its rows are compared as text with those
*      of the file of the run that is not stopped, four lines for each
*      row.
*   6  interp-longstep.cir: a stop after 99 rows, in the rows of the last
*      computed step. The simulator has reached the stop time and ends
*      the run: it has all its 101 rows. The request to stop that the
*      stop has made is not taken by another analysis, with the option
*      as without it (doc/codex/issues/0130): the operating point behind
*      the run is solved. The next analysis to ask used to take the
*      request, and was given up.
* In parts 1 to 4 the rows right behind a stop are compared on their own:
* they are the ones that are interpolated from the timepoint before it.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- seeded, so that a run that leaves no plot fails below instead of
* --- passing: the numbers of rows, the time of the last row at a stop,
* --- the largest difference from the run that was not stopped, in the
* --- times (d_t) and in the other vectors together (d_v), and that of
* --- v(out) in the rows right behind the stops (b_v)
let n_ref1 = -1
let n_a1 = -1
let t_a1 = -1
let n_b1 = -1
let t_b1 = -1
let n_end1 = -1
let d_t1 = 1
let d_v1 = 1
let b_v1 = 1
let n_ref2 = -1
let n_a2 = -1
let t_a2 = -1
let n_b2 = -1
let t_b2 = -1
let n_end2 = -1
let d_t2 = 1
let d_v2 = 1
let b_v2 = 1
let n_ref3 = -1
let n_a3 = -1
let n_b3 = -1
let n_c3 = -1
let n_end3 = -1
let d_t3 = 1
let d_v3 = 1
let b_v3 = 1
let n_ref4 = -1
let n_a4 = -1
let n_end4 = -1
let d_t4 = 1
let d_v4 = 1
let b_v4 = 1
let n_u3 = 0
let l_ref5 = -1
let l_stop5 = -1
let n_ref6 = -1
let n_end6 = -1
let d_t6 = 1
let d_v6 = 1
let s_op6 = 1

* ======================================================================
* 1. interp-unset.cir, short steps: stops after 10 and after 15 rows
* ======================================================================
source interp-unset.cir
* --- the command 'option' needs a circuit; the variable it sets is that
* --- of the session and holds for the circuits that follow
option interp
run
let const.n_ref1 = length(tran1.time)
stop after 10
stop after 15
run
let const.n_a1 = length(tran2.time)
let const.t_a1 = tran2.time[const.n_a1 - 1]
if const.n_ref1 ne 21 or const.n_a1 ne 10 or abs(const.t_a1 - 9e-9) > 1e-18
  echo "ERROR: 1: 'stop after 10' stopped the run with $&const.n_a1 rows, the last at $&const.t_a1 s, expected 10 rows, the last at 9e-09 s, of the $&const.n_ref1 rows (21) of the run that is not stopped"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_b1 = length(tran2.time)
let const.t_b1 = tran2.time[const.n_b1 - 1]
if const.n_b1 ne 15 or abs(const.t_b1 - 14e-9) > 1e-18
  echo "ERROR: 1: after 'resume' the run has $&const.n_b1 rows, the last at $&const.t_b1 s, expected the 15 rows of 'stop after 15', the last at 1.4e-08 s: with 10 rows the stop after 10 was met again"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end1 = length(tran2.time)
if const.n_end1 ne 21
  echo "ERROR: 1: after the second 'resume' the plot of the stopped run has $&const.n_end1 rows, expected 21: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t1 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v1 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t1 > 0 or const.d_v1 > 0
    echo "ERROR: 1: the run that was resumed twice differs from the run that was not stopped by $&const.d_t1 s in a time and by $&const.d_v1 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
if const.n_end1 > 16
  let const.b_v1 = vecmax(abs(tran2.v(out)[10, 11] - tran1.v(out)[10, 11])) + vecmax(abs(tran2.v(out)[15, 16] - tran1.v(out)[15, 16]))
  if const.b_v1 > 0
    echo "ERROR: 1: the two rows behind each stop differ from those of the run that was not stopped by $&const.b_v1 V in v(out), expected no difference: they are not interpolated from the computed timepoint before the stop"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 2. interp-longstep.cir, long steps: stops after 30 and after 64 rows
* ======================================================================
source interp-longstep.cir
run
let const.n_ref2 = length(tran1.time)
stop after 30
stop after 64
run
let const.n_a2 = length(tran2.time)
let const.t_a2 = tran2.time[const.n_a2 - 1]
if const.n_ref2 ne 101 or const.n_a2 ne 30 or abs(const.t_a2 - 29e-9) > 1e-18
  echo "ERROR: 2: 'stop after 30' stopped the run with $&const.n_a2 rows, the last at $&const.t_a2 s, expected 30 rows, the last at 2.9e-08 s, of the $&const.n_ref2 rows (101) of the run that is not stopped"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_b2 = length(tran2.time)
let const.t_b2 = tran2.time[const.n_b2 - 1]
if const.n_b2 ne 64 or abs(const.t_b2 - 63e-9) > 1e-18
  echo "ERROR: 2: after 'resume' the run has $&const.n_b2 rows, the last at $&const.t_b2 s, expected the 64 rows of 'stop after 64', the last at 6.3e-08 s"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end2 = length(tran2.time)
if const.n_end2 ne 101
  echo "ERROR: 2: after the second 'resume' the plot of the stopped run has $&const.n_end2 rows, expected 101: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t2 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v2 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t2 > 0 or const.d_v2 > 0
    echo "ERROR: 2: the run that was resumed twice differs from the run that was not stopped by $&const.d_t2 s in a time and by $&const.d_v2 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
if const.n_end2 > 69
  let const.b_v2 = vecmax(abs(tran2.v(out)[30, 35] - tran1.v(out)[30, 35])) + vecmax(abs(tran2.v(out)[64, 69] - tran1.v(out)[64, 69]))
  if const.b_v2 > 0
    echo "ERROR: 2: the six rows behind each stop differ from those of the run that was not stopped by $&const.b_v2 V in v(out), expected no difference: they are not interpolated from the computed timepoint before the stop"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 3. interp-longstep.cir with saved values of devices: stops after 33, 34
*    and 36 rows, rows of one computed step
* ======================================================================
source interp-longstep.cir
save v(in) v(out) @r1[i] @c1[i] @r9[resistance]
run
let const.n_ref3 = length(tran1.time)
stop after 33
stop after 34
stop after 36
run
let const.n_a3 = length(tran2.time)
resume
let const.n_b3 = length(tran2.time)
resume
let const.n_c3 = length(tran2.time)
if const.n_ref3 ne 101 or const.n_a3 ne 33 or const.n_b3 ne 34 or const.n_c3 ne 36
  echo "ERROR: 3: with stops after 33, 34 and 36 rows the run stopped with $&const.n_a3 rows, after 'resume' with $&const.n_b3 and after the next with $&const.n_c3, expected 33, 34 and 36"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end3 = length(tran2.time)
if const.n_end3 ne 101 or length(tran2.@r1[i]) ne 101 or length(tran2.@c1[i]) ne 101
  echo "ERROR: 3: after the third 'resume' the plot of the stopped run has $&const.n_end3 rows, expected 101 for the time and for each current: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t3 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v3 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.@r1[i] - tran1.@r1[i])) + vecmax(abs(tran2.@c1[i] - tran1.@c1[i]))
  if const.d_t3 > 0 or const.d_v3 > 0
    echo "ERROR: 3: the run that was resumed three times differs from the run that was not stopped by $&const.d_t3 s in a time and by $&const.d_v3 in v(in), v(out) and the currents of r1 and c1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
if const.n_end3 > 41
  let const.b_v3 = vecmax(abs(tran2.@c1[i][33, 41] - tran1.@c1[i][33, 41]))
  if const.b_v3 > 0
    echo "ERROR: 3: the rows behind the stops, 33 to 41 ns, differ from those of the run that was not stopped by $&const.b_v3 A in the current of c1, expected no difference: they are not interpolated from the computed timepoint before the stop"
    let const.fail_count = const.fail_count + 1
  end
end
* --- the name that the circuit does not have: 'length' of a vector without
* --- values fails, with a message, and leaves the 0 that n_u3 is seeded with
let const.n_u3 = length(tran2.@r9[resistance])
if const.n_u3 ne 0
  echo "ERROR: 3: the saved value of a device that the circuit does not have has $&const.n_u3 values in the plot of the resumed run, expected none"
  let const.fail_count = const.fail_count + 1
end
delete all
destroy all

* ======================================================================
* 4. interp-stop-op.cir, an operating point in front of the transient: a
*    stop after 10 rows. The plots of the first run are op1 and tran1,
*    that of the stopped transient is tran2.
* ======================================================================
source interp-stop-op.cir
run
let const.n_ref4 = length(tran1.time)
stop after 10
run
let const.n_a4 = length(tran2.time)
if const.n_ref4 ne 21 or const.n_a4 ne 10
  echo "ERROR: 4: 'stop after 10' stopped the run with $&const.n_a4 rows, expected 10 of the $&const.n_ref4 rows (21) of the run that is not stopped"
  let const.fail_count = const.fail_count + 1
end
resume
let const.n_end4 = length(tran2.time)
if const.n_end4 ne 21
  echo "ERROR: 4: after 'resume' the plot of the stopped run has $&const.n_end4 rows, expected 21: the run did not go on to its end"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t4 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v4 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t4 > 0 or const.d_v4 > 0
    echo "ERROR: 4: the resumed run differs from the run that was not stopped by $&const.d_t4 s in a time and by $&const.d_v4 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
if const.n_end4 > 11
  let const.b_v4 = vecmax(abs(tran2.v(out)[10, 11] - tran1.v(out)[10, 11]))
  if const.b_v4 > 0
    echo "ERROR: 4: the two rows behind the stop differ from those of the run that was not stopped by $&const.b_v4 V in v(out), expected no difference: they are not interpolated from the computed timepoint before the stop"
    let const.fail_count = const.fail_count + 1
  end
end
delete all
destroy all

* ======================================================================
* 5. interp-unset.cir into a rawfile: a stop after 10 rows. Behind the
*    line "Values:" a row has four lines, 40 for 10 rows and 84 for 21.
* ======================================================================
set filetype = ascii
shell rm -f isa_ref.raw isa_stop.raw
source interp-unset.cir
run isa_ref.raw
set lref = "`awk 'f{n++} /^Values:/{f=1} END{print n+0}' isa_ref.raw`"
let const.l_ref5 = $lref
stop after 10
run isa_stop.raw
set lstop = "`awk 'f{n++} /^Values:/{f=1} END{print n+0}' isa_stop.raw`"
let const.l_stop5 = $lstop
if const.l_ref5 ne 84 or const.l_stop5 ne 40
  echo "ERROR: 5: 'stop after 10' stopped the run into a rawfile with $&const.l_stop5 lines behind 'Values:', expected the 40 of 10 rows, of the $&const.l_ref5 lines (84) of the run that is not stopped"
  let const.fail_count = const.fail_count + 1
end
resume
set rowsref = "`awk 'f{print} /^Values:/{f=1}' isa_ref.raw | head -n 84 | cksum | tr ' ' '_'`"
set rowsend = "`awk 'f{print} /^Values:/{f=1}' isa_stop.raw | head -n 84 | cksum | tr ' ' '_'`"
set same = 1
strcmp same $rowsref $rowsend
if $same ne 0
  echo "ERROR: 5: after 'resume' the first 84 lines behind 'Values:' of the rawfile of the stopped run are not those of the rawfile of the run that was not stopped (checksum and bytes $rowsend and $rowsref): the run did not go on to its end, or its rows differ"
  let const.fail_count = const.fail_count + 1
end
shell rm -f isa_ref.raw isa_stop.raw
delete all
destroy all

* ======================================================================
* 6. interp-longstep.cir: a stop after 99 rows, in the rows of the last
*    computed step, and an operating point behind the run
* ======================================================================
source interp-longstep.cir
run
let const.n_ref6 = length(tran1.time)
stop after 99
run
let const.n_end6 = length(tran2.time)
if const.n_ref6 ne 101 or const.n_end6 ne 101
  echo "ERROR: 6: with 'stop after 99' the run that the simulator ends has $&const.n_end6 rows, expected the 101 of the run that is not stopped: the rows behind the stop are lost"
  let const.fail_count = const.fail_count + 1
else
  let const.d_t6 = vecmax(abs(tran2.time - tran1.time))
  let const.d_v6 = vecmax(abs(tran2.v(in) - tran1.v(in))) + vecmax(abs(tran2.v(out) - tran1.v(out))) + vecmax(abs(tran2.v1#branch - tran1.v1#branch))
  if const.d_t6 > 0 or const.d_v6 > 0
    echo "ERROR: 6: the run with a stop in its last rows differs from the run that was not stopped by $&const.d_t6 s in a time and by $&const.d_v6 in v(in), v(out) and the current of v1 together, expected no difference"
    let const.fail_count = const.fail_count + 1
  end
end
op
let const.s_op6 = $sim_status
if not (const.s_op6 < 1)
  echo "ERROR: 6: the operating point behind the run that the simulator ended with a stop met in its last rows left sim_status $&const.s_op6, expected 0: the request to stop has outlived the run and the analysis was given up"
  let const.fail_count = const.fail_count + 1
end
delete all
destroy all

unset interp

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a transient with the option interp that a stop on a number of rows has stopped failed"
  quit 1
else
  echo "INFO: with the option interp 'stop after N' stops the run with N rows, and the resumed run has the rows of the run that was not stopped"
  quit 0
end
