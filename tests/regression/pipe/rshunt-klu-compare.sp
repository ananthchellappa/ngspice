*ng_script
* Helper of the rshunt-klu*.cmd tests: what the cards of a deck with
* 'option rshunt' left with KLU is what they left with Sparse, and it is
* not what the deck leaves without the option.
*
* The caller has built one deck three times and has sourced
* rshunt-klu-run.sp behind each, so that these hold the plots of the
* three runs, oldest first:
*
*   rsk_new_without   the deck without the option, with Sparse
*   rsk_new_sparse    the deck with the option, with Sparse
*   rsk_new_klu       the deck with the option, with KLU
*
* and it says what is to be found there:
*
*   rsk_what    the deck, for the messages
*   rsk_want    the number of plots that a run of the deck leaves
*   rsk_nodes   the nodes and the branches of the circuit
*   rsk_dc      those of them that are not 0 at dc with the option
*   rsk_sens    the sensitivities that are compared; the first of them
*               is the one that the option has to move
*
* Each run must have left that many plots, and plot for plot the three
* runs must have left the same kind, which is the word that the name of a
* plot begins with. Then two things are asked of every plot.
*
* The option shows in it: one vector of the plot, the one in brackets
* below, has with the option, in every row, a value that is more than
* 1e-3 of itself away from the value without the option. Both are those
* of Sparse. A deck in which the resistors do not matter fails here.
*
* And KLU has the values of Sparse: every vector of the list below has as
* many rows with KLU as with Sparse, at least one, and in every row KLU
* is within 1e-9 of what Sparse has there. The rows are judged one by one,
* 1 for a row that is near, and the smallest of these must be 1. In a
* transient it is 1e-6: there the two solvers differ by what the
* iterations of a time point leave, with the option and without it
* (4.8e-9 of the value on this stage).
*
*   ac, disto   the frequency, the nodes and the branches [c]
*   noise       the first plot of an analysis has the two spectra
*               [onoise_spectrum], the second one the two totals
*               [onoise_total]
*   stb         the frequency and the loop gain [loopgain]
*   stbmargin   the phase margin and its frequency [phasemargin]. The
*               loop of the stage has no gain margin.
*   sp          the frequency, the nodes and the branches and the twelve
*               parameters of two ports [S_1_1]
*   sens        the sensitivities that the caller names [the first]
*   op, dc      the nodes and the branches that are not 0 at dc [fb]
*   tran        the time and those nodes and branches, 1e-6 [fb]
*   tf          the transfer function and the input impedance
*               [Transfer_function]
*
* Each number that a check reads is seeded with a value that fails, and
* each check passes on a comparison that a number which is none does not
* pass. It fails with 'quit 1', and counts the decks it has compared in
* const.rsk_done.
if $#rsk_new_without ne $rsk_want
  echo "ERROR: $rsk_what, without the option: the run left $#rsk_new_without plots ( $rsk_new_without ), expected $rsk_want"
  quit 1
end
if $#rsk_new_sparse ne $rsk_want
  echo "ERROR: $rsk_what, sparse: the run left $#rsk_new_sparse plots ( $rsk_new_sparse ), expected $rsk_want"
  quit 1
end
if $#rsk_new_klu ne $rsk_want
  echo "ERROR: $rsk_what, klu: the run left $#rsk_new_klu plots ( $rsk_new_klu ), expected $rsk_want"
  quit 1
end

set rsk_spectra = 1
let const.rsk_plots = 0
foreach rski 1 2 3 4 5 6 7 8
  if $rski <= $rsk_want
    set rsk_pn = $rsk_new_without[$rski]
    set rsk_ps = $rsk_new_sparse[$rski]
    set rsk_pk = $rsk_new_klu[$rski]

* the kind of the three plots
    set rsk_kinds = ( )
    foreach rsk_p $rsk_pn $rsk_ps $rsk_pk
      set rsk_kind = none
      foreach rsk_k ac dc disto noise stbmargin stb sp op tran tf sens
        strcmp rsk_open "$rsk_kind" "none"
        strstr rsk_at "$rsk_p" "$rsk_k"
        if $rsk_open eq 0
          if $rsk_at eq 0
            set rsk_kind = $rsk_k
          end
        end
      end
      set rsk_kinds = ( $rsk_kinds $rsk_kind )
    end
    set rsk_kind = $rsk_kinds[2]
    foreach rska 1 3
      strcmp rsk_same "$rsk_kinds[$rska]" "$rsk_kind"
      if $rsk_same ne 0
        echo "ERROR: $rsk_what: plot $rski of the run is $rsk_pn without the option, $rsk_ps with Sparse and $rsk_pk with KLU"
        quit 1
      end
    end

