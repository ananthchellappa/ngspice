* Behind the command sens, every analysis has the sources of the circuit
*
* In one session a transient behind the command sens was solved with
* every independent voltage source at 0 V, at every timepoint and without
* a message, whatever the source was: a dc value alone, a pwl or a sine
* waveform. An operating point behind it took 0 for a source of either
* kind that has a waveform and no dc value (doc/codex/issues/0095).
*
* The sensitivity analysis sets one parameter of one device after the
* other to a value a millionth away, and it set the old value again
* through the routine of the device (sens_sens() in
* src/spicelib/analysis/cktsens.c). For a voltage source these are also
* pwr and freq, and VSRCparam() makes the source a port source when one
* of them is set: a port source without a power is 0 V in a transient.
* The dc value of a source that has none was given from then on, with 0,
* and an operating point takes a dc value that is given. The analysis now
* puts back what the device held (doc/codex/issues/0108), and
* sens-keep-tran.cmd holds that for a transient and one source with a dc
* value. This test holds it for the kinds of sources and for the analyses
* that read them.
*
* sens-keep-sources.cir, with Sparse and then with KLU, on a circuit that
* is read once for each solver and has run no analysis before the first
* sens. For the dc form of the command and then for the ac form:
*
*   sens v(out) [ac dec 1 1k 10k]   its values
*   tran 100n 300n                  the eight sources, in every row
*   op                              the same
*   dc vdc 0 0.2 0.1                the same
*   ac dec 1 1k 10k                 the same
*   sens v(out) [ac dec 1 1k 10k]   its values once more
*
* A source is held against what the deck says of it, not against a run
* before the analysis:
*
*   source                      tran, at the time t        op    ac
*   vdc    dc 0.1               0.1                        0.1   0
*   vpwl   dc 0.1 ac 1 pwl      0.3 + 0.3e6 t              0.1   1
*   vsin   dc 0.1 sin           0.3 + 0.1 sin(2 pi t/1u)   0.1   0
*   vwave  sin, no dc value     0.2 + 0.1 sin(2 pi t/1u)   0.2   0
*   idc    dc 1m                1m                         1m    0
*   ipwl   dc 1m ac 1 pwl       3m + 3e3 t                 1m    1
*   isin   dc 1m sin            3m + 1m sin(2 pi t/1u)     1m    0
*   iwave  pwl, no dc value     2m + 2e3 t                 2m    0
*
* and in the dc sweep each has its value of the operating point, but vdc,
* which is swept. A voltage is read at the node of the source, a current
* over the resistor between the source and the node out.
*
* The sensitivity analysis is held against the derivative of v(out),
* within 1e-4: 0.2 for the dc value of vdc, vpwl and vsin, 200 for that of
* idc, ipwl and isin and v(out) / 5k for the load rl, and in the ac form
* 0.2 and 200 for the ac value of vpwl and of ipwl and v(out) / 5k for the
* load, in both rows. The dc value of vwave and of iwave is not asked: for
* a parameter that the deck does not give the analysis answers what giving
* it does (doc/codex/issues/0108, "Also Met, Not Changed").
*
* It fails on a ngspice that sets the old value and leaves the source as
* that call made it: the first transient has 0 V at vdc in every row.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first. The rows of a vector are judged one by one, 1
* for a row that is near, and the smallest of these must be 1. Each number
* that a check reads is seeded with a value that fails, and each check
* passes on a comparison that a number which is none does not pass. The
* analyses that were checked are counted.

set prompt = ""
set num_threads = 1
let c = 0
let rows = 0
let checked = 0
let rounds = 0

* --- what the sensitivity analysis has to answer, dc and ac
setplot new
set gold_dc = "$curplot"
let vdc = 0.2
let vpwl = 0.2
let vsin = 0.2
let idc = 200
let ipwl = 200
let isin = 200
let rl = 1.1 / 5e3
setplot new
set gold_ac = "$curplot"
let vpwl_acmag = 0.2
let ipwl_acmag = 200
let rl = 200.2 / 5e3

foreach solver sparse klu
  source sens-keep-sources.cir
  option $solver

  foreach form dc ac
    set form_ac = 1
    strcmp form_ac "$form" "ac"
    if $form_ac eq 0
      set gold = "$gold_ac"
      set sens_names = ( vpwl_acmag ipwl_acmag rl )
      set sens_rows = 2
    else
      set gold = "$gold_dc"
      set sens_names = ( vdc vpwl vsin idc ipwl isin rl )
      set sens_rows = 1
    end

    foreach pass first second

