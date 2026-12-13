* Behind a sensitivity analysis a transistor is the transistor it was
*
* The sensitivity analysis perturbs every parameter of a model too, also
* one that its card does not give, and the routine of the device notes a
* parameter that is set as given. With the old value set again, which for
* a parameter that is not given is what the device answers when asked,
* often 0, the model kept that value as a given one. A bipolar transistor
* whose model has both ibe and ibc given takes them for its saturation
* currents (BJTtemp()), and with 0 for both it carries no current: the
* operating point behind the analysis had the collector at the supply, a
* second sensitivity analysis had 0 where the first had a value, and in
* the first one bf and vaf of the model and the area of the transistor,
* which stand behind ibc in the order of the analysis, had 0.
* sens_sens() in src/spicelib/analysis/cktsens.c now takes the change of
* a parameter back by putting back what the model and the instance held.
*
* sens-keep-bjt.cir, with Sparse and then with KLU, on one circuit:
*
*   op          v(c), kept
*   sens v(c)   kept
*   op          v(c) of the first
*   sens v(c)   the values of the first, for the two resistors, the two
*               sources, is, bf and vaf of the model and the area
*
* None of these may be 0 in the first analysis.
*
* It fails on a ngspice that sets the old value and leaves ibe and ibc
* given: v(c) of the second operating point is the supply, 2 V.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first, and the plots are kept by name. Each number
* that a check reads is seeded with a value that fails, and each check
* passes on a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let d = 1
let ref = 0
let rounds = 0

foreach solver sparse klu
  source sens-keep-bjt.cir
  option $solver

  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the first operating point left no plot"
    quit 1
  end
  set plot_op1 = "$curplot"

  set before = "$curplot"
  sens v(c)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the first sens v(c) left no plot"
    quit 1
  end
  set plot_sens1 = "$curplot"

  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point behind sens v(c) left no plot"
    quit 1
  end
  set plot_op2 = "$curplot"

  set before = "$curplot"
  sens v(c)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the second sens v(c) left no plot"
    quit 1
  end
  set plot_sens2 = "$curplot"
  remcirc

* --- the operating point
  let const.ref = 0
  let const.ref = abs({$plot_op1}.v(c)[0])
  if not (0 < const.ref)
    echo "ERROR: $solver: the first operating point has no v(c)"
    quit 1
  end
  let const.d = 1
  let const.d = abs({$plot_op2}.v(c)[0] - {$plot_op1}.v(c)[0]) / const.ref
  if not (const.d < 1e-6)
    print {$plot_op1}.v(c) {$plot_op2}.v(c)
    echo "ERROR: $solver: behind sens v(c), v(c) of an operating point is $&const.d of its value away from what it was before the analysis, expected less than 1e-6"
    quit 1
  end

* --- the second analysis has what the first has
  foreach n rc re v1 vb q1:is q1:bf q1:vaf q1_area
    let const.ref = 0
    let const.ref = abs({$plot_sens1}.{$n}[0])
    if not (0 < const.ref)
      echo "ERROR: $solver: the first sens v(c) has 0 for $n"
      quit 1
    end
    let const.d = 1
    let const.d = abs({$plot_sens2}.{$n}[0] - {$plot_sens1}.{$n}[0]) / const.ref
    if not (const.d < 1e-6)
      print {$plot_sens1}.$n {$plot_sens2}.$n
      echo "ERROR: $solver: $n of a second sens v(c) is $&const.d of its value away from what the first has, expected less than 1e-6"
      quit 1
    end
  end
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end

echo "INFO: behind a sensitivity analysis a transistor has the operating point it had, and a second analysis has the values of the first, with Sparse and with KLU"
quit 0
