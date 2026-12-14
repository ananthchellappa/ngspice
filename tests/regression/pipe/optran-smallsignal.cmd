* Behind an operating point that the transient method found, a
* small-signal analysis has the values it has behind one that was found
* directly
*
* When the iteration, gmin stepping and source stepping do not find an
* operating point, it is sought by a transient (OPtran(), "Note: Transient
* op started"), and 'optran 0 0 0 100n 10u 0' goes to that transient
* without the three others. The node voltages it ends with are those of
* the operating point. What the devices kept was what its last time step
* had left: each conductance with the companion conductance of the charge
* beside it (in a diode gd, in a bipolar transistor gpi and gmu, in a JFET
* ggs and ggd), and a matrix with the companion conductance of every
* capacitance of the circuit. An ac, noise, distortion or stability
* analysis read those conductances, a transfer function and a sensitivity
* analysis solved with that matrix, and 'op' printed them: other values
* than behind an operating point that was found directly, without a
* message. Now the devices are loaded once more where that transient ends,
* as the last iteration of an operating point loads them, and the matrix
* is factored (op_reload() in src/spicelib/analysis/cktop.c).
*
* A stage with each of four devices: 1 kOhm from the source to the node b,
* the device between b and the node out, 1 kOhm as load, 100 pF at b and
* at out, and 100 kOhm from out back to b through the probe vprb, which is
* the loop of the stability analysis.
*
*   diode   between b and out, the load to ground
*   bjt     the base at b, the collector at out
*   jfet    the gate at b, the drain at out
*   mos1    the gate at b, the drain at out. Its load keeps no companion
*           conductance, so only the two analyses that solve with the
*           matrix of the operating point differed, tf and sens
*
* With each device, with Sparse and with KLU, each of seven analyses is
* done twice, each time on a circuit that is built anew: directly, and
* behind 'optran 0 0 0 100n 10u 0'. What the analysis writes for the user
* goes into a file, ots_msg.txt, which is read back: "Transient op
* finished successfully" is there once in the second arm and not in the
* first, so the transient method was used where it was asked for and
* nowhere else, and the setting of 'optran' has not outlived the circuit
* it was given to. Then every vector below has as many rows in both arms,
* and in every row the second arm is within 1e-4 of the first:
*
*   op      the nodes out and b, and the conductance of the device that
*           the ac load reads: @d1[gd], @q1[gpi], @j1[ggs], @m1[gds]
*   ac      the frequency, out and b
*   noise   the two totals
*   tf      the transfer function and the input impedance
*   sens    the sensitivities of out to the source vin and to the load rc
*   disto   the frequency and out
*   stb     the frequency and the loop gain
*
* The circuits have 'option reltol=1e-6', so that the two operating points
* are the same one. With the default, 1e-3, the one that the iteration
* finds for the diode is 1.6e-6 of a node voltage away from the one of the
* transient, which is the nearer one, and the distortion analyses behind
* the two differ by 1e-4. With the option the two arms are within 3e-11 of
* each other. Where they differed they were 2e-2 to 1 apart, and the
* conductance of the JFET, which is gmin, by a factor of 8e7.
*
* It fails on a ngspice that leaves the devices as the last time step of
* the transient loaded them: "diode, sparse, op: @d1[gd] is ..." at the
* first comparison of a value that a device keeps.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked before a value is read. The rows are judged one by
* one, 1 for a row that is near, and the smallest of these must be 1. Each
* number that a check reads is seeded with a value that fails, and each
* check passes on a comparison that a number which is none does not pass.
* The comparisons are counted.

set prompt = ""
set num_threads = 1
let c = 0
let gdirect = -1
let gtran = -2
let ots_ran = 0
let ots_compared = 0

foreach dev diode bjt jfet mos1
  strcmp isdiode "$dev" "diode"
  strcmp isbjt "$dev" "bjt"
  strcmp isjfet "$dev" "jfet"
  strcmp ismos1 "$dev" "mos1"
* the conductance that the device keeps for its ac load
  set devval = none
  if $isdiode eq 0
    set devval = "@d1[gd]"
  end
  if $isbjt eq 0
    set devval = "@q1[gpi]"
  end
  if $isjfet eq 0
    set devval = "@j1[ggs]"
  end
  if $ismos1 eq 0
    set devval = "@m1[gds]"
  end

  foreach solver sparse klu
    foreach an op ac noise tf sens disto stb
      strcmp isop "$an" "op"
      set pdirect = none
      set ptran = none
      let const.gdirect = -1
      let const.gtran = -2

      foreach arm direct optran
        circbyline optran, small signal: $dev, $solver, $an, $arm
        if $isdiode eq 0
          circbyline vin in 0 dc 1.2 ac 1 distof1 1m
          circbyline d1 b out dmod
          circbyline .model dmod d(is=1e-14 cjo=2p tt=5n)
          circbyline rc out 0 1k
        else
          circbyline vcc vcc 0 dc 5
          circbyline rc vcc out 1k
        end
        if $isbjt eq 0
          circbyline vin in 0 dc 0.7 ac 1 distof1 1m
          circbyline q1 out b 0 qmod
          circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
        end
        if $isjfet eq 0
          circbyline vin in 0 dc -1 ac 1 distof1 1m
          circbyline j1 out b 0 jmod
          circbyline .model jmod njf(vto=-2 beta=1m lambda=0.01 cgs=2p cgd=1p is=1e-14)
        end
        if $ismos1 eq 0
          circbyline vin in 0 dc 1.5 ac 1 distof1 1m
          circbyline m1 out b 0 0 nmod l=1u w=20u ad=20p as=20p pd=24u ps=24u
          circbyline .model nmod nmos(level=1 vto=0.7 kp=100u lambda=0.02 cgso=0.3n cgdo=0.3n cgbo=0.1n cj=0.5m cjsw=0.3n tox=20n pb=0.8)
        end
        circbyline rb in b 1k
        circbyline cb b 0 100p
        circbyline cl out 0 100p
        circbyline rf out fb 100k
        circbyline vprb fb b dc 0
        circbyline .end
        option $solver
        option reltol=1e-6
        strcmp isdirect "$arm" "direct"
        set ots_want = 0
        if $isdirect ne 0
          optran 0 0 0 100n 10u 0
          set ots_want = 1
        end

* the analysis, by its command
        set ots_last = "$curplot"
        set did = 0
        shell rm -f ots_msg.txt
        if $isop eq 0
          op >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "ac"
        if $same eq 0
          ac dec 2 2k 2meg >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "noise"
        if $same eq 0
          noise v(out) vin dec 2 2k 2meg >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "tf"
        if $same eq 0
          tf v(out) vin >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "sens"
        if $same eq 0
          sens v(out) >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "disto"
        if $same eq 0
          disto dec 2 2k 2meg >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "stb"
        if $same eq 0
          stb vprb dec 2 2k 2meg >& ots_msg.txt
          set did = 1
        end
        if $did ne 1
          echo "ERROR: $dev, $solver, $arm: this test has no command for the analysis $an"
          quit 1
        end
        set ots_what = "$dev, $solver, $arm"
        set ots_kind = $an
        source optran-smallsignal-ran.sp

        if $isdirect eq 0
          set pdirect = "$curplot"
          if $isop eq 0
            let const.gdirect = $devval
          end
        else
          set ptran = "$curplot"
          if $isop eq 0
            let const.gtran = $devval
          end
        end
        remcirc
      end

* what is compared in the plot of this analysis, and the vector that must
* not be 0
      set ots_vecs = ( none )
      set ots_main = none
      if $isop eq 0
        set ots_vecs = ( out b )
        set ots_main = out
      end
      strcmp same "$an" "ac"
      if $same eq 0
        set ots_vecs = ( frequency out b )
        set ots_main = out
      end
      strcmp same "$an" "noise"
      if $same eq 0
        set ots_vecs = ( onoise_total inoise_total )
        set ots_main = onoise_total
      end
      strcmp same "$an" "tf"
      if $same eq 0
        set ots_vecs = ( Transfer_function vin#Input_impedance )
        set ots_main = Transfer_function
      end
      strcmp same "$an" "sens"
      if $same eq 0
        set ots_vecs = ( vin rc )
        set ots_main = vin
      end
      strcmp same "$an" "disto"
      if $same eq 0
        set ots_vecs = ( frequency out )
        set ots_main = out
      end
      strcmp same "$an" "stb"
      if $same eq 0
        set ots_vecs = ( frequency loopgain )
        set ots_main = loopgain
      end

      set ots_what = "$dev, $solver, $an"
      set ots_pdirect = "$pdirect"
      set ots_ptran = "$ptran"
      set ots_bound = 1e-4
      source optran-smallsignal-compare.sp

* the conductance that the device keeps
      if $isop eq 0
        if not (0 < const.gdirect)
          echo "ERROR: $dev, $solver, op: $devval is $&const.gdirect behind the operating point that was found directly"
          quit 1
        end
        let const.c = 0
        let const.c = (abs(const.gtran - const.gdirect) / abs(const.gdirect)) lt 1e-4
        if not (0.5 < const.c)
          echo "ERROR: $dev, $solver, op: $devval is $&const.gtran behind the operating point of the transient method and $&const.gdirect behind the one that was found directly"
          quit 1
        end
      end

      destroy all
    end
  end
end
shell rm -f ots_msg.txt

* the analyses and the comparisons are counted: a loop that was left
* early fails here
if not (abs(const.ots_ran - 112) < 0.5)
  echo "ERROR: $&const.ots_ran of the 112 analyses (four devices, two solvers, seven analyses, two arms) were done"
  quit 1
end
if not (abs(const.ots_compared - 56) < 0.5)
  echo "ERROR: $&const.ots_compared of the 56 comparisons (four devices, two solvers, seven analyses) were made"
  quit 1
end

echo "INFO: behind an operating point that the transient method found, op, ac, noise, tf, sens, disto and stb have the values they have behind one that was found directly, with a diode, a bipolar transistor, a JFET and a MOS transistor, with Sparse and with KLU"
quit 0
