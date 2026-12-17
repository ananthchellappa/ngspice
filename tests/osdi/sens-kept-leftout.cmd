* A sensitivity analysis leaves out a parameter of a Verilog-A model whose
* value in the instance it cannot know, says so, and works out the others
*
* The analysis takes one instance at a time, alone with its model, moves
* a parameter by a millionth and takes the difference of two loads. For
* a parameter of the model it gives the model the moved value. A module
* may have a parameter of the model that an instance has a value of its
* own for: p = 2 * w with w a parameter of the instance, pdep.va. An
* instance whose w is 4 works with 8 and its model answers 2
* (instparam-default.cmd, doc/codex/issues/0099). A library of
* OpenVAF-Reloaded from its commit d6a432af on hands out the 8, and the
* analysis steps from there: sens-kept.cmd. pdep_compact.osdi is of an
* older one (README) and hands out nothing. With it the analysis had the
* effect of a step from 8 to 2.000002 for the sensitivity: 2.999999e+06
* where -1 is right, without a message (doc/codex/issues/0122).
*
* So the analysis tries, for each parameter of a Verilog-A model alone,
* what its second load would do: it gives the model the value that it
* has for the parameter, unchanged, and has the module set the instance
* up. That value is the one of the instance where the library hands one
* out, and the one that the model answers otherwise. An instance that is
* another one then does not work with that value, and what it works with
* is not known. Such a parameter is left out of the analysis and of its
* plot, and one line says so: "Warning: sens: no sensitivity is worked
* out for 4 model parameter(s) of Verilog-A modules; they are left out of
* the result (the first of them is n5:p). ...", the first in the order in
* which the analysis takes the instances. An instance that is the same
* works with the value, and the parameter is worked out as ever.
*
* A. instparam-default.cir with pdep_compact.osdi: n1, n2, n4 and n5 work
*    with another p than their models answer; n3 has the default of w,
*    and the card of n6 gives p.
*    1  'sens i(va1)': a plot without n1:p, n2:p, n4:p and n5:p and with
*       n3:p and n6:p; -2 for n1_w; the line once, with the 4 and n5:p
*    2  'sens i(va3)' has -1 for n3:p and -2 for n3_w, 'sens i(va6)' -1
*       for n6:p and 0 for n6_w
*    3  'sens i(va1) ac lin 2 1k 2k', with 'ac 1' on the source: the same
*       vectors, -2 for n1_w at both frequencies, the line once and not
*       once for each frequency
*    4  'sens i(va3) n3:p n3_w', which names no such parameter, does not
*       print the line; 'sens i(va1) n1:p', which names nothing else,
*       prints it, with the 1 and n1:p, and leaves no plot
*    5  behind them an operating point has the six currents, -8, -8, -2,
*       -8, -6 and -5 A, and the models answer 2 for p, and 5 for the
*       model of n6
* B. sens-kept-given.cir with pkept_compact.osdi, a library of d6a432af.
*    The model of pk_given answers 2 for q, a plain default, and the
*    module works with 3 * w where no card gives q: ng1, with w = 4, has
*    12, and the current of its source is -144 A. No library hands out a
*    value for that. 'sens i(vg1)' has no ng1:q, the line once with the 1
*    and ng1:q, and -72 for ng1_w. ng2, whose card gives q = 7, has -14
*    for ng2:q in 'sens i(vg2)'.
* C. sens-kept-both.cir with the same library. pk_both has p = 2 * w,
*    and the library hands out the p of an instance: 8 for nk1, whose w
*    is 4. The module works with 3 * w where no card gives p, 12, and the
*    current of the source is -144 A. Stepped from the 8, the second load
*    is one with a given p of 8.000008 beside a first one with 12.
*    'sens i(vk1) nk1:p' prints the line, with the 1 and nk1:p, and
*    leaves no plot; 'sens i(vk1)' has no nk1:p, the line once, and -72
*    for nk1_w. nk2, whose card gives p = 7, has -14 for nk2:p in
*    'sens i(vk2)'. Behind them an operating point has -144 and -49 A.
* D. sens-kept-pair.cir with the same library. pk_pair works with b1
*    where a card gives b1, with 5 * a1 where a card gives a1 and not b1,
*    and with 3 where no card gives either; its model answers 1 for a1
*    and 3 for b1. np1 has neither on its card. It is the same with both
*    given as the model answers them, and another one with a1 alone
*    given, which is what the analysis does for its second load: each
*    parameter is tried alone. 'sens i(vp1) np1:a1' prints the line, with
*    the 1 and np1:a1, and leaves no plot; 'sens i(vp1)' has no np1:a1,
*    the line once, and -6 for np1:b1. np2, whose card gives b1 = 3, has
*    -9 for np2:a1 and -6 for np2:b1 in 'sens i(vp2)'. Behind them an
*    operating point has -9 A in each source.
*
* Each part runs with one thread, with KLU and with Sparse.
*
* It fails on a ngspice that works such a parameter out: in A4 with
* "sens i(va1) n1:p left a plot", and without that check where the lines
* are counted, with "the analysis says 0 time(s) that parameters are
* left out". On one that makes no trial where the library hands out a
* value it fails in C with "sens i(vk1) nk1:p left a plot, ..., with
* 9.99998E+06 for nk1:p", and on one that tries the parameters of an
* instance all at once, and each alone only where that makes the
* instance another one, in D with "sens i(vp1) np1:a1 left a plot, ...,
* with -1.60001E+07 for np1:a1".
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks.

