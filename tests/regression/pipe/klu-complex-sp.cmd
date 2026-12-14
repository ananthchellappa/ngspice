* With KLU, an S-parameter analysis beside the other cards of one run
* makes its first solution with factors of its own, has the values of
* Sparse, and leaves the devices bound to the real values where it ends
* with an error
*
* The S-parameter analysis is one of the analyses that find the operating
* point, a real matrix, and then solve a complex one at every frequency.
* klu-complex-cards.cmd has the other four and what went wrong where two
* of them stood in one deck: the second came to its complex matrix behind
* the real factors of its own operating point, and ngspice ended with a
* segmentation fault. SPan() in src/spicelib/analysis/span.c asks for
* factors of its own now, ahead of its first frequency, and at every
* frequency where a source depends on 'hertz'.
*
* A deck is the transistor stage of klu-complex-cards.cmd with two RF
* ports, the source at the input and one behind 10 kOhm at the collector,
* and the cards of one row. 'run' does an .sp card behind every other
* card but .stb.
*
*   ac-sp      .ac and .sp          sp-sp     two .sp cards, the second
*   disto-sp   .disto and .sp                 one from 2 kHz to 200 kHz
*   noise-sp   .noise and .sp       sp-stb    .sp and .stb
*   hertz-sp   an .sp card and a source that depends on hertz
*   all-sp     .op .tran .tf .ac .disto .noise .sp .stb
*
* Every deck is run with Sparse and with KLU, and the plots are compared
* as in klu-complex-cards.cmd: every vector of every plot of an analysis
* that solves a complex matrix within 1e-9 of what Sparse has there.
*
* The last part is for what an S-parameter analysis leaves behind where
* a step of its loop over the frequencies fails. Only a .stb card stands
* behind an .sp card in a run, and the stability analysis binds the
* devices to the real values itself. So the deck has two .sp cards, on a
* circuit whose complex matrix is singular while its real one is not
* (the node a, see klu-complex-left-real.cmd). Each of the two finds its
* operating point and ends at its first frequency: what 'run' writes goes
* into a file, kcs_msg.txt, which is read back and has the line
* "doAnalyses: matrix is singular" once. Where the first analysis left
* the devices bound to the complex values, the second did not find its
* operating point with KLU, and the line was "doAnalyses: SP:  Timestep
* too small".
*
* It fails on a ngspice whose S-parameter analysis does not ask for
* factors of its own: the driver sees the exit status 139 at the first
* run with KLU.
*
* Every check is fail-fast with 'quit 1', and the decks and the rounds
* are counted.

set prompt = ""
set num_threads = 1
let c = -1
let nsing = -1
let nabort = -1
let rounds = 0
let const.kcc_done = 0
set kcc_nodes = ( vcc in b c fb fp o vcc#branch vin#branch vprb#branch vout#branch )
set kcc_dc = ( vcc in b c fb fp o vcc#branch vin#branch vout#branch )

foreach cards ac-sp disto-sp noise-sp sp-sp sp-stb hertz-sp all-sp
* how many cards of each kind the deck has, by its name
  foreach kind ac disto noise sp stb hertz all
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
    set n_stb = 1
  end
* the plots of a run: one of an ac, an op, a tran, a tf and an sp card,
* two of a disto, a noise and a stb card
  let const.c = -1
  let const.c = $n_ac + 2 * $n_disto + 2 * $n_noise + $n_sp + 2 * $n_stb + 3 * $n_all
  set kcc_want = "$&const.c"
  set kcc_what = "$cards"

  foreach solver sparse klu
    circbyline klu, an sp card beside the cards of one run: $cards
    circbyline vcc vcc 0 dc 5
    circbyline vin in 0 dc 0.7 ac 1 distof1 1m portnum 1 z0 50
    circbyline rb in b 1k
    circbyline rc vcc c 1k
    circbyline cl c 0 100n
    circbyline rf c fb 5k
    circbyline cf fb fp 1u
    circbyline vprb fp b dc 0
    circbyline q1 c b 0 qmod
    circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
    circbyline ro c o 10k
    circbyline vout o 0 dc 0 portnum 2 z0 50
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
    if $n_disto >= 1
      circbyline .disto dec 1 1k 100k
    end
    if $n_noise >= 1
      circbyline .noise v(c) vin dec 1 1k 100k
    end
    if $n_sp >= 1
      circbyline .sp dec 1 1k 100k
    end
    if $n_sp >= 2
      circbyline .sp dec 1 2k 200k
    end
    if $n_stb >= 1
      circbyline .stb vprb dec 1 1k 100k
    end
    circbyline .end
    source klu-complex-run.sp
  end
  source klu-complex-compare.sp
end

* the decks are counted: a loop that was left early fails here
if not (abs(const.kcc_done - 7) < 0.5)
  echo "ERROR: $&const.kcc_done of the 7 decks were compared"
  quit 1
end

* --- two .sp cards that end at their first frequency, in one run
foreach solver sparse klu
  circbyline klu, two sp cards on a circuit whose complex matrix is singular
  circbyline i1 0 a dc 1m ac 1
  circbyline r1 a 0 1k
  circbyline r2 a 0 1k ac=-1k
  circbyline v1 p1 0 dc 1 portnum 1 z0 50
  circbyline rd p1 p2 1k
  circbyline d1 p2 0 dm
  circbyline .model dm d(is=1e-14)
  circbyline v2 p2 0 dc 0 portnum 2 z0 50
  circbyline .sp lin 3 1k 3k
  circbyline .sp lin 3 2k 4k
  circbyline .end
  option $solver
  shell rm -f kcs_msg.txt
  run >& kcs_msg.txt
  remcirc
  let const.nsing = 0
  let const.nabort = 0
  set n1 = 1
  fopen f1 kcs_msg.txt r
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
  if not (abs(const.nsing - 1) < 0.1)
    echo "ERROR: $solver: $&const.nsing lines 'doAnalyses: matrix is singular' behind two sp cards on a circuit whose complex matrix is singular, expected 1"
    quit 1
  end
  if not (abs(const.nabort - 1) < 0.1)
    echo "ERROR: $solver: $&const.nabort lines 'run simulation(s) aborted' behind two sp cards on a circuit whose complex matrix is singular, expected 1"
    quit 1
  end
  let const.rounds = const.rounds + 1
end
shell rm -f kcs_msg.txt

if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the 2 rounds with two sp cards that end at their first frequency came to their end"
  quit 1
end

echo "INFO: with KLU an sp card beside an .ac, a .disto, a .noise, an .sp or a .stb card, beside a source that depends on hertz and beside the cards of every analysis has the values of Sparse; the second of two sp cards that end at their first frequency ends there too"
quit 0
