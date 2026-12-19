* A card that a resume begins behind a stopped analysis is begun as a card of a run
*
* A stop holds the run at the analysis that is stopped, and the 'resume'
* goes on with that one and then begins the cards behind it
* (doc/codex/issues/0135). A card that is begun so is not set up anew
* with the circuit, but it gets every call that a card of a run gets
* where it begins (CKTdoJob()). Three of them are for Verilog-A modules,
* and each part below is a deck whose card behind the stop has the
* values of a run only with its call:
*
* S. The variables of a module (OSDIanalysisStart()). cross_hs.osdi,
*    module crossor of cross.va, with the sources of cross-or.cir: cnt
*    counts the first point and the rising crossings of a, cntb the
*    falling crossings of b, and nothing in the module puts either back.
*    An analysis starts with the values of the setup, not with what the
*    analysis before it left. Two .tran cards, of 0.5 us and of 1 us;
*    the cards of one kind are done from the last to the first, so the
*    card of 1 us is done first, in 190 rows, and 'stop after 100' stops
*    it. The card of 0.5 us, which has 87 rows and so does not meet the
*    stop, is begun by the 'resume': it ends with 3 in cnt and 1 in cntb,
*    as in a run. Without the call it ends with 9 and 3, the 6 and 2 of
*    the card of 1 us and its own.
* W. A sweep of the temperature that switches a tie (sweep_setup()).
*    tieres_cur.osdi, module tie_hot, as in sweep-switch.cmd, part A: a
*    wire from a to b up to 350 K, 3 V at b, and 9 kOhm above, 1.2 V. An
*    .ac card of 300 rows that 'stop after 250' stops, and '.dc temp 27
*    127 100' behind it. The sweep asks the modules ahead what they join
*    at its temperatures and the circuit is set up once more, with a
*    branch for the wire: 3 V and 1.2 V at b, -2 mA and -2.4 mA in vc.
* T. A schedule of the temperature that switches a tie (sched_setup()).
*    The same module and .ac card, and '.tran 10u 2m param=temp
*    param_vec=[1m 127]' behind it, as in sched-switch-step.cmd, part A:
*    the transient reaches 2 ms, with 3 V at b at its start and 1.2 V
*    and -2.4 mA at its end. It has 211 rows and does not meet the stop.
*
* With KLU and with Sparse. In each part: 'stop after', 'run'; the run
* is stopped and has left the one plot of the stopped analysis, with the
* rows of the stop. 'resume': $sim_status is 0, the run has left one
* more plot, the stopped analysis has all its rows, and the card behind
* it has the values above.
*
* The test fails on a ngspice that does the card behind in the stopped
* part (two plots behind the stop), and on one that begins a card behind
* the stop without the call of its part.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi cross_hs.osdi
osdi tieres_cur.osdi
let c = 1
let seen = 0
let before = 1e9
let rows = -1
let last = -1
let rounds = 0

foreach solver klu sparse

