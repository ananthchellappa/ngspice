* With KLU, an analysis that solves a complex matrix leaves the devices
* bound to the real values, at its end and where it ends with an error
*
* KLU keeps two sets of values for the matrix of a circuit, real ones and
* complex ones, and a device loads through pointers that are bound to one
* of the two. An analysis that solves a complex matrix binds them to the
* complex ones behind its operating point. 'run' sets the circuit up once
* for all the cards of a deck, so the next card starts with the pointers
* where the one before left them: bound to the complex values, its
* operating point loads into them and factors the real ones, which are
* all 0. It ended with "singular matrix" and left no plot.
*
* The noise analysis left them so where it came to its end, and the ac
* analysis where a step of its loop over the frequencies failed (NOISEan()
* and ACan() in src/spicelib/analysis). Both bind them back on every way
* out now. Two S-parameter analyses are in klu-complex-sp.cmd.
*
*   end     a transistor stage with a .noise card and a .sens card: the
*           noise analysis comes to its end
*   error   a circuit whose complex matrix is singular while its real one
*           is not, with an .ac card and a .sens card: the ac analysis
*           ends at its first frequency, "matrix is singular"
*
* In the second circuit the node a has 2 mS to ground at dc, from two
* resistors of 1 kOhm, and 0 in the ac matrix: one of the two has
* ac=-1k. A diode behind a resistor, on a source of its own, gives the
* sensitivity analysis something that is not linear.
*
* With each solver, 'run' does the two cards, and what it writes for the
* user goes into a file, kcl_msg.txt, which is read back: the line
* "doAnalyses: matrix is singular" and the line "run simulation(s)
* aborted" are there once behind the ac analysis that failed, and not
* behind the noise analysis. The run leaves the plots of both cards,
* three behind the noise analysis and two behind the ac analysis, so the
* card ahead was done. The last plot of the run is that of the
* sensitivity analysis, and the sensitivities in it are those of a
* sensitivity analysis without a card ahead, which the command
* 'sens v(c)' does on the same circuit (1e-12 of the value). KLU is not
* compared with Sparse here: the two differ in a sensitivity analysis of
* its own (issue 0112).
*
* It fails on a ngspice whose noise analysis does not bind the devices
* back at its end, and on one whose ac analysis returns from inside its
* loop: with KLU the sensitivity analysis behind does not find its
* operating point, and the last plot of the run is not one of a
* sensitivity analysis.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked before a value is read, and the plots are kept by
* name. The rows are judged one by one, 1 for a row that is near, and the
* smallest of these must be 1. Each number that a check reads is seeded
* with a value that fails, and each check passes on a comparison that a
* number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 0
let ref = 0
let rows = -1
let nsing = -1
let nabort = -1
let before = 1e9
let nplots = -1
let rounds = 0

foreach how end error
  set iserror = 1
  strcmp iserror "$how" "error"
  set vecs = ( rb rc vcc vin q1:bf q1:is q1_m )
  set main = vin
  set wantsing = 0
  set wantplots = 3
  if $iserror eq 0
    set vecs = ( rd v2 d1:is d1:n d1_m rd_m )
    set main = v2
    set wantsing = 1
    set wantplots = 2
  end

  foreach solver sparse klu
    set sens_alone = none
    set sens_behind = none
    foreach part alone behind
      set isbehind = 1
      strcmp isbehind "$part" "behind"
      circbyline klu, a sensitivity analysis $part, the complex analysis comes to its $how
      if $iserror eq 0
        circbyline i1 0 a dc 1m ac 1
        circbyline r1 a 0 1k
        circbyline r2 a 0 1k ac=-1k
        circbyline v2 d 0 dc 1
        circbyline rd d c 1k
        circbyline d1 c 0 dm
        circbyline .model dm d(is=1e-14)
        if $isbehind eq 0
          circbyline .ac lin 3 1k 3k
        end
      else
        circbyline vcc vcc 0 dc 5
        circbyline vin in 0 dc 0.7 ac 1
        circbyline rb in b 1k
        circbyline rc vcc c 1k
        circbyline cl c 0 10p
        circbyline q1 c b 0 qmod
        circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
        if $isbehind eq 0
          circbyline .noise v(c) vin dec 1 1k 100k
        end
      end
      if $isbehind eq 0
        circbyline .sens v(c)
      end
      circbyline .end
      option $solver
      set before = "$curplot"
      if $isbehind eq 0
