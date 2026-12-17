* A sensitivity analysis tells the code models of XSPICE which analysis runs
*
* One routine loads a code model in every analysis (MIFload() in
* src/xspice/mif/mifload.c). It reads in g_mif_info.circuit.anal_type what
* it is to load: in a DC analysis the outputs of the model and their
* partial derivatives, with the constant part of the linearised model in
* the right-hand side; in an ac analysis the ac gains and nothing else,
* from the inputs that its last DC load has left. Each analysis sets that
* variable for its operating point and for its sweep. The sensitivity
* analysis (sens_sens() in src/spicelib/analysis/cktsens.c) did not: it
* ran with what the analysis before it had left, and behind 'source' that
* is a DC analysis.
*
*   - In the frequency pass of a first 'sens ... ac', and of one behind an
*     op or a tran, a code model was loaded as in a DC analysis: the
*     constant part of the linearised model was a source of the
*     small-signal circuit. A multiplier with 2 V and 3 V at its inputs
*     has 6 - 3 * 2 - 2 * 3 = -6 V of it, beside the 3 V that an ac
*     source of 1 V at the first input makes: -3 V where 3 V is right,
*     and every value of the plot with the wrong sign. With 5 V at that
*     input it is -12 V: four times the value, with the wrong sign.
*   - Behind an ac or a noise analysis the operating point of the
*     analysis was solved with the code models as in an ac analysis: the
*     multiplier had 3 * 2 + 2 * 3 = 12 V at its output, and the DC form
*     of the analysis had twice the value.
*   - Behind a tran that operating point was solved with the code models
*     as in a transient analysis: a model that integrates, a transfer
*     function in s, did so there, and no operating point was found.
*
* sens-xspice-mult.cir: the multiplier a1 with v(m) = v(a) v(b), behind it
* rs = 1 kOhm, co = 1 uF and rl = 1 kOhm, a high-pass with the output
* out, and beside it rd = 1 kOhm and re = 3 kOhm, a divider with the
* output d. Each value is held against two analyses with the parameter
* 1e-4 of it above and below, to 1e-5 of the value: the analysis moves a
* parameter by 1e-6 of it to one side, so what it has for a resistance
* is the derivative over 1 + 1e-6.
*
*   A. A first 'sens v(out) rl rs co ac lin 3 100 1000', right behind
*      'source': rl has a positive real part at each frequency, and rl
*      and co are what two ac analyses give.
*   B. The same behind a tran, in a circuit that is read anew.
*   C. The same with 5 V at the first input, in a first analysis: the
*      small-signal circuit does not depend on that voltage.
*   D. 'sens v(d) rd re' behind an ac analysis: rd is negative, and rd
*      and re are what two operating points give.
*   E. What was right and has to stay: 'sens v(d) rd re' in a first
*      analysis, and 'sens ... ac' behind an ac analysis.
*   F. A code model that is linear, sens-xspice-gain.cir: a gain block
*      with a current output that feeds a diode, 500 Ohm (r1) and 100 nF
*      behind the diode. 'sens v(y) r1 ac lin 3 1k 10k' in a first
*      analysis and behind an ac analysis, to 1e-3 of what two ac
*      analyses give: r1 carries the current of the diode, and what it
*      does to the operating point, 0.03 per cent here, is not in the
*      value of the analysis.
*   G. What the analysis leaves the code models told, a DC analysis,
*      seen by a tf, which does not say it for itself and solves an
*      operating point. sens-xspice-states.cir: the gain block with an
*      offset of 1 mA at its output, and the diode behind it, which
*      carries 2.6 mA with the offset and 1.7 mA without. 'tf v(y) v1'
*      behind an ac analysis and 'sens v(y) r1 ac lin 3 1k 10k' has the
*      transfer function of a first tf, 0.45373, to 1e-9 of it.
*   H. A code model that integrates, behind a tran, which leaves the
*      code models told a transient analysis. sens-xspice-sxfer.cir: a
*      transfer function in s, 1 / (1 + 1e-4 s), with 2 V at its input
*      and at its output, and the high-pass and the divider behind it.
*      'sens v(d) rd re' and 'sens v(out) rl ac lin 3 100 1000', each
*      behind a tran in a circuit that is read anew, leave a plot: rd
*      is what two operating points give and rl what two ac analyses
*      give. Told a transient analysis at the operating point of the
*      sensitivity analysis, the model integrated there, and no
*      operating point was found.
*
* It fails in A on a ngspice whose sensitivity analysis does not set the
* variable: rl has (-8.2e-4, -2.8e-4) at 100 Hz where (8.2e-4, 2.8e-4) is
* right. With A to C cut out it fails in D: rd has -2.25e-3 where
* -1.125e-3 is right. With A to D cut out it fails in G, on a ngspice
* whose sensitivity analysis leaves the variable as it finds it: the tf
* has 0.45329, the value without the offset. (So has a tf right behind
* an ac analysis, before and now: tfanal.c does not set the variable.
* That is not held here.) With A to G cut out it fails in H: the
* analysis ends with "Timestep too small" and leaves no plot.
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
let s = -1
let tf1 = 0

