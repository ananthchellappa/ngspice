*ng_script
* Helper of the klu-complex-*.cmd tests: what the cards of a deck left
* with KLU is what they left with Sparse.
*
* The caller has built one deck twice and has sourced klu-complex-run.sp
* behind each, so that these hold the plots of the two runs, oldest
* first:
*
*   kcc_new_sparse   the plots that 'run' left with Sparse
*   kcc_new_klu      and with KLU
*
* and it says what is to be found there:
*
*   kcc_what    the deck, for the messages
*   kcc_want    the number of plots that a run of the deck leaves
*   kcc_nodes   the nodes and the branches of the circuit
*   kcc_dc      those of them that are not 0 at dc
*
* Each run must have left that many plots, and plot for plot the two runs
* must have left the same kind, which is the word that the name of a plot
* begins with. Then every vector of the plot is compared: as many rows
* with KLU as with Sparse, at least one, and in every row KLU within 1e-9
* of what Sparse has there. The rows are judged one by one, 1 for a row
* that is near, and the smallest of these must be 1.
*
*   ac, disto   the frequency, the nodes and the branches; the collector
*               is not 0 in any row
*   noise       the first plot of an analysis has the two spectra, the
*               second one the two totals; the output noise is not 0
*   stb         the frequency and the loop gain, which is not 0
*   stbmargin   the four margins. A margin that the loop does not have is
*               no number, with either solver: a vector passes where both
*               have none. The phase margin is a number.
*   sp          the frequency, the nodes and the branches and the twelve
*               parameters of two ports; S_2_1 is not 0
*   op          the nodes and the branches that are not 0 at dc. One that
*               is 0 there holds what the rounding of the solver left,
*               which is not compared.
*   tf          the transfer function and the input impedance
*   tran, sens  the rows are counted and no value is compared: the two
*               solvers differ in a transient and in a sensitivity
*               analysis of its own, by what the iterations leave in the
*               first (1.5e-08 of the value in the transient of this
*               stage) and by the size of the perturbation in the
*               second (6.0e-05 of the value in the sensitivity to
*               q1:ikr on the stage of klu-complex-cards.cmd; issue
*               0112)
*
* Each number that a check reads is seeded with a value that fails, and
* each check passes on a comparison that a number which is none does not
* pass. It fails with 'quit 1', and counts the decks it has compared in
* const.kcc_done.
if $#kcc_new_sparse ne $kcc_want
  echo "ERROR: $kcc_what, sparse: the run left $#kcc_new_sparse plots ( $kcc_new_sparse ), expected $kcc_want"
  quit 1
end
if $#kcc_new_klu ne $kcc_want
  echo "ERROR: $kcc_what, klu: the run left $#kcc_new_klu plots ( $kcc_new_klu ), expected $kcc_want"
  quit 1
end

set kcc_spectra = 1
let const.kcc_plots = 0
foreach kcci 1 2 3 4 5 6 7 8 9 10 11 12
  if $kcci <= $kcc_want
    set kcc_ps = $kcc_new_sparse[$kcci]
    set kcc_pk = $kcc_new_klu[$kcci]

* the kind of the two plots
    set kcc_kind = none
    foreach kcc_k ac disto noise stbmargin stb sp op tran tf sens
      strcmp kcc_open "$kcc_kind" "none"
      strstr kcc_at "$kcc_ps" "$kcc_k"
      if $kcc_open eq 0
        if $kcc_at eq 0
          set kcc_kind = $kcc_k
        end
      end
    end
    set kcc_kindk = none
    foreach kcc_k ac disto noise stbmargin stb sp op tran tf sens
      strcmp kcc_open "$kcc_kindk" "none"
      strstr kcc_at "$kcc_pk" "$kcc_k"
      if $kcc_open eq 0
        if $kcc_at eq 0
          set kcc_kindk = $kcc_k
        end
      end
    end
    strcmp kcc_same "$kcc_kind" "$kcc_kindk"
    if $kcc_same ne 0
      echo "ERROR: $kcc_what: plot $kcci of the run is $kcc_ps with Sparse and $kcc_pk with KLU"
      quit 1
    end