* 'run' does the two cards, and leaves the plots of both
        shell rm -f kcl_msg.txt
        let const.before = 1e9
        let const.before = $#plots
        run >& kcl_msg.txt
        let const.nplots = -1
        let const.nplots = $#plots - const.before
        if not (abs(const.nplots - $wantplots) < 0.5)
          echo "ERROR: $how, $solver: the run left $&const.nplots plots, expected $wantplots: the card ahead of the sensitivity analysis and that analysis"
          quit 1
        end
      else
* the command does the one analysis
        sens v(c)
      end
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $how, $solver, $part: no analysis left a plot"
        quit 1
      end
      set pos = -1
      strstr pos "$curplot" "sens"
      if $pos ne 0
        echo "ERROR: $how, $solver, $part: the sensitivity analysis left no plot, the last one is $curplot"
        quit 1
      end
      set sens_$part = "$curplot"
      remcirc
    end

* what the run wrote: the analysis ahead ended as it was meant to
    let const.nsing = 0
    let const.nabort = 0
    set n1 = 1
    fopen f1 kcl_msg.txt r
    while $n1 >= 0
      set ln = "none"
      fread ln $f1 n1
      if $n1 >= 0
        strstr pos "$ln" "doAnalyses: matrix is singular"
        if $pos >= 0
          let const.nsing = const.nsing + 1
        end
        strstr pos "$ln" "run simulation(s) aborted"
        if $pos >= 0
          let const.nabort = const.nabort + 1
        end
      end
    end
    fclose $f1
    if not (abs(const.nsing - $wantsing) < 0.1)
      echo "ERROR: $how, $solver: $&const.nsing lines 'doAnalyses: matrix is singular' behind the run, expected $wantsing"
      quit 1
    end
    if not (abs(const.nabort - $wantsing) < 0.1)
      echo "ERROR: $how, $solver: $&const.nabort lines 'run simulation(s) aborted' behind the run, expected $wantsing"
      quit 1
    end

    let const.ref = 0
    let const.ref = vecmin(abs({$sens_alone}.$main))
    if not (0 < const.ref)
      echo "ERROR: $how, $solver, $sens_alone: the sensitivity to $main is 0 without a card ahead"
      quit 1
    end
    foreach n $vecs
      let const.rows = -1
      let const.rows = length({$sens_behind}.$n) - length({$sens_alone}.$n)
      if not (abs(const.rows) < 0.5)
        echo "ERROR: $how, $solver: $n has not as many rows behind the complex analysis as without it"
        quit 1
      end
      let const.c = 0
      let const.c = vecmin((abs({$sens_behind}.$n - {$sens_alone}.$n) / (abs({$sens_alone}.$n) + 1e-30)) lt 1e-12)
      if not (0.5 < const.c)
        print {$sens_alone}.$n {$sens_behind}.$n
        echo "ERROR: $how, $solver: the sensitivity to $n behind the complex analysis is not within 1e-12 of what it is without it"
        quit 1
      end
    end
    let const.rounds = const.rounds + 1
  end
end
shell rm -f kcl_msg.txt

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 4) < 0.5)
  echo "ERROR: $&const.rounds of the 4 rounds (a noise analysis that comes to its end and an ac analysis that ends with an error, two solvers) came to their end"
  quit 1
end

echo "INFO: with KLU a sensitivity analysis behind a noise analysis, and behind an ac analysis that ended at its first frequency, in the same run is what it is without a card ahead"
quit 0