* tests/bin/spinit, which the pipe suite uses, loads no code models, so
* the one that is needed is loaded here from the build tree. The tests run
* with the build directory tests/regression/pipe as working directory, so
* the .cm files sit three levels up. Not to find it is a failure: the
* test is run in a build with XSPICE only (Makefile.am), so the file
* exists.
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
  echo "ERROR: there is no analog.cm under $cmdir"
  quit 1
end
codemodel $cmdir/analog/analog.cm

foreach solver klu sparse
* --- A. the first analysis of the circuit
  source sens-xspice-mult.cir
  option $solver
  set before = "$curplot"
  sens v(out) rl rs co ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the first ac sensitivity analysis left no plot"
    quit 1
  end
  set plot_first = "$curplot"

* --- what two ac analyses give for rl and for co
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

  alter co = 1.0001u
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with co above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter co = 0.9999u
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with co below left no plot"
    quit 1
  end
  set plot_co = "$curplot"
  let want = ({$pa}.v(out) - v(out)) / 0.0002u
  alter co = 1u

* two ac analyses themselves, against the value by hand at 100 Hz:
* 3 (rs + zc) / (rs + rl + zc)^2 with zc = 1 / (j w co)
  let const.c = 1
  let const.c = abs({$plot_rl}.want[0] / (8.1529706e-04 + j(2.8336904e-04)) - 1) + abs(length({$plot_rl}.want) - 3)
  if not (const.c < 1e-6)
    print {$plot_rl}.want
    echo "ERROR: $solver: expected (8.1529706e-04, 2.8336904e-04) at 100 Hz from two ac analyses with rl 0.1 Ohm above and below (off by $&const.c of it)"
    quit 1
  end

  let const.s = -1
  let const.s = vecmin(real({$plot_first}.rl))
  if not (const.s > 0)
    print {$plot_first}.rl {$plot_rl}.want
    echo "ERROR: A, $solver: in a first sens ... ac the value for rl has a real part that is not positive at each of the three frequencies (the least is $&const.s)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs({$plot_first}.rl - {$plot_rl}.want) / abs({$plot_rl}.want)) + vecmax(abs({$plot_first}.co - {$plot_co}.want) / abs({$plot_co}.want)) + abs(length({$plot_first}.rl) - 3)
  if not (const.c < 1e-5)
    print {$plot_first}.rl {$plot_rl}.want {$plot_first}.co {$plot_co}.want
    echo "ERROR: A, $solver: a first sens ... ac has not what two ac analyses give for rl and co, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- E. behind the ac analyses, in the same circuit
  set before = "$curplot"
  sens v(out) rl rs co ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the ac sensitivity analysis behind an ac analysis left no plot"
    quit 1
  end
  let const.s = -1
  let const.s = vecmin(real(rl))
  let const.c = 1
  let const.c = vecmax(abs(rl - {$plot_rl}.want) / abs({$plot_rl}.want)) + vecmax(abs(co - {$plot_co}.want) / abs({$plot_co}.want)) + abs(length(rl) - 3)
  if not (const.s > 0)
    print rl {$plot_rl}.want
    echo "ERROR: E, $solver: behind an ac analysis the value of sens ... ac for rl has a real part that is not positive (the least is $&const.s)"
    quit 1
  end
  if not (const.c < 1e-5)
    print rl {$plot_rl}.want co {$plot_co}.want
    echo "ERROR: E, $solver: behind an ac analysis sens ... ac has not what two ac analyses give for rl and co, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- B. behind a tran, in a circuit that is read anew
  source sens-xspice-mult.cir
  option $solver
  set before = "$curplot"
  tran 1u 10u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the transient analysis left no plot"
    quit 1
  end
  set before = "$curplot"
  sens v(out) rl rs co ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the ac sensitivity analysis behind a tran left no plot"
    quit 1
  end
  let const.s = -1
  let const.s = vecmin(real(rl))
  let const.c = 1
  let const.c = vecmax(abs(rl - {$plot_rl}.want) / abs({$plot_rl}.want)) + vecmax(abs(co - {$plot_co}.want) / abs({$plot_co}.want)) + abs(length(rl) - 3)
  if not (const.s > 0)
    print rl {$plot_rl}.want
    echo "ERROR: B, $solver: behind a tran the value of sens ... ac for rl has a real part that is not positive at each of the three frequencies (the least is $&const.s)"
    quit 1
  end
  if not (const.c < 1e-5)
    print rl {$plot_rl}.want co {$plot_co}.want
    echo "ERROR: B, $solver: behind a tran sens ... ac has not what two ac analyses give for rl and co, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- C. 5 V at the first input, in a first analysis
  source sens-xspice-mult.cir
  option $solver
  alter v1 dc = 5
  set before = "$curplot"
  sens v(out) rl rs co ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the ac sensitivity analysis with 5 V at the first input left no plot"
    quit 1
  end
  let const.s = -1
  let const.s = vecmin(real(rl))
  let const.c = 1
  let const.c = vecmax(abs(rl - {$plot_rl}.want) / abs({$plot_rl}.want)) + vecmax(abs(co - {$plot_co}.want) / abs({$plot_co}.want)) + abs(length(rl) - 3)
  if not (const.s > 0)
    print rl {$plot_rl}.want
    echo "ERROR: C, $solver: with 5 V at the first input the value of a first sens ... ac for rl has a real part that is not positive (the least is $&const.s)"
    quit 1
  end
  if not (const.c < 1e-5)
    print rl {$plot_rl}.want co {$plot_co}.want
    echo "ERROR: C, $solver: with 5 V at the first input a first sens ... ac has not what two ac analyses give for rl and co, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- E. the DC form in a first analysis
  source sens-xspice-mult.cir
  option $solver
  set before = "$curplot"
  sens v(d) rd re
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the first sensitivity analysis left no plot"
    quit 1
  end
  set plot_dc = "$curplot"