set prompt = ""
set num_threads = 1
set noinit

osdi pdep_compact.osdi
osdi pkept_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each check sets its sums to a value that fails first
let c = 1
let d = 1
let g = 0
let nmsg = -1
let nfirst = -1
let ngone = -1
let nkept = -1
let nlong = -1

foreach solver klu sparse

* --- A. a library that hands out no value -----------------------------------
  source instparam-default.cir
  option $solver
  alter va1 ac = 1

* 1
  set before = "$curplot"
  sens i(va1) >& sens-kept-leftout-dc.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A1, $solver: sens i(va1) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(n1_w + 2) + abs(n3:p) + abs(n6:p)
  if not (const.c < 1e-6)
    print n1_w n3:p n6:p
    echo "ERROR: A1, $solver: sens i(va1): expected -2 for n1_w and 0 for n3:p and n6:p (off by $&const.c together)"
    quit 1
  end
  display >& sens-kept-leftout-dc-vec.tmp

* 2
  set before = "$curplot"
  sens i(va3) >& sens-kept-leftout-third.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A2, $solver: sens i(va3) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(n3:p + 1) + abs(n3_w + 2)
  if not (const.c < 1e-6)
    print n3:p n3_w
    echo "ERROR: A2, $solver: sens i(va3): expected -1 for n3:p and -2 for n3_w: n3 works with the p of its model (off by $&const.c together)"
    quit 1
  end
  set before = "$curplot"
  sens i(va6) >& sens-kept-leftout-sixth.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A2, $solver: sens i(va6) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(n6:p + 1) + abs(n6_w)
  if not (const.c < 1e-6)
    print n6:p n6_w
    echo "ERROR: A2, $solver: sens i(va6): expected -1 for n6:p and 0 for n6_w: the card gives p (off by $&const.c together)"
    quit 1
  end

* 3
  set before = "$curplot"
  sens i(va1) ac lin 2 1k 2k >& sens-kept-leftout-ac.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A3, $solver: sens i(va1) ac lin 2 1k 2k left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(n1_w + 2)) + vecmax(abs(n3:p)) + abs(length(n1_w) - 2)
  if not (const.c < 1e-6)
    print n1_w n3:p
    echo "ERROR: A3, $solver: sens i(va1) ac lin 2 1k 2k: expected -2 for n1_w and 0 for n3:p at each of two frequencies (off by $&const.c together)"
    quit 1
  end
  display >& sens-kept-leftout-ac-vec.tmp

* 4
  set before = "$curplot"
  sens i(va3) n3:p n3_w >& sens-kept-leftout-words.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A4, $solver: sens i(va3) n3:p n3_w left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(n3:p + 1) + abs(n3_w + 2)
  if not (const.c < 1e-6)
    print n3:p n3_w
    echo "ERROR: A4, $solver: sens i(va3) n3:p n3_w: expected -1 and -2 (off by $&const.c together)"
    quit 1
  end
  set before = "$curplot"
  sens i(va1) n1:p >& sens-kept-leftout-named.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same ne 0
    echo "ERROR: A4, $solver: sens i(va1) n1:p left a plot, $curplot, where no parameter is worked out"
    quit 1
  end

