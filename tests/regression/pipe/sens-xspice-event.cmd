* A sensitivity analysis solves the event-driven part of a circuit too
*
* The operating point of a circuit with event-driven instances of XSPICE
* is found by EVTop(), which takes the analog and the event-driven
* solution in turn until no event-driven output changes; an operating
* point, an ac and a transient analysis call it. The sensitivity analysis
* (sens_sens() in src/spicelib/analysis/cktsens.c) called CKTop(), the
* analog solution alone: every event-driven node was at the value that
* the setup of the analysis gives it, 0, and an analog node that a bridge
* drives from such a node was at the voltage of a 0.
*
* sens-xspice-event.cir: v(b) = 3 V is a 0 for the bridge aadc, the
* inverter makes a 1 of it and the bridge adac has 5 V at q. Behind q
* the divider rq3 = rq4 = 1 kOhm with the output q3, and, through an ac
* source of 1 V, rq1 = 1 kOhm to the diode d1 with cq = 1 uF beside it,
* with the output q2: the diode carries 4.3 mA and has 0.17 S. With q at
* 0 V the divider has no voltage, and the diode no current. Beside that
* the multiplier and the high-pass of sens-xspice-mult.cir, with the
* output out.
*
* Each value is held against two analyses with the parameter 1e-4 of it
* above and below, to 1e-5 of the value (the analysis moves a parameter
* by 1e-6 of it to one side). cq and rl carry no direct current, so the
* operating point is the same in the two.
*
*   A. A first 'sens v(q3) rq3 rq4': rq3 is negative, and both are what
*      two operating points give.
*   B. A first 'sens v(q2) cq ac lin 3 100 1000', in a circuit that is
*      read anew: what two ac analyses give.
*   C. A first 'sens v(out) rl ac lin 3 100 1000', in a circuit that is
*      read anew: a positive real part, and what two ac analyses give.
*   D. Behind these an operating point analysis has the 5 V at q and
*      the 2.5 V at q3 that it had before them.
*   E. 'eprint nbd' behind the analysis of A prints the 1 of that node
*      at the operating point: the analysis saves the event-driven nodes
*      as an operating point analysis does.
*
* It fails in A on a ngspice whose sensitivity analysis does not solve
* the event-driven part: rq3 and rq4 have 0 where -1.25e-3 and 1.25e-3
* are right. With A cut out it fails in B: cq has (4.1e+05, 2.0e+05) at
* 100 Hz, the value with a diode that carries no current, where
* (0.17, 22.4) is right. And in E, where the process ends with a
* segmentation fault: nothing is saved for the nodes, and eprint reads
* what is saved.
*
* Each part runs with KLU and with Sparse.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first. Each number that a check reads is seeded
* with a value that fails, and each check passes on a comparison that a
* number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 1
let s = 1
let vq = 0
let vq3 = 0
let n = -1

* tests/bin/spinit, which the pipe suite uses, loads no code models, so
* the two that are needed are loaded here from the build tree. The tests
* run with the build directory tests/regression/pipe as working
* directory, so the .cm files sit three levels up. Not to find one is a
* failure: the test is run in a build with XSPICE only (Makefile.am), so
* the files exist.
set cmdir = "../../../src/xspice/icm"
set silent_fileio
let have_cm = 0
fopen fh "$cmdir/analog/analog.cm"
if $fh >= 0
  fclose $fh
  let have_cm = have_cm + 1
end
fopen fh "$cmdir/digital/digital.cm"
if $fh >= 0
  fclose $fh
  let have_cm = have_cm + 1
end
unset silent_fileio
if have_cm < 2
  echo "ERROR: there is no analog.cm or no digital.cm under $cmdir"
  quit 1
end
codemodel $cmdir/analog/analog.cm
codemodel $cmdir/digital/digital.cm

foreach solver klu sparse
* --- the operating point, and what two operating points give for rq3, rq4
  source sens-xspice-event.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.vq = 0
  let const.vq = v(q)
  let const.vq3 = 0
  let const.vq3 = v(q3)
  if not (abs(const.vq / 5 - 1) + abs(const.vq3 / 2.5 - 1) < 1e-9)
    echo "ERROR: $solver: expected 5 V at q and 2.5 V at q3 at the operating point (it has $&const.vq and $&const.vq3)"
    quit 1
  end
  alter rq3 = 1000.1
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rq3 above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rq3 = 999.9
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rq3 below left no plot"
    quit 1
  end
  let const.want_rq3 = 0
  let const.want_rq3 = ({$pa}.v(q3) - v(q3)) / 0.2
  alter rq3 = 1000
  alter rq4 = 1000.1
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rq4 above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rq4 = 999.9
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rq4 below left no plot"
    quit 1
  end
  let const.want_rq4 = 0
  let const.want_rq4 = ({$pa}.v(q3) - v(q3)) / 0.2
  alter rq4 = 1000
  let const.c = 1
  let const.c = abs(const.want_rq3 / -1.25e-3 - 1) + abs(const.want_rq4 / 1.25e-3 - 1)
  if not (const.c < 1e-6)
    echo "ERROR: $solver: expected -1.25e-3 and 1.25e-3 from two operating points each for rq3 and rq4 (they give $&const.want_rq3 and $&const.want_rq4)"
    quit 1
  end

