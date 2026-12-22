* What analysis() returns in an op, a DC sweep, a transient, an ac and a
* noise analysis, in a module that waits for INITIAL_STEP and in one that
* does not
*
* anavals_hs.osdi is anavals.va compiled with -s. Both of its modules drive
* their output to
*
*   analysis("dc") + 2 analysis("ac") + 4 analysis("noise")
*     + 8 analysis("tran") + 16 analysis("static")
*
* in volts, keep that sum in an output variable of the instance, asum, and
* print it with $strobe, a line for each point that is accepted
* (doc/codex/issues/0136), and with $debug, a line in every evaluation.
* anawait, n1 of analysis-values.cir, has a
* statement under @(initial_step("ac")): it waits for INITIAL_STEP, and with
* that flag the loader tells a module the analysis of the job that runs.
* anaplain, n2, is the same without the statement: it does not wait, and is
* told the flags of the mode of the load. This is the record of the sum in
* both, which is what analysis() returns:
*
*                         op   sweep   tran              ac   noise
*                                      OP  first  later
*   n1, solve             17   17      8   24     8      18   20
*   n1, linearization     17                             18   20
*   n2, solve             17   17      8   24     8      17   17
*   n2, linearization     19                             19   23
*
* 'solve' are the loads that solve a point: the operating point of the
* analysis, a point of the sweep, a timepoint. 'linearization' is the one
* load behind the solve of an operating point that linearizes it for the
* small-signal values; an op, an ac and a noise analysis have it. 'first' is
* the first load of the first timepoint of the transient, which has "static"
* and "ic" as well; the loads behind it have 8, and so has the timepoint.
* In the operating point of the transient ngspice tells neither "static"
* nor "ic". doc/codex/issues/0087 has that under "Still open", against
* Table 4-22 of the Verilog-AMS standard; it is held here as it is.
*
* The two modules differ where the job and the mode of the load do. While
* the operating point of an ac or a noise analysis is solved, n1 has the
* analysis of the job and n2 has "dc". In the load that linearizes an
* operating point the mode has "ac" beside "dc", and in a noise analysis
* "noise" beside both, which is what n2 has; n1 has there what it has in
* the solve. A loader that tells n1 the flags of the mode fails in five
* cells of its two rows: 19 for the linearization of the op, 17 and 19 in
* the ac and 17 and 23 in the noise analysis.
*
* What is read where. The sum of a point that was solved is the output, o1
* and o2, in the plot of the analysis. With keepopinfo an ac and a noise
* analysis leave their operating point as a plot of its own: op2 and op3
* below. The load that linearizes an operating point leaves nothing in a
* vector; it is the last evaluation of its analysis, and @n1[asum] is the
* sum as that one left it. The first load of the first timepoint is not
* the last of anything and no accepted point: its 24 is in the lines of
* $debug only.
*
* The lines. Every analysis here has another input, so that a line says
* which analysis printed it: 0.1 V in the op, 0.2 V to 0.22 V in the sweep,
* 0.3 V in the operating point of the transient, 0.4 V in the ac and 0.5 V
* in the noise analysis. A line of $strobe, "OSDI n1: ...", is that of a
* point that is accepted. analysis-values.expect has the lines of every
* analysis. analysis-values.once has those that are the only ones of their
* kind in the run: for n1 the operating point of the ac and of the noise
* analysis, and for both the operating point of the transient.
* analysis-values.absent has the lines of n1 with the flags of the mode,
* those of n2 with the analysis of the job, a sum at the input of an
* analysis that does not have it, a sum that is not in the table, and the
* sums of the two evaluations that are no accepted point: the
* linearization of n2 and the first load of the first timepoint.
* A line of $debug, "OSDI(debug) n1: ...", is that of an evaluation,
* accepted or not, and the three files have the lines of every load in
* that form behind the others: analysis-values.expect those of the loads
* that solve a point, analysis-values.once those of a load that is the
* only one of its kind, the linearization of n2, the first load of the
* first timepoint, and for n1 the first iteration of the operating point
* of the ac and of the noise analysis, whose input is 0 V in every
* analysis, and analysis-values.absent the sums that no load of an
* analysis may have.
*
* See transition-ramp.cmd for how this directory asserts. As in
* initstep-list.cmd, a check of a cell that fails does not end the run: it
* is reported, the run goes on, and 'quit 1' is at the end. One run then
* names every cell that is not held. A check that an analysis ran at all
* still ends the run at once.

set prompt = ""
set num_threads = 1
* a line that reports how far an analysis is has no end either
set norefvalue
osdi anavals_hs.osdi
source analysis-values.cir
option keepopinfo
* defined before each analysis: it stays 0 if that one leaves no vectors,
* and a check on a vector that does not exist would pass. Every value that
* is checked is set to one that fails first, for the same reason.
let ran = 0

* --- op, 0.1 V: "dc" and "static" -----------------------------------------
op
let ran = length(op1.v(in))
if ran < 1
  echo "ERROR: op: the operating point was not found"
  quit 1
