* @(cross(expr, dir, time_tol, expr_tol, enable)): enable is looked at
*
* The fifth argument switches the event off while it is zero. Here it is
* V(gate) > 0.5. Six crossings fall before the gate closes at 330 ns, seven
* while it is closed, and six after it opens again at 681 ns. Opening the
* gate is not an event: V(in) is above the threshold on both sides of it.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi cross_hs.osdi
source cross-enable.cir
tran 5n 1u 0 20n

meas tran c find v(cnt) at=320n
if abs(c - 6) > 1e-9
  echo "ERROR: $&c events before the gate closes, expected 6"
  quit 1
end
meas tran c find v(cnt) at=670n
if abs(c - 6) > 1e-9
  echo "ERROR: $&c events at 670 ns, expected 6: seven crossings fell while enable was 0"
  quit 1
end
meas tran c find v(cnt) at=700n
if abs(c - 6) > 1e-9
  echo "ERROR: $&c events at 700 ns, expected 6: opening the gate is not a crossing"
  quit 1
end
meas tran c find v(cnt) at=990n
if abs(c - 12) > 1e-9
  echo "ERROR: $&c events at the end, expected 12"
  quit 1
end

echo "INFO: cross() counted the crossings that fell while enable was nonzero"
quit 0