* its vectors, and the one that must not be 0
    set kcc_vecs = ( none )
    set kcc_main = none
    set kcc_nonumber = 0
    set kcc_values = 1
    strcmp kcc_is "$kcc_kind" "ac"
    if $kcc_is eq 0
      set kcc_vecs = ( frequency $kcc_nodes )
      set kcc_main = c
    end
    strcmp kcc_is "$kcc_kind" "disto"
    if $kcc_is eq 0
      set kcc_vecs = ( frequency $kcc_nodes )
      set kcc_main = c
    end
    strcmp kcc_is "$kcc_kind" "noise"
    if $kcc_is eq 0
      if $kcc_spectra eq 1
        set kcc_vecs = ( frequency inoise_spectrum onoise_spectrum )
        set kcc_main = onoise_spectrum
        set kcc_spectra = 0
      else
        set kcc_vecs = ( inoise_total onoise_total )
        set kcc_main = onoise_total
        set kcc_spectra = 1
      end
    end
    strcmp kcc_is "$kcc_kind" "stb"
    if $kcc_is eq 0
      set kcc_vecs = ( frequency loopgain )
      set kcc_main = loopgain
    end
    strcmp kcc_is "$kcc_kind" "stbmargin"
    if $kcc_is eq 0
      set kcc_vecs = ( phasemarginfreq phasemargin gainmarginfreq gainmargin )
      set kcc_main = phasemargin
      set kcc_nonumber = 1
    end
    strcmp kcc_is "$kcc_kind" "sp"
    if $kcc_is eq 0
      set kcc_vecs = ( frequency $kcc_nodes S_1_1 S_1_2 S_2_1 S_2_2 Y_1_1 Y_1_2 Y_2_1 Y_2_2 Z_1_1 Z_1_2 Z_2_1 Z_2_2 )
      set kcc_main = S_2_1
    end
    strcmp kcc_is "$kcc_kind" "op"
    if $kcc_is eq 0
      set kcc_vecs = ( $kcc_dc )
      set kcc_main = c
    end
    strcmp kcc_is "$kcc_kind" "tran"
    if $kcc_is eq 0
      set kcc_vecs = ( time c )
      set kcc_main = c
      set kcc_values = 0
    end
    strcmp kcc_is "$kcc_kind" "tf"
    if $kcc_is eq 0
      set kcc_vecs = ( Transfer_function vin#Input_impedance )
      set kcc_main = Transfer_function
    end
    strcmp kcc_is "$kcc_kind" "sens"
    if $kcc_is eq 0
      set kcc_vecs = ( vin )
      set kcc_main = vin
      set kcc_values = 0
    end
    strcmp kcc_is "$kcc_main" "none"
    if $kcc_is eq 0
      echo "ERROR: $kcc_what: the plot $kcc_ps is of no kind that this test knows"
      quit 1
    end

    let const.kcc_ref = 0
    let const.kcc_ref = vecmin(abs({$kcc_ps}.$kcc_main))
    if not (0 < const.kcc_ref)
      print {$kcc_ps}.$kcc_main
      echo "ERROR: $kcc_what, $kcc_ps: $kcc_main is 0 or no number in a row with Sparse"
      quit 1
    end
    foreach kcc_n $kcc_vecs
      let const.kcc_rows = 0
      let const.kcc_rows = length({$kcc_ps}.$kcc_n)
      if not (0.5 < const.kcc_rows)
        echo "ERROR: $kcc_what, $kcc_ps: $kcc_n has no row with Sparse"
        quit 1
      end
      let const.kcc_rows = -1
      let const.kcc_rows = length({$kcc_pk}.$kcc_n) - length({$kcc_ps}.$kcc_n)
      if not (abs(const.kcc_rows) < 0.5)
        echo "ERROR: $kcc_what, $kcc_ps and $kcc_pk: $kcc_n has not as many rows with KLU as with Sparse"
        quit 1
      end
      if $kcc_values eq 1
        let const.kcc_c = 0
        if $kcc_nonumber eq 1
          let const.kcc_c = vecmin((({$kcc_pk}.$kcc_n ne {$kcc_pk}.$kcc_n) and ({$kcc_ps}.$kcc_n ne {$kcc_ps}.$kcc_n)) or ((abs({$kcc_pk}.$kcc_n - {$kcc_ps}.$kcc_n) / (abs({$kcc_ps}.$kcc_n) + 1e-30)) lt 1e-9))
        else
          let const.kcc_c = vecmin((abs({$kcc_pk}.$kcc_n - {$kcc_ps}.$kcc_n) / (abs({$kcc_ps}.$kcc_n) + 1e-30)) lt 1e-9)
        end
        if not (0.5 < const.kcc_c)
          print {$kcc_ps}.$kcc_n {$kcc_pk}.$kcc_n
          echo "ERROR: $kcc_what, $kcc_ps and $kcc_pk: $kcc_n with KLU is not within 1e-9 of what it is with Sparse in every row"
          quit 1
        end
      end
    end
    let const.kcc_plots = const.kcc_plots + 1
  end
end

* the plots are counted: a loop that was left early fails here
if not (abs(const.kcc_plots - $kcc_want) < 0.5)
  echo "ERROR: $kcc_what: $&const.kcc_plots of the $kcc_want plots were compared"
  quit 1
end
let const.kcc_done = const.kcc_done + 1