* --- what two operating points give for rd and for re
  alter rd = 1000.1
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rd above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rd = 999.9
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rd below left no plot"
    quit 1
  end
  let const.want_rd = 0
  let const.want_rd = ({$pa}.v(d) - v(d)) / 0.2
  alter rd = 1000
  alter re = 3000.3
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with re above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter re = 2999.7
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with re below left no plot"
    quit 1
  end
  let const.want_re = 0
  let const.want_re = ({$pa}.v(d) - v(d)) / 0.6
  alter re = 3000

* two operating points themselves: -6 re / (rd + re)^2 and 6 rd / (rd + re)^2
  let const.c = 1
  let const.c = abs(const.want_rd / -1.125e-3 - 1) + abs(const.want_re / 3.75e-4 - 1)
  if not (const.c < 1e-6)
    echo "ERROR: $solver: expected -1.125e-3 and 3.75e-4 from two operating points each for rd and re (they give $&const.want_rd and $&const.want_re)"
    quit 1
  end

  let const.c = 1
  let const.c = abs({$plot_dc}.rd / const.want_rd - 1) + abs({$plot_dc}.re / const.want_re - 1)
  if not (const.c < 1e-5)
    print {$plot_dc}.rd {$plot_dc}.re
    echo "ERROR: E, $solver: a first sens v(d) has not what two operating points give for rd and re, $&const.want_rd and $&const.want_re, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- D. the DC form behind an ac analysis, in a circuit that is read anew
  source sens-xspice-mult.cir
  option $solver
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the ac analysis left no plot"
    quit 1
  end
  set before = "$curplot"
  sens v(d) rd re
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the sensitivity analysis behind an ac analysis left no plot"
    quit 1
  end
  let const.s = 1
  let const.s = rd
  if not (const.s < 0)
    print rd re
    echo "ERROR: D, $solver: behind an ac analysis the value of sens v(d) for rd is not negative (it is $&const.s)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(rd / const.want_rd - 1) + abs(re / const.want_re - 1)
  if not (const.c < 1e-5)
    print rd re
    echo "ERROR: D, $solver: behind an ac analysis sens v(d) has not what two operating points give for rd and re, $&const.want_rd and $&const.want_re, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- F. a code model that is linear
  source sens-xspice-gain.cir
  option $solver
  set before = "$curplot"
  sens v(y) r1 ac lin 3 1k 10k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the first ac sensitivity analysis of the gain block left no plot"
    quit 1
  end
  set plot_first = "$curplot"
  alter r1 = 500.05
  set before = "$curplot"
  ac lin 3 1k 10k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the ac analysis with r1 above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter r1 = 499.95
  set before = "$curplot"
  ac lin 3 1k 10k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the ac analysis with r1 below left no plot"
    quit 1
  end
  set plot_r1 = "$curplot"
  let want = ({$pa}.v(y) - v(y)) / 0.1
  alter r1 = 500
  let const.c = 1
  let const.c = vecmax(abs({$plot_first}.r1 - want) / abs(want)) + abs(length({$plot_first}.r1) - 3)
  if not (const.c < 1e-3)
    print {$plot_first}.r1 want
    echo "ERROR: F, $solver: a first sens ... ac of the gain block has not what two ac analyses give for r1, to 1e-3 of it (off by $&const.c)"
    quit 1
  end
  set before = "$curplot"
  sens v(y) r1 ac lin 3 1k 10k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: F, $solver: the ac sensitivity analysis of the gain block behind an ac analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(r1 - {$plot_r1}.want) / abs({$plot_r1}.want)) + abs(length(r1) - 3)
  if not (const.c < 1e-3)
    print r1 {$plot_r1}.want
    echo "ERROR: F, $solver: behind an ac analysis sens ... ac of the gain block has not what two ac analyses give for r1, to 1e-3 of it (off by $&const.c)"
    quit 1
  end

