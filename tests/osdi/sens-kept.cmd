* The sensitivity to a parameter of the model that an instance has a value
* of its own for is the derivative at the value of the instance
*
* A Verilog-A module may have
*     (* type = "instance" *) parameter real w = 1;
*     parameter real p = 2 * w;
* An instance whose w is 4 works with p = 8, and the model answers 2 for
* p where no card gives it: twice the default of w (instparam-default.cmd,
* doc/codex/issues/0099). The sensitivity analysis took the 2 of the
* model for the value of the parameter and gave the model 2.000002: the
* difference of its two loads was the effect of a step from 8 to
* 2.000002, and the sensitivity of a current of -p ampere to p was
* 2.999999e+06 where -1 is right, without a message
* (doc/codex/issues/0122).
*
* A library of OpenVAF-Reloaded from its commit d6a432af on hands out the
* value that an instance works with: access() with ACCESS_FLAG_INSTANCE
* alone, for a parameter of the model. The analysis asks the instance
* that it has alone with its model, and steps from that value: the two
* loads are one with the 8 of the instance and one with 8.000008.
*
* pdep_inst.osdi is pdep.va, the module of instparam-default.cmd, and
* pkept_compact.osdi is pkept.va, both from that compiler (README).
*
* A. instparam-default.cir, six instances of pdep with a source of 1 V
*    at each terminal, so that the current of the source va<k> is -p
*    ampere and that of vb<k> is -w ampere:
*      n1  w = 4 on the model card                        p 8
*      n2  w = 4 on the instance line                     p 8
*      n3  the model of n2, w on no card                  p 2
*      n4  w = 4 on the model card                        p 8
*      n5  the model of n4, w = 3 on the instance line    p 6
*      n6  w = 4 and p = 5 on the model card              p 5
*    'sens i(va<k>)' has -1 for n<k>:p of each, and -2 for n<k>_w, 0 for
*    n6, whose p does not follow w. 'sens i(va<k>) ac lin 2 1k 2k', with
*    'ac 1' on the source, has the same at both frequencies. Behind the
*    analyses the circuit is what it was: an operating point has the six
*    currents, the models answer 2 for p, and 5 where the card gives it,
*    and one more 'sens i(va1)' has the numbers of the first, to the last
*    digit.
* B. sens-kept.cir, the modules of pkept.va, whose currents are not
*    linear in the parameter, so that the value says where the derivative
*    was taken:
*      nc1  pk_chain, fixed = 2 * w and next = 3 * fixed, w = 4 on the
*           model card: fixed^2 = 64 A at a and next^2 = 576 A at b. The
*           current at a has -2 * fixed = -16 for fixed (-4 at the 2 of
*           the model), the current at b -2 * next = -48 for next and
*           -6 * next = -144 for fixed, which next follows
*      nc2  pk_chain with fixed = 5 on the model card: -6 * 15 = -90 and
*           -2 * 15 = -30, and 0 for w
*      ni1  pk_int, ni = 2 * nf an integer and g = 0.5 * ni, nf = 3 on
*           the instance line: g^2 * ni = 54 A, and -2 * g * ni = -36 for
*           g. An integer is not a parameter of the analysis: the plot
*           has no vector for ni
*      nq1  pk_plain, a plain parameter q = 3 of the model beside w = 4:
*           -2 * q * w = -24 for q and -q^2 = -9 for w, as ever
*    The small-signal form has the three numbers of nc1 at b too.
* C. sens-kept-card.cir, nc1 with the card '.sens i(vcb1)': 'run' has
*    the plot of the card with -48 and -144.
* D. A and the numbers of nc1 with two threads ('set num_threads = 2',
*    'set osdi_threads_from = 1'). The threads of the process are not
*    counted here; threads-all.cmd says what that variable does.
*
* A to C run with one thread, each part with KLU and with Sparse.
*
* It fails on a ngspice that asks the model for the value: in A with
* "sens i(va1): n1:p is 3E+06", and with A cut out in B with "sens
* i(vca1): expected -16, 0 and -32 ... (off by 1.875E+06 of them
* together)".
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks.

