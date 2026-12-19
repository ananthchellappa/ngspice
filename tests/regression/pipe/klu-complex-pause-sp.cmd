* With KLU as with Sparse, an S-parameter analysis that is stopped inside
* its sweep is resumed, and the .sp card behind it is done then
*
* See klu-complex-pause.cmd for the ac and the noise analysis, and for
* what a stop did when this test was written: 'run' went on with the
* other cards of the deck in the stopped part. Behind an .sp card 'run'
* has only another .sp card or a .stb card to do, and the stability
* analysis binds the devices to the real values itself, so the witness
* was a deck with two .sp cards: 'stop after 2' stopped the one that is
* done first, and the other one needs an operating point. SPan()
* returned from the stop with the devices bound to the complex values:
* with KLU that operating point failed and the run was aborted, "SP:
* Timestep too small", or ngspice ended with a segmentation fault.
*
* Now a stop holds the run at the analysis that is stopped
* (doc/codex/issues/0135): the other card is begun by the 'resume',
* behind the sweep that this has taken to its end, and finds the devices
* as the end of the sweep leaves them, bound to the real values. So this
* test does not fail any more on a ngspice whose SPan() leaves them
* bound to the complex values at the stop, and no deck was found that
* does.
*
* With each solver: 'stop after 2' and 'run', whose lines for the user go
* into a file, kcq_msg.txt, which is read back: "doAnalyses: pause
* requested" is there once and "run simulation(s) aborted" is not, and
* $sim_status is 0. The run leaves one plot of an S-parameter analysis,
* stopped inside its sweep with 1 to 4 of its 5 rows. 'resume' takes
* that sweep to its 5 rows and begins the other card, which the same
* stop stops with 1 to 4 rows: $sim_status is 0 and the run has two
* plots, and S21 of the first row of each is not 0 and with KLU within
* 1e-9 of Sparse. A second 'resume' takes the other sweep to its 5 rows.
*
* It fails on a ngspice that does the card behind in the stopped part,
* and on one whose SPan() ends its sweep with the devices bound to the
* complex values: with KLU the operating point of the other card fails,
* and $sim_status is 1 behind the 'resume'.
*
* 'resume' behind two stopped .sp cards ended ngspice with either solver
* (issue 0113): the two were called again, each as an analysis that goes
* on.
*
* Every check is fail-fast with 'quit 1'. The plots are kept by name.
* Each number that a check reads is seeded with a value that fails, and
* each check passes on a comparison that a number which is none does not
* pass.

set prompt = ""
set num_threads = 1
let c = 0
let ref = 0
let rows = -1
let npause = -1
let nabort = -1
let seen = 0
let before = 1e9
let rounds = 0
set sp_sparse = ( none none )

foreach solver sparse klu
  circbyline klu, two sp cards, each stopped inside its sweep
  circbyline vcc vcc 0 dc 5
  circbyline vin in 0 dc 0.7 ac 1 portnum 1 z0 50
  circbyline rb in b 1k
  circbyline rc vcc c 1k
  circbyline cl c 0 100n
  circbyline q1 c b 0 qmod
  circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
  circbyline ro c o 10k
  circbyline vout o 0 dc 0 portnum 2 z0 50
  circbyline .sp dec 2 1k 100k
  circbyline .sp dec 2 2k 200k
  circbyline .end
  option $solver

  stop after 2
  let const.before = 1e9
  let const.before = $#plots
  shell rm -f kcq_msg.txt
  run >& kcq_msg.txt
  if $sim_status ne 0
    echo "ERROR: $solver: sim_status is $sim_status behind a run that was stopped, expected 0"
    quit 1
  end

* what the run wrote: it was interrupted, not aborted
  let const.npause = 0
  let const.nabort = 0
  set n1 = 1
  fopen f1 kcq_msg.txt r
  while $n1 >= 0
    set ln = "none"
    fread ln $f1 n1
    if $n1 >= 0
      strstr pos "$ln" "doAnalyses: pause requested"
      if $pos >= 0
        let const.npause = const.npause + 1
      end
      strstr pos "$ln" "run simulation(s) aborted"
      if $pos >= 0
        let const.nabort = const.nabort + 1
      end
    end
  end
  fclose $f1
  if not (abs(const.npause - 1) < 0.1)
    echo "ERROR: $solver: $&const.npause lines 'doAnalyses: pause requested' behind the run, expected 1"
    quit 1
  end
  if not (abs(const.nabort) < 0.1)
    echo "ERROR: $solver: $&const.nabort lines 'run simulation(s) aborted' behind the run, expected 0"
    quit 1
  end

