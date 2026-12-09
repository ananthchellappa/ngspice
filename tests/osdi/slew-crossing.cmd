* slew() and last_crossing() need the time step and the accept() call
*
* Both operators keep their state inside the model. The simulator's part is
* to say how long the step is (OsdiSimInfo.dt) and to call the model's
* accept() when a timepoint is accepted, which is what makes the state of
* that timepoint the one the next step starts from. With no step length and
* no accept(), slew() limits nothing and last_crossing() never sees a
* crossing.
*
* up = 1 V/ns, dn = 0.5 V/ns. V(in) steps up at 2 ns and down at 8 ns in
* 1 ps, a thousand times faster than either limit, so V(sl) is a ramp of the
* limiting slope from the breakpoint at the foot of the edge. V(lc) is the
* time of the last rising crossing of 0.5 V in ns, and -1 V before there is
* one. The crossing is interpolated between two timepoints of a linear edge,
* so it is 2.0005 ns exactly.
*
* The second run asserts that an analysis starts with fresh hidden state:
* V(lc) at 1 ns is -1 V again, not the crossing time the first run left.
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi slewlc_hs.osdi
source slewlc.cir
tran 5p 14n

* --- slew: 1 V/ns up from 2 ns, 0.5 V/ns down from 8 ns --------------------
meas tran a find v(sl) at=1n
if abs(a) > 1e-9
  echo "ERROR: v(sl) at 1 ns is $&a, expected 0"
  quit 1
end
meas tran a find v(sl) at=2.5n
if abs(a - 0.5) > 2e-3
  echo "ERROR: v(sl) at 2.5 ns is $&a, expected 0.5 (1 V/ns from 2 ns)"
  quit 1
end
meas tran a find v(sl) at=3.5n
if abs(a - 1) > 1e-6
  echo "ERROR: v(sl) at 3.5 ns is $&a, expected 1"
  quit 1
end
meas tran a find v(sl) at=9n
if abs(a - 0.5) > 2e-3
  echo "ERROR: v(sl) at 9 ns is $&a, expected 0.5 (-0.5 V/ns from 8 ns)"
  quit 1
end
meas tran a find v(sl) at=10.5n
if abs(a) > 1e-6
  echo "ERROR: v(sl) at 10.5 ns is $&a, expected 0"
  quit 1
end

* --- last_crossing: -1 before, 2.0005 ns after, falling edge ignored -------
meas tran a find v(lc) at=1n
if abs(a + 1) > 1e-9
  echo "ERROR: v(lc) at 1 ns is $&a, expected -1: nothing has crossed yet"
  quit 1
end
meas tran a find v(lc) at=5n
if abs(a - 2.0005) > 1e-5
  echo "ERROR: v(lc) at 5 ns is $&a, expected 2.0005 (the crossing, in ns)"
  quit 1
end
meas tran a find v(lc) at=12n
if abs(a - 2.0005) > 1e-5
  echo "ERROR: v(lc) at 12 ns is $&a, expected 2.0005: the falling edge is not a rising crossing"
  quit 1
end

* --- a second analysis starts from fresh state -----------------------------
tran 5p 14n
meas tran a find v(lc) at=1n
if abs(a + 1) > 1e-9
  echo "ERROR: second run, v(lc) at 1 ns is $&a, expected -1: the crossing of the first run is still there"
  quit 1
end
meas tran a find v(lc) at=5n
if abs(a - 2.0005) > 1e-5
  echo "ERROR: second run, v(lc) at 5 ns is $&a, expected 2.0005"
  quit 1
end
meas tran a find v(sl) at=2.5n
if abs(a - 0.5) > 2e-3
  echo "ERROR: second run, v(sl) at 2.5 ns is $&a, expected 0.5"
  quit 1
end

echo "INFO: slew() limited both slopes and last_crossing() found the rising crossing, twice"
quit 0