* 5
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A5, $solver: the operating point analysis behind the sensitivity analyses left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(va1) + 8) + abs(i(va2) + 8) + abs(i(va3) + 2) + abs(i(va4) + 8) + abs(i(va5) + 6) + abs(i(va6) + 5)
  let const.d = 1
  let const.d = abs(@pcard[p] - 2) + abs(@pline[p] - 2) + abs(@ptwo[p] - 2) + abs(@pboth[p] - 5)
  if not (const.c + const.d < 1e-9)
    print i(va1) i(va2) i(va3) i(va4) i(va5) i(va6)
    print @pcard[p] @pline[p] @ptwo[p] @pboth[p]
    echo "ERROR: A5, $solver: behind the sensitivity analyses the six currents are not -8, -8, -2, -8, -6 and -5 A (off by $&const.c together), or the models do not answer 2, 2, 2 and 5 for p (off by $&const.d together)"
    quit 1
  end
  remcirc

* --- B. a value that no library hands out ------------------------------------
  source sens-kept-given.cir
  option $solver
  set before = "$curplot"
  sens i(vg1) >& sens-kept-leftout-given.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: sens i(vg1) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(ng1_w / -72 - 1) + abs(ng2:q)
  if not (const.c < 1e-5)
    print ng1_w ng2:q
    echo "ERROR: B, $solver: sens i(vg1): expected -72 for ng1_w and 0 for ng2:q: the current is -(3 * w)^2 ampere with w = 4 (off by $&const.c together)"
    quit 1
  end
  display >& sens-kept-leftout-given-vec.tmp
  set before = "$curplot"
  sens i(vg2) >& sens-kept-leftout-card.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: sens i(vg2) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(ng2:q / -14 - 1) + abs(ng2_w)
  if not (const.c < 1e-5)
    print ng2:q ng2_w
    echo "ERROR: B, $solver: sens i(vg2): expected -14 for ng2:q and 0 for ng2_w: the card gives q = 7 (off by $&const.c together)"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the operating point analysis behind the sensitivity analyses left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vg1) + 144) + abs(i(vg2) + 49) + abs(@kg[q] - 2) + abs(@kh[q] - 7)
  if not (const.c < 1e-9)
    print i(vg1) i(vg2) @kg[q] @kh[q]
    echo "ERROR: B, $solver: behind the sensitivity analyses the two currents are not -144 and -49 A, or the models do not answer 2 and 7 for q (off by $&const.c together)"
    quit 1
  end
  remcirc

* --- C. a value that the library hands out and the module does not work with -
  source sens-kept-both.cir
  option $solver
  set before = "$curplot"
  sens i(vk1) nk1:p >& sens-kept-leftout-both-named.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same ne 0
    let const.g = 0
    let const.g = nk1:p
    echo "ERROR: C, $solver: sens i(vk1) nk1:p left a plot, $curplot, with $&const.g for nk1:p, where no parameter is worked out: nk1 has p = 8 by its library and works with 12"
    quit 1
  end
  set before = "$curplot"
  sens i(vk1) >& sens-kept-leftout-both.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: sens i(vk1) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nk1_w / -72 - 1) + abs(nk2:p)
  if not (const.c < 1e-5)
    print nk1_w nk2:p
    echo "ERROR: C, $solver: sens i(vk1): expected -72 for nk1_w and 0 for nk2:p: the current is -(3 * w)^2 ampere with w = 4 (off by $&const.c together)"
    quit 1
  end
  display >& sens-kept-leftout-both-vec.tmp
  set before = "$curplot"
  sens i(vk2) >& sens-kept-leftout-both-second.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: sens i(vk2) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nk2:p / -14 - 1) + abs(nk2_w)
  if not (const.c < 1e-5)
    print nk2:p nk2_w
    echo "ERROR: C, $solver: sens i(vk2): expected -14 for nk2:p and 0 for nk2_w: the card gives p = 7 (off by $&const.c together)"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the operating point analysis behind the sensitivity analyses left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vk1) + 144) + abs(i(vk2) + 49) + abs(@nk1[xv] - 12) + abs(@kk[p] - 2) + abs(@kl[p] - 7)
  if not (const.c < 1e-9)
    print i(vk1) i(vk2) @nk1[xv] @kk[p] @kl[p]
    echo "ERROR: C, $solver: behind the sensitivity analyses the two currents are not -144 and -49 A, nk1 does not work with 12, or the models do not answer 2 and 7 for p (off by $&const.c together)"
    quit 1
  end
  remcirc

