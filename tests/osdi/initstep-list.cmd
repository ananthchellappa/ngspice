* @(initial_step) with a list of analyses runs as Table 5-1 of the
* Verilog-AMS standard has it
*
* The statement under @(initial_step("name")) runs at the first point of the
* analysis that is named, and in no other analysis (Verilog-AMS, 5.10.2,
* Table 5-1, read in the edition 2.4.0 of 2014; each analysis has its
* operating point for first point, a DC sweep its first point):
*
*                           op   dc sweep   tran   ac   noise
*   initial_step            1    1          1      1    1
*   initial_step("ac")      0    0          0      1    0
*   initial_step("noise")   0    0          0      0    1
*   initial_step("tran")    0    0          1      0    0
*   initial_step("dc")      1    1          0      0    0
*
* A module compiled with -s runs such a statement in an evaluation that is
* told INITIAL_STEP and whose analysis flag is of the list. A loader that
* takes that flag from the mode of the load tells "dc" while the operating
* point of an ac or a noise analysis is solved, and "ac" in the load that
* linearizes an operating point, that of 'op' included. It fails here in
* six cells: ("ac") runs in 'op' and in the noise analysis, ("dc") runs in
* the ac and in the noise analysis, and ("ac") and ("noise") do not run
* while the operating point of their analysis is solved.
*
* isteplist_hs.osdi is isteplist.va compiled with -s. ilist, n1 of
* initstep-list.cir, has no hidden state; ilistk, n2, is the same with a
* variable that keeps the largest input. Each of the five statements
* doubles the gain of an output of its own for the evaluation it runs in
* and prints its name and the input, with $strobe and with $debug. So an
* output is 2 V(in) at a point that was solved with its statement running
* and V(in) at every other one, and the gain of a small-signal analysis is
* 2 if the operating point was linearized with the statement running. The
* gains are output variables of the instances: @n1[gac] is the gain of c1
* as the last evaluation left it. After 'op' and after the noise analysis
* that is the load which linearizes the operating point, and it leaves
* nothing in a vector.
*
* Every analysis here has another input, so that a line says which analysis
* printed it: 0.1 V in the op, 0.2 V at the first point of the sweep, 0.3 V
* in the operating point of the transient, 0.4 V in the ac and 0.5 V in the
* noise analysis. initstep-list.expect has the lines of the cells with a 1
* and initstep-list.absent those of the cells with a 0, each for both
* tasks. With $strobe a statement prints when the point that it ran at is
* accepted, one line for that point (doc/codex/issues/0136):
* initstep-list.once holds that ("ac"), ("tran") and ("noise") each print
* one such line in the whole run, at the operating point of their own
* analysis. ("dc") prints two, in the op and in the sweep, and the driver
* cannot ask for two. With $debug a statement prints in every evaluation
* that it runs in, "OSDI(debug) n1: ...", so those lines show the
* iterations that are no accepted point as well. The first iteration of a
* solve has an input of 0 V in every analysis, so its lines do not say
* which analysis printed them: initstep-list.once holds that ("ac"),
* ("tran") and ("noise") each print one such line of $debug in the whole
* run, that of their own analysis, and initstep-list.absent that $strobe
* prints none. A ("dc") that runs in the first iteration of another
* analysis and in no later one is not seen here.
*
* With keepopinfo an ac and a noise analysis leave their operating point as
* a plot of its own: op2 and op3 below.
*
* See transition-ramp.cmd for how this directory asserts. Unlike the other
* tests of the directory, and on purpose, a check of a cell that fails does
* not end the run: it is reported, the run goes on, and 'quit 1' is at the
* end. One run then names every cell that is not held. A check that an
* analysis ran at all still ends the run at once.

set prompt = ""
set num_threads = 1
* a line that reports how far an analysis is has no end either
set norefvalue
osdi isteplist_hs.osdi
source initstep-list.cir
option keepopinfo
* defined before each analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0

* --- op, 0.1 V: initial_step and ("dc") -----------------------------------
op
let ran = length(op1.v(in))
if ran < 1
  echo "ERROR: op: the operating point was not found"
  quit 1
