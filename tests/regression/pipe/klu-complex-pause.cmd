* With KLU as with Sparse, an ac or a noise analysis that is stopped
* inside its sweep is resumed, and the card behind it is done then
*
* KLU keeps two sets of values for the matrix of a circuit, real ones and
* complex ones, and a device loads through pointers that are bound to one
* of the two (see klu-complex-left-real.cmd). An analysis that solves a
* complex matrix binds them to the complex ones, and binds them back on
* every way out of its sweep, its end and the stop by an interrupt or a
* 'stop' condition among them (ACan() and NOISEan() in
* src/spicelib/analysis). The S-parameter analysis is in
* klu-complex-pause-sp.cmd.
*
* When this test was written a stop did not hold the run: 'run' went on
* with the other cards of the deck in the stopped part. The ac and the
* noise analysis returned from the stop with the pointers bound to the
* complex values: the operating point of the card behind ended with
* "singular matrix", and the run was aborted and not interrupted. Now a
* stop holds the run at the analysis that is stopped
* (doc/codex/issues/0135): the card behind it is begun by the 'resume',
* behind the sweep that this has taken to its end, and finds the devices
* as the end of the sweep leaves them. Nothing comes to the devices as
* the stop leaves them: a command that is given while the run is stopped
* sets the circuit up anew. So this test does not fail any more on a
* ngspice that leaves them bound to the complex values at the stop, and
* no deck was found that does. It holds what a stopped ac or noise
* analysis and the card behind it do with either solver.
*
*   ac      a transistor stage with an .ac card and an .op card. 'stop
*           after 2' stops the ac analysis inside its sweep, 'resume'
*           takes the sweep to its end, and the operating point behind
*           it is found
*   noise   the same stage with a .noise card and a .sens card. The
*           noise analysis is stopped and resumed, and the sensitivity
*           analysis behind it runs. The values of the resumed noise
*           analysis are not looked at: its integrated noise is not
*           that of one that was not stopped (issue 0113)
*
* With each solver the card behind is first done by a command of its own
* ('op', 'sens v(c)'), and the whole sweep by 'ac'. Then 'stop after 2'
* and 'run', whose lines for the user go into a file, kcp_msg.txt, which
* is read back: "doAnalyses: pause requested" is there once and "run
* simulation(s) aborted" is not, and $sim_status is 0. The run leaves one
* plot, that of the stopped analysis, with fewer rows than the sweep, and
* none of the card behind. Behind 'resume' $sim_status is 0, the stopped
* plot has all its rows, and the plot of the card behind is the last of
* the plots that the run has made: the card behind has the value it has
* alone (the voltage of the collector within 1e-6, a second operating
* point starts from the first one; the sensitivity to vin within 1e-9).
* In the arm ac the rows are those of the sweep that was not stopped
* (1e-9), and with KLU those of Sparse (1e-9).
*
* It fails on a ngspice that does the card behind in the stopped part,
* and on one whose ac or noise analysis ends with the devices bound to
* the complex values: with KLU the card behind is aborted, and
* $sim_status is 1 behind the 'resume'.
*
* Every check is fail-fast with 'quit 1'. That a command or the run left
* a plot of its own is checked before a value is read, and the plots are
* kept by name. The rows are judged one by one, 1 for a row that is
* near, and the smallest of these must be 1. Each number that a check
* reads is seeded with a value that fails, and each check passes on a
* comparison that a number which is none does not pass.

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
set ac_sparse = none

foreach how ac noise
  set isnoise = 1
  strcmp isnoise "$how" "noise"
  set kindbehind = op
  if $isnoise eq 0
    set kindbehind = sens
  end

  foreach solver sparse klu
    circbyline klu, the card behind an analysis that is stopped inside its sweep: $how
    circbyline vcc vcc 0 dc 5
    circbyline vin in 0 dc 0.7 ac 1
    circbyline rb in b 1k
    circbyline rc vcc c 1k
    circbyline cl c 0 10p
    circbyline q1 c b 0 qmod
    circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
    if $isnoise eq 0
      circbyline .noise v(c) vin dec 2 1k 100k
      circbyline .sens v(c)
    else
      circbyline .ac dec 2 1k 100k
      circbyline .op
    end
    circbyline .end
    option $solver

