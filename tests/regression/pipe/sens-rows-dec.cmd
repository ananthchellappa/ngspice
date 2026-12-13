* Every row of sens ... ac has the values of the analysis at that frequency
*
* The ac sensitivity analysis goes through all parameters of all devices
* once for each frequency. One of them is the parameter ac of a resistor,
* its resistance for the ac analyses, which a resistor need not have:
* without it the resistance is taken. RESparam() notes a parameter that
* is set as given, so with the old value set again the resistor kept an
* ac resistance of its own, and from the second frequency on a change of
* the resistance changed nothing in the ac load: the sensitivity to the
* value of every resistor was 0 in every row but the first. sens_sens()
* in src/spicelib/analysis/cktsens.c now takes the change of a parameter
* back by putting back what the device held.
*
* sens-rows-rc.cir, with Sparse and then with KLU:
*
*   sens v(3) ac dec 1 1k 100k   three rows: 1 kHz, 10 kHz and 100 kHz
*
* and for each of the three frequencies, on the circuit read anew:
*
*   sens v(3) ac lin 1 f f       one row, at f
*
* A row of the sweep has, for every resistor, every capacitor and the
* amplitude of the source, the value that the analysis at that one
* frequency has, which must not be 0. The frequencies are the numbers of
* the command; no result is written down.
*
* It fails on a ngspice that leaves the ac resistance given: r1 is then 0
* in the second row of the sweep. And on one that leaves the supply and
* the current source of the deck, which have no ac value, with the
* amplitude 1 that VSRCtemp() and ISRCtemp() take for a source whose
* phase is set: from the second row on the circuit then has three
* sources, and no value is that of the analysis at one frequency.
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
  sens v(3) ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: sens v(3) ac dec 1 1k 100k left no plot"
    quit 1
  end
  set plot_sweep = "$curplot"
  remcirc
  let const.rows = 0
  let const.rows = length({$plot_sweep}.frequency)
  if not (abs(const.rows - 3) < 0.5)
    echo "ERROR: $solver: sens v(3) ac dec 1 1k 100k has $&const.rows rows, expected 3"
    quit 1
  end

* --- one frequency after the other, on a circuit read anew
  let const.k = 0
  foreach f 1k 10k 100k
    let const.d = 1
    let const.d = abs({$plot_sweep}.frequency[$&const.k] - $f) / $f
    if not (const.d < 1e-9)
      print {$plot_sweep}.frequency
      echo "ERROR: $solver: row $&const.k of sens v(3) ac dec 1 1k 100k is not at $f Hz"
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
        echo "ERROR: $solver: $n in row $&const.k of sens v(3) ac dec 1 1k 100k is $&const.d of its value away from what the analysis at $f Hz alone has, expected less than 1e-6"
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

echo "INFO: every row of sens ... ac dec 1 1k 100k has the values of the analysis at that one frequency, the resistors too, with Sparse and with KLU"
quit 0
