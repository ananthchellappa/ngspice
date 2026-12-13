* The ac phase of a source without an ac value has no sensitivity
*
* A supply, or a current source, with a dc value only is no source in an
* ac analysis: its amplitude is 0, and so is the derivative of every
* output by its phase. The ac sensitivity analysis perturbs the phase
* like every other parameter, through VSRCparam() and ISRCparam(), which
* note the phase as given; VSRCtemp() and ISRCtemp() take the amplitude
* 1 for a source that has an ac phase and no amplitude, as for the word
* ac alone on its line. With that the supply was an ac source of 1 V
* while its phase was perturbed, and its phase had the transfer of the
* supply times 1e6 for a sensitivity, the largest number of the plot.
* The two routines leave the amplitude alone while the sensitivity
* analysis perturbs a parameter (CKTsensTemp of the circuit, set by
* sens_temp() in src/spicelib/analysis/cktsens.c).
*
* sens-rows-rc.cir, with Sparse and then with KLU:
*
*   sens v(3) ac dec 1 1k 100k   three rows
*
*   vdd_acphase, ib_acphase      0 in every row: neither has an ac value
*   v1_acphase, v1_acmag         not 0 in any row: v1 has ac 1
*   vdd_acmag, ib_acmag          not 0 in any row: the transfer from the
*                                supply and from the current source
*
* It fails on a ngspice that takes the amplitude 1 for the perturbed
* phase: vdd_acphase is then about 1e5.
*
* Every check is fail-fast with 'quit 1'. That the analysis left a plot
* of its own is checked first. Each number that a check reads is seeded
* with a value that fails, and each check passes on a comparison that a
* number which is none does not pass.

set prompt = ""
set num_threads = 1
let big = 1
let small = 0
let rows = 0
let rounds = 0

foreach solver sparse klu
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
  let const.rows = 0
  let const.rows = length(frequency)
  if not (abs(const.rows - 3) < 0.5)
    echo "ERROR: $solver: sens v(3) ac dec 1 1k 100k has $&const.rows rows, expected 3"
    quit 1
  end

  foreach n vdd_acphase ib_acphase
    let const.big = 1
    let const.big = vecmax(abs($n))
    if not (const.big < 1e-12)
      print $n
      echo "ERROR: $solver: $n of sens v(3) ac dec 1 1k 100k is up to $&const.big, expected 0 in every row for a source without an ac value"
      quit 1
    end
  end

  foreach n v1_acphase v1_acmag vdd_acmag ib_acmag
    let const.small = 0
    let const.small = vecmin(abs($n))
    if not (const.small > 1e-9)
      print $n
      echo "ERROR: $solver: $n of sens v(3) ac dec 1 1k 100k is as small as $&const.small in a row, expected a value in every row"
      quit 1
    end
  end

  remcirc
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end

echo "INFO: the ac phase of a source without an ac value has the sensitivity 0 in every row, with Sparse and with KLU"
quit 0