* its vectors, and the one that the option has to move
    set rsk_vecs = ( none )
    set rsk_main = none
    set rsk_tol = "1e-9"
    strcmp rsk_is "$rsk_kind" "ac"
    if $rsk_is eq 0
      set rsk_vecs = ( frequency $rsk_nodes )
      set rsk_main = c
    end
    strcmp rsk_is "$rsk_kind" "disto"
    if $rsk_is eq 0
      set rsk_vecs = ( frequency $rsk_nodes )
      set rsk_main = c
    end
    strcmp rsk_is "$rsk_kind" "noise"
    if $rsk_is eq 0
      if $rsk_spectra eq 1
        set rsk_vecs = ( frequency inoise_spectrum onoise_spectrum )
        set rsk_main = onoise_spectrum
        set rsk_spectra = 0
      else
        set rsk_vecs = ( inoise_total onoise_total )
        set rsk_main = onoise_total
        set rsk_spectra = 1
      end
    end
    strcmp rsk_is "$rsk_kind" "stb"
    if $rsk_is eq 0
      set rsk_vecs = ( frequency loopgain )
      set rsk_main = loopgain
    end
    strcmp rsk_is "$rsk_kind" "stbmargin"
    if $rsk_is eq 0
      set rsk_vecs = ( phasemarginfreq phasemargin )
      set rsk_main = phasemargin
    end
    strcmp rsk_is "$rsk_kind" "sp"
    if $rsk_is eq 0
      set rsk_vecs = ( frequency $rsk_nodes S_1_1 S_1_2 S_2_1 S_2_2 Y_1_1 Y_1_2 Y_2_1 Y_2_2 Z_1_1 Z_1_2 Z_2_1 Z_2_2 )
      set rsk_main = S_1_1
    end
    strcmp rsk_is "$rsk_kind" "sens"
    if $rsk_is eq 0
      set rsk_vecs = ( $rsk_sens )
      set rsk_main = $rsk_sens[1]
    end
    strcmp rsk_is "$rsk_kind" "op"
    if $rsk_is eq 0
      set rsk_vecs = ( $rsk_dc )
      set rsk_main = fb
    end
    strcmp rsk_is "$rsk_kind" "dc"
    if $rsk_is eq 0
      set rsk_vecs = ( $rsk_dc )
      set rsk_main = fb
    end
    strcmp rsk_is "$rsk_kind" "tran"
    if $rsk_is eq 0
      set rsk_vecs = ( time $rsk_dc )
      set rsk_main = fb
      set rsk_tol = "1e-6"
    end
    strcmp rsk_is "$rsk_kind" "tf"
    if $rsk_is eq 0
      set rsk_vecs = ( Transfer_function vcc#Input_impedance )
      set rsk_main = Transfer_function
    end
    strcmp rsk_is "$rsk_main" "none"
    if $rsk_is eq 0
      echo "ERROR: $rsk_what: the plot $rsk_ps is of no kind that this test knows"
      quit 1
    end

* the option shows in the plot
    let const.rsk_rows = 0
    let const.rsk_rows = length({$rsk_ps}.$rsk_main)
    if not (0.5 < const.rsk_rows)
      echo "ERROR: $rsk_what, $rsk_ps: $rsk_main has no row with Sparse"
      quit 1
    end
    let const.rsk_rows = -1
    let const.rsk_rows = length({$rsk_pn}.$rsk_main) - length({$rsk_ps}.$rsk_main)
    if not (abs(const.rsk_rows) < 0.5)
      echo "ERROR: $rsk_what, $rsk_pn and $rsk_ps: $rsk_main has not as many rows without the option as with it"
      quit 1
    end
    let const.rsk_c = 0
    let const.rsk_c = vecmin((abs({$rsk_ps}.$rsk_main - {$rsk_pn}.$rsk_main) / (abs({$rsk_ps}.$rsk_main) + 1e-30)) gt 1e-3)
    if not (0.5 < const.rsk_c)
      print {$rsk_pn}.$rsk_main {$rsk_ps}.$rsk_main
      echo "ERROR: $rsk_what, $rsk_pn and $rsk_ps: $rsk_main with 'option rshunt' is not more than 1e-3 of the value away from what it is without the option in every row: the deck does not show the resistors"
      quit 1
    end

* KLU has the values of Sparse
    foreach rsk_n $rsk_vecs
      let const.rsk_rows = 0
      let const.rsk_rows = length({$rsk_ps}.$rsk_n)
      if not (0.5 < const.rsk_rows)
        echo "ERROR: $rsk_what, $rsk_ps: $rsk_n has no row with Sparse"
        quit 1
      end
      let const.rsk_rows = -1
      let const.rsk_rows = length({$rsk_pk}.$rsk_n) - length({$rsk_ps}.$rsk_n)
      if not (abs(const.rsk_rows) < 0.5)
        echo "ERROR: $rsk_what, $rsk_ps and $rsk_pk: $rsk_n has not as many rows with KLU as with Sparse"
        quit 1
      end
      let const.rsk_c = 0
      let const.rsk_c = vecmin((abs({$rsk_pk}.$rsk_n - {$rsk_ps}.$rsk_n) / (abs({$rsk_ps}.$rsk_n) + 1e-30)) lt $rsk_tol)
      if not (0.5 < const.rsk_c)
        print {$rsk_ps}.$rsk_n {$rsk_pk}.$rsk_n
        echo "ERROR: $rsk_what, $rsk_ps and $rsk_pk: with 'option rshunt', $rsk_n with KLU is not within $rsk_tol of what it is with Sparse in every row"
        quit 1
      end
    end
    let const.rsk_plots = const.rsk_plots + 1
  end
end

* the plots are counted: a loop that was left early fails here
if not (abs(const.rsk_plots - $rsk_want) < 0.5)
  echo "ERROR: $rsk_what: $&const.rsk_plots of the $rsk_want plots were compared"
  quit 1
end
let const.rsk_done = const.rsk_done + 1