* --- S. two .tran cards of a module that keeps its counts
  circbyline * tests/osdi: two transients of a module that keeps its counts, the one that is done first stopped
  circbyline va a 0 pulse(0 1 100n 10n 10n 40n 200n)
  circbyline vb b 0 pulse(1 0 300n 10n 10n 40n 400n)
  circbyline .model or1 crossor
  circbyline n1 a b cnt cntb or1
  circbyline .tran 5n 0.5u 0 20n
  circbyline .tran 5n 1u 0 20n
  circbyline .end
  option $solver

  stop after 100
  let const.before = 1e9
  let const.before = $#plots
  run
  if $sim_status ne 0
    echo "ERROR: S, $solver: sim_status is $sim_status behind a run that was stopped, expected 0"
    quit 1
  end
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 1
    echo "ERROR: S, $solver: the stopped run left $#new plots ( $new ), expected 1, that of the card of 1 us"
    quit 1
  end
  set stopped = $new[1]
  let const.rows = -1
  let const.rows = length({$stopped}.time)
  if not (abs(const.rows - 100) < 0.5)
    echo "ERROR: S, $solver, $stopped: the stopped transient has $&const.rows rows, expected the 100 of 'stop after 100'"
    quit 1
  end

  resume
  if $sim_status ne 0
    echo "ERROR: S, $solver: sim_status is $sim_status behind resume, expected 0"
    quit 1
  end
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 2
    echo "ERROR: S, $solver: behind resume the run has left $#new plots ( $new ), expected 2: the card of 1 us and the card of 0.5 us that the resume began"
    quit 1
  end
  set first = $new[1]
  set same = 1
  strcmp same "$first" "$stopped"
  if $same ne 0
    echo "ERROR: S, $solver: behind resume the first plot of the run is $first, expected $stopped, that of the stopped card"
    quit 1
  end
  set behind = $new[2]
  let const.rows = -1
  let const.rows = length({$stopped}.time)
  let const.last = -1
  let const.last = {$stopped}.time[const.rows - 1]
  let const.c = 1
  let const.c = abs({$stopped}.v(cnt)[const.rows - 1] - 6) + abs({$stopped}.v(cntb)[const.rows - 1] - 2)
  if not (abs(const.last - 1u) < 1e-15 and const.c < 1e-9)
    print {$stopped}.v(cnt)[const.rows - 1] {$stopped}.v(cntb)[const.rows - 1]
    echo "ERROR: S, $solver, $stopped: the card of 1 us that was stopped and resumed ends at $&const.last s, expected 1 us with 6 in cnt and 2 in cntb (off by $&const.c together)"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$behind}.time)
  let const.last = -1
  let const.last = {$behind}.time[const.rows - 1]
  let const.c = 1
  let const.c = abs({$behind}.v(cnt)[const.rows - 1] - 3) + abs({$behind}.v(cntb)[const.rows - 1] - 1)
  if not (abs(const.last - 0.5u) < 1e-15 and const.c < 1e-9)
    print {$behind}.v(cnt)[const.rows - 1] {$behind}.v(cntb)[const.rows - 1]
    echo "ERROR: S, $solver, $behind: the card of 0.5 us that the resume began ends at $&const.last s, expected 0.5 us with 3 in cnt and 1 in cntb (off by $&const.c together): it has not begun with the variables of the setup"
    quit 1
  end
  delete all
  destroy all
  remcirc

* --- W. an .ac card that is stopped, a sweep of the temperature behind it
  circbyline * tests/osdi: an ac card that is stopped, a sweep of the temperature behind it that switches a tie
  circbyline va a 0 dc 3
  circbyline rb b 0 1k
  circbyline vc c 0 dc 0
  circbyline .model mh tie_hot
  circbyline nh a b c mh
  circbyline .ac lin 300 1k 5k
  circbyline .dc temp 27 127 100
  circbyline .end
  option $solver

  stop after 250
  let const.before = 1e9
  let const.before = $#plots
  run
  if $sim_status ne 0
    echo "ERROR: W, $solver: sim_status is $sim_status behind a run that was stopped, expected 0"
    quit 1
  end
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 1
    echo "ERROR: W, $solver: the stopped run left $#new plots ( $new ), expected 1, that of the ac analysis"
    quit 1
  end
  set stopped = $new[1]
  let const.rows = -1
  let const.rows = length({$stopped}.frequency)
  if not (abs(const.rows - 250) < 0.5)
    echo "ERROR: W, $solver, $stopped: the stopped ac analysis has $&const.rows rows, expected the 250 of 'stop after 250'"
    quit 1
  end

  resume
  if $sim_status ne 0
    echo "ERROR: W, $solver: sim_status is $sim_status behind resume, expected 0"
    quit 1
  end
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 2
    echo "ERROR: W, $solver: behind resume the run has left $#new plots ( $new ), expected 2: the ac analysis and the sweep that the resume began"
    quit 1
  end
  set first = $new[1]
  set same = 1
  strcmp same "$first" "$stopped"
  if $same ne 0
    echo "ERROR: W, $solver: behind resume the first plot of the run is $first, expected $stopped, that of the stopped ac analysis"
    quit 1
  end
  set behind = $new[2]
  let const.rows = -1
  let const.rows = length({$stopped}.frequency)
  if not (abs(const.rows - 300) < 0.5)
    echo "ERROR: W, $solver, $stopped: the resumed ac analysis has $&const.rows rows, expected 300"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$behind}.v(b))
  if not (abs(const.rows - 2) < 0.5)
    echo "ERROR: W, $solver, $behind: the sweep that the resume began has $&const.rows points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs({$behind}.v(b)[0] - 3) + abs({$behind}.v(b)[1] - 1.2) + 1e3 * (abs({$behind}.i(vc)[0] + 2m) + abs({$behind}.i(vc)[1] + 2.4m))
  if not (const.c < 1e-9)
    print {$behind}.v(b) {$behind}.i(vc)
    echo "ERROR: W, $solver, $behind: the sweep that the resume began: expected v(b) = 3 and i(vc) = -2 mA at 27 degrees, 1.2 and -2.4 mA at 127 (off by $&const.c together): the circuit was not set up for what the module joins at its temperatures"
    quit 1
  end
  delete all
  destroy all
  remcirc

