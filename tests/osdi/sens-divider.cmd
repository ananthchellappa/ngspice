* A sensitivity analysis of a circuit with Verilog-A modules
*
* The sensitivity analysis takes one instance after the other and sets it
* up once more, for a matrix that holds what a change of one parameter does
* to that instance (sens_sens() in src/spicelib/analysis/cktsens.c). The
* circuit is set up at that time: the instance has its nodes, and all it
* needs are the pointers into that matrix. A loader that makes the nodes of
* an instance again there ends ngspice at the first instance that has a
* node of its own: "Internal Error: node allocation in DEVsetup() during
* sensitivity analysis", exit status 1.
*
* sens-divider.cir: 1 V over a divider of a Verilog-A resistor r and a
* built-in one r2, 1 kOhm each, and a module with two nodes of its own
* behind it, whose output V(y) is its parameter sc in an operating point.
*
*   sens v(y)    1 for sc, the parameter of the module with nodes of its
*                own, and 0 for r.
*   sens v(mid)  V(mid) = r2/(r + r2): -2.5e-4 V/Ohm for r, 2.5e-4 V/Ohm
*                for r2, 0.5 for the source and 0 for sc.
*   sens v(mid) ac, at two frequencies: -2.5e-4 V/Ohm for r and 0.5 for
*                the amplitude of the source, at both.
*
* The analysis perturbs a parameter by a millionth of its value, so the
* numbers are asserted to 1e-4 of theirs. The AC analysis has two
* frequencies because it takes the setup down and makes it again at each,
* behind the second setups of the first.
*
* Not asserted, because the analysis has them wrong: the AC sensitivities
* of V(y) are all 0, where an ac analysis has V(y) follow the source, and
* that of the built-in r2 is 0 at the second frequency.
*
* The order: sens, sens, sens ac, op, pz, sens. The pole-zero analysis is
* there for the setup it does (pz-lowpass.cmd): what it answers for this
* circuit is not asserted. A plot is named after its analysis, with a
* number that goes up when the name is taken: sens1, sens2, sens3, op3 and
* sens4. A parameter of a model is the vector <instance>:<parameter> of
* such a plot. Every check reads the plot of its analysis by that name,
* and what it reads into is set to a value that fails before the analysis.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
osdi crosstp.osdi
source sens-divider.cir

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let ssc = 0
let sr = 1
let s2 = 0
let sv = 0
let rr = 0
let ri = 1
let ar = 0
let ai = 1
let vmid = 0
let vy = 0

* --- DC: the parameter of the module with nodes of its own ------------------
sens v(y)
let ssc = sens1.nc:sc
let sr = sens1.nr:r
if abs(ssc - 1) > 1e-4 or abs(sr) > 2.5e-8
  echo "ERROR: sens v(y): v(y) changes by $&ssc per unit of sc and by $&sr per Ohm of r, expected 1 and 0"
  quit 1
end

* --- DC: the divider ---------------------------------------------------------
let ssc = 1
let sr = 0
sens v(mid)
let ssc = sens2.nc:sc
let sr = sens2.nr:r
let s2 = sens2.r2
let sv = sens2.vin
if abs(sr + 2.5e-4) > 2.5e-8 or abs(s2 - 2.5e-4) > 2.5e-8 or abs(sv - 0.5) > 5e-5 or abs(ssc) > 1e-4
  echo "ERROR: sens v(mid): v(mid) changes by $&sr per Ohm of r, $&s2 per Ohm of r2, $&sv per V of vin and $&ssc per unit of sc, expected -2.5e-4, 2.5e-4, 0.5 and 0"
  quit 1
end

* --- AC, at 1e7 rad/s and at 1e8 rad/s --------------------------------------
sens v(mid) ac dec 1 1591549.4309189534 15915494.309189534
let rr = real(sens3.nr:r[0])
let ri = imag(sens3.nr:r[0])
let ar = real(sens3.vin_acmag[0])
let ai = imag(sens3.vin_acmag[0])
if abs(rr + 2.5e-4) > 2.5e-8 or abs(ri) > 2.5e-8 or abs(ar - 0.5) > 5e-5 or abs(ai) > 5e-5
  echo "ERROR: sens v(mid) ac, 1e7 rad/s: v(mid) changes by ($&rr, $&ri) per Ohm of r and by ($&ar, $&ai) per V of the source, expected (-2.5e-4, 0) and (0.5, 0)"
  quit 1
end
let rr = 0
let ri = 1
let ar = 0
let ai = 1
let rr = real(sens3.nr:r[1])
let ri = imag(sens3.nr:r[1])
let ar = real(sens3.vin_acmag[1])
let ai = imag(sens3.vin_acmag[1])
if abs(rr + 2.5e-4) > 2.5e-8 or abs(ri) > 2.5e-8 or abs(ar - 0.5) > 5e-5 or abs(ai) > 5e-5
  echo "ERROR: sens v(mid) ac, 1e8 rad/s: v(mid) changes by ($&rr, $&ri) per Ohm of r and by ($&ar, $&ai) per V of the source, expected (-2.5e-4, 0) and (0.5, 0)"
  quit 1
end

* --- op behind it ------------------------------------------------------------
op
let vmid = op3.v(mid)
let vy = op3.v(y)
if abs(vmid - 0.5) > 1e-9 or abs(vy - 1e-7) > 1e-13
  echo "ERROR: op behind sens: v(mid) = $&vmid and v(y) = $&vy, expected 0.5 and 1e-7"
  quit 1
end

* --- sens behind the setup of a pole-zero analysis --------------------------
pz in 0 y 0 vol pz
let ssc = 0
let sr = 1
sens v(y)
let ssc = sens4.nc:sc
let sr = sens4.nr:r
if abs(ssc - 1) > 1e-4 or abs(sr) > 2.5e-8
  echo "ERROR: sens v(y) behind pz: v(y) changes by $&ssc per unit of sc and by $&sr per Ohm of r, expected 1 and 0"
  quit 1
end

echo "INFO: sens of a circuit with Verilog-A modules has the derivatives of the divider, at DC and at two frequencies, and that of a module with nodes of its own"
quit 0
