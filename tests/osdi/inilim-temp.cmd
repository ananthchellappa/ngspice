* $simparam("iniLim") is 0 where a module is told a temperature, at every
* point of a sweep of the temperature
*
* inilim-setup.cmd says what the rule is and what the two modules of
* inilim.cir are. A change of the temperature calls the set-up code of
* every module again, in the mode that the sweep is in there: with
* MODEINITJCT where the sweep sets its first temperature, and where the
* inner one of two sweeps has passed its last point and the temperature
* takes its next step. A loader that takes the value of a set-up from the
* mode gives the module 1 at those points (doc/codex/issues/0139).
*
* Two sweeps, on one thread:
*   0  dc temp 10 30 10                  3 rows
*   1  dc v1 1 2 0.5 temp 20 30 10       6 rows
* What is held: x of both modules is 0 at every row. A loader that reads
* the mode has in 0 the x of n1, which keeps nothing, at 1 in the first
* row and at 0 in the two behind it, and the x of n2, which keeps what
* the start of the sweep gave it, at 1 in all three; in 1 it has both at
* 1 in every row.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi inilim_compact.osdi
osdi inilimkeep_hs.osdi
source inilim.cir

* defined before the first analysis, each with a value that fails
* per sweep: the rows, and the largest |x| of n1 (a) and of n2 (b) in them
let rows = vector(2) - 1000
let amax = vector(2) + 1000
let bmax = vector(2) + 1000

set before = "$curplot"
dc temp 10 30 10
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 0: the sweep of the temperature left no plot"
  quit 1
end
let xa = v(in) / v(a) - 3
let xb = v(in) / v(b) - 3
let const.rows[0] = length(xa)
let const.amax[0] = vecmax(abs(xa))
let const.bmax[0] = vecmax(abs(xb))
* what each set-up was given, for the reader of a run that fails below
let i = 0
while i < length(xa)
  let ra = floor(xa[i] * 1e6 + 0.5) / 1e6
  let rb = floor(xb[i] * 1e6 + 0.5) / 1e6
  echo "INFO: 0, row $&i: iniLim at the set-up of n1, which keeps nothing: $&ra, of n2, which keeps x: $&rb"
  let i = i + 1
end

set before = "$curplot"
dc v1 1 2 0.5 temp 20 30 10
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 1: the sweep of the source inside the sweep of the temperature left no plot"
  quit 1
end
let xa = v(in) / v(a) - 3
let xb = v(in) / v(b) - 3
let const.rows[1] = length(xa)
let const.amax[1] = vecmax(abs(xa))
let const.bmax[1] = vecmax(abs(xb))
let i = 0
while i < length(xa)
  let ra = floor(xa[i] * 1e6 + 0.5) / 1e6
  let rb = floor(xb[i] * 1e6 + 0.5) / 1e6
  echo "INFO: 1, row $&i: iniLim at the set-up of n1, which keeps nothing: $&ra, of n2, which keeps x: $&rb"
  let i = i + 1
end

let s = 0
foreach need 3 6
  let r = const.rows[s]
  if not (abs(r - $need) < 0.5)
    echo "ERROR: $&s: the sweep has $&r rows, expected $need"
    quit 1
  end
  let x = const.amax[s]
  if not (x < 1e-6)
    echo "ERROR: $&s: n1, which keeps nothing, has x off 0 by up to $&x in the $&r rows, expected 0 in every one: where a module is told a temperature, the first value of its variable is given 0 for iniLim, whatever mode the sweep is in"
    quit 1
  end
  let x = const.bmax[s]
  if not (x < 1e-6)
    echo "ERROR: $&s: n2, which keeps x, has x off 0 by up to $&x in the $&r rows, expected 0 in every one: where a sweep starts, the analog initial block of the module is given 0 for iniLim, whatever mode the sweep is in"
    quit 1
  end
  echo "INFO: $&s: $&r rows, x of both modules 0 in every one"
  let s = s + 1
end

echo "INFO: a module is given 0 for iniLim where it is told a temperature: at the first temperature of a sweep and at each temperature of a sweep around a sweep of a source"
quit 0
