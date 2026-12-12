* @(final_step) in modules compiled with -s: the statement never runs, and
* the loader says so for each of them, with hidden state or without
*
* ngspice does not tell a device that an analysis has reached its last
* point: no evaluation has FINAL_STEP in its flags. A module that is not a
* compact model runs the statement under @(final_step) only in such an
* evaluation, so there the statement never runs, and the loader warns when
* it loads the file. Which module waits is in its module_flags
* (src/osdi/osdi.h): MODULEFLAG_FINAL_STEP without MODULEFLAG_COMPACT.
* Whether it has hidden state has no part in that.
*
* finalstep_hs.osdi is finalstep.va compiled with -s. fstep, n1 of
* finalstep.cir, has no hidden state; fstepk, n2, has a variable that
* keeps its value, and fstepi, n3, an integral with a reset. The statement
* of each prints a line. finalstep-warn.once holds the warning, once for
* each module, and finalstep-warn.absent that no instance prints. On a
* loader that warns only of a module with hidden state the warning for
* fstep is missing.
*
* The checks below are that the file was loaded and that the three
* instances are evaluated; n2 and n3 show what they keep.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi finalstep_hs.osdi
source finalstep.cir
* defined before the analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0
tran 100n 1u
let ran = length(time)
if ran < 3
  echo "ERROR: the transient did not run"
  quit 1
end
let last = ran - 1
let a = -1
let a = time[last]
if abs(a - 1u) > 1e-15
  echo "ERROR: the transient ended at $&a s, expected 1 us"
  quit 1
end

* n1: the current of the source is that of 1 mS
let c = 1
let c = vecmax(abs(i(vin) + 1m * v(in)))
if c > 1e-9
  echo "ERROR: n1 is not a conductance of 1 mS (the current of vin is off by $&c A)"
  quit 1
end

* n2: 0 before the crossing of 0.5 V, 1 behind it
let a = -1
let b = -1
let a = v(o2)[0]
let b = v(o2)[last]
if abs(a) > 1e-9 or abs(b - 1) > 1e-9
  echo "ERROR: v(o2) is $&a at the start and $&b at the end, expected 0 and 1: fstepk does not keep its variable"
  quit 1
end

* n3: the integral reaches 0.28 V where V(in) passes 0.75 V, and the reset
* holds it at 0 from there on
let a = -1
let b = -1
let a = vecmax(v(o3))
let b = v(o3)[last]
if a < 0.25 or a > 0.32 or abs(b) > 1e-6
  echo "ERROR: v(o3) has a largest value of $&a and is $&b at the end, expected 0.28 and 0: the integral of fstepi or its reset"
  quit 1
end

echo "INFO: three modules with @(final_step) that are compiled with -s were loaded and ran a transient of $&ran timepoints"
quit 0