set prompt = ""
set num_threads = 1
set noinit
set silent_fileio

osdi pdep_inst.osdi
osdi pkept_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each check sets its sums to a value that fails first.
* ep is the p that instance k works with and ew the sensitivity of the
* current at its terminal a to its w, at the index k.
let c = 1
let d = 1
let e = 1
let g = 0
let xp = -1
let xw = -1
let nint = -1
let ng = -1
let ep = vector(7)
let ew = vector(7)
let ep[1] = 8
let ep[2] = 8
let ep[3] = 2
let ep[4] = 8
let ep[5] = 6
let ep[6] = 5
let ew[1] = -2
let ew[2] = -2
let ew[3] = -2
let ew[4] = -2
let ew[5] = -2
let ew[6] = 0

foreach threads 1 2
  set num_threads = $threads
  if $threads eq 2
    set osdi_threads_from = 1
  end
  foreach solver klu sparse

* --- A. the six instances of pdep -------------------------------------------
    source instparam-default.cir
    option $solver
    foreach k 1 2 3 4 5 6
      alter va{$k} ac = 1
    end

    foreach k 1 2 3 4 5 6
      set before = "$curplot"
      sens i(va{$k})
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: A, $solver, $threads thread(s): sens i(va$k) left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = abs(n{$k}:p + 1)
      let const.d = 1
      let const.d = abs(n{$k}_w - const.ew[$k])
      if not (const.c + const.d < 1e-6)
        let const.g = n{$k}:p
        let const.e = n{$k}_w
        let const.xw = const.ew[$k]
        let const.xp = const.ep[$k]
        echo "ERROR: A, $solver, $threads thread(s): sens i(va$k): n$k:p is $&const.g and the sensitivity to w of n$k is $&const.e, expected -1 and $&const.xw: the current of va$k is -p ampere, with the p = $&const.xp that n$k works with"
        quit 1
      end

      set before = "$curplot"
      sens i(va{$k}) ac lin 2 1k 2k
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: A, $solver, $threads thread(s): sens i(va$k) ac lin 2 1k 2k left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = vecmax(abs(n{$k}:p + 1)) + abs(length(n{$k}:p) - 2)
      let const.d = 1
      let const.d = vecmax(abs(n{$k}_w - const.ew[$k]))
      if not (const.c + const.d < 1e-6)
        print n{$k}:p n{$k}_w
        let const.xw = const.ew[$k]
        echo "ERROR: A, $solver, $threads thread(s): sens i(va$k) ac lin 2 1k 2k: expected -1 for n$k:p and $&const.xw for the sensitivity to w of n$k at each of two frequencies (off by $&const.c and $&const.d)"
        quit 1
      end
    end

* the circuit behind the analyses
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: A, $solver, $threads thread(s): the operating point analysis behind the sensitivity analyses left no plot"
      quit 1
    end
    foreach k 1 2 3 4 5 6
      let const.c = 1
      let const.c = abs(i(va{$k}) + const.ep[$k]) + abs(@n{$k}[pv] - const.ep[$k])
      if not (const.c < 1e-9)
        let const.g = -i(va{$k})
        let const.xp = const.ep[$k]
        echo "ERROR: A, $solver, $threads thread(s): behind the sensitivity analyses n$k works with p = $&const.g by the current of its source, expected $&const.xp there and in its output variable pv (off by $&const.c together)"
        quit 1
      end
    end
    let const.c = 1
    let const.c = abs(@pcard[p] - 2) + abs(@pline[p] - 2) + abs(@ptwo[p] - 2) + abs(@pboth[p] - 5)
    if not (const.c < 1e-12)
      print @pcard[p] @pline[p] @ptwo[p] @pboth[p]
      echo "ERROR: A, $solver, $threads thread(s): behind the sensitivity analyses the models do not answer 2, 2, 2 and 5 for p (off by $&const.c together)"
      quit 1
    end