end
let got = -1
let got = op1.v(o1)
if abs(got - 17) > 1e-9
  echo "ERROR: op, solve: the module that waits has $&got, expected 17"
  set failed
end
let got = -1
let got = op1.v(o2)
if abs(got - 17) > 1e-9
  echo "ERROR: op, solve: the twin has $&got, expected 17"
  set failed
end
* the load that linearizes the operating point is the last evaluation of
* 'op': the sum it left is read from the instances
let got = -1
let got = @n1[asum]
if abs(got - 17) > 1e-9
  echo "ERROR: op, linearization: the module that waits has $&got, expected 17"
  set failed
end
let got = -1
let got = @n2[asum]
if abs(got - 19) > 1e-9
  echo "ERROR: op, linearization: the twin has $&got, expected 19"
  set failed
end

* --- a sweep of three points from 0.2 V: "dc" and "static" at each ---------
setplot const
let ran = 0
dc vin 0.2 0.22 0.01
let ran = length(dc1.v(in))
if abs(ran - 3) > 0.5
  echo "ERROR: sweep, $&ran points, expected 3"
  quit 1
end
let e = 1
let e = vecmax(abs(dc1.v(o1) - 17))
if e > 1e-9
  echo "ERROR: sweep: the module that waits is off 17 at a point by $&e"
  set failed
end
let e = 1
let e = vecmax(abs(dc1.v(o2) - 17))
if e > 1e-9
  echo "ERROR: sweep: the twin is off 17 at a point by $&e"
  set failed
end

* --- tran, 0.3 V at time 0: "tran" alone, in the operating point and at
* every timepoint
setplot const
let ran = 0
tran 100n 1u
let ran = length(tran1.time)
if ran < 3
  echo "ERROR: tran: the transient did not run"
  quit 1
end
let last = ran - 1
let got = -1
let got = tran1.v(o1)[0]
if abs(got - 8) > 1e-9
  echo "ERROR: tran, operating point: the module that waits has $&got, expected 8"
  set failed
end
let got = -1
let got = tran1.v(o2)[0]
if abs(got - 8) > 1e-9
  echo "ERROR: tran, operating point: the twin has $&got, expected 8"
  set failed
end
let e = 1
let e = vecmax(abs(tran1.v(o1)[1,last] - 8))
if e > 1e-9
  echo "ERROR: tran: the module that waits is off 8 at a timepoint by $&e"
  set failed
end
let e = 1
let e = vecmax(abs(tran1.v(o2)[1,last] - 8))
if e > 1e-9
  echo "ERROR: tran: the twin is off 8 at a timepoint by $&e"
  set failed
end

* --- ac, 0.4 V: "ac" and "static" in the module that waits; in the twin
* "dc" and "static", and "ac" beside them in the linearization
setplot const
let ran = 0
alter vin dc = 0.4
ac lin 1 1k 1k
let ran = length(ac2.v(in))
if ran < 1
  echo "ERROR: the ac analysis did not run"
  quit 1
end
let got = -1
let got = op2.v(o1)
if abs(got - 18) > 1e-9
  echo "ERROR: ac, solve of the operating point: the module that waits has $&got, expected 18"
  set failed
end
let got = -1
let got = op2.v(o2)
if abs(got - 17) > 1e-9
  echo "ERROR: ac, solve of the operating point: the twin has $&got, expected 17"
  set failed
end
let got = -1
let got = @n1[asum]
if abs(got - 18) > 1e-9
  echo "ERROR: ac, linearization: the module that waits has $&got, expected 18"
  set failed
end
let got = -1
let got = @n2[asum]
if abs(got - 19) > 1e-9
  echo "ERROR: ac, linearization: the twin has $&got, expected 19"
  set failed
end

* --- noise, 0.5 V: "noise" and "static" in the module that waits; in the
* twin "dc" and "static", and "ac" and "noise" beside them in the
* linearization
setplot const
let ran = 0
alter vin dc = 0.5
noise v(in) vin lin 1 1k 1k
let ran = length(noise3.onoise_spectrum)
if ran < 1
  echo "ERROR: the noise analysis did not run"
  quit 1
end
let got = -1
let got = op3.v(o1)
if abs(got - 20) > 1e-9
  echo "ERROR: noise, solve of the operating point: the module that waits has $&got, expected 20"
  set failed
end
let got = -1
let got = op3.v(o2)
if abs(got - 17) > 1e-9
  echo "ERROR: noise, solve of the operating point: the twin has $&got, expected 17"
  set failed
end
let got = -1
let got = @n1[asum]
if abs(got - 20) > 1e-9
  echo "ERROR: noise, linearization: the module that waits has $&got, expected 20"
  set failed
end
let got = -1
let got = @n2[asum]
if abs(got - 23) > 1e-9
  echo "ERROR: noise, linearization: the twin has $&got, expected 23"
  set failed
end

if $?failed
  echo "ERROR: some values of analysis() are not the ones on record, see above"
  quit 1
end
echo "INFO: analysis() returned the values on record in an op, a DC sweep, a transient, an ac and a noise analysis, in a module that waits for INITIAL_STEP and in one that does not"
quit 0
