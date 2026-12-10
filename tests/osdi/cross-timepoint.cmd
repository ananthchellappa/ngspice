* @(cross()) in a module without hidden state: a timepoint at the threshold
*
* crosstp.osdi is compiled without -s. Its event has an empty statement, so
* there is nothing to commit and nothing that accept() would have to rotate;
* what is left of the event is that the simulator puts a timepoint no more
* than time_tol after each crossing. With steps of 100 ns the nearest
* timepoint would otherwise be tens of nanoseconds away.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi crosstp.osdi
source cross-timepoint.cir
tran 100n 3u 0 100n

let tol = 1.0001e-12
let k = 0
while k < 3
  let tc = 0.0484933420103e-6 + k * 1e-6
  let hit = vecmax((time ge tc) and (time le tc + tol))
  if hit < 0.5
    echo "ERROR: no timepoint within 1 ps after the rising crossing at $&tc"
    quit 1
  end
  let tc = 0.4515066579897e-6 + k * 1e-6
  let hit = vecmax((time ge tc) and (time le tc + tol))
  if hit < 0.5
    echo "ERROR: no timepoint within 1 ps after the falling crossing at $&tc"
    quit 1
  end
  let k = k + 1
end

echo "INFO: a timepoint within 1 ps after each of six crossings"
quit 0
