* A distortion analysis runs with KLU and has the values of Sparse
*
* The analysis finds the operating point, which is a real matrix, and
* then solves a complex matrix at every frequency (DISTOan() in
* src/spicelib/analysis/distoan.c). KLU keeps two sets of values, a real
* one and a complex one, and the devices load through pointers that are
* bound to one of them. The analysis did not bind them to the complex
* set: the devices loaded the real one, the complex one stayed 0, and the
* first solution ended with "doAnalyses: matrix is singular" and "disto
* simulation(s) aborted". With Sparse it ran.
*
* Every analysis below is run twice, each time on a circuit that is read
* anew: with Sparse and then with KLU. What KLU answers is compared with
* what Sparse answers, so no number is written down here.
*
*   disto-klu-linear.cir  disto lin 1 1k 1k        the harmonics of a
*                                                  linear circuit, which
*                                                  are 0
*   disto-klu-diode.cir   disto dec 1 1k 100k      the harmonics
*   disto-klu-bjt.cir     disto dec 1 1k 100k 0.9  the mixing products of
*                                                  two tones
*   disto-klu-run.cir     run                      an .ac card and a
*                                                  .disto card
*
* The harmonics are two plots, the second and the third, and the mixing
* products are three: f1+f2, f1-f2 and 2f1-f2. The run of the two cards
* leaves three as well: the ac analysis and the two harmonics. Compared
* is every vector of every plot, the frequencies too. In every row KLU
* must be within 1e-9 of what Sparse has there, 0 where Sparse has 0. In
* a circuit that is not linear, the node of the diode or the collector
* must not be at 0 with Sparse in any row of any plot.
*
* The run of the two cards is there for the factors that KLU keeps. They
* are real or complex, and a complex matrix can be factored anew into the
* factors of the one before only where these are complex. The two
* analyses of the run share one set-up of the circuit, the ac analysis
* is the first to factor a complex matrix in it, and the distortion
* analysis comes to its own complex matrix behind the real one of its
* operating point: it has to ask for new factors.
*
* Behind a distortion analysis the circuit is as usable as it was: an
* operating point and an ac analysis that follow the harmonics of the
* transistor stage in the same session have, with either solver, the
* values that they have in a session without the distortion analysis.
*
* That holds for a distortion analysis that ends inside its loop over the
* frequencies as well, and there the next card of the same run shows it:
* the cards of a run share one set-up of the circuit, so with KLU an
* analysis starts with the pointers of the devices where the one before
* left them.
*
*   disto-klu-nof2.cir      run                    a .disto card for two
*                                                  tones on a source
*                                                  with one, and a .sens
*                                                  card
*   disto-klu-singular.cir  run                    a .disto card on a
*                                                  circuit whose complex
*                                                  matrix is singular,
*                                                  and a .sens card
*
* The distortion analysis ends at its first frequency, "No source with f2
* distortion input" in the first deck and "matrix is singular" at its
* first solution in the second, and leaves no plot. The sensitivity
* analysis behind it leaves one, and with either solver the sensitivities
* in it are those of a sensitivity analysis without the .disto card
* ahead, which the command 'sens v(c)' does on the same deck. What 'run'
* writes for the user goes into a file, dkl_msg.txt, and is read back: it
* has the line of the distortion analysis, once.
*
* It fails on a ngspice whose distortion analysis leaves the pointers of
* the devices at the real values with KLU: the analysis with KLU leaves
* no plot. On one that binds them and does not ask for new factors, the
* run of the two cards ends with a segmentation fault. On one that binds
* them back only where the loop comes to its end, the sensitivity
* analysis behind the one that ended early does not find its operating
* point with KLU and leaves no plot.
*
* Every check is fail-fast with 'quit 1'. That an analysis left plots of
* its own is checked first, and the plots are kept by name. The rows are
* judged one by one, 1 for a row that is near, and the smallest of these
* must be 1: the largest difference of a vector would pass over a row
* that is no number. Each number that a check reads is seeded with a
* value that fails, so a vector that is not there fails it, and each
* check passes on a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 0
let ref = 0
let rows = -1
let decks = 0
let rounds = 0
let nf2 = -1
let early = 0