* --- the sensitivity analysis, and what it answers
      set before = "$curplot"
      if $form_ac eq 0
        sens v(out) ac dec 1 1k 10k
      else
        sens v(out)
      end
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $solver: the $pass sens v(out) $form left no plot"
        quit 1
      end
      set plot_sens = "$curplot"
      foreach n $sens_names
        let const.rows = -1
        let const.rows = length({$plot_sens}.$n) - $sens_rows
        if not (abs(const.rows) < 0.5)
          echo "ERROR: $solver: $n of the $pass sens v(out) $form has not $sens_rows rows"
          quit 1
        end
        let const.c = 0
        let const.c = vecmin(abs({$plot_sens}.$n - {$gold}.$n) lt 1e-4 * abs({$gold}.$n))
        if not (0.5 < const.c)
          print {$plot_sens}.$n {$gold}.$n
          echo "ERROR: $solver: $n of the $pass sens v(out) $form is not within 1e-4 of the derivative of v(out) in every row"
          quit 1
        end
      end
      let const.checked = const.checked + 1

* --- behind the first one, the analyses that read the sources
      set pass_first = 1
      strcmp pass_first "$pass" "first"
      if $pass_first eq 0
        foreach an tran op dc ac
          foreach kind tran op dc ac
            set an_$kind = 1
            strcmp an_$kind "$an" "$kind"
          end
          set before = "$curplot"
          if $an_tran eq 0
            tran 100n 300n
          end
          if $an_op eq 0
            op
          end
          if $an_dc eq 0
            dc vdc 0 0.2 0.1
          end
          if $an_ac eq 0
            ac dec 1 1k 10k
          end
          set same = 0
          strcmp same "$curplot" "$before"
          if $same eq 0
            echo "ERROR: $solver: $an behind sens v(out) $form left no plot"
            quit 1
          end

* what the deck says of each source: in an operating point,
          set rows_least = 1
          set rows_most = 1
          let want_vdc = 0.1
          let want_vpwl = 0.1
          let want_vsin = 0.1
          let want_vwave = 0.2
          let want_idc = 1e-3
          let want_ipwl = 1e-3
          let want_isin = 1e-3
          let want_iwave = 2e-3
* in a transient,
          if $an_tran eq 0
            set rows_least = 10
            set rows_most = 100000
            let want_vpwl = 0.3 + 0.3e6 * time
            let want_vsin = 0.3 + 0.1 * sin(2 * pi * 1e6 * time)
            let want_vwave = 0.2 + 0.1 * sin(2 * pi * 1e6 * time)
            let want_ipwl = 3e-3 + 3e3 * time
            let want_isin = 3e-3 + 1e-3 * sin(2 * pi * 1e6 * time)
            let want_iwave = 2e-3 + 2e3 * time
          end
* in the three rows of the sweep of vdc,
          if $an_dc eq 0
            set rows_least = 3
            set rows_most = 3
            let want_vdc = 0.1 * vector(3)
          end
* and in the two rows of the ac analysis
          if $an_ac eq 0
            set rows_least = 2
            set rows_most = 2
            let want_vdc = 0
            let want_vpwl = 1
            let want_vsin = 0
            let want_vwave = 0
            let want_idc = 0
            let want_ipwl = 1
            let want_isin = 0
            let want_iwave = 0
          end

* what the analysis has for it
          foreach n vdc vpwl vsin vwave
            let got_$n = v(n_$n)
          end
          foreach n idc ipwl isin iwave
            let got_$n = (v(n_$n) - v(out)) / 1e3
          end

          foreach n vdc vpwl vsin vwave idc ipwl isin iwave
            let const.rows = 0
            let const.rows = length(got_$n)
            if not ($rows_least - 0.5 < const.rows)
              echo "ERROR: $solver: $an behind sens v(out) $form has $&const.rows rows of the source $n, expected $rows_least at least"
              quit 1
            end
            if not (const.rows < $rows_most + 0.5)
              echo "ERROR: $solver: $an behind sens v(out) $form has $&const.rows rows of the source $n, expected $rows_most at most"
              quit 1
            end
            let const.c = 0
            let const.c = vecmin(abs(got_$n - want_$n) lt (1e-6 * abs(want_$n) + 1e-12))
            if not (0.5 < const.c)
              print got_$n want_$n
              echo "ERROR: $solver: in $an behind sens v(out) $form, the source $n is not within 1e-6 of its value in every row"
              quit 1
            end
          end
          let const.checked = const.checked + 1
        end
      end
    end
  end
  remcirc
  let const.rounds = const.rounds + 1
end

* a command that fails ends the loop: both rounds came to their end, and
* in each the two forms had two sensitivity analyses and four others
if not (abs(const.rounds - 2) < 0.5)
  echo "ERROR: $&const.rounds of the two rounds, with Sparse and with KLU, came to their end"
  quit 1
end
if not (abs(const.checked - 24) < 0.5)
  echo "ERROR: $&const.checked of the 24 analyses were checked"
  quit 1
end

echo "INFO: behind the command sens, dc and ac, a transient, an operating point, a dc sweep and an ac analysis have the eight sources of the deck, and the sensitivity analysis has its values twice, with Sparse and with KLU"
quit 0
