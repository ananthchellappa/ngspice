* transition() ramps: a rise of tr and a fall of tf, with a timepoint at
* every corner
*
* quant_hs.osdi is quant.va compiled with hidden state (openvaf-r -s). Its
* input level changes at the first accepted timepoint after V(in) crosses
* 0.5 V, which is between 2.0005 ns and 2.001 ns for the step up and between
* 8.0005 ns and 8.001 ns for the step down, so every time below has a window
* of 0.5 ps and is asserted to 0.35 ps around the middle of it.
*
* The 0.1 % and 99.9 % crossings are what assert the corners: 'meas'
* interpolates between timepoints, so on a ramp whose ends are not timepoints
* they move by much more than the 0.2 ps allowed here.
*
* This directory asserts by exit code: every check is fail-fast with an
* explicit 'quit 1'. A 'when' measurement that finds nothing leaves its
* vector at the -1 it was seeded with, and so fails its check.

set prompt = ""
osdi quant_hs.osdi
source quant-ramp.cir
tran 5p 16n

* --- levels before, between and after the two ramps -----------------------
meas tran v1 find v(out) at=1n
if abs(v1) > 1e-9
  echo "ERROR: v(out) at 1 ns is $&v1, expected 0"
  quit 1
end
meas tran v5 find v(out) at=5n
if abs(v5 - 1) > 1e-9
  echo "ERROR: v(out) at 5 ns is $&v5, expected 1"
  quit 1
end
meas tran v14 find v(out) at=14n
if abs(v14) > 1e-9
  echo "ERROR: v(out) at 14 ns is $&v14, expected 0"
  quit 1
end

* --- the rise: tr = 1 ns, starting where the input crossed -----------------
let r50 = -1
meas tran r50 when v(out)=0.5 rise=1
if abs(r50 - 2.50075e-9) > 0.35e-12
  echo "ERROR: the rise passes 0.5 V at $&r50, expected 2.5005 ns to 2.501 ns"
  quit 1
end
let r001 = -1
let r999 = -1
meas tran r001 when v(out)=0.001 rise=1
meas tran r999 when v(out)=0.999 rise=1
let rspan = r999 - r001
if abs(rspan - 0.998e-9) > 0.2e-12
  echo "ERROR: the rise takes $&rspan from 0.1 % to 99.9 %, expected 0.998 ns"
  quit 1
end

* --- the fall: tf = 2 ns ----------------------------------------------------
let f50 = -1
meas tran f50 when v(out)=0.5 fall=1
if abs(f50 - 9.00075e-9) > 0.35e-12
  echo "ERROR: the fall passes 0.5 V at $&f50, expected 9.0005 ns to 9.001 ns"
  quit 1
end
let f999 = -1
let f001 = -1
meas tran f999 when v(out)=0.999 fall=1
meas tran f001 when v(out)=0.001 fall=1
let fspan = f001 - f999
if abs(fspan - 1.996e-9) > 0.4e-12
  echo "ERROR: the fall takes $&fspan from 99.9 % to 0.1 %, expected 1.996 ns"
  quit 1
end

echo "INFO: transition() ramped up in tr and down in tf, corners on timepoints"
quit 0
