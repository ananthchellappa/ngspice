* absdelay() in a transient still works
*
* The delay line shares OSDIaccept() and OSDIload() with the hidden-state
* code, and it is the one OSDI 0.5 feature this simulator had before. This
* deck holds what it did then: V(out) is V(in) 1 ns later. The loader
* interpolates the delayed value between accepted timepoints, which puts the
* 1 ps edge a few ps off, so the crossings are asserted to 5 ps.
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi absdelay_compact.osdi
source absdelay.cir
tran 5p 16n

meas tran a find v(out) at=1n
if abs(a) > 1e-9
  echo "ERROR: v(out) at 1 ns is $&a, expected 0"
  quit 1
end
meas tran a find v(out) at=2.9n
if abs(a) > 1e-9
  echo "ERROR: v(out) at 2.9 ns is $&a, expected 0: the delay is 1 ns"
  quit 1
end
meas tran a find v(out) at=5n
if abs(a - 1) > 1e-9
  echo "ERROR: v(out) at 5 ns is $&a, expected 1"
  quit 1
end
let r50 = -1
meas tran r50 when v(out)=0.5 rise=1
if abs(r50 - 3.0005e-9) > 5e-12
  echo "ERROR: the delayed rise passes 0.5 V at $&r50, expected 3.0005 ns"
  quit 1
end
let f50 = -1
meas tran f50 when v(out)=0.5 fall=1
if abs(f50 - 9.0005e-9) > 5e-12
  echo "ERROR: the delayed fall passes 0.5 V at $&f50, expected 9.0005 ns"
  quit 1
end

echo "INFO: absdelay() delayed both edges by td"
quit 0
