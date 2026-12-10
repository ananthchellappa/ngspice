* @(initial_step or cross() or cross()): once per timepoint
*
* The statement of an event list runs once at a timepoint at which any of
* its events occurs, also when two of them occur there. Here it counts: 1
* for initial_step, then 5 for the rising crossings of a. Two falling
* crossings of b are in the list too, but they fall on crossings of a, so
* they add nothing. A second statement on b alone counts those two.
*
* None of the three cross() calls names a tolerance; the loader's default
* is a thousandth of the print step.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-or.cir
tran 5n 1u 0 20n

meas tran c find v(cnt) at=50n
if abs(c - 1) > 1e-9
  echo "ERROR: the list has run $&c times at 50 ns, expected 1 (initial_step)"
  quit 1
end
meas tran c find v(cnt) at=250n
if abs(c - 2) > 1e-9
  echo "ERROR: the list has run $&c times at 250 ns, expected 2"
  quit 1
end
meas tran c find v(cnt) at=450n
if abs(c - 3) > 1e-9
  echo "ERROR: the list has run $&c times at 450 ns, expected 3: a and b cross together at 305 ns, which is one timepoint"
  quit 1
end
meas tran c find v(cnt) at=990n
if abs(c - 6) > 1e-9
  echo "ERROR: the list has run $&c times at the end, expected 6"
  quit 1
end
meas tran c find v(cntb) at=250n
if abs(c) > 1e-9
  echo "ERROR: $&c falling crossings of b at 250 ns, expected 0"
  quit 1
end
meas tran c find v(cntb) at=990n
if abs(c - 2) > 1e-9
  echo "ERROR: $&c falling crossings of b at the end, expected 2"
  quit 1
end

echo "INFO: an event list ran once per timepoint"
quit 0