end
let e = 1
let e = abs(op1.v(a1) - 0.2) + abs(op1.v(a2) - 0.2)
if e > 1e-9
  echo "ERROR: op: @(initial_step) did not run in the solve (outputs off 0.2 V by $&e)"
  set failed
end
let e = 1
let e = abs(op1.v(d1) - 0.2) + abs(op1.v(d2) - 0.2)
if e > 1e-9
  echo "ERROR: op: @(initial_step(\"dc\")) did not run in the solve (outputs off 0.2 V by $&e)"
  set failed
end
let e = 1
let e = abs(op1.v(c1) - 0.1) + abs(op1.v(c2) - 0.1)
if e > 1e-9
  echo "ERROR: op: @(initial_step(\"ac\")) ran in the solve (outputs off 0.1 V by $&e)"
  set failed
end
let e = 1
let e = abs(op1.v(t1) - 0.1) + abs(op1.v(t2) - 0.1) + abs(op1.v(s1) - 0.1) + abs(op1.v(s2) - 0.1)
if e > 1e-9
  echo "ERROR: op: @(initial_step(\"tran\")) or (\"noise\") ran in the solve (outputs off 0.1 V by $&e)"
  set failed
end

* the load that linearizes the operating point is the last evaluation of
* 'op': the gains it left are read from the instances
let e = 1
let e = abs(@n1[gany] - 2) + abs(@n2[gany] - 2) + abs(@n1[gdc] - 2) + abs(@n2[gdc] - 2)
if e > 1e-9
  echo "ERROR: op: @(initial_step) or (\"dc\") did not run in the load that linearizes the operating point (gains off 2 by $&e)"
  set failed
end
let e = 1
let e = abs(@n1[gac] - 1) + abs(@n2[gac] - 1)
if e > 1e-9
  echo "ERROR: op: @(initial_step(\"ac\")) ran in the load that linearizes the operating point (gains off 1 by $&e)"
  set failed
end
let e = 1
let e = abs(@n1[gtran] - 1) + abs(@n2[gtran] - 1) + abs(@n1[gnoise] - 1) + abs(@n2[gnoise] - 1)
if e > 1e-9
  echo "ERROR: op: @(initial_step(\"tran\")) or (\"noise\") ran in the load that linearizes the operating point (gains off 1 by $&e)"
  set failed
end

* --- a sweep from 0.2 V: initial_step and ("dc"), at the first point -------
setplot const
let ran = 0
dc vin 0.2 0.22 0.01
let ran = length(dc1.v(in))
if abs(ran - 3) > 0.5
  echo "ERROR: sweep, $&ran points, expected 3"
  quit 1
end
let e = 1
let e = abs(dc1.v(a1)[0] - 0.4) + abs(dc1.v(a2)[0] - 0.4) + abs(dc1.v(d1)[0] - 0.4) + abs(dc1.v(d2)[0] - 0.4)
if e > 1e-9
  echo "ERROR: sweep: @(initial_step) or (\"dc\") did not run at the first point (outputs off 0.4 V by $&e)"
  set failed
end
let e = 1
let e = vecmax(abs(dc1.v(a1)[1,2] - dc1.v(in)[1,2])) + vecmax(abs(dc1.v(a2)[1,2] - dc1.v(in)[1,2])) + vecmax(abs(dc1.v(d1)[1,2] - dc1.v(in)[1,2])) + vecmax(abs(dc1.v(d2)[1,2] - dc1.v(in)[1,2]))
if e > 1e-9
  echo "ERROR: sweep: @(initial_step) or (\"dc\") ran at a later point (outputs off V(in) by $&e)"
  set failed
end
let e = 1
let e = vecmax(abs(dc1.v(c1) - dc1.v(in))) + vecmax(abs(dc1.v(c2) - dc1.v(in))) + vecmax(abs(dc1.v(t1) - dc1.v(in))) + vecmax(abs(dc1.v(t2) - dc1.v(in))) + vecmax(abs(dc1.v(s1) - dc1.v(in))) + vecmax(abs(dc1.v(s2) - dc1.v(in)))
if e > 1e-9
  echo "ERROR: sweep: @(initial_step(\"ac\")), (\"tran\") or (\"noise\") ran at a point (outputs off V(in) by $&e)"
  set failed
end

