* Behind an operating point that the transient method found, an
* S-parameter analysis has the values it has behind one that was found
* directly
*
* optran-smallsignal.cmd has what this is about: where the transient that
* seeks an operating point ends, the devices are loaded once more as the
* last iteration of an operating point loads them (op_reload() in
* src/spicelib/analysis/cktop.c). Before, the S-parameter analysis read
* the conductances that the last time step of that transient had left in
* the devices.
*
* A bipolar transistor with 1 kOhm at its base and at its collector c,
* 10 pF at the collector, the source at the input as the first RF port
* and a second one behind 10 kOhm at the collector. With Sparse and with
* KLU the analysis is done twice, each time on a circuit that is built
* anew: directly, and behind 'optran 0 0 0 100n 10u 0'. "Transient op
* finished successfully" is written once in the second arm and not in the
* first (optran-smallsignal-ran.sp), and the frequency, the nodes c and b
* and the four S-parameters of the second arm are within 1e-4 of the
* first, row by row (optran-smallsignal-compare.sp).
*
* It fails on a ngspice that leaves the devices as the last time step of
* the transient loaded them: "sparse: c behind the operating point of the
* transient method is not within 0.0001 ...".
*
* Every check is fail-fast with 'quit 1'. The analyses and the
* comparisons are counted.

set prompt = ""
set num_threads = 1
let ots_ran = 0
let ots_compared = 0

foreach solver sparse klu
  foreach arm direct optran
    circbyline optran, S-parameters: $solver, $arm
    circbyline vcc vcc 0 dc 5
    circbyline vin in 0 dc 0.7 ac 1 portnum 1 z0 50
    circbyline rb in b 1k
    circbyline rc vcc c 1k
    circbyline cl c 0 10p
    circbyline q1 c b 0 qmod
    circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
    circbyline ro c o 10k
    circbyline vout o 0 dc 0 portnum 2 z0 50
    circbyline .end
    option $solver
    strcmp isdirect "$arm" "direct"
    set ots_want = 0
    if $isdirect ne 0
      optran 0 0 0 100n 10u 0
      set ots_want = 1
    end
    set ots_last = "$curplot"
    shell rm -f ots_msg.txt
    sp dec 2 2k 2meg >& ots_msg.txt
    set ots_what = "$solver, $arm"
    set ots_kind = sp
    source optran-smallsignal-ran.sp
    if $isdirect eq 0
      set ots_pdirect = "$curplot"
    else
      set ots_ptran = "$curplot"
    end
    remcirc
  end
  set ots_what = "$solver"
  set ots_vecs = ( frequency c b S_1_1 S_1_2 S_2_1 S_2_2 )
  set ots_main = S_2_1
  set ots_bound = 1e-4
  source optran-smallsignal-compare.sp
  destroy all
end
shell rm -f ots_msg.txt

* the analyses and the comparisons are counted: a loop that was left
* early fails here
if not (abs(const.ots_ran - 4) < 0.5)
  echo "ERROR: $&const.ots_ran of the 4 analyses (two solvers, two arms) were done"
  quit 1
end
if not (abs(const.ots_compared - 2) < 0.5)
  echo "ERROR: $&const.ots_compared of the 2 comparisons (two solvers) were made"
  quit 1
end

echo "INFO: behind an operating point that the transient method found, an S-parameter analysis has the values it has behind one that was found directly, with Sparse and with KLU"
quit 0