* the card behind, by a command of its own
    set last = "$curplot"
    if $isnoise eq 0
      sens v(c)
    else
      op
    end
    set same = 0
    strcmp same "$curplot" "$last"
    set pos = -1
    strstr pos "$curplot" "$kindbehind"
    if $same eq 0
      set pos = -1
    end
    if $pos ne 0
      echo "ERROR: $how, $solver: the command for the card behind left no plot of its own, the current one is $curplot"
      quit 1
    end
    set ref_behind = "$curplot"

* the whole sweep, not stopped
    set ref_sweep = none
    if $isnoise ne 0
      set last = "$curplot"
      ac dec 2 1k 100k
      set same = 0
      strcmp same "$curplot" "$last"
      set pos = -1
      strstr pos "$curplot" "ac"
      if $same eq 0
        set pos = -1
      end
      if $pos ne 0
        echo "ERROR: $how, $solver: the command ac left no plot of its own, the current one is $curplot"
        quit 1
      end
      set ref_sweep = "$curplot"
    end

* the two cards, the first one stopped behind two points
    stop after 2
    let const.before = 1e9
    let const.before = $#plots
    shell rm -f kcp_msg.txt
    run >& kcp_msg.txt
    if $sim_status ne 0
      echo "ERROR: $how, $solver: sim_status is $sim_status behind a run that was stopped, expected 0"
      quit 1
    end

* what the run wrote: it was interrupted, not aborted
    let const.npause = 0
    let const.nabort = 0
    set n1 = 1
    fopen f1 kcp_msg.txt r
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
      echo "ERROR: $how, $solver: $&const.npause lines 'doAnalyses: pause requested' behind the run, expected 1"
      quit 1
    end
    if not (abs(const.nabort) < 0.1)
      echo "ERROR: $how, $solver: $&const.nabort lines 'run simulation(s) aborted' behind the run, expected 0"
      quit 1
    end

* the plot that the run left: the stopped analysis, with fewer rows than
* the sweep. The stop holds the run there: the card behind has no plot
    set new = ( )
    let const.seen = 0
    foreach pl $plots
      let const.seen = const.seen + 1
      if const.seen > const.before
        set new = ( $new $pl )
      end
    end
    if $#new ne 1
      echo "ERROR: $how, $solver: the stopped run left $#new plots ( $new ), expected 1, that of the stopped analysis"
      quit 1
    end
    set stopped = $new[1]
    set pos = -1
    strstr pos "$stopped" "$how"
    if $pos ne 0
      echo "ERROR: $how, $solver: the plot of the stopped run is $stopped"
      quit 1
    end
    let const.rows = -1
    let const.rows = length({$stopped}.frequency)
    if not (abs(const.rows - 2.5) < 2)
      echo "ERROR: $how, $solver, $stopped: the stopped sweep has $&const.rows rows, expected 1 to 4 of the 5"
      quit 1
    end

* the run goes on: the stopped sweep is taken to its end, and the card
* behind it is begun
    resume
    if $sim_status ne 0
      echo "ERROR: $how, $solver: sim_status is $sim_status behind resume, expected 0"
      quit 1
    end

* the plots that the run has left now: the stopped analysis first, which
* has gone on in its plot, and the card behind last. Between them is the
* integrated noise of a noise analysis that has come to its end
    set new = ( )
    set behind = none
    let const.seen = 0
    foreach pl $plots
      let const.seen = const.seen + 1
      if const.seen > const.before
        set new = ( $new $pl )
        set behind = $pl
      end
    end
    set want = 2
    if $isnoise eq 0
      set want = 3
    end
    if $#new ne $want
      echo "ERROR: $how, $solver: behind resume the run has left $#new plots ( $new ), expected $want"
      quit 1
    end
    set first = $new[1]
    set same = 1
    strcmp same "$first" "$stopped"
    if $same ne 0
      echo "ERROR: $how, $solver: behind resume the first plot of the run is $first, not the plot $stopped of the stopped analysis"
      quit 1
    end
    set pos = -1
    strstr pos "$behind" "$kindbehind"
    if $pos ne 0
      echo "ERROR: $how, $solver: the card behind the stopped analysis left no plot, the last plot of the run is $behind"
      quit 1
    end

