* transition() keeps every change that is posted inside one delay
*
* td = 10 ns, tr = tf = 0.1 ns, and the input level changes six times between
* 1 ns and 6 ns. All six changes are waiting when the first one starts at
* 11 ns, and each of them has to come out, 10 ns after it went in. An
* implementation with a fixed number of slots merges or drops some of them.
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi quant_hs.osdi
source quant-queue.cir
tran 10p 18n

meas tran v109 find v(out) at=10.9n
if abs(v109) > 1e-9
  echo "ERROR: v(out) at 10.9 ns is $&v109, expected 0: nothing is due yet"
  quit 1
end
meas tran v115 find v(out) at=11.5n
if abs(v115 - 1) > 1e-9
  echo "ERROR: v(out) at 11.5 ns is $&v115, expected 1 (first change)"
  quit 1
end
meas tran v125 find v(out) at=12.5n
if abs(v125) > 1e-9
  echo "ERROR: v(out) at 12.5 ns is $&v125, expected 0 (second change)"
  quit 1
end
meas tran v135 find v(out) at=13.5n
if abs(v135 - 1) > 1e-9
  echo "ERROR: v(out) at 13.5 ns is $&v135, expected 1 (third change)"
  quit 1
end
meas tran v145 find v(out) at=14.5n
if abs(v145) > 1e-9
  echo "ERROR: v(out) at 14.5 ns is $&v145, expected 0 (fourth change)"
  quit 1
end
meas tran v155 find v(out) at=15.5n
if abs(v155 - 1) > 1e-9
  echo "ERROR: v(out) at 15.5 ns is $&v155, expected 1 (fifth change)"
  quit 1
end
meas tran v165 find v(out) at=16.5n
if abs(v165) > 1e-9
  echo "ERROR: v(out) at 16.5 ns is $&v165, expected 0 (sixth change)"
  quit 1
end

* --- and each one 10 ns after it went in ----------------------------------
let r50 = -1
meas tran r50 when v(out)=0.5 rise=3
if abs(r50 - 15.05075e-9) > 0.35e-12
  echo "ERROR: the third rise passes 0.5 V at $&r50, expected 15.0505 ns to 15.051 ns"
  quit 1
end

echo "INFO: six changes posted inside one delay all came out"
quit 0