* the plot that the run left: the card that is done first, stopped inside
* its sweep. The stop holds the run there: the other card has no plot
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 1
    echo "ERROR: $solver: the stopped run left $#new plots ( $new ), expected 1, that of the card that is done first"
    quit 1
  end
  set pl = $new[1]
  let const.rows = -1
  let const.rows = length({$pl}.frequency)
  if not (abs(const.rows - 2.5) < 2)
    echo "ERROR: $solver, $pl: the stopped sweep has $&const.rows rows, expected 1 to 4 of the 5"
    quit 1
  end

* the run goes on: the stopped sweep is taken to its end, and the other
* card is begun and stopped inside its sweep by the same stop
  resume
  if $sim_status ne 0
    echo "ERROR: $solver: sim_status is $sim_status behind resume, expected 0"
    quit 1
  end

* the plots that the run has left now: one of each card
  set new = ( )
  let const.seen = 0
  foreach pl $plots
    let const.seen = const.seen + 1
    if const.seen > const.before
      set new = ( $new $pl )
    end
  end
  if $#new ne 2
    echo "ERROR: $solver: behind resume the run has left $#new plots ( $new ), expected 2"
    quit 1
  end
  set pl = $new[1]
  let const.rows = -1
  let const.rows = length({$pl}.frequency)
  if not (abs(const.rows - 5) < 0.5)
    echo "ERROR: $solver, $pl: the resumed sweep has $&const.rows rows, expected 5"
    quit 1
  end
  set pl = $new[2]
  let const.rows = -1
  let const.rows = length({$pl}.frequency)
  if not (abs(const.rows - 2.5) < 2)
    echo "ERROR: $solver, $pl: the sweep of the card behind, stopped by the same stop, has $&const.rows rows, expected 1 to 4 of the 5"
    quit 1
  end
  foreach k 1 2
    set pl = $new[$k]
    set pos = -1
    strstr pos "$pl" "sp"
    if $pos ne 0
      echo "ERROR: $solver: plot $k of the run is $pl, not one of an S-parameter analysis"
      quit 1
    end
    let const.ref = 0
    let const.ref = abs({$pl}.S_2_1[0])
    if not (0 < const.ref)
      echo "ERROR: $solver, $pl: S21 of the first row is 0"
      quit 1
    end
    strcmp same "$solver" "sparse"
    if $same ne 0
      set ps = $sp_sparse[$k]
      let const.c = 0
      let const.c = (abs({$pl}.S_2_1[0] - {$ps}.S_2_1[0]) / abs({$ps}.S_2_1[0])) lt 1e-9
      if not (0.5 < const.c)
        print {$ps}.S_2_1[0] {$pl}.S_2_1[0]
        echo "ERROR: plot $k: S21 of the first row with KLU is not within 1e-9 of the one with Sparse"
        quit 1
      end
    end
  end
  strcmp same "$solver" "sparse"
  if $same eq 0
    set sp_sparse = ( $new )
  end

* the run goes on once more: the sweep of the card behind is taken to its
* end
  resume
  if $sim_status ne 0
    echo "ERROR: $solver: sim_status is $sim_status behind the second resume, expected 0"
    quit 1
  end
  set pl = $new[2]
  let const.rows = -1
  let const.rows = length({$pl}.frequency)
  if not (abs(const.rows - 5) < 0.5)
    echo "ERROR: $solver, $pl: the resumed sweep of the card behind has $&const.rows rows, expected 5"
    quit 1
  end

  delete all
  remcirc
  let const.rounds = const.rounds + 1
end
shell rm -f kcq_msg.txt

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the 2 rounds (two sp cards, stopped and resumed, two solvers) came to their end"
  quit 1
end

echo "INFO: with KLU as with Sparse the first of two sp cards that was stopped inside its sweep is resumed, and the second one runs then"
quit 0