* --- G. what the analysis leaves the code models told
  source sens-xspice-states.cir
  option $solver
  set before = "$curplot"
  tf v(y) v1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, $solver: the first tf left no plot"
    quit 1
  end
  let const.tf1 = 0
  let const.tf1 = transfer_function
  if not (abs(const.tf1 / 0.45373 - 1) < 1e-4)
    echo "ERROR: G, $solver: expected a transfer function of 0.45373 from v1 to v(y) in a first tf (it has $&const.tf1)"
    quit 1
  end
  source sens-xspice-states.cir
  option $solver
  set before = "$curplot"
  ac lin 3 1k 10k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, $solver: the ac analysis left no plot"
    quit 1
  end
  set before = "$curplot"
  sens v(y) r1 ac lin 3 1k 10k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  set before = "$curplot"
  tf v(y) v1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, $solver: the tf behind sens ... ac left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(transfer_function / const.tf1 - 1)
  if not (const.c < 1e-9)
    let const.s = transfer_function
    echo "ERROR: G, $solver: behind an ac analysis and sens ... ac a tf has the transfer function $&const.s, not the $&const.tf1 of a first tf: the analysis has left the code models told an ac analysis"
    quit 1
  end

* --- H. a code model that integrates: what two operating points give
* for rd, -2 re / (rd + re)^2
  source sens-xspice-sxfer.cir
  option $solver
  alter rd = 1000.1
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the operating point analysis with rd above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rd = 999.9
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the operating point analysis with rd below left no plot"
    quit 1
  end
  let const.want_rd = 0
  let const.want_rd = ({$pa}.v(d) - v(d)) / 0.2
  alter rd = 1000
  let const.c = 1
  let const.c = abs(const.want_rd / -3.75e-4 - 1)
  if not (const.c < 1e-6)
    echo "ERROR: H, $solver: expected -3.75e-4 from two operating points for rd behind the transfer function in s (they give $&const.want_rd)"
    quit 1
  end

