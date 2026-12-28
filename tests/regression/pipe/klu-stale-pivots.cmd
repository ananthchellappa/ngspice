* With KLU, a solution of the Newton iteration is held against its
* equations, and pivots that no longer fit are chosen anew
*
* klu_factor() chooses the pivots. klu_refactor(), which every later
* iteration calls, keeps them and looks at none of them again, but for
* one that is exactly zero. An operating point asks for klu_factor() as
* it begins and a transient at its first time point, so the pivots of
* that moment serve all that follows. In klu-stale-pivots.sp,
* a divider of 61 MOSFETs, some of them are no diagonal of a node but
* the gain of a transistor from one node to another. When the
* transistors switch, such a pivot fades while the matrix stays as well
* conditioned as it was. The factors lose most of their digits, and the
* voltages of a solution are off by 1e-8 V and more.
*
* What that did to this circuit, which Sparse runs without trouble:
*
*   op     the iteration failed, dynamic gmin stepping took over and
*          ended in another state of the flip-flops: v(xa.out) = 0.358 V
*          after 183 iterations, where Sparse has 4.302756 V after 30
*   tran   a transient multiplies the error of the voltages by C/dt into
*          its currents, so that every cut of the time step makes the
*          current of the supply worse. In a build whose compiler makes
*          one instruction of a multiplication and an addition (gcc with
*          -mfma, which -march=x86-64-v3 switches on) the run ended at
*          1.65e-08 s of its 1.2e-07 s: "Timestep too small ... trouble
*          with node va4#branch". A build without such instructions
*          reached the end, because klu_refactor() met a pivot of
*          exactly zero on its way and NIiter() then factors anew
*
* Now NIiter() has every solution held against the values that are
* loaded (KLUsolveChecked(), KLUsolveResidual() in
* src/maths/KLU/klusmp.c). Where an equation is left with a residual
* above 1e-12 of the size of its terms, klu_factor() chooses pivots for
* these values, and the system is solved again.
*
* For Sparse, which is the reference, and for KLU:
*
*   op     v(xa.out) is within 1 mV of 4.302756 V
*   tran   'tran 2e-8 1.2e-7' has its last row within 1 ps of 1.2e-07 s,
*          so it reached its end, and no more than 80 rows, one for each
*          accepted time point
*
* Where the numbers are from. 4.302756 V is what Sparse has, and with
* the check KLU has the same thirteen digits, 4.302756472478 V. Two
* solvers that agree on the state were at most 2e-5 V apart at a node of
* this circuit, and the other state is 3.9 V away: hence 1 mV. Sparse
* takes 77 time points, and so does KLU with the check. With the end
* value of vd1 at 1.80, 1.88, 1.92, 2.00 and 2.08 V in place of 1.96 V
* both take 78. Without the check KLU took up to 91 with other end
* values, and a run that crawls where it does not stop takes many more:
* hence 80.
*
* It fails on a ngspice without the check, with
* "ERROR: klu, op: v(xa.out) is 0.358414 V, expected 4.302756 V within 1 mV"
* and, where the transient stops, with
* "ERROR: klu, tran: the last row is at 1.64952E-08 s, expected 1.2e-07 s: the run did not reach its end"
* as well.
*
* The checks are counted and not fail-fast, so that a run shows all that
* is wrong. That an analysis left a plot of its own is checked before a
* value of it is read. Each number that a check reads is seeded with a
* value that fails, and each check passes on a comparison that a number
* which is none does not pass. The analyses are counted.

set prompt = ""
set num_threads = 1
* a transient does not print its first row, a line for each node and
* for each source
set noinit
let ksp_fails = 0
let ksp_seen = 0
let ksp_out = -1
let ksp_rows = 1e9
let ksp_tlast = -1

foreach solver sparse klu
  source klu-stale-pivots.sp
  option $solver

* the operating point
  set ksp_last = "$curplot"
  op
  set ksp_same = 0
  strcmp ksp_same "$curplot" "$ksp_last"
  set ksp_pos = -1
  strstr ksp_pos "$curplot" "op"
  if $ksp_same eq 0
    set ksp_pos = -1
  end
  if $ksp_pos ne 0
    echo "ERROR: $solver, op: the analysis left no plot of its own, the current one is $curplot"
    let const.ksp_fails = const.ksp_fails + 1
  else
    let const.ksp_out = -1
    let const.ksp_out = {$curplot}.xa.out
    if not (abs(const.ksp_out - 4.302756) < 1e-3)
      echo "ERROR: $solver, op: v(xa.out) is $&const.ksp_out V, expected 4.302756 V within 1 mV"
      let const.ksp_fails = const.ksp_fails + 1
    end
    let const.ksp_seen = const.ksp_seen + 1
  end

* the transient
  set ksp_last = "$curplot"
  tran 2e-8 1.2e-7
  set ksp_same = 0
  strcmp ksp_same "$curplot" "$ksp_last"
  set ksp_pos = -1
  strstr ksp_pos "$curplot" "tran"
  if $ksp_same eq 0
    set ksp_pos = -1
  end
  if $ksp_pos ne 0
    echo "ERROR: $solver, tran: the analysis left no plot of its own, the current one is $curplot"
    let const.ksp_fails = const.ksp_fails + 1
  else
    let const.ksp_rows = 1e9
    let const.ksp_rows = length({$curplot}.time)
    let const.ksp_tlast = -1
    let const.ksp_tlast = {$curplot}.time[const.ksp_rows - 1]
    if not (abs(const.ksp_tlast - 1.2e-7) < 1e-12)
      echo "ERROR: $solver, tran: the last row is at $&const.ksp_tlast s, expected 1.2e-07 s: the run did not reach its end"
      let const.ksp_fails = const.ksp_fails + 1
    end
    if not (const.ksp_rows < 80.5)
      echo "ERROR: $solver, tran: the run has $&const.ksp_rows rows, expected no more than 80"
      let const.ksp_fails = const.ksp_fails + 1
    end
    let const.ksp_seen = const.ksp_seen + 1
  end
  remcirc
end

* the analyses are counted: a loop that was left early fails here
if not (abs(const.ksp_seen - 4) < 0.5)
  echo "ERROR: $&const.ksp_seen of the 4 analyses were seen"
  quit 1
end
if not (const.ksp_fails < 0.5)
  echo "ERROR: $&const.ksp_fails checks failed"
  quit 1
end

echo "INFO: with KLU the divider of 61 MOSFETs has the operating point that it has with Sparse, and its transient reaches the end in no more than 80 time points"
quit 0
