* With KLU, the ac sensitivity analysis of a circuit with a numerical
* device of CIDER is refused, and ngspice goes on
*
* The small signal code of CIDER has no KLU. The ac analysis says so and
* ends ngspice: the routines of CIDER look at the mode of the circuit,
* which the ac analysis sets. The sensitivity analysis does not set it,
* loads the ac matrix of the device all the same, and the run ended with
* a segmentation fault in the factorization of the device's own matrix.
* sens_sens() in src/spicelib/analysis/cktsens.c now refuses an ac
* sensitivity analysis with KLU of a circuit that has such a device,
* with a message, before it does anything: no plot is made and the
* circuit is as it was. The message is not looked at here, the driver
* has the exit status only.
*
* rawfile-ac-device-cider.cir: a numerical diode in one dimension behind
* 10 Ohm, so this is a test of a build with CIDER only (--enable-cider).
*
*   KLU     sens v(a) ac   refused: no plot
*   KLU     sens v(a) dc   on the same circuit: runs, rs has a value
*   Sparse  sens v(a) ac   on the circuit read anew: three rows, and rs
*                          has a value (in the first row: behind it the
*                          analysis has 0 for a resistor with both
*                          solvers, doc/codex/issues/0102)
*
* It fails on a ngspice that runs into the factorization (exit status
* 139) and on one that ends itself at the refusal. If the small signal
* code of CIDER learns KLU, the first part is to compare KLU with Sparse
* as sens-klu.cmd does.
*
* Every check is fail-fast with 'quit 1', is seeded with a value that
* fails and passes on a comparison that a number which is none does not
* pass.

set prompt = ""
set num_threads = 1
let c = 0
let rows = 0

* --- KLU, ac: refused
source rawfile-ac-device-cider.cir
option klu
set before = "$curplot"
sens v(a) ac dec 1 1meg 100meg
set same = 1
strcmp same "$curplot" "$before"
if $same ne 0
  echo "ERROR: KLU, sens v(a) ac: the analysis left a plot where it is to be refused"
  quit 1
end

* --- KLU, dc: ngspice goes on with the circuit
set before = "$curplot"
sens v(a) dc
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: KLU, sens v(a) dc behind the refusal: the analysis left no plot"
  quit 1
end
let const.c = 0
let const.c = vecmax(abs(rs))
if not (0 < const.c)
  echo "ERROR: KLU, sens v(a) dc behind the refusal: no value that is not 0 for rs"
  quit 1
end
remcirc

* --- Sparse, ac: runs
source rawfile-ac-device-cider.cir
option sparse
set before = "$curplot"
sens v(a) ac dec 1 1meg 100meg
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: Sparse, sens v(a) ac: the analysis left no plot"
  quit 1
end
let const.rows = 0
let const.rows = length(frequency)
if not (abs(const.rows - 3) < 0.5)
  echo "ERROR: Sparse, sens v(a) ac: $&const.rows rows, expected 3"
  quit 1
end
let const.c = 0
let const.c = vecmax(abs(rs))
if not (0 < const.c)
  print rs
  echo "ERROR: Sparse, sens v(a) ac: no value that is not 0 for rs"
  quit 1
end

echo "INFO: with KLU the ac sensitivity analysis of a circuit with a numerical device of CIDER is refused and the dc analysis runs behind it; with Sparse the ac analysis runs"
quit 0
