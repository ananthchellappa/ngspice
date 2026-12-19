* A run that goes on begins no card in a circuit that is not what its modules are
*
* coltemp_up.osdi, module col_res: see sched-switch-param.cmd. An
* instance with r = 0 has its inner net n at its terminal a, and the
* circuit is set up so: 3 V over the 1 kOhm of the module and a resistor
* of 1 kOhm, 1.5 V at e. 'alter' gives it 1 kOhm while a run is stopped,
* and the module then takes n off a. The analysis that was stopped does
* not go on in such a circuit: the 'resume' is refused with one error
* that names the instance.
*
* A stop holds the run at the analysis that is stopped, and the 'resume'
* begins the cards behind it (doc/codex/issues/0135). They begin in the
* setup that the run has, so they are refused as the stopped one is, by
* the same question to the modules and with no second error
* (CKTdoJob()). A card that is begun there has every load refused: the
* operating point went through gmin stepping, source stepping and the
* transient operating point to "Timestep too small".
*
* With KLU and with Sparse: a deck with an .ac card and an .op card,
* 'stop after 2' and 'run'. The run is stopped in the ac analysis and has
* left the one plot of it. 'alter' gives the instance 1 kOhm, and
* 'resume': $sim_status is 1 and the run has left no further plot. Then
* the stop is deleted and 'run' sets the circuit up for what the module
* is now: both cards reach their end, and e is at 1 V, 3 V over 3 kOhm.
*
* The instance is named after the solver, so that each round has an
* error line of its own: resume-cards-off-setup.once holds that each is
* there once, and resume-cards-off-setup.absent that no operating point
* was sought behind the 'resume' that was refused.
*
* The test fails on a ngspice that does the card behind in the stopped
* part (two plots behind the stop), and on one that begins the card
* behind the analysis whose 'resume' was refused.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi coltemp_up.osdi
let c = 1
let seen = 0
let before = 1e9
let rows = -1
let rounds = 0

foreach solver klu sparse
  circbyline * tests/osdi: an ac card that is stopped, a module off its setup at the resume, an op card behind
  circbyline va a 0 dc 3 ac 1
  circbyline re e 0 1k
  circbyline .model mj col_res
  circbyline n$solver a e mj r=0
  circbyline .ac dec 2 1k 100k
  circbyline .op
  circbyline .end
  option $solver

* --- the run is stopped in the ac analysis, and the stop holds it there
  stop after 2
  let const.before = 1e9
  let const.before = $#plots
  run
  if $sim_status ne 0
    echo "ERROR: $solver: sim_status is $sim_status behind a run that was stopped, expected 0"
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
    echo "ERROR: $solver: the stopped run left $#new plots ( $new ), expected 1, that of the ac analysis"
    quit 1
  end
  set stopped = $new[1]
  let const.rows = -1
  let const.rows = length({$stopped}.frequency)
  if not (abs(const.rows - 2) < 0.5)
    echo "ERROR: $solver, $stopped: the stopped ac analysis has $&const.rows rows, expected the 2 of 'stop after 2'"
    quit 1
  end

* --- the module is given a resistance, and the resume is refused: for the
* --- ac analysis and for the operating point behind it
  alter n$solver r = 1k
  resume
  if $sim_status ne 1
    echo "ERROR: $solver: sim_status is $sim_status behind a resume in a circuit that is not what the module is, expected 1"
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
    echo "ERROR: $solver: behind the resume that was refused the run has left $#new plots ( $new ), expected the 1 of the stopped ac analysis: the card behind was begun"
    quit 1
  end
  let const.rows = -1
  let const.rows = length({$stopped}.frequency)
  if not (abs(const.rows - 2) < 0.5)
    echo "ERROR: $solver, $stopped: behind the resume that was refused the ac analysis has $&const.rows rows, expected the 2 that it had: it has gone on"
    quit 1
  end

* --- a new run sets the circuit up for what the module is now
  delete all
  set last = "$curplot"
  run
  if $sim_status ne 0
    echo "ERROR: $solver: sim_status is $sim_status behind the run that sets the circuit up anew, expected 0"
    quit 1
  end
  set same = 0
  strcmp same "$curplot" "$last"
  set pos = -1
  strstr pos "$curplot" "op"
  if $same eq 0
    set pos = -1
  end
  if $pos ne 0
    echo "ERROR: $solver: the run that sets the circuit up anew left no plot of the operating point, the current one is $curplot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(e) - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: $solver: with 1 kOhm in the instance e is off 1 V by $&const.c"
    quit 1
  end

  destroy all
  remcirc
  let const.rounds = const.rounds + 1
end

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the 2 rounds (two solvers) came to their end"
  quit 1
end

echo "INFO: a resume in a circuit that is not what its module is is refused once, and the card behind the stopped analysis is not begun"
quit 0