* --- tran, 0.3 V at time 0: initial_step and ("tran"), in the operating point
setplot const
let ran = 0
tran 100n 1u
let ran = length(tran1.time)
if ran < 3
  echo "ERROR: tran: the transient did not run"
  quit 1
end
let last = ran - 1
let e = 1
let e = abs(tran1.v(a1)[0] - 0.6) + abs(tran1.v(a2)[0] - 0.6) + abs(tran1.v(t1)[0] - 0.6) + abs(tran1.v(t2)[0] - 0.6)
if e > 1e-9
  echo "ERROR: tran: @(initial_step) or (\"tran\") did not run in the operating point (outputs off 0.6 V by $&e)"
  set failed
end
let e = 1
let e = vecmax(abs(tran1.v(a1)[1,last] - tran1.v(in)[1,last])) + vecmax(abs(tran1.v(a2)[1,last] - tran1.v(in)[1,last])) + vecmax(abs(tran1.v(t1)[1,last] - tran1.v(in)[1,last])) + vecmax(abs(tran1.v(t2)[1,last] - tran1.v(in)[1,last]))
if e > 1e-9
  echo "ERROR: tran: @(initial_step) or (\"tran\") ran at a later timepoint (outputs off V(in) by $&e)"
  set failed
end
let e = 1
let e = vecmax(abs(tran1.v(c1) - tran1.v(in))) + vecmax(abs(tran1.v(c2) - tran1.v(in))) + vecmax(abs(tran1.v(d1) - tran1.v(in))) + vecmax(abs(tran1.v(d2) - tran1.v(in))) + vecmax(abs(tran1.v(s1) - tran1.v(in))) + vecmax(abs(tran1.v(s2) - tran1.v(in)))
if e > 1e-9
  echo "ERROR: tran: @(initial_step(\"ac\")), (\"dc\") or (\"noise\") ran at a timepoint (outputs off V(in) by $&e)"
  set failed
end
* the twin is a module with hidden state: it holds the largest input
let e = 1
let e = abs(tran1.v(pk)[last] - 0.6)
if e > 1e-6
  echo "ERROR: tran: the twin does not hold the peak of 0.6 V at the end (off by $&e)"
  set failed
end

* --- ac, 0.4 V: initial_step and ("ac"), in the operating point and in its
* linearization
setplot const
let ran = 0
alter vin dc = 0.4
ac lin 1 1k 1k
let ran = length(ac2.v(in))
if ran < 1
  echo "ERROR: the ac analysis did not run"
  quit 1
end
let e = 1
let e = abs(op2.v(a1) - 0.8) + abs(op2.v(a2) - 0.8)
if e > 1e-9
  echo "ERROR: ac: @(initial_step) did not run in the solve of the operating point (outputs off 0.8 V by $&e)"
  set failed
end
let e = 1
let e = abs(op2.v(c1) - 0.8) + abs(op2.v(c2) - 0.8)
if e > 1e-9
  echo "ERROR: ac: @(initial_step(\"ac\")) did not run in the solve of the operating point (outputs off 0.8 V by $&e)"
  set failed
end
let e = 1
let e = abs(op2.v(d1) - 0.4) + abs(op2.v(d2) - 0.4)
if e > 1e-9
  echo "ERROR: ac: @(initial_step(\"dc\")) ran in the solve of the operating point (outputs off 0.4 V by $&e)"
  set failed
end
let e = 1
let e = abs(op2.v(t1) - 0.4) + abs(op2.v(t2) - 0.4) + abs(op2.v(s1) - 0.4) + abs(op2.v(s2) - 0.4)
if e > 1e-9
  echo "ERROR: ac: @(initial_step(\"tran\")) or (\"noise\") ran in the solve of the operating point (outputs off 0.4 V by $&e)"
  set failed
end
let e = 1
let e = abs(mag(ac2.v(a1)[0]) - 2) + abs(mag(ac2.v(a2)[0]) - 2) + abs(mag(ac2.v(c1)[0]) - 2) + abs(mag(ac2.v(c2)[0]) - 2)
if e > 1e-9
  echo "ERROR: ac: the operating point was not linearized with @(initial_step) and (\"ac\") (gains off 2 by $&e)"
  set failed
