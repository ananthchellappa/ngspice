* With KLU, the resistors of 'option rshunt' are in an S-parameter
* analysis, as they are with Sparse
*
* rshunt-klu.cmd has what went wrong and the other analyses that solve a
* complex matrix. The S-parameter analysis loads its matrix with
* CKTacLoad() as they do, from NIspPreload() in src/maths/ni/niaciter.c,
* and with KLU it had the parameters of the deck without the option.
*
* The circuit is the transistor stage of rshunt-klu.cmd with two RF
* ports, each behind a capacitor: one at the base, and one behind 10 kOhm
* at the collector. A port has its impedance at dc too, so a port in the
* path of the bias would let the resistors move the transistor; behind
* the capacitors the ports are at 0 V, and the bias is the same with the
* option and without it. The resistor at the node of the first port
* stands across that port, so the reflection there shows it.
*
* The deck is run three times, each time on a circuit that is built
* anew: without the option and with it, both with Sparse, and with it
* with KLU. rshunt-klu-compare.sp compares the three plots: the option
* moves S_1_1 by more than 1e-3 of its value in every row, and every
* vector with KLU is within 1e-9 of what Sparse has there.
*
* It fails on a ngspice that does not load the resistors into the complex
* values of KLU: the node b with KLU is not what it is with Sparse.
*
* Every check is fail-fast with 'quit 1', and the deck is counted.

set prompt = ""
set num_threads = 1
let const.rsk_done = 0
set rsk_nodes = ( vcc in b c fb fp o p1 p2 vcc#branch vin#branch vprb#branch vp1#branch vp2#branch lb#branch lc#branch )
set rsk_dc = ( none )
set rsk_sens = ( none )
set rsk_want = 1
set rsk_how = run
set rsk_what = "sp"

foreach arm without sparse klu
  circbyline rshunt and klu - $arm - sp
  circbyline vcc vcc 0 dc 5
  circbyline vin in 0 dc 0.7
  circbyline lb in b 1
  circbyline lc vcc c 1
  circbyline cl c 0 100n
  circbyline rf c fb 5k
  circbyline cf fb fp 1u
  circbyline vprb fp b dc 0
  circbyline q1 c b 0 qmod
  circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
  circbyline vp1 p1 0 dc 0 portnum 1 z0 50
  circbyline cp1 p1 b 1u
  circbyline ro c o 10k
  circbyline cp2 o p2 1u
  circbyline vp2 p2 0 dc 0 portnum 2 z0 50
  strcmp bare "$arm" "without"
  if $bare ne 0
    circbyline .options rshunt=1e4
  end
  circbyline .sp dec 1 1k 100k
  circbyline .end
  source rshunt-klu-run.sp
end
source rshunt-klu-compare.sp

* the deck is counted: a helper that was left early fails here
if not (abs(const.rsk_done - 1) < 0.5)
  echo "ERROR: $&const.rsk_done of the 1 deck was compared"
  quit 1
end

echo "INFO: with KLU the resistors of 'option rshunt' are in an S-parameter analysis: the plot has the values of Sparse, and not those of the deck without the option"
quit 0
