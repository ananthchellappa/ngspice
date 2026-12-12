* A pole-zero analysis of a circuit with Verilog-A modules, and the
* analyses behind it
*
* The pole-zero analysis finds the operating point and then sets the
* circuit up once more, for a matrix of its own (CKTpzSetup()). The circuit
* is set up at that time: an instance has its nodes, and all it needs are
* the pointers into the new matrix. A loader that makes the nodes of an
* instance again there answers the pole-zero analysis, and the analysis
* behind it ends ngspice: the setup is taken down first, the nodes of the
* first setup are still in the circuit, and "Internal Error: incomplete
* CKTunsetup()" is the last line, with the exit status 1.
*
* pz-lowpass.cir has two low passes in a row, leakyp of idtref.va with
* tau = 100 ns and 400 ns. Each has two nodes of its own, the current of
* its output and the unknown of its integral. With w = 1/tau:
*
*   pz    the poles of V(out)/V(in) are -1e7 rad/s and -2.5e6 rad/s. They
*         are asserted by their sum and their product, which do not ask
*         which of the two is pole(1).
*   ac    at 1e7 rad/s, V(out) = 1/((1 + j)(1 + 4j)) = (-3 - 5j)/34.
*   tran  the input steps from 0 V to 1 V at 0.5 ns, and t later
*         V(out) = 1 - (4 exp(-t/400n) - exp(-t/100n))/3, which is
*         0.515599 V at t = 400 ns.
*
* The order: pz, ac, pz, tran; then pz and 'reset', which parses the
* circuit again while it is as the pole-zero analysis left it, and tran;
* then pz and 'remcirc', the same for a circuit that is removed, the deck
* once more, and ac.
*
* A plot is named after its analysis, with a number that goes up when the
* name is taken: pz1, ac1, pz2, tran2, pz3, tran3, pz4, ac4. Every check reads
* the plot of its analysis by that name, and what it reads into is set to a
* value that fails before the analysis: were an analysis not run, its plot
* would not be there.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi idtref_hs.osdi
source pz-lowpass.cir

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let psum = 0
let pprod = 0
let pimag = 1
let hr = 0
let hi = 0
let nt = 0
let vt = -1

* --- pz: the two poles ------------------------------------------------------
pz in 0 out 0 vol pz
let psum = real(pz1.pole(1)) + real(pz1.pole(2))
let pprod = real(pz1.pole(1)) * real(pz1.pole(2))
let pimag = abs(imag(pz1.pole(1))) + abs(imag(pz1.pole(2)))
if abs(psum + 1.25e7) > 12.5 or abs(pprod - 2.5e13) > 2.5e7 or pimag > 1
  echo "ERROR: pz: the poles have the sum $&psum, the product $&pprod and imaginary parts of $&pimag in all, expected -1.25e7, 2.5e13 and 0"
  quit 1
end

* --- ac behind it -----------------------------------------------------------
ac lin 1 1591549.4309189534 1591549.4309189534
let hr = real(ac1.v(out))
let hi = imag(ac1.v(out))
if abs(hr + 3 / 34) > 1e-7 or abs(hi + 5 / 34) > 1e-7
  echo "ERROR: ac behind pz: v(out) = ($&hr, $&hi) at 1e7 rad/s, expected (-0.0882353, -0.1470588)"
  quit 1
end

* --- pz once more -----------------------------------------------------------
let psum = 0
let pprod = 0
let pimag = 1
pz in 0 out 0 vol pz
let psum = real(pz2.pole(1)) + real(pz2.pole(2))
let pprod = real(pz2.pole(1)) * real(pz2.pole(2))
let pimag = abs(imag(pz2.pole(1))) + abs(imag(pz2.pole(2)))
if abs(psum + 1.25e7) > 12.5 or abs(pprod - 2.5e13) > 2.5e7 or pimag > 1
  echo "ERROR: second pz: the poles have the sum $&psum, the product $&pprod and imaginary parts of $&pimag in all, expected -1.25e7, 2.5e13 and 0"
  quit 1
end

* --- tran behind it ---------------------------------------------------------
tran 1n 1u
let nt = length(tran2.time)
if nt < 100
  echo "ERROR: tran behind pz: $&nt timepoints, the transient did not run"
  quit 1
end
meas tran vt find v(out) at=400.5n
if abs(vt - 0.515599) > 1e-3
  echo "ERROR: tran behind pz: v(out) = $&vt 400 ns after the step, expected 0.515599"
  quit 1
end

* --- pz, and the circuit is parsed again ------------------------------------
let psum = 0
let pprod = 0
let pimag = 1
pz in 0 out 0 vol pz
let psum = real(pz3.pole(1)) + real(pz3.pole(2))
let pprod = real(pz3.pole(1)) * real(pz3.pole(2))
let pimag = abs(imag(pz3.pole(1))) + abs(imag(pz3.pole(2)))
if abs(psum + 1.25e7) > 12.5 or abs(pprod - 2.5e13) > 2.5e7 or pimag > 1
  echo "ERROR: third pz: the poles have the sum $&psum, the product $&pprod and imaginary parts of $&pimag in all, expected -1.25e7, 2.5e13 and 0"
  quit 1
end
reset
let nt = 0
let vt = -1
tran 1n 1u
let nt = length(tran3.time)
if nt < 100
  echo "ERROR: tran behind pz and 'reset': $&nt timepoints, the transient did not run"
  quit 1
end
meas tran vt find v(out) at=400.5n
if abs(vt - 0.515599) > 1e-3
  echo "ERROR: tran behind pz and 'reset': v(out) = $&vt 400 ns after the step, expected 0.515599"
  quit 1
end

* --- pz, and the circuit is removed -----------------------------------------
let psum = 0
let pprod = 0
let pimag = 1
pz in 0 out 0 vol pz
let psum = real(pz4.pole(1)) + real(pz4.pole(2))
let pprod = real(pz4.pole(1)) * real(pz4.pole(2))
let pimag = abs(imag(pz4.pole(1))) + abs(imag(pz4.pole(2)))
if abs(psum + 1.25e7) > 12.5 or abs(pprod - 2.5e13) > 2.5e7 or pimag > 1
  echo "ERROR: fourth pz: the poles have the sum $&psum, the product $&pprod and imaginary parts of $&pimag in all, expected -1.25e7, 2.5e13 and 0"
  quit 1
end
remcirc
source pz-lowpass.cir
let hr = 0
let hi = 0
ac lin 1 1591549.4309189534 1591549.4309189534
let hr = real(ac4.v(out))
let hi = imag(ac4.v(out))
if abs(hr + 3 / 34) > 1e-7 or abs(hi + 5 / 34) > 1e-7
  echo "ERROR: ac behind pz and 'remcirc': v(out) = ($&hr, $&hi) at 1e7 rad/s, expected (-0.0882353, -0.1470588)"
  quit 1
end

echo "INFO: pz found the poles of two Verilog-A low passes four times, and ac and tran behind it had their results"
quit 0