* --- D. a parameter that makes the instance another one where it alone is given
  source sens-kept-pair.cir
  option $solver
  set before = "$curplot"
  sens i(vp1) np1:a1 >& sens-kept-leftout-pair-named.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same ne 0
    let const.g = 0
    let const.g = np1:a1
    echo "ERROR: D, $solver: sens i(vp1) np1:a1 left a plot, $curplot, with $&const.g for np1:a1, where no parameter is worked out: np1 works with 3 in the place of b1, and with 5 * a1 once a1 alone is given"
    quit 1
  end
  set before = "$curplot"
  sens i(vp1) >& sens-kept-leftout-pair.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: sens i(vp1) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(np1:b1 / -6 - 1) + abs(np2:a1) + abs(np2:b1)
  if not (const.c < 1e-5)
    print np1:b1 np2:a1 np2:b1
    echo "ERROR: D, $solver: sens i(vp1): expected -6 for np1:b1 and 0 for np2:a1 and np2:b1: given alone, b1 = 3 leaves np1 as it is (off by $&const.c together)"
    quit 1
  end
  display >& sens-kept-leftout-pair-vec.tmp
  set before = "$curplot"
  sens i(vp2) >& sens-kept-leftout-pair-second.tmp
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: sens i(vp2) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(np2:a1 / -9 - 1) + abs(np2:b1 / -6 - 1)
  if not (const.c < 1e-5)
    print np2:a1 np2:b1
    echo "ERROR: D, $solver: sens i(vp2): expected -9 for np2:a1 and -6 for np2:b1: the card gives b1 = 3 (off by $&const.c together)"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the operating point analysis behind the sensitivity analyses left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vp1) + 9) + abs(i(vp2) + 9) + abs(@np1[bv] - 3) + abs(@kp[a1] - 1) + abs(@kp[b1] - 3) + abs(@kr[b1] - 3)
  if not (const.c < 1e-9)
    print i(vp1) i(vp2) @np1[bv] @kp[a1] @kp[b1] @kr[b1]
    echo "ERROR: D, $solver: behind the sensitivity analyses the two currents are not -9 A, np1 does not work with 3 in the place of b1, or the models do not answer 1 for a1 and 3 for b1 (off by $&const.c together)"
    quit 1
  end
  remcirc