* --- KLU against Sparse, four circuits
foreach deck linear diode bjt run
  set isdiode = 1
  strcmp isdiode "$deck" "diode"
  set isbjt = 1
  strcmp isbjt "$deck" "bjt"
  set isrun = 1
  strcmp isrun "$deck" "run"
  set nplots = 2
  set main = none
  set vecs = ( frequency a a0 a1 vin#branch vp#branch )
  if $isdiode eq 0
    set main = a
    set vecs = ( frequency in a vin#branch )
  end
  if $isbjt eq 0
    set nplots = 3
    set main = c
    set vecs = ( frequency vcc in b c vcc#branch vin#branch )
  end
  if $isrun eq 0
    set nplots = 3
    set main = c
    set vecs = ( frequency vcc in b c vcc#branch vin#branch )
  end

  set plots_sparse = ( none none none )
  set plots_klu = ( none none none )
  foreach solver sparse klu
    source disto-klu-{$deck}.cir
    option $solver
    set before = "$curplot"
    if $isrun eq 0
      run
    else
      if $isbjt eq 0
        disto dec 1 1k 100k 0.9
      else
        if $isdiode eq 0
          disto dec 1 1k 100k
        else
          disto lin 1 1k 1k
        end
      end
    end
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $deck, $solver: the distortion analysis left no plot"
      quit 1
    end
* the plots of the analysis, the last one first; two plots are held as
* three, the first of them twice
    set p3 = "$curplot"
    setplot previous
    set p2 = "$curplot"
    set same = 0
    strcmp same "$p2" "$before"
    if $same eq 0
      echo "ERROR: $deck, $solver: the distortion analysis left one plot, expected $nplots"
      quit 1
    end
    set p1 = "$p2"
    if $nplots eq 3
      setplot previous
      set p1 = "$curplot"
      set same = 0
      strcmp same "$p1" "$before"
      if $same eq 0
        echo "ERROR: $deck, $solver: the distortion analysis left two plots, expected $nplots"
        quit 1
      end
    end
    setplot $p3
    set plots_$solver = ( $p1 $p2 $p3 )
    remcirc
  end
  set same = 0
  strcmp same "$plots_klu[3]" "none"
  if $same eq 0
    echo "ERROR: $deck: the runs with Sparse and with KLU did not both come to their end"
    quit 1
  end

  foreach h 1 2 3
    set ps = $plots_sparse[$h]
    set pk = $plots_klu[$h]
    let const.rows = 0
    let const.rows = length({$ps}.frequency)
    if not (0.5 < const.rows)
      echo "ERROR: $deck, $ps: Sparse has no row"
      quit 1
    end
    set same = 1
    strcmp same "$main" "none"
    if $same ne 0
      let const.ref = 0
      let const.ref = vecmin(abs({$ps}.$main))
      if not (0 < const.ref)
        echo "ERROR: $deck, $ps: Sparse has a row with 0 at $main"
        quit 1
      end
    end
    foreach n $vecs
      let const.rows = -1
      let const.rows = length({$pk}.$n) - length({$ps}.$n)
      if not (abs(const.rows) < 0.5)
        echo "ERROR: $deck, $ps and $pk: $n has not as many rows with KLU as with Sparse"
        quit 1
      end
      let const.c = 0
      let const.c = vecmin((abs({$pk}.$n - {$ps}.$n) / (abs({$ps}.$n) + 1e-30)) lt 1e-9)
      if not (0.5 < const.c)
        print {$ps}.$n {$pk}.$n
        echo "ERROR: $deck, $ps and $pk: $n with KLU is not within 1e-9 of what it is with Sparse in every row"
        quit 1
      end
    end
  end
  let const.decks = const.decks + 1
end

* the circuits are counted: a loop that was left early fails here
if not (abs(const.decks - 4) < 0.5)
  echo "ERROR: $&const.decks of the 4 circuits were compared"
  quit 1
end

* --- an operating point and an ac analysis behind a distortion analysis
foreach solver sparse klu
* without the distortion analysis
  source disto-klu-bjt.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point without a distortion analysis left no plot"
    quit 1
  end
  set op_alone = "$curplot"
  ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$op_alone"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis without a distortion analysis left no plot"
    quit 1
  end
  set ac_alone = "$curplot"
  remcirc

* behind it
  source disto-klu-bjt.cir
  option $solver
  disto dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$ac_alone"
  if $same eq 0
    echo "ERROR: $solver: the distortion analysis ahead of the operating point left no plot"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point behind the distortion analysis left no plot"
    quit 1
  end
  set op_behind = "$curplot"
  ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$op_behind"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis behind the distortion analysis left no plot"
    quit 1
  end
  set ac_behind = "$curplot"
  remcirc

  foreach n vcc in b c vcc#branch vin#branch
    let const.rows = -1
    let const.rows = length({$op_behind}.$n) - length({$op_alone}.$n)
    if not (abs(const.rows) < 0.5)
      echo "ERROR: $solver, operating point: $n has not as many rows behind the distortion analysis as without it"
      quit 1
    end
    let const.c = 0
    let const.c = vecmin((abs({$op_behind}.$n - {$op_alone}.$n) / (abs({$op_alone}.$n) + 1e-30)) lt 1e-12)
    if not (0.5 < const.c)
      print {$op_alone}.$n {$op_behind}.$n
      echo "ERROR: $solver, operating point: $n behind the distortion analysis is not within 1e-12 of what it is without it"
      quit 1
    end
  end
  foreach n frequency vcc in b c vcc#branch vin#branch
    let const.rows = -1
    let const.rows = length({$ac_behind}.$n) - length({$ac_alone}.$n)
    if not (abs(const.rows) < 0.5)
      echo "ERROR: $solver, ac: $n has not as many rows behind the distortion analysis as without it"
      quit 1
    end
    let const.c = 0
    let const.c = vecmin((abs({$ac_behind}.$n - {$ac_alone}.$n) / (abs({$ac_alone}.$n) + 1e-30)) lt 1e-12)
    if not (0.5 < const.c)
      print {$ac_alone}.$n {$ac_behind}.$n
      echo "ERROR: $solver, ac: $n behind the distortion analysis is not within 1e-12 of what it is without it in every row"
      quit 1
    end
  end
  let const.rounds = const.rounds + 1
end

if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the 2 rounds with an operating point and an ac analysis behind a distortion analysis came to their end"
  quit 1
end

* --- a sensitivity analysis behind a distortion analysis that ends early,
* --- in one run
foreach exit nof2 singular
* the line of the distortion analysis, and the sensitivities that are
* compared: the first of them is not 0
  set msg = "No source with f2 distortion input"
  set vecs = ( vin rb rc vcc q1:bf q1:is q1_m )
  set issingular = 1
  strcmp issingular "$exit" "singular"
  if $issingular eq 0
    set msg = "matrix is singular"
    set vecs = ( v2 rd d1:is d1:n d1_m rd_m )
  end

  foreach solver sparse klu
* without the distortion analysis: the command does the one analysis
    source disto-klu-{$exit}.cir
    option $solver
    set before = "$curplot"
    sens v(c)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $exit, $solver: the sensitivity analysis without a distortion analysis left no plot"
      quit 1
    end
    set sens_alone = "$curplot"
    remcirc

* behind it: 'run' does the two cards
    source disto-klu-{$exit}.cir
    option $solver
    shell rm -f dkl_msg.txt
    run >& dkl_msg.txt
    set same = 0
    strcmp same "$curplot" "$sens_alone"
    if $same eq 0
      echo "ERROR: $exit, $solver: the sensitivity analysis behind a distortion analysis that ended early left no plot"
      quit 1
    end
    set sens_behind = "$curplot"
* the distortion analysis ended for the reason of the deck
    let const.nf2 = 0
    set n1 = 1
    fopen f1 dkl_msg.txt r
    while $n1 >= 0
      set ln = "none"
      fread ln $f1 n1
      if $n1 >= 0
        strstr pos "$ln" "$msg"
        if $pos >= 0
          let const.nf2 = const.nf2 + 1
        end
      end
    end
    fclose $f1
    if not (abs(const.nf2 - 1) < 0.1)
      echo "ERROR: $exit, $solver: $&const.nf2 lines '$msg' behind the run, expected 1"
      quit 1
    end
* and it left no plot: the one of the sensitivity analysis is the only one
    setplot previous
    set same = 1
    strcmp same "$curplot" "$sens_alone"
    if $same ne 0
      echo "ERROR: $exit, $solver: the run left more than one plot, and the distortion analysis was to leave none"
      quit 1
    end
    setplot $sens_behind
    remcirc

    let const.ref = 0
    let const.ref = vecmin(abs({$sens_alone}.$vecs[1]))
    if not (0 < const.ref)
      echo "ERROR: $exit, $solver, $sens_alone: the sensitivity to $vecs[1] is 0 without a distortion analysis"
      quit 1
    end
    foreach n $vecs
      let const.rows = -1
      let const.rows = length({$sens_behind}.$n) - length({$sens_alone}.$n)
      if not (abs(const.rows) < 0.5)
        echo "ERROR: $exit, $solver, sensitivity: $n has not as many rows behind the distortion analysis that ended early as without it"
        quit 1
      end
      let const.c = 0
      let const.c = vecmin((abs({$sens_behind}.$n - {$sens_alone}.$n) / (abs({$sens_alone}.$n) + 1e-30)) lt 1e-12)
      if not (0.5 < const.c)
        print {$sens_alone}.$n {$sens_behind}.$n
        echo "ERROR: $exit, $solver, sensitivity: $n behind the distortion analysis that ended early is not within 1e-12 of what it is without it"
        quit 1
      end
    end
    let const.early = const.early + 1
  end
end
shell rm -f dkl_msg.txt

if not (abs(const.early - 4) < 0.5)
  echo "ERROR: $&const.early of the 4 rounds with a sensitivity analysis behind a distortion analysis that ends early came to their end"
  quit 1
end

echo "INFO: a distortion analysis has the values of Sparse with KLU: the harmonics of a linear circuit and of a diode, the mixing products of a transistor stage, the harmonics behind an ac analysis in one run; an operating point and an ac analysis behind it are what they are without it; a sensitivity analysis behind one that ended early in the same run is what it is without it"
quit 0
