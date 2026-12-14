* A circuit that comes to the transient method by itself, one whose
* matrix is singular at the operating point, the option bypass, a source
* with a pulse, and the transient analysis behind an operating point of
* the transient method
*
* optran-smallsignal.cmd has what this is about: where the transient that
* seeks an operating point ends, the devices are loaded once more as the
* last iteration of an operating point loads them, and the matrix is
* factored (op_reload() in src/spicelib/analysis/cktop.c). The stage here
* is a bipolar transistor with 1 kOhm at its base and at its collector c
* and 10 pF at the collector.
*
*   itself    No 'optran' command. With Sparse the stage has a node, mid,
*             that only a capacitor holds: the iteration, gmin stepping
*             and source stepping end with "singular matrix", and the
*             transient finds the operating point. Its ac analysis is
*             that of the stage without that node. With KLU the stage has
*             a gain and an s_xfer code model behind its collector, the
*             circuit of issue 0113: source stepping fails with KLU and
*             succeeds with Sparse, and the ac analysis with KLU is that
*             with Sparse. This arm needs XSPICE and is left out without
*             it.
*   singular  The stage with the node mid behind 'optran 0 0 0 100n 10u
*             0'. No method has left a conductance on the diagonal of the
*             matrix, and the matrix of the operating point is singular:
*             it is factored with gmin on its diagonal. tf, sens and ac
*             are those of the stage without that node, found directly.
*   nogmin    The same with 'option gmin=0' in both arms: the option has
*             no conductance for the diagonal. The operating point of
*             the transient method stands all the same, for an ac and a
*             transient analysis, which do not solve with that matrix,
*             and for tf and sens, which do: the matrix is factored with
*             1e-12 S, the default of gmin, on its diagonal, and a
*             warning says so, once for each operating point ("the
*             matrix of the operating point is singular"). tf, sens, ac
*             and tran are those of the stage without that node. In no
*             other arm of this file is that warning written.
*   bypass    The stage with 'option bypass=1', directly and behind
*             'optran 0 0 0 100n 10u 0'. A device that bypasses its
*             evaluation loads what it kept, so the load behind the
*             transient is done without bypass. With 'option reltol=1e-6'
*             beside it: with the default the two operating points are
*             7.5e-5 apart in the ac analysis, with it 1.2e-8.
*   pulse     The source of the stage has a pulse beside its dc value.
*             The sensitivity analysis loads the devices in the mode the
*             operating point has left: in that of an operating point the
*             source has its dc value, to which the output is sensitive,
*             and in that of a transient it has the pulse, and the
*             sensitivity to the source is 0.
*   tran      A transient analysis of the stage, directly and behind
*             'optran 0 0 0 100n 10u 0': as many rows, and the same
*             values. The devices are loaded in the mode of the operating
*             point that was asked for, here that of a transient
*             analysis. The conductance gpi of the transistor is saved
*             with the nodes: its row at time 0 is what the operating
*             point left in the device.
*
* Each arm is run on a circuit that is built anew. What the analysis
* writes for the user goes into ots_msg.txt, and "Transient op finished
* successfully" is counted there: once where the transient method is to
* be used, and not at all in the arm it is compared with
* (optran-smallsignal-ran.sp). Then the two plots are compared, vector by
* vector and row by row (optran-smallsignal-compare.sp): within 1e-4, the
* transient analysis within 1e-6. The two arms are within 8e-8 of each
* other, in the transient analysis the nodes within 3e-9; in every part
* they were 0.18 to 1 apart.
*
* It fails on a ngspice that leaves the devices as the last time step of
* the transient loaded them: "itself, sparse: c behind the operating
* point of the transient method is not within 0.0001 ..." at the first
* comparison. And on one that takes the operating point of the transient
* method for failed where gmin is 0 and the matrix is singular: "nogmin,
* sparse, optran: tf left no plot of its own ...".
*
* Every check is fail-fast with 'quit 1'. The analyses and the
* comparisons are counted.

set prompt = ""
set num_threads = 1
let ots_ran = 0
let ots_compared = 0
let want_ran = 1e9
let want_compared = 1e9
let rows = -1

* The code models of the arm with KLU. tests/bin/spinit, which the pipe
* suite uses, loads none, so the one that is needed is loaded from the
* build tree: the tests run with the build directory
* tests/regression/pipe as working directory, in a build in the source
* tree and in one outside it, so the .cm files sit three levels up. Not to
* find it in a build with XSPICE is a failure, not a skip.
let have_xspice = 0
if $?xspice_enabled
  let have_xspice = 1
end
if have_xspice > 0.5
  set cmdir = "../../../src/xspice/icm"
  set silent_fileio
  let have_cm = 0
  fopen fh "$cmdir/analog/analog.cm"
  if $fh >= 0
    fclose $fh
    let have_cm = 1
  end
  unset silent_fileio
  if have_cm < 1
    echo "ERROR: XSPICE is enabled but there is no analog.cm under $cmdir"
    quit 1
  end
  codemodel $cmdir/analog/analog.cm
end

* --- itself, Sparse: a node that only a capacitor holds
foreach arm direct itself
  circbyline optran, by itself: a node that only a capacitor holds, $arm
  circbyline vcc vcc 0 dc 5
  circbyline vin in 0 dc 0.7 ac 1
  circbyline rb in b 1k
  circbyline rc vcc c 1k
  circbyline cl c 0 10p
  circbyline q1 c b 0 qmod
  circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
  strcmp isdirect "$arm" "direct"
  set ots_want = 0
  if $isdirect ne 0
    circbyline cf mid 0 1p
    set ots_want = 1
  end
  circbyline .end
  option sparse
  set ots_last = "$curplot"
  shell rm -f ots_msg.txt
  ac dec 2 2k 2meg >& ots_msg.txt
  set ots_what = "itself, sparse, $arm"
  set ots_kind = ac
  source optran-smallsignal-ran.sp
  if $isdirect eq 0
    set ots_pdirect = "$curplot"
  else
    set ots_ptran = "$curplot"
  end
  remcirc
end
set ots_what = "itself, sparse"
set ots_vecs = ( frequency c b )
set ots_main = c
set ots_bound = 1e-4
source optran-smallsignal-compare.sp
destroy all

* --- itself, KLU: the stage with two code models, against Sparse
if have_xspice > 0.5
  foreach solver sparse klu
    circbyline optran, by itself: two code models, $solver
    circbyline vcc vcc 0 dc 5
    circbyline vin in 0 dc 0.7 ac 1
    circbyline rb in b 1k
    circbyline rc vcc c 1k
    circbyline cl c 0 10p
    circbyline q1 c b 0 qmod
    circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
    circbyline a1 c g1 gblk
    circbyline .model gblk gain(gain=2.0)
    circbyline rg1 g1 0 1k
    circbyline a2 %vd(g1 0) %vd(s1 0) sblk
    circbyline .model sblk s_xfer(num_coeff=[1] den_coeff=[1e-6 1] gain=1)
    circbyline rs1 s1 0 1k
    circbyline .end
    option $solver
    strcmp issparse "$solver" "sparse"
    set ots_want = 0
    if $issparse ne 0
      set ots_want = 1
    end
    set ots_last = "$curplot"
    shell rm -f ots_msg.txt
    ac dec 2 2k 2meg >& ots_msg.txt
    set ots_what = "itself, two code models, $solver"
    set ots_kind = ac
    source optran-smallsignal-ran.sp
    if $issparse eq 0
      set ots_pdirect = "$curplot"
    else
      set ots_ptran = "$curplot"
    end
    remcirc
  end
  set ots_what = "itself, two code models, klu against sparse"
  set ots_vecs = ( frequency c b g1 s1 )
  set ots_main = c
  set ots_bound = 1e-4
  source optran-smallsignal-compare.sp
  destroy all
end

* --- singular, nogmin, bypass, pulse, tran: behind the command, against
* the stage alone
foreach part singular nogmin bypass pulse tran
  strcmp issingular "$part" "singular"
  strcmp isnogmin "$part" "nogmin"
  strcmp isbypass "$part" "bypass"
  strcmp ispulse "$part" "pulse"
  strcmp istran "$part" "tran"
  set list = ( ac )
  set hasmid = 0
  if $issingular eq 0
    set list = ( tf sens ac )
    set hasmid = 1
  end
  if $isnogmin eq 0
    set list = ( tf sens ac tran )
    set hasmid = 1
  end
  if $ispulse eq 0
    set list = ( sens )
  end
  if $istran eq 0
    set list = ( tran )
  end

  foreach solver sparse klu
    foreach an $list
      foreach arm direct optran
        strcmp isdirect "$arm" "direct"
        circbyline optran, $part: $solver, $an, $arm
        circbyline vcc vcc 0 dc 5
        if $ispulse eq 0
          circbyline vin in 0 dc 0.7 ac 1 pulse(0.7 0.9 1u 10n 10n 1u 4u)
        else
          circbyline vin in 0 dc 0.7 ac 1
        end
        circbyline rb in b 1k
        circbyline rc vcc c 1k
        circbyline cl c 0 10p
        circbyline q1 c b 0 qmod
        circbyline .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
        if $hasmid eq 1
          if $isdirect ne 0
            circbyline cf mid 0 1p
          end
        end
        circbyline .end
        option $solver
        if $isnogmin eq 0
          option gmin=0
        end
        if $isbypass eq 0
          option bypass=1
          option reltol=1e-6
        end
        if $istran eq 0
          save all @q1[gpi]
        end
        set ots_want = 0
        set ots_sing = 0
        if $isdirect ne 0
          optran 0 0 0 100n 10u 0
          set ots_want = 1
          if $isnogmin eq 0
            set ots_sing = 1
          end
        end

        set ots_last = "$curplot"
        set did = 0
        shell rm -f ots_msg.txt
        strcmp same "$an" "ac"
        if $same eq 0
          ac dec 2 2k 2meg >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "tf"
        if $same eq 0
          tf v(c) vin >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "sens"
        if $same eq 0
          sens v(c) >& ots_msg.txt
          set did = 1
        end
        strcmp same "$an" "tran"
        if $same eq 0
          tran 10n 1u >& ots_msg.txt
          set did = 1
        end
        if $did ne 1
          echo "ERROR: $part, $solver, $arm: this test has no command for the analysis $an"
          quit 1
        end
        set ots_what = "$part, $solver, $arm"
        set ots_kind = $an
        source optran-smallsignal-ran.sp
        if $istran eq 0
          let gpi = @q1[gpi]
          let const.rows = -1
          let const.rows = length(gpi) - length(time)
          if not (abs(const.rows) < 0.5)
            echo "ERROR: $part, $solver, $arm: the conductance gpi was not saved with the rows of the transient analysis"
            quit 1
          end
        end
        if $isdirect eq 0
          set ots_pdirect = "$curplot"
        else
          set ots_ptran = "$curplot"
        end
        remcirc
      end

      set ots_vecs = ( none )
      set ots_main = none
      set ots_bound = 1e-4
      strcmp same "$an" "ac"
      if $same eq 0
        set ots_vecs = ( frequency c b )
        set ots_main = c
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
      strcmp same "$an" "tran"
      if $same eq 0
        set ots_vecs = ( time c b )
        if $istran eq 0
          set ots_vecs = ( time c b gpi )
        end
        set ots_main = c
        set ots_bound = 1e-6
      end
      set ots_what = "$part, $solver, $an"
      source optran-smallsignal-compare.sp
      destroy all
    end
  end
end
shell rm -f ots_msg.txt

* the analyses and the comparisons are counted: a loop that was left
* early fails here
let const.want_ran = 42 + 2 * const.have_xspice
let const.want_compared = 21 + const.have_xspice
if not (abs(const.ots_ran - const.want_ran) < 0.5)
  echo "ERROR: $&const.ots_ran of the $&const.want_ran analyses were done"
  quit 1
end
if not (abs(const.ots_compared - const.want_compared) < 0.5)
  echo "ERROR: $&const.ots_compared of the $&const.want_compared comparisons were made"
  quit 1
end

echo "INFO: a circuit that comes to the transient method by itself has the ac analysis it has behind an operating point that was found directly; so have tf, sens and ac where the matrix of the operating point is singular, and tf, sens, ac and tran where gmin is 0 besides, and ac with the option bypass, and the sensitivity to a source with a pulse; a transient analysis behind an operating point of the transient method has the rows of one behind an operating point that was found directly"
quit 0
