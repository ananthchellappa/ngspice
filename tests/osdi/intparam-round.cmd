* a number with a fraction for an integer parameter is rounded to the
* nearest integer, and an exact half away from zero
*
* A card may give a number with a fraction for a parameter that is an
* integer: im=-2.5. Verilog-AMS (LRM 2023, 4.2.1.1) converts a real to an
* integer by rounding to the nearest one, and a value that lies half way
* between two integers away from zero: -2.5 is -3 and 2.5 is 3. ngspice
* took the integer below the value plus one half, floor(x + 0.5), which is
* the same for every value but a negative exact half: -2.5 became -2.
*
* The rule is that of the netlist parser for an integer parameter of any
* device (INPgetValue()) and of the alter and altermod commands (doset()).
* A Verilog-A module shows it best, since it can print what arrived:
* vecparam_hs.osdi is vecparam.va compiled with hidden state (openvaf-r
* -s), with the integer im of the model, the integer ii of the instance
* and the array n of three integers of the model. Its output si is
* im + 10 ii and its output sn is n[0] + 10 n[1] + 100 n[2], in volts.
*
* intparam-round.cir gives negative and positive halves on model cards and
* on instance lines, one of each from a .param, in the array, and beside
* them values that are no half: they are as they always were. Then alter
* gives a negative half to ii of one instance, altermod one to im of its
* model and altermod three values to the array n of another model, and a
* second transient shows what arrived.
*
* The module prints its values at the first point of a transient, and
* intparam-round.expect holds the lines; intparam-round.absent holds the
* lines of a ngspice that rounds a negative half towards zero.
*
* Each run is named by its plot, tran1 and tran2: were the second
* analysis not run, the vectors of the current plot would be those of the
* first.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far a slow transient is has no end, and what the
* module prints next would not be at the start of a line
set norefvalue
osdi vecparam_hs.osdi

* defined before the first analysis, with values that fail: they keep them
* if an analysis leaves no vectors
let ran = 0
let c = 1

* --- from the cards ------------------------------------------------------------
source intparam-round.cir
tran 1u 2u
let ran = length(tran1.time)
if ran < 2
  echo "ERROR: the transient did not run, a card of intparam-round.cir was refused"
  quit 1
end

* im + 10 ii
let c = 1
let c = vecmax(abs(tran1.v(sia) + 43))
if c > 1e-9
  echo "ERROR: im=-2.5 on a model card and ii=-3.5 on an instance line are not -3 and -4: v(sia) differs from -43 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sib) - 43))
if c > 1e-9
  echo "ERROR: im=2.5 on a model card and ii=3.5 on an instance line are not 3 and 4: v(sib) differs from 43 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sid) + 33))
if c > 1e-9
  echo "ERROR: im and ii from a .param that is -2.5 are not -3 and -3: v(sid) differs from -33 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sie) + 19))
if c > 1e-9
  echo "ERROR: ii=-2.4 is not -2: v(sie) differs from -19 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sif) + 29))
if c > 1e-9
  echo "ERROR: ii=-2.6 is not -3: v(sif) differs from -29 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sig) + 9))
if c > 1e-9
  echo "ERROR: ii=-0.5 is not -1: v(sig) differs from -9 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sih) - 11))
if c > 1e-9
  echo "ERROR: ii=0.5 is not 1: v(sih) differs from 11 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sii) + 69))
if c > 1e-9
  echo "ERROR: ii=-7 is not -7: v(sii) differs from -69 V by $&c"
  quit 1
end

* n[0] + 10 n[1] + 100 n[2]
let c = 1
let c = vecmax(abs(tran1.v(snc) + 73))
if c > 1e-9
  echo "ERROR: n=[-2.5 2.5 -0.5] is not -3, 3 and -1: v(snc) differs from -73 V by $&c"
  quit 1
end

* --- from alter and altermod -----------------------------------------------------
let ran = 0
alter nrh ii = -2.5
altermod re im = -4.5
altermod rc n = [ -1.5 1.5 3 ]
tran 1u 2u
let ran = length(tran2.time)
if ran < 2
  echo "ERROR: the transient behind alter and altermod did not run"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(sih) + 35))
if c > 1e-9
  echo "ERROR: alter ii = -2.5 and altermod im = -4.5 are not -3 and -5: v(sih) differs from -35 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran2.v(snc) - 318))
if c > 1e-9
  echo "ERROR: altermod n = [ -1.5 1.5 3 ] is not -2, 2 and 3: v(snc) differs from 318 V by $&c"
  quit 1
end
* the model of nri was not altered
let c = 1
let c = vecmax(abs(tran2.v(sii) + 69))
if c > 1e-9
  echo "ERROR: an instance of a model that was not altered changed: v(sii) differs from -69 V by $&c"
  quit 1
end

echo "INFO: a negative exact half for an integer parameter was rounded away from zero, from model cards, instance lines, a .param, an array, alter and altermod"
quit 0