* --- T. an .ac card that is stopped, a transient with a schedule behind it
  circbyline * tests/osdi: an ac card that is stopped, a transient behind it whose schedule switches a tie
  circbyline va a 0 dc 3
  circbyline rb b 0 1k
  circbyline vc c 0 dc 0
  circbyline .model mh tie_hot
  circbyline nh a b c mh
  circbyline .ac lin 300 1k 5k
  circbyline .tran 10u 2m param=temp param_vec=[1m 127]
  circbyline .end
  option $solver

  stop after 250
  let const.before = 1e9
  let const.before = $#plots
  run
  if $sim_status ne 0
    echo "ERROR: T, $solver: sim_status is $sim_status behind a run that was stopped, expected 0"
    quit 1
  end
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 1
    echo "ERROR: T, $solver: the stopped run left $#new plots ( $new ), expected 1, that of the ac analysis"
    quit 1
  end
  set stopped = $new[1]
  let const.rows = -1
  let const.rows = length({$stopped}.frequency)
  if not (abs(const.rows - 250) < 0.5)
    echo "ERROR: T, $solver, $stopped: the stopped ac analysis has $&const.rows rows, expected the 250 of 'stop after 250'"
    quit 1
  end

  resume
  if $sim_status ne 0
    echo "ERROR: T, $solver: sim_status is $sim_status behind resume, expected 0"
    quit 1
  end
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 2
    echo "ERROR: T, $solver: behind resume the run has left $#new plots ( $new ), expected 2: the ac analysis and the transient that the resume began"
    quit 1
  end
  set first = $new[1]
  set same = 1
  strcmp same "$first" "$stopped"
  if $same ne 0
    echo "ERROR: T, $solver: behind resume the first plot of the run is $first, expected $stopped, that of the stopped ac analysis"
    quit 1
  end
  set behind = $new[2]
  let const.rows = -1
  let const.rows = length({$stopped}.frequency)
  if not (abs(const.rows - 300) < 0.5)
    echo "ERROR: T, $solver, $stopped: the resumed ac analysis has $&const.rows rows, expected 300"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$behind}.time)
  let const.last = -1
  let const.last = {$behind}.time[const.rows - 1]
  if not (abs(const.last - 2m) < 1e-12)
    echo "ERROR: T, $solver, $behind: the transient that the resume began ended at $&const.last s, not at 2 ms: the module is not followed across the change of the schedule"
    quit 1
  end
  let const.c = 1
  let const.c = abs({$behind}.v(b)[0] - 3) + abs({$behind}.v(b)[const.rows - 1] - 1.2) + 1e3 * abs({$behind}.i(vc)[const.rows - 1] + 2.4m)
  if not (const.c < 1e-9)
    print {$behind}.v(b)[0] {$behind}.v(b)[const.rows - 1] {$behind}.i(vc)[const.rows - 1]
    echo "ERROR: T, $solver, $behind: the transient that the resume began: expected v(b) = 3 at its start, 1.2 and i(vc) = -2.4 mA at its end (off by $&const.c together)"
    quit 1
  end
  delete all
  destroy all
  remcirc

  let const.rounds = const.rounds + 1
end

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the 2 rounds (two solvers) came to their end"
  quit 1
end

echo "INFO: a card that a resume begins behind a stopped analysis starts with the variables of the setup, and the circuit is set up for what a sweep or a schedule of the temperature switches"
quit 0
