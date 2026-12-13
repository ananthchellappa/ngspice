* The branch of a tie between two terminals is in the matrix of every
* analysis: a DC sweep, an ac analysis, a transient, a transfer function,
* a noise, a sensitivity and a pole-zero analysis
*
* collapse_compact.osdi: see collapse-ref.cmd, and collapse-open.cmd for
* the branch of 0 V with which the loader carries out a tie between two
* terminals. Its two rows and columns are the loader's own and not the
* module's, so every routine that loads a matrix has to load them: the
* one of the operating point and the transient, the one of the ac matrix,
* which the noise analysis and the ac sensitivity use as well, and the one
* of the pole-zero analysis, which makes a matrix of its own. With KLU
* they are bound to the real and to the complex matrix like the entries of
* the module.
*
* collapse-branch-analyses.cir: n1 is V(a, b) <+ 0 with 1 kOhm from the
* source to a, 1 kOhm and 1 uF from b to the reference node, and the
* 2 MOhm of the module from a to the reference node. Beside it stands
* what that is with a and b one node, t, of plain elements. The two have
* the same source, so they are solved at the same points.
*   op      v(a) = v(b) = v(t) = 0.4998750 V
*   dc      the same at five values of the source
*   ac      the same at nine frequencies, and 1 mS / (2.0005 mS + jw 1 uF)
*   tran    the same at every timepoint while the source rises to 2 V,
*           and 0.970524 V at 2 ms
*   tf      v(b) / v1 = 0.4998750 with 499.875 Ohm at the output, as at t
*   noise   the output noise at b from 10 Hz to 100 kHz is that at t
*   sens    v(b) changes with the two resistors as the divider says, at
*           DC, and by -1.249375e-4 with the multiplier m of n1, which
*           is more or less of its 0.5 uS; in the ac analysis it follows
*           the source by the transfer function at each of three
*           frequencies, and changes with the 1 kOhm at a and with m as
*           that function says
* with KLU and with Sparse. collapse-branch-pz.cir is n1 alone:
*   pz      one pole, at -2000.5 rad/s, which is 2.0005 mS over 1 uF
* with Sparse, as the analysis refuses KLU.
*
* Without the branch b is apart from a: it stays at 0 in every analysis,
* its noise is that of 1 kOhm beside 1 uF, and the pole is at -1000 rad/s.
* A loader that does not load the branch in one of the matrices leaves an
* empty row there: the analysis ends with a singular matrix, or with
* numbers that are not these.
*
* The multiplier is read for the matrix that the sensitivity analysis
* gives an instance while it changes a parameter of that instance. The
* branch is loaded there as well: a loader that leaves its entries where
* they were writes into the matrix of the circuit, which Sparse has
* factored by then.
*
* The sensitivity to a resistor is read at the first frequency of the ac
* analysis only, and the transient stands in front of the sensitivity
* analyses. Neither has to be so: that a later frequency has the value
* of a plain resistor, and a transient behind a sensitivity analysis its
* sources, is held by tests/regression/pipe/sens-rows-dec.cmd and
* sens-keep-tran.cmd.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1
let e = 0
let f = 0
* what 1 kOhm beside the 2 MOhm of the module is, and the potential behind
* 1 kOhm from 1 V at that
let rp = 1 / (1m + 0.5u)
let want = rp / (1k + rp)

foreach solver klu sparse
  source collapse-branch-analyses.cir
  option $solver

* --- the operating point
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a) - v(t)) + abs(v(b) - v(t)) + abs(v(t) - want)
  let const.d = 1
  let const.d = 1k * abs(i(n1#tie:a:b) - want / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, op: expected v(a) = v(b) = v(t) = $&want (off by $&const.c) and i(n1#tie:a:b) = 0.499875m (off by $&const.d mA)"
    quit 1
  end

* --- the DC sweep
  set before = "$curplot"
  dc v1 0 2 0.5
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the DC sweep left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - v(t))) + vecmax(abs(v(b) - v(t)))
  let const.d = 1
  let const.d = abs(v(b)[4] - 2 * want) + abs(length(v(b)) - 5)
  if not (const.c + const.d < 1e-9)
    print v(a) v(b) v(t)
    echo "ERROR: $solver, dc: expected v(a) = v(b) = v(t) at each of five points (off by $&const.c), and 2 * $&want at 2 V (off by $&const.d)"
    quit 1
  end

* --- the ac analysis: the complex matrix
  set before = "$curplot"
  ac dec 2 10 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - v(t))) + vecmax(abs(v(b) - v(t)))
  let const.d = 1
  let const.d = vecmax(abs(v(b) - 1m / (2.0005m + j(2 * pi * frequency * 1u)))) + abs(length(v(b)) - 9)
  if not (const.c + const.d < 1e-9)
    print v(a) v(b) v(t)
    echo "ERROR: $solver, ac: expected v(a) = v(b) = v(t) at each of nine frequencies (off by $&const.c), and 1m / (2.0005m + jw 1u) (off by $&const.d)"
    quit 1
  end

