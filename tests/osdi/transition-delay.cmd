* transition() with a delay: the waveform of transition-ramp.cmd, 2 ns later
*
* td = 2 ns, tr = 1 ns, tf = 2 ns. The input level changes between 2.0005 ns
* and 2.001 ns and between 8.0005 ns and 8.001 ns; the output starts to move
* td after that and not before. See transition-ramp.cmd for the reasoning
* behind the tolerances and for how this directory asserts.

set prompt = ""
osdi quant_hs.osdi
source quant-delay.cir
tran 5p 18n

* --- the output does not move during the delay ----------------------------
meas tran v39 find v(out) at=3.9n
if abs(v39) > 1e-9
  echo "ERROR: v(out) at 3.9 ns is $&v39, expected 0: the delay is not over"
  quit 1
end
meas tran v99 find v(out) at=9.9n
if abs(v99 - 1) > 1e-9
  echo "ERROR: v(out) at 9.9 ns is $&v99, expected 1: the delay is not over"
  quit 1
end
meas tran v16 find v(out) at=16n
if abs(v16) > 1e-9
  echo "ERROR: v(out) at 16 ns is $&v16, expected 0"
  quit 1
end

* --- the rise, td later ----------------------------------------------------
let r50 = -1
meas tran r50 when v(out)=0.5 rise=1
if abs(r50 - 4.50075e-9) > 0.35e-12
  echo "ERROR: the rise passes 0.5 V at $&r50, expected 4.5005 ns to 4.501 ns"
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

* --- the fall, td later ----------------------------------------------------
let f50 = -1
meas tran f50 when v(out)=0.5 fall=1
if abs(f50 - 11.00075e-9) > 0.35e-12
  echo "ERROR: the fall passes 0.5 V at $&f50, expected 11.0005 ns to 11.001 ns"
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

echo "INFO: transition() delayed both ramps by td"
quit 0