* the same analysis twice
    set before = "$curplot"
    sens i(va1)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: A, $solver, $threads thread(s): the first of two sens i(va1) left no plot"
      quit 1
    end
    set first = "$curplot"
    set before = "$curplot"
    sens i(va1)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: A, $solver, $threads thread(s): the second of two sens i(va1) left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(n1:p - {$first}.n1:p) + abs(n1_w - {$first}.n1_w) + abs(n5:p - {$first}.n5:p) + abs(n1:p + 1)
    if not (const.c < 1e-6)
      print n1:p {$first}.n1:p n1_w {$first}.n1_w
      echo "ERROR: A, $solver, $threads thread(s): the second sens i(va1) has not the n1:p, n1_w and n5:p of the first, or n1:p is not -1 (off by $&const.c together)"
      quit 1
    end
    let const.c = 1
    let const.c = abs(n1:p - {$first}.n1:p) + abs(n1_w - {$first}.n1_w)
    if not (const.c eq 0)
      echo "ERROR: A, $solver, $threads thread(s): the second sens i(va1) has not the n1:p and the n1_w of the first to the last digit (off by $&const.c together)"
      quit 1
    end
    remcirc

* --- B. the modules of pkept.va ------------------------------------------------
    source sens-kept.cir
    option $solver

    set before = "$curplot"
    sens i(vca1)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: B, $solver, $threads thread(s): sens i(vca1) left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(nc1:fixed / -16 - 1) + abs(nc1:next) + abs(nc1_w / -32 - 1)
    if not (const.c < 1e-5)
      print nc1:fixed nc1:next nc1_w
      echo "ERROR: B, $solver, $threads thread(s): sens i(vca1): expected -16, 0 and -32 for nc1:fixed, nc1:next and nc1_w: the current is -fixed^2 ampere and nc1 works with fixed = 8 (off by $&const.c of them together)"
      quit 1
    end

    set before = "$curplot"
    sens i(vcb1)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: B, $solver, $threads thread(s): sens i(vcb1) left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(nc1:next / -48 - 1) + abs(nc1:fixed / -144 - 1) + abs(nc1_w / -288 - 1)
    if not (const.c < 1e-5)
      print nc1:next nc1:fixed nc1_w
      echo "ERROR: B, $solver, $threads thread(s): sens i(vcb1): expected -48, -144 and -288 for nc1:next, nc1:fixed and nc1_w: the current is -next^2 ampere and nc1 works with next = 24, three times its fixed (off by $&const.c of them together)"
      quit 1
    end

    if $threads eq 1
      set before = "$curplot"
      sens i(vcb1) ac lin 2 1k 2k
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: B, $solver: sens i(vcb1) ac lin 2 1k 2k left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = vecmax(abs(nc1:next / -48 - 1)) + vecmax(abs(nc1:fixed / -144 - 1)) + vecmax(abs(nc1_w / -288 - 1)) + abs(length(nc1:next) - 2)
      if not (const.c < 1e-5)
        print nc1:next nc1:fixed nc1_w
        echo "ERROR: B, $solver: sens i(vcb1) ac lin 2 1k 2k: expected -48, -144 and -288 for nc1:next, nc1:fixed and nc1_w at each of two frequencies (off by $&const.c of them together)"
        quit 1
      end

      set before = "$curplot"
      sens i(vcb2)
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: B, $solver: sens i(vcb2) left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = abs(nc2:fixed / -90 - 1) + abs(nc2:next / -30 - 1) + abs(nc2_w)
      if not (const.c < 1e-5)
        print nc2:fixed nc2:next nc2_w
        echo "ERROR: B, $solver: sens i(vcb2): expected -90, -30 and 0 for nc2:fixed, nc2:next and nc2_w: the card gives fixed = 5 (off by $&const.c together)"
        quit 1
      end

      set before = "$curplot"
      sens i(vi1)
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: B, $solver: sens i(vi1) left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = abs(ni1:g / -36 - 1)
      if not (const.c < 1e-5)
        print ni1:g
        echo "ERROR: B, $solver: sens i(vi1): expected -36 for ni1:g: the current is -g^2 * ni ampere and ni1 works with g = 3 and ni = 6 (off by $&const.c of it)"
        quit 1
      end
