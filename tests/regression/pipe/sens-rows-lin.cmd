* sens ... ac lin has the frequencies it was asked for
*
* A linear sweep of an ac sensitivity analysis over N points from f1 to
* f2 is f1, f1 + (f2 - f1)/(N - 1), ... f2.
* inc_freq() in src/spicelib/analysis/cktsens.c went from one frequency
* to the next by asking for LINEAR, the name of a step of another
* analysis, where the steps of this one are SENS_LINEAR and its
* neighbours: it took every sweep for one by decades or octaves and
* multiplied the frequency by the step, and count_steps() had divided the
* range by N for that step. 'lin 3 1k 3k' was 1 kHz, 666.7 kHz and
* 444.4 MHz.
*
* sens-rows-rc.cir, with Sparse and then with KLU:
*
*   sens v(3) ac lin 3 1k 3k     three rows: 1 kHz, 2 kHz and 3 kHz
*
* and for each of the three frequencies, on the circuit read anew:
*
*   sens v(3) ac lin 1 f f       one row, at f
*
* A row of the sweep has the frequency that was asked for, and for every
* resistor, every capacitor and the amplitude of the source the value
* that the analysis at that one frequency has. The frequencies are the
* numbers of the command; no result is written down.
*
* It fails on a ngspice that multiplies: the second row of the sweep is
* then at 666.7 kHz.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first, and the plots are kept by name. Each number
* that a check reads is seeded with a value that fails, and each check
* passes on a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let d = 1
let ref = 0
let rows = 0
let k = 0
let rounds = 0

foreach solver sparse klu

* --- the sweep
  source sens-rows-rc.cir
  option $solver
  set before = "$curplot"
  sens v(3) ac lin 3 1k 3k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: sens v(3) ac lin 3 1k 3k left no plot"
    quit 1
  end
  set plot_sweep = "$curplot"
  remcirc
  let const.rows = 0
  let const.rows = length({$plot_sweep}.frequency)
  if not (abs(const.rows - 3) < 0.5)
    echo "ERROR: $solver: sens v(3) ac lin 3 1k 3k has $&const.rows rows, expected 3"
    quit 1
  end

* --- one frequency after the other, on a circuit read anew
  let const.k = 0
  foreach f 1k 2k 3k
    let const.d = 1
    let const.d = abs({$plot_sweep}.frequency[$&const.k] - $f) / $f
    if not (const.d < 1e-9)
      print {$plot_sweep}.frequency
      echo "ERROR: $solver: row $&const.k of sens v(3) ac lin 3 1k 3k is not at $f Hz"
      quit 1
    end
    source sens-rows-rc.cir
    option $solver
    set before = "$curplot"
    sens v(3) ac lin 1 $f $f
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver: sens v(3) ac lin 1 $f $f left no plot"
      quit 1
    end
    set plot_one = "$curplot"
    remcirc
    let const.d = 1
    let const.d = abs({$plot_one}.frequency[0] - $f) / $f
    if not (const.d < 1e-9)
      print {$plot_one}.frequency
      echo "ERROR: $solver: sens v(3) ac lin 1 $f $f is not at $f Hz"
      quit 1
    end
    foreach n r1 r2 r3 c1 c2 v1_acmag
      let const.ref = 0
      let const.ref = abs({$plot_one}.{$n}[0])
      if not (0 < const.ref)
        echo "ERROR: $solver: sens v(3) ac lin 1 $f $f has 0 for $n"
        quit 1
      end
      let const.d = 1
      let const.d = abs({$plot_sweep}.{$n}[$&const.k] - {$plot_one}.{$n}[0]) / const.ref
      if not (const.d < 1e-6)
        print {$plot_sweep}.$n {$plot_one}.$n
        echo "ERROR: $solver: $n in row $&const.k of sens v(3) ac lin 3 1k 3k is $&const.d of its value away from what the analysis at $f Hz alone has, expected less than 1e-6"
        quit 1
      end
    end
    let const.k = const.k + 1
  end
  if not (abs(const.k - 3) < 0.5)
    echo "ERROR: $solver: $&const.k of the three frequencies were compared"
    quit 1
  end
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end

echo "INFO: sens ... ac lin 3 1k 3k is at 1 kHz, 2 kHz and 3 kHz, and each row has the values of the analysis at that one frequency, with Sparse and with KLU"
quit 0
