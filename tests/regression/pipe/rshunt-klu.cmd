* With KLU, the resistors of 'option rshunt' are in every analysis that
* solves a complex matrix, as they are with Sparse
*
* The option puts a resistor from every voltage node to ground. It is no
* device: CKTsetup() makes an element on the diagonal of the matrix for
* every node, CKTload() adds the conductance there for the real matrix
* and CKTacLoad() for the complex one (src/spicelib/analysis). KLU keeps
* two sets of values, a real one and a complex one, and what loads the
* matrix does so through pointers that are bound to one of them. The
* pointers of the option were bound to the real values once and never to
* the complex ones: an ac, a distortion, a noise, a stability and an ac
* sensitivity analysis added the conductance to values that their
* solution does not read, and had the answer of the deck without the
* option. With Sparse they had the resistors.
*
* The circuit is a transistor stage whose bias the resistors do not move:
* the base is at the source vin behind the choke lb, the collector at
* the supply behind the choke lc. So the transistor is the same with the
* option and without it, and what the option changes in an analysis over
* the frequencies is in the complex matrix alone. At dc the resistors
* show at the node fb between rf and cf, which nothing else loads: 5 V
* without the option, two thirds of that with a resistor of 10 kOhm.
*
* A deck is the stage with the cards of one row, built line by line:
*
*   ac       .ac                       disto    .disto
*   noise    .noise                    stb      .stb
*   sens     .sens of v(c), ac         hertz    .ac and a source that
*                                               depends on hertz
*   all      .ac .dc .op .tran .tf .noise and .sens of v(fb), dc
*   session  no card: the commands 'ac' and 'op', one behind the other
*
* The last three are for the real matrix beside the complex one. 'run'
* does the cards in the order that the analyses have in analInfo[]
* (src/spicelib/analysis/analysis.c): ac, dc, op, tran, tf, noise, sens.
* So in 'all' every analysis of the real matrix stands behind one of the
* complex matrix in one set-up of the circuit, and the noise analysis
* behind those again. Where a source depends on hertz, the ac analysis
* finds its operating point anew at every frequency, and goes from the
* complex values to the real ones and back for it.
*
* Every deck is run three times, each time on a circuit that is built
* anew: without the option and with it, both with Sparse, and with it
* with KLU. rshunt-klu-run.sp does the run and keeps the plots it left,
* and rshunt-klu-compare.sp compares them, so no number is written down
* here: in every plot the option moves a value by more than 1e-3 of it,
* and every vector with KLU is within 1e-9 of what Sparse has there
* (1e-6 in the transient). The header of rshunt-klu-compare.sp has what
* is compared in a plot of each kind. The S-parameter analysis is in
* rshunt-klu-sp.cmd.
*
* It fails on a ngspice that does not load the resistors into the complex
* values of KLU: at the first deck, v(b) of the ac analysis with KLU is
* not what it is with Sparse. On one that takes them out of the real
* values instead, the first six decks pass, because the bias does not
* move, and 'all' fails at v(fb) of its dc sweep.
*
* Every check is fail-fast with 'quit 1', and the decks are counted.

set prompt = ""
set num_threads = 1
let const.rsk_done = 0
set rsk_nodes = ( vcc in b c fb fp vcc#branch vin#branch vprb#branch lb#branch lc#branch )
set rsk_dc = ( vcc in b c fb fp vcc#branch vin#branch vprb#branch lb#branch lc#branch )

foreach cards ac disto noise stb sens hertz all session
* the cards of the deck, by its name, and the plots that they leave: one
* of an ac, a dc, an op, a tran, a tf and a sens card, two of a disto, a
* noise and a stb card
  foreach kind ac disto noise stb sens hertz all session
    set n_$kind = 1
    strcmp n_$kind "$cards" "$kind"
  end
  set rsk_want = 1
  set rsk_how = run
  set rsk_sens = ( rf frequency cl cf lb lc )
  if $n_disto eq 0
    set rsk_want = 2
  end
  if $n_noise eq 0
    set rsk_want = 2
  end
  if $n_stb eq 0
    set rsk_want = 2
  end
  if $n_all eq 0
    set rsk_want = 8
    set rsk_sens = ( rf vcc )
  end
  if $n_session eq 0
    set rsk_want = 2
    set rsk_how = session
  end
  set rsk_what = "$cards"

  foreach arm without sparse klu
    circbyline rshunt and klu - $arm - $cards
    circbyline vcc vcc 0 dc 5
    circbyline vin in 0 dc 0.7 ac 1 distof1 1m
    circbyline lb in b 1
    circbyline lc vcc c 1
    circbyline cl c 0 100n
    circbyline rf c fb 5k
    circbyline cf fb fp 1u
    circbyline vprb fp b dc 0
    circbyline q1 c b 0 qmod
    circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
    strcmp bare "$arm" "without"
    if $bare ne 0
      circbyline .options rshunt=1e4
    end
    if $n_hertz eq 0
      circbyline bh c 0 i=1e-12*hertz*v(b)
      circbyline .ac dec 1 1k 100k
    end
    if $n_ac eq 0
      circbyline .ac dec 1 1k 100k
    end
    if $n_disto eq 0
      circbyline .disto dec 1 1k 100k
    end
    if $n_noise eq 0
      circbyline .noise v(c) vin dec 1 1k 100k
    end
    if $n_stb eq 0
      circbyline .stb vprb dec 1 1k 100k
    end
    if $n_sens eq 0
      circbyline .sens v(c) ac dec 1 1k 100k
    end
    if $n_all eq 0
      circbyline .ac dec 1 1k 100k
      circbyline .dc vcc 4 5 1
      circbyline .op
      circbyline .tran 1u 20u
      circbyline .tf v(fb) vcc
      circbyline .noise v(c) vin dec 1 1k 100k
      circbyline .sens v(fb)
    end
    circbyline .end
    source rshunt-klu-run.sp
  end
  source rshunt-klu-compare.sp
end

* the decks are counted: a loop that was left early fails here
if not (abs(const.rsk_done - 8) < 0.5)
  echo "ERROR: $&const.rsk_done of the 8 decks were compared"
  quit 1
end

echo "INFO: with KLU the resistors of 'option rshunt' are in an ac, a distortion, a noise, a stability and an ac sensitivity analysis, in an ac analysis beside a source that depends on hertz, and in the analyses of the real matrix behind them: every plot has the values of Sparse, and not those of the deck without the option"
quit 0
