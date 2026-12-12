* A distortion analysis at one frequency, 'disto lin 1 1k 1k', runs
*
* With the same start and stop frequency the step of a linear sweep is
* zero. The analysis counted the points it has to keep room for by
* dividing through that step, got a number that is none, and asked for
* 18446744056529682464 bytes: ngspice ended with a malloc error and exit
* status 1. The sweep itself has always ended behind its first point when
* the step is zero.
*
* The circuit is a diode behind a resistor. The analysis at one frequency
* is run first, a sweep from that frequency on second; the first row of
* the sweep is the same frequency, so the two have to agree, in the plot
* of the second harmonic and in that of the third. Plots are named: the
* first analysis makes disto1 and disto2, the second disto3 and disto4.
* How many rows a sweep over a range has is not held here.

set prompt = ""
set num_threads = 1
let fail_count = 0

circbyline * tests/regression/pipe: disto at one frequency
circbyline v1 in 0 dc 0.7 ac 1 distof1 1m
circbyline r1 in a 100
circbyline d1 a 0 dm
circbyline .model dm d is=1e-14
circbyline .end

disto lin 1 1k 1k
disto lin 3 1k 3k

let n2 = -1
let n3 = -1
let f2 = -1
let h2 = -1
let h3 = -1
let s2 = -2
let s3 = -2
let n2 = length(disto1.frequency)
let n3 = length(disto2.frequency)
let f2 = real(disto1.frequency[0])
let h2 = mag(disto1.a[0])
let h3 = mag(disto2.a[0])
let s2 = mag(disto3.a[0])
let s3 = mag(disto4.a[0])

if abs(n2 - 1) > 0.1
  echo "ERROR: the second harmonic at one frequency has $&n2 rows, expected 1"
  let const.fail_count = const.fail_count + 1
end
if abs(n3 - 1) > 0.1
  echo "ERROR: the third harmonic at one frequency has $&n3 rows, expected 1"
  let const.fail_count = const.fail_count + 1
end
if abs(f2 - 1000) > 1e-6
  echo "ERROR: the one row is at $&f2 Hz, expected 1000"
  let const.fail_count = const.fail_count + 1
end
if h2 < 1e-12
  echo "ERROR: the second harmonic of v(a) is $&h2, expected a distortion product of the diode"
  let const.fail_count = const.fail_count + 1
end
if abs(h2 - s2) > 1e-9 * abs(s2)
  echo "ERROR: the second harmonic of v(a) is $&h2 at one frequency and $&s2 in the first row of a sweep from it"
  let const.fail_count = const.fail_count + 1
end
if abs(h3 - s3) > 1e-9 * abs(s3)
  echo "ERROR: the third harmonic of v(a) is $&h3 at one frequency and $&s3 in the first row of a sweep from it"
  let const.fail_count = const.fail_count + 1
end

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a distortion analysis at one frequency"
  quit 1
else
  echo "INFO: a distortion analysis at one frequency runs and agrees with the first row of a sweep"
  quit 0
end