* the vectors of the plot: one for g, none for the integer ni
      display > sens-kept.tmp
      let const.nint = 0
      let const.ng = 0
      set n1 = 1
      fopen f1 sens-kept.tmp r
      if $f1 < 0
        echo "ERROR: B, $solver: sens-kept.tmp, the output of 'display', cannot be read"
        quit 1
      end
      while $n1 >= 0
        set ln = "none"
        fread ln $f1 n1
        if $n1 >= 0
          strstr pos "$ln" "ni1:ni"
          if $pos >= 0
            let const.nint = const.nint + 1
          end
          strstr pos "$ln" "ni1:g"
          if $pos >= 0
            let const.ng = const.ng + 1
          end
        end
      end
      fclose $f1
      if not (abs(const.ng - 1) + const.nint < 0.5)
        echo "ERROR: B, $solver: the plot of sens i(vi1) has $&const.ng vector(s) ni1:g and $&const.nint ni1:ni, expected one and none: an integer is not a parameter of the analysis"
        quit 1
      end

      set before = "$curplot"
      sens i(vq1)
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: B, $solver: sens i(vq1) left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = abs(nq1:q / -24 - 1) + abs(nq1_w / -9 - 1)
      if not (const.c < 1e-5)
        print nq1:q nq1_w
        echo "ERROR: B, $solver: sens i(vq1): expected -24 and -9 for nq1:q and nq1_w, a plain parameter of the model and one of the instance (off by $&const.c of them together)"
        quit 1
      end
    end

* the circuit behind the analyses
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: B, $solver, $threads thread(s): the operating point analysis behind the sensitivity analyses left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(i(vca1) + 64) + abs(i(vcb1) + 576) + abs(i(vca2) + 25) + abs(i(vcb2) + 225) + abs(i(vi1) + 54) + abs(i(vq1) + 36)
    let const.d = 1
    let const.d = abs(@kc[fixed] - 2) + abs(@kc[next] - 6) + abs(@kd[fixed] - 5) + abs(@kd[next] - 15) + abs(@ki[g] - 1) + abs(@kq[q] - 3)
    if not (const.c + const.d < 1e-9)
      print i(vca1) i(vcb1) i(vca2) i(vcb2) i(vi1) i(vq1)
      print @kc[fixed] @kc[next] @kd[fixed] @kd[next] @ki[g] @kq[q]
      echo "ERROR: B, $solver, $threads thread(s): behind the sensitivity analyses the six currents are not -64, -576, -25, -225, -54 and -36 A (off by $&const.c together), or the models do not answer 2, 6, 5, 15, 1 and 3 (off by $&const.d together)"
      quit 1
    end
    remcirc

* --- C. a .sens card ---------------------------------------------------------
    if $threads eq 1
      source sens-kept-card.cir
      option $solver
      set before = "$curplot"
      run
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: C, $solver: 'run' of a deck with the card .sens i(vcb1) left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = abs(nc1:next / -48 - 1) + abs(nc1:fixed / -144 - 1)
      if not (const.c < 1e-5)
        print nc1:next nc1:fixed
        echo "ERROR: C, $solver: the card .sens i(vcb1): expected -48 and -144 for nc1:next and nc1:fixed (off by $&const.c of them together)"
        quit 1
      end
      remcirc
    end
  end
end

echo "INFO: the sensitivity to a model parameter that an instance has a value of its own for is the derivative at that value: by the command and by a card, at DC and at two frequencies, with a second parameter that reads the first and with one that reads an integer, on one thread and on two, with KLU and with Sparse"
quit 0