* the card behind has the value it has alone
    if $isnoise eq 0
      let const.ref = 0
      let const.ref = vecmin(abs({$ref_behind}.vin))
      if not (0 < const.ref)
        echo "ERROR: $how, $solver, $ref_behind: the sensitivity to vin is 0 without a card ahead"
        quit 1
      end
      let const.rows = -1
      let const.rows = length({$behind}.vin)
      if not (abs(const.rows - 1) < 0.5)
        echo "ERROR: $how, $solver, $behind: the sensitivity to vin has $&const.rows rows, expected 1"
        quit 1
      end
      let const.c = 0
      let const.c = vecmin((abs({$behind}.vin - {$ref_behind}.vin) / abs({$ref_behind}.vin)) lt 1e-9)
      if not (0.5 < const.c)
        print {$ref_behind}.vin {$behind}.vin
        echo "ERROR: $how, $solver: the sensitivity to vin behind the stopped analysis is not within 1e-9 of what it is alone"
        quit 1
      end
    else
      let const.ref = 0
      let const.ref = vecmin(abs({$ref_behind}.c))
      if not (0 < const.ref)
        echo "ERROR: $how, $solver, $ref_behind: the voltage of the collector is 0 without a card ahead"
        quit 1
      end
      let const.rows = -1
      let const.rows = length({$behind}.c)
      if not (abs(const.rows - 1) < 0.5)
        echo "ERROR: $how, $solver, $behind: the voltage of the collector has $&const.rows rows, expected 1"
        quit 1
      end
      let const.c = 0
      let const.c = vecmin((abs({$behind}.c - {$ref_behind}.c) / abs({$ref_behind}.c)) lt 1e-6)
      if not (0.5 < const.c)
        print {$ref_behind}.c {$behind}.c
        echo "ERROR: $how, $solver: the voltage of the collector behind the stopped analysis is not within 1e-6 of what it is alone"
        quit 1
      end
    end

* the stopped sweep was taken to its end
    let const.rows = -1
    let const.rows = length({$stopped}.frequency)
    if not (abs(const.rows - 5) < 0.5)
      echo "ERROR: $how, $solver, $stopped: the resumed sweep has $&const.rows rows, expected 5"
      quit 1
    end
    if $isnoise ne 0
      let const.ref = 0
      let const.ref = vecmin(abs({$ref_sweep}.c))
      if not (0 < const.ref)
        echo "ERROR: $how, $solver, $ref_sweep: the collector has a row that is 0 in the sweep that was not stopped"
        quit 1
      end
      foreach n frequency c b
        let const.c = 0
        let const.c = vecmin((abs({$stopped}.$n - {$ref_sweep}.$n) / (abs({$ref_sweep}.$n) + 1e-30)) lt 1e-9)
        if not (0.5 < const.c)
          print {$ref_sweep}.$n {$stopped}.$n
          echo "ERROR: $how, $solver: $n of the resumed sweep is not within 1e-9 of the sweep that was not stopped"
          quit 1
        end
      end
      strcmp same "$solver" "sparse"
      if $same eq 0
        set ac_sparse = "$stopped"
      else
        foreach n frequency c b
          let const.c = 0
          let const.c = vecmin((abs({$stopped}.$n - {$ac_sparse}.$n) / (abs({$ac_sparse}.$n) + 1e-30)) lt 1e-9)
          if not (0.5 < const.c)
            print {$ac_sparse}.$n {$stopped}.$n
            echo "ERROR: $how: $n of the resumed sweep with KLU is not within 1e-9 of the one with Sparse"
            quit 1
          end
        end
      end
    end

    delete all
    remcirc
    let const.rounds = const.rounds + 1
  end
end
shell rm -f kcp_msg.txt

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 4) < 0.5)
  echo "ERROR: $&const.rounds of the 4 rounds (an ac and a noise analysis that are stopped and resumed, two solvers) came to their end"
  quit 1
end

echo "INFO: with KLU as with Sparse an ac or a noise analysis that was stopped inside its sweep is resumed, the card behind it runs then, and the resumed ac sweep has the values of one that was not stopped"
quit 0