* --- what each analysis printed, and the vectors of its plot ---------------
* nmsg: the lines that say what is left out; nfirst: those that name the
* number of the parameters and the first of them as expected. ngone: the
* lines that name a vector which is to be missing; nkept: those that
* name one which is to be there; nlong: those that name any vector.
* A file of B, C or D is of a deck with one such parameter, $gone, and
* $kept is a parameter of the same module that is to be there.
  foreach f sens-kept-leftout-dc.tmp sens-kept-leftout-third.tmp sens-kept-leftout-sixth.tmp sens-kept-leftout-ac.tmp sens-kept-leftout-words.tmp sens-kept-leftout-named.tmp sens-kept-leftout-given.tmp sens-kept-leftout-card.tmp sens-kept-leftout-both-named.tmp sens-kept-leftout-both.tmp sens-kept-leftout-both-second.tmp sens-kept-leftout-pair-named.tmp sens-kept-leftout-pair.tmp sens-kept-leftout-pair-second.tmp sens-kept-leftout-dc-vec.tmp sens-kept-leftout-ac-vec.tmp sens-kept-leftout-given-vec.tmp sens-kept-leftout-both-vec.tmp sens-kept-leftout-pair-vec.tmp
    let const.nmsg = 0
    let const.nfirst = 0
    let const.ngone = 0
    let const.nkept = 0
    let const.nlong = 0
    set isone = -1
    set gone = "none"
    set kept = "none"
    strstr isone "$f" "given"
    if $isone < 0
      strstr isone "$f" "card"
    end
    if $isone >= 0
      set gone = "ng1:q"
      set kept = "ng2:q"
    end
    set pos = -1
    strstr pos "$f" "both"
    if $pos >= 0
      set isone = $pos
      set gone = "nk1:p"
      set kept = "nk2:p"
    end
    set pos = -1
    strstr pos "$f" "pair"
    if $pos >= 0
      set isone = $pos
      set gone = "np1:a1"
      set kept = "np1:b1"
    end
    set n1 = 1
    fopen f1 $f r
    if $f1 < 0
      echo "ERROR: $solver: $f cannot be read"
      quit 1
    end
    while $n1 >= 0
      set ln = "none"
      fread ln $f1 n1
      if $n1 >= 0
        strstr pos "$ln" "left out of the result"
        if $pos >= 0
          let const.nmsg = const.nmsg + 1
        end
        strstr pos "$ln" " long"
        if $pos >= 0
          let const.nlong = const.nlong + 1
        end
        if $isone >= 0
          strstr pos "$ln" "for 1 model parameter(s) of Verilog-A modules; they are left out of the result (the first of them is $gone)"
          if $pos >= 0
            let const.nfirst = const.nfirst + 1
          end
          strstr pos "$ln" "$gone "
          if $pos >= 0
            let const.ngone = const.ngone + 1
          end
          strstr pos "$ln" "$kept "
          if $pos >= 0
            let const.nkept = const.nkept + 1
          end
        else
          set isnamed = -1
          strstr isnamed "$f" "named"
          if $isnamed >= 0
            strstr pos "$ln" "for 1 model parameter(s) of Verilog-A modules; they are left out of the result (the first of them is n1:p)"
          else
            strstr pos "$ln" "for 4 model parameter(s) of Verilog-A modules; they are left out of the result (the first of them is n5:p)"
          end
          if $pos >= 0
            let const.nfirst = const.nfirst + 1
          end
          strstr pos "$ln" "n1:p "
          if $pos >= 0
            let const.ngone = const.ngone + 1
          end
          strstr pos "$ln" "n2:p "
          if $pos >= 0
            let const.ngone = const.ngone + 1
          end
          strstr pos "$ln" "n4:p "
          if $pos >= 0
            let const.ngone = const.ngone + 1
          end
          strstr pos "$ln" "n5:p "
          if $pos >= 0
            let const.ngone = const.ngone + 1
          end
          strstr pos "$ln" "n3:p "
          if $pos >= 0
            let const.nkept = const.nkept + 1
          end
          strstr pos "$ln" "n6:p "
          if $pos >= 0
            let const.nkept = const.nkept + 1
          end
        end
      end
    end
    fclose $f1

    set islist = -1
    strstr islist "$f" "-vec"
    if $islist >= 0
      if not (0.5 < const.nlong)
        echo "ERROR: $solver: $f: the list of the vectors of the plot names no vector, so it does not show which are missing"
        quit 1
      end
      if not (const.ngone < 0.5)
        echo "ERROR: $solver: $f: the plot has $&const.ngone vector(s) of a model parameter that the instance does not take from its model, expected none"
        quit 1
      end
      set wantkept = 2
      if $isone >= 0
        set wantkept = 1
      end
      if not (abs(const.nkept - $wantkept) < 0.5)
        echo "ERROR: $solver: $f: the plot has $&const.nkept vector(s) of the model parameters that the instance takes from its model, expected $wantkept"
        quit 1
      end
    else
      set wantmsg = 1
      set iswords = -1
      strstr iswords "$f" "words"
      if $iswords >= 0
        set wantmsg = 0
      end
      if not (abs(const.nmsg - $wantmsg) + abs(const.nfirst - $wantmsg) < 0.5)
        echo "ERROR: $solver: $f: the analysis says $&const.nmsg time(s) that parameters are left out, and $&const.nfirst time(s) with the number of them and the first that are expected; expected $wantmsg of each"
        quit 1
      end
    end
  end
end

echo "INFO: a sensitivity analysis leaves out a model parameter of a Verilog-A module that the instance does not work with as the analysis has it, from the model or from the library, says so once, and works out the others; each parameter is tried alone"
quit 0