* and what two ac analyses give for rl, at 100 Hz
* h (rs + zc) / (rs + rl + zc)^2 with h = 1 / (1 + 1e-4 j w)
  alter rl = 1000.1
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the ac analysis with rl above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rl = 999.9
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the ac analysis with rl below left no plot"
    quit 1
  end
  set plot_rl = "$curplot"
  let want = ({$pa}.v(out) - v(out)) / 0.2
  alter rl = 1000
  let const.c = 1
  let const.c = abs(want[0] / (2.7660855e-04 + j(7.7076520e-05)) - 1) + abs(length(want) - 3)
  if not (const.c < 1e-6)
    print want
    echo "ERROR: H, $solver: expected (2.7660855e-04, 7.7076520e-05) at 100 Hz from two ac analyses with rl 0.1 Ohm above and below (off by $&const.c of it)"
    quit 1
  end

* --- H. the DC form behind a tran, in a circuit that is read anew
  source sens-xspice-sxfer.cir
  option $solver
  set before = "$curplot"
  tran 1u 20u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the transient analysis of the transfer function in s left no plot"
    quit 1
  end
  set before = "$curplot"
  sens v(d) rd re
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: behind a tran the sensitivity analysis of a circuit with a transfer function in s left no plot: its operating point was not found"
    quit 1
  end
  let const.c = 1
  let const.c = abs(rd / const.want_rd - 1)
  if not (const.c < 1e-5)
    print rd re
    echo "ERROR: H, $solver: behind a tran sens v(d) has not what two operating points give for rd, $&const.want_rd, to 1e-5 of it (off by $&const.c)"
    quit 1
  end

* --- H. the ac form behind a tran, in a circuit that is read anew
  source sens-xspice-sxfer.cir
  option $solver
  set before = "$curplot"
  tran 1u 20u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the second transient analysis of the transfer function in s left no plot"
    quit 1
  end
  set before = "$curplot"
  sens v(out) rl ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: behind a tran the ac sensitivity analysis of a circuit with a transfer function in s left no plot: its operating point was not found"
    quit 1
  end
  let const.s = -1
  let const.s = vecmin(real(rl))
  let const.c = 1
  let const.c = vecmax(abs(rl - {$plot_rl}.want) / abs({$plot_rl}.want)) + abs(length(rl) - 3)
  if not (const.s > 0)
    print rl {$plot_rl}.want
    echo "ERROR: H, $solver: behind a tran the value of sens ... ac for rl behind the transfer function in s has a real part that is not positive at each of the three frequencies (the least is $&const.s)"
    quit 1
  end
  if not (const.c < 1e-5)
    print rl {$plot_rl}.want
    echo "ERROR: H, $solver: behind a tran sens ... ac has not what two ac analyses give for rl behind the transfer function in s, to 1e-5 of it (off by $&const.c)"
    quit 1
  end
end

echo "INFO: a sensitivity analysis loads a code model of XSPICE as a DC analysis at its operating point and as an ac analysis in its frequency pass, whatever ran before it"
quit 0