end
let e = 1
let e = abs(mag(ac2.v(d1)[0]) - 1) + abs(mag(ac2.v(d2)[0]) - 1)
if e > 1e-9
  echo "ERROR: ac: the operating point was linearized with @(initial_step(\"dc\")) (gains off 1 by $&e)"
  set failed
end
let e = 1
let e = abs(mag(ac2.v(t1)[0]) - 1) + abs(mag(ac2.v(t2)[0]) - 1) + abs(mag(ac2.v(s1)[0]) - 1) + abs(mag(ac2.v(s2)[0]) - 1)
if e > 1e-9
  echo "ERROR: ac: the operating point was linearized with @(initial_step(\"tran\")) or (\"noise\") (gains off 1 by $&e)"
  set failed
end

* --- noise, 0.5 V: initial_step and ("noise"), in the operating point and in
* its linearization. The noise of rs reaches s1 through the gain of n1.
setplot const
let ran = 0
alter vin dc = 0.5
noise v(s1) vin lin 1 1k 1k
let ran = length(noise3.onoise_spectrum)
if ran < 1
  echo "ERROR: the noise analysis did not run"
  quit 1
end
let e = 1
let e = abs(op3.v(a1) - 1) + abs(op3.v(a2) - 1)
if e > 1e-9
  echo "ERROR: noise: @(initial_step) did not run in the solve of the operating point (outputs off 1 V by $&e)"
  set failed
end
let e = 1
let e = abs(op3.v(s1) - 1) + abs(op3.v(s2) - 1)
if e > 1e-9
  echo "ERROR: noise: @(initial_step(\"noise\")) did not run in the solve of the operating point (outputs off 1 V by $&e)"
  set failed
end
let e = 1
let e = abs(op3.v(d1) - 0.5) + abs(op3.v(d2) - 0.5)
if e > 1e-9
  echo "ERROR: noise: @(initial_step(\"dc\")) ran in the solve of the operating point (outputs off 0.5 V by $&e)"
  set failed
end
let e = 1
let e = abs(op3.v(c1) - 0.5) + abs(op3.v(c2) - 0.5) + abs(op3.v(t1) - 0.5) + abs(op3.v(t2) - 0.5)
if e > 1e-9
  echo "ERROR: noise: @(initial_step(\"ac\")) or (\"tran\") ran in the solve of the operating point (outputs off 0.5 V by $&e)"
  set failed
end
let e = 1
let e = abs(noise3.onoise_spectrum[0] / noise3.inoise_spectrum[0] - 2)
if e > 1e-6
  echo "ERROR: noise: the operating point was not linearized with @(initial_step(\"noise\")) (the gain to s1 is off 2 by $&e)"
  set failed
end
* the load that linearizes the operating point is the last evaluation of
* the noise analysis as well: the gains it left
let e = 1
let e = abs(@n1[gany] - 2) + abs(@n2[gany] - 2) + abs(@n1[gnoise] - 2) + abs(@n2[gnoise] - 2)
if e > 1e-9
  echo "ERROR: noise: @(initial_step) or (\"noise\") did not run in the load that linearizes the operating point (gains off 2 by $&e)"
  set failed
end
let e = 1
let e = abs(@n1[gac] - 1) + abs(@n2[gac] - 1)
if e > 1e-9
  echo "ERROR: noise: @(initial_step(\"ac\")) ran in the load that linearizes the operating point (gains off 1 by $&e)"
  set failed
end
let e = 1
let e = abs(@n1[gdc] - 1) + abs(@n2[gdc] - 1)
if e > 1e-9
  echo "ERROR: noise: @(initial_step(\"dc\")) ran in the load that linearizes the operating point (gains off 1 by $&e)"
  set failed
end
let e = 1
let e = abs(@n1[gtran] - 1) + abs(@n2[gtran] - 1)
if e > 1e-9
  echo "ERROR: noise: @(initial_step(\"tran\")) ran in the load that linearizes the operating point (gains off 1 by $&e)"
  set failed
end

if $?failed
  echo "ERROR: some cells of the table are not held, see above"
  quit 1
end
echo "INFO: @(initial_step) with a list of analyses ran at the first point of the analyses of its list and in no other, in an op, a DC sweep, a transient, an ac and a noise analysis"
quit 0