* --- what two ac analyses give for cq and for rl
  alter cq = 1.0001u
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with cq above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter cq = 0.9999u
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with cq below left no plot"
    quit 1
  end
  set plot_cq = "$curplot"
  let want = ({$pa}.v(q2) - v(q2)) / 0.0002u
  alter cq = 1u
  alter rl = 1000.1
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with rl above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rl = 999.9
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with rl below left no plot"
    quit 1
  end
  set plot_rl = "$curplot"
  let want = ({$pa}.v(out) - v(out)) / 0.2
  alter rl = 1000

* --- A. the DC form in a first analysis
  source sens-xspice-event.cir
  option $solver
  set before = "$curplot"
  sens v(q3) rq3 rq4
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the first sensitivity analysis left no plot"
    quit 1
  end
  let const.s = 1
  let const.s = rq3
  if not (const.s < 0)
    print rq3 rq4
    echo "ERROR: A, $solver: the value of a first sens v(q3) for rq3 is not negative (it is $&const.s): the bridge adac has not the 5 V of its 1 at q"
    quit 1
  end
  let const.c = 1
  let const.c = abs(rq3 / const.want_rq3 - 1) + abs(rq4 / const.want_rq4 - 1)
  if not (const.c < 1e-5)
    print rq3 rq4
    echo "ERROR: A, $solver: a first sens v(q3) has not what two operating points give for rq3 and rq4, $&const.want_rq3 and $&const.want_rq4, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- E. the event-driven nodes behind the analysis
  eprint nbd >& sxs_evt.txt
  let const.n = 0
  set n1 = 1
  fopen f1 sxs_evt.txt r
  while $n1 >= 0
    set ln = "none"
    fread ln $f1 n1
    if $n1 >= 0
      strstr pos "$ln" "1s"
      if $pos >= 0
        let const.n = const.n + 1
      end
    end
  end
  fclose $f1
  if not (0.5 < const.n)
    echo "ERROR: E, $solver: eprint nbd behind sens v(q3) does not print the 1 that the node nbd has at the operating point"
    quit 1
  end

* --- B. the ac form in a first analysis: the diode behind the bridge
  source sens-xspice-event.cir
  option $solver
  set before = "$curplot"
  sens v(q2) cq ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the first ac sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(cq - {$plot_cq}.want) / abs({$plot_cq}.want)) + abs(length(cq) - 3)
  if not (const.c < 1e-5)
    print cq {$plot_cq}.want
    echo "ERROR: B, $solver: a first sens v(q2) ac has not what two ac analyses give for cq at each of three frequencies, to 1e-5 of it (off by $&const.c): the diode is not the one that the 5 V of the bridge adac bias"
    quit 1
  end

* --- C. the ac form in a first analysis: the multiplier beside it
  source sens-xspice-event.cir
  option $solver
  set before = "$curplot"
  sens v(out) rl ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the first ac sensitivity analysis for rl left no plot"
    quit 1
  end
  let const.s = -1
  let const.s = vecmin(real(rl))
  if not (const.s > 0)
    print rl {$plot_rl}.want
    echo "ERROR: C, $solver: in a first sens v(out) ac the value for rl has a real part that is not positive at each of the three frequencies (the least is $&const.s)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(rl - {$plot_rl}.want) / abs({$plot_rl}.want)) + abs(length(rl) - 3)
  if not (const.c < 1e-5)
    print rl {$plot_rl}.want
    echo "ERROR: C, $solver: a first sens v(out) ac has not what two ac analyses give for rl at each of three frequencies, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- D. an operating point behind the analyses
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the operating point analysis behind sens ... ac left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(q) / const.vq - 1) + abs(v(q3) / const.vq3 - 1)
  if not (const.c < 1e-12)
    print v(q) v(q3)
    echo "ERROR: D, $solver: behind sens ... ac an operating point analysis has not the v(q) and the v(q3) of the one before it (off by $&const.c)"
    quit 1
  end
end

echo "INFO: a sensitivity analysis, dc and ac, has the event-driven part of a circuit as its operating point has it"
quit 0
