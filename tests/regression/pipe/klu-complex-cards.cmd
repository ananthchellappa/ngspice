* With KLU, every card of a run that solves a complex matrix makes its
* first solution with factors of its own, and has the values of Sparse
*
* An ac, a distortion, a noise and a stability analysis find the operating
* point, which is a real matrix, and then solve a complex one at every
* frequency. The factors that KLU keeps are real or complex, and a matrix
* can be factored anew into the factors of the one before only where both
* are of one kind. The first complex factorization behind a set-up of the
* circuit is told to make factors of its own, once (NIreinit() in
* src/maths/ni/nireinit.c), and 'run' sets the circuit up once for all
* the cards of a deck. So the second card of a run that solved a complex
* matrix came to it behind the real factors of its own operating point,
* and ngspice ended there with a segmentation fault. A single .ac or
* .noise card ended the same way on a circuit with a source that depends
* on 'hertz': the operating point is found again at every frequency.
*
* Each of these analyses asks for factors of its own where it binds the
* devices to the complex values (ACan(), NOISEan() and STBan() in
* src/spicelib/analysis; DISTOan() did so already). The S-parameter
* analysis is in klu-complex-sp.cmd.
*
* A deck is the transistor stage below with the cards of one row, built
* line by line. The second card of a kind sweeps 2 kHz to 200 kHz.
*
*   ac-ac        two .ac cards         disto-noise  .disto and .noise
*   ac-disto     .ac and .disto        disto-stb    .disto and .stb
*   ac-noise     .ac and .noise        noise-noise  two .noise cards
*   ac-stb       .ac and .stb          noise-stb    .noise and .stb
*   disto-disto  two .disto cards      stb-stb      two .stb cards
*   hertz-ac     an .ac card and a source that depends on hertz
*   hertz-noise  a .noise card and that source
*   all-sens     .op .tran .tf .ac .disto .noise .sens
*   all-stb      .op .tran .tf .ac .disto .noise .stb
*
* 'run' does the cards in the order that the analyses have in analInfo[]
* (src/spicelib/analysis/analysis.c), whatever the order of the deck: ac,
* op, tran, tf, disto, noise, sens, stb. No deck has a .sens and a .stb
* card: an analysis behind a sensitivity analysis in the same run is
* another defect, with either solver (issue 0096).
*
* Every deck is run twice, each time on a circuit that is built anew:
* with Sparse and then with KLU. klu-complex-run.sp does the run and keeps
* the plots it left, and klu-complex-compare.sp compares what KLU left
* with what Sparse left, so no number is written down here: as many plots
* as the cards make, of the same kinds, and every vector of every plot of
* an analysis that solves a complex matrix within 1e-9 of what Sparse has
* there. The header of klu-complex-compare.sp has what is compared in a
* plot of each kind.
*
* The loop of the stage goes from the collector through rf, cf and the
* probe vprb to the base. Its gain is above 1 at 1 kHz and below 1 at
* 100 kHz, so the stability analysis has a phase margin. The loop has no
* gain margin, with either solver.
*
* It fails on a ngspice whose analyses do not ask for factors of their
* own: the driver sees the exit status 139 at the first run with KLU.
*
* Every check is fail-fast with 'quit 1', and the decks are counted.

set prompt = ""
set num_threads = 1
let c = -1
let const.kcc_done = 0
set kcc_nodes = ( vcc in b c fb fp vcc#branch vin#branch vprb#branch )
set kcc_dc = ( vcc in b c fb fp vcc#branch vin#branch )

foreach cards ac-ac ac-disto ac-noise ac-stb disto-disto disto-noise disto-stb noise-noise noise-stb stb-stb hertz-ac hertz-noise all-sens all-stb
* how many cards of each kind the deck has, by its name
  foreach kind ac disto noise stb sens hertz all
    set n_$kind = 0
    strstr at "$cards" "$kind"
    if $at >= 0
      set n_$kind = 1
    end
    strstr at "$cards" "{$kind}-{$kind}"
    if $at >= 0
      set n_$kind = 2
    end
  end
  if $n_all eq 1
    set n_ac = 1
    set n_disto = 1
    set n_noise = 1
  end
* the plots of a run: one of an ac, an op, a tran, a tf and a sens card,
* two of a disto, a noise and a stb card
  let const.c = -1
  let const.c = $n_ac + 2 * $n_disto + 2 * $n_noise + 2 * $n_stb + $n_sens + 3 * $n_all
  set kcc_want = "$&const.c"
  set kcc_what = "$cards"

  foreach solver sparse klu
    circbyline klu, the cards of one run: $cards
    circbyline vcc vcc 0 dc 5
    circbyline vin in 0 dc 0.7 ac 1 distof1 1m
    circbyline rb in b 1k
    circbyline rc vcc c 1k
    circbyline cl c 0 100n
    circbyline rf c fb 5k
    circbyline cf fb fp 1u
    circbyline vprb fp b dc 0
    circbyline q1 c b 0 qmod
    circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
    if $n_hertz eq 1
      circbyline bh c 0 i=1e-12*hertz*v(b)
    end
    if $n_all eq 1
      circbyline .op
      circbyline .tran 1u 20u
      circbyline .tf v(c) vin
    end
    if $n_ac >= 1
      circbyline .ac dec 1 1k 100k
    end
    if $n_ac >= 2
      circbyline .ac dec 1 2k 200k
    end
    if $n_disto >= 1
      circbyline .disto dec 1 1k 100k
    end
    if $n_disto >= 2
      circbyline .disto dec 1 2k 200k
    end
    if $n_noise >= 1
      circbyline .noise v(c) vin dec 1 1k 100k
    end
    if $n_noise >= 2
      circbyline .noise v(c) vin dec 1 2k 200k
    end
    if $n_stb >= 1
      circbyline .stb vprb dec 1 1k 100k
    end
    if $n_stb >= 2
      circbyline .stb vprb dec 1 2k 200k
    end
    if $n_sens >= 1
      circbyline .sens v(c)
    end
    circbyline .end
    source klu-complex-run.sp
  end
  source klu-complex-compare.sp
end

* the decks are counted: a loop that was left early fails here
if not (abs(const.kcc_done - 14) < 0.5)
  echo "ERROR: $&const.kcc_done of the 14 decks were compared"
  quit 1
end

echo "INFO: with KLU the cards of one run that solve a complex matrix have the values of Sparse: every pair of .ac, .disto, .noise and .stb cards, an .ac and a .noise card beside a source that depends on hertz, and the cards of every analysis in one deck"
quit 0