* --- the transient: every timepoint
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the transient left no plot"
    quit 1
  end
  let last = length(time) - 1
  let const.c = 1
  let const.c = vecmax(abs(v(a) - v(t))) + vecmax(abs(v(b) - v(t)))
  let const.d = 1
  let const.d = abs(v(b)[last] - 0.970524)
  if not (const.c < 1e-9)
    print v(a)[last] v(b)[last] v(t)[last]
    echo "ERROR: $solver, tran: expected v(a) = v(b) = v(t) at every timepoint (off by $&const.c)"
    quit 1
  end
  if not (const.d < 1e-4)
    print v(a)[last] v(b)[last] v(t)[last]
    echo "ERROR: $solver, tran: expected v(b) = 0.970524 at 2 ms (off by $&const.d)"
    quit 1
  end

* --- the transfer function
  let const.e = 0
  let const.f = 0
  set before = "$curplot"
  tf v(b) v1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the transfer function analysis left no plot"
    quit 1
  end
  let const.e = transfer_function
  let const.f = "output_impedance_at_v(b)"
  tf v(t) v1
  let const.c = 1
  let const.c = abs(const.e - transfer_function) + abs(const.e - want)
  let const.d = 1
  let const.d = abs(const.f - "output_impedance_at_v(t)") + abs(const.f - 1 / 2.0005m)
  if not (const.c + 1m * const.d < 1e-9)
    echo "ERROR: $solver, tf: expected v(b) / v1 = $&want as at t, got $&const.e (off by $&const.c), and 499.875 Ohm at the output as at t, got $&const.f (off by $&const.d)"
    quit 1
  end

* --- the noise at the output
  let const.e = 0
  noise v(b) v1 dec 2 10 100k
  let const.e = onoise_total
  let const.f = 0
  noise v(t) v1 dec 2 10 100k
  let const.f = onoise_total
  let const.c = 1
  let const.c = abs(const.e / const.f - 1)
  if not (const.c < 1e-6)
    echo "ERROR: $solver, noise: expected the output noise at b to be that at t, $&const.f V, got $&const.e V (off by $&const.c of it)"
    quit 1
  end

* --- the sensitivity at DC
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(r1 + rp / (1k + rp)^2) + abs(r2 - 1k / (1k + rp)^2 * (2meg / (2meg + 1k))^2)
  let const.d = 1
  let const.d = abs(v1 - want)
  let const.e = 1
  let const.e = abs(n1_m + 1m * 0.5u / (2.0005m)^2)
  if not (40 * const.c + const.d + 40 * const.e < 1e-6)
    print r1 r2 v1 n1_m
    echo "ERROR: $solver, sens: expected v(b) to change by -2.5e-4 per Ohm of r1 and 2.49875e-4 per Ohm of r2 (off by $&const.c), by $&want per V of v1 (off by $&const.d) and by -1.249375e-4 with the multiplier of n1 (off by $&const.e)"
    quit 1
  end

* --- the sensitivity in an ac analysis, which sets the circuit up again
* --- at every frequency
  set before = "$curplot"
  sens v(b) ac dec 1 1k 100k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let y = 2.0005m + j(2 * pi * frequency * 1u)
  let const.c = 1
  let const.c = vecmax(abs(v1_acmag - 1m / y)) + abs(length(v1_acmag) - 3)
  let const.d = 1
  let const.d = abs(r1[0] + 1u * (y[0] - 1m) / y[0]^2)
  let const.e = 1
  let const.e = vecmax(abs(n1_m + 1m * 0.5u / y^2))
  if not (const.c + 40 * const.d + 40 * const.e < 1e-6)
    print v1_acmag r1 n1_m
    echo "ERROR: $solver, sens ac: expected v(b) to follow v1 by 1m / (2.0005m + jw 1u) at each of three frequencies (off by $&const.c), to change by (-6.4775e-5, 1.3121e-4) per Ohm of r1 at 1 kHz (off by $&const.d), and by -0.5n / (2.0005m + jw 1u)^2 with the multiplier of n1 at each (off by $&const.e)"
    quit 1
  end
  remcirc
end

* --- the pole-zero analysis, which makes a matrix of its own
source collapse-branch-pz.cir
option sparse
set before = "$curplot"
pz x 0 b 0 vol pol
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the pole-zero analysis left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(real(pole(1)) + 2000.5) + abs(imag(pole(1)))
if not (const.c < 2e-3)
  print all
  echo "ERROR: pz: expected one pole, at -2000.5 rad/s (off by $&const.c)"
  quit 1
end

echo "INFO: the branch of a tie between two terminals is loaded in a DC sweep, an ac analysis, a transient, a transfer function, a noise and a sensitivity analysis, with KLU and with Sparse, and in a pole-zero analysis"
quit 0
