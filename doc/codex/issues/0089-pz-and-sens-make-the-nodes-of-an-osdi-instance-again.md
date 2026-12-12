# Issue: After `pz` on a Circuit with a Verilog-A Model the Next Analysis Ends ngspice, and `sens` Ends It at Once

## Status

Fixed 2026-12-11 on branch `ver_55`, filed the same day. Found by the
verifier of the shared-library check (the pole-zero analysis) and on the
same day by hand (the sensitivity analysis). The code is upstream's, from
the first version of the loader (`acfaf023b`, 2022-04-20). See Resolution.

## Summary

Two analyses set a circuit up once more while it is set up: the pole-zero
analysis, for a matrix of its own behind its operating point, and the
sensitivity analysis, for a matrix that takes the change of one instance.
The OSDI loader answered both with its whole setup, which makes the nodes
of an instance without asking whether the instance has them. A module with
a node of its own, an internal node or the current of a voltage
contribution, then has two sets of them in the circuit, and ngspice ends
at the next check of the list of nodes.

```spice
* a Verilog-A low pass, leakyp of tests/osdi/idtref.va, tau = 100 ns
.model lp leakyp tau=1e-7
vin in 0 dc 0 ac 1
n1 in out lp
rl out 0 1k
.end
```

With `osdi idtref_hs.osdi` and this deck on the standard input of
`ngspice -p -n`, in the environment of `tests/osdi`:

| commands | result before the fix |
| --- | --- |
| `pz in 0 out 0 vol pz`, `print all` | `pole(1) = -1.00000e+07,0.000000e+00`, which is right |
| the same, then `ac dec 1 1.5915494e6 1.5915494e6` | `Internal Error: incomplete CKTunsetup(), this will cause serious problems, please report this issue !`, `ERROR: fatal error in ngspice, exit(1)`, exit status 1 |
| `sens v(out)` | `Internal Error: node allocation in DEVsetup() during sensitivity analysis, this will cause serious troubles !, please report this issue !`, `ERROR: fatal error in ngspice, exit(1)`, exit status 1 |

The same for every analysis behind the `pz`, and whether the `pz` finds a
pole or is aborted: `osdi quant_hs.osdi`, `source quant-ramp.cir`,
`pz in 0 out 0 vol pz` ("The input signal is shorted on the way to the
output", "pz simulation(s) aborted"), `tran 5p 16n` ends the same way. A
module without a node of its own is not affected: `sens` of a divider with
`crosstp` of `tests/osdi/crosstp.va`, a resistor, had its derivatives.

Run on 2026-12-11 with the binary built from `a3c6c8a14`.

## Impact

- `pz` and then any other analysis in one session is an ordinary sequence,
  and `sens` is an analysis of its own. Both end the process with status 1;
  a program that uses `libngspice` is asked to unload the library.
- The models concerned are most of the compact models that are loaded
  through OSDI: a series resistance or a voltage contribution is a node of
  the module.
- Memory: each setup of the pole-zero analysis allocated the eight arrays
  of an `absdelay()` again and dropped the first ones, 64 bytes for a
  module with one delay.
- Nothing wrong was computed: the pole-zero analysis itself had the nodes
  it made and answered with them.

## Root Cause

The registration, `src/osdi/osdiinit.c:193` at `a3c6c8a14`:

```c
OSDIinfo->DEVsetup = OSDIsetup;
OSDIinfo->DEVpzSetup = OSDIsetup;
```

`OSDIsetup()` (`src/osdi/osdisetup.c:246-440`) is written for a circuit
that is not set up. For every instance it runs `setup_instance` with
`INIT_HIDDEN_STATE` (`:321-325`), collapses the nodes and makes every node
that is not a terminal with `CKTmkCur()` or `CKTmkVolt()` (`:341-357`),
allocates the arrays of each `absdelay()` (`:376-385`) and the state of
each `transition()` and of the events (`:410-422`). None of these asks
whether the instance has them.

How the callers count:

- `CKTsetup()` returns at once for a circuit that is set up
  (`src/spicelib/analysis/cktsetup.c:304`), so it calls `DEVsetup` only
  behind a `CKTunsetup()`. It notes the last node of the circuit before the
  devices make theirs: `ckt->prev_CKTlastNode = ckt->CKTlastNode` (`:335`).
- `CKTunsetup()` has every device delete its nodes and then compares:
  `if (ckt->prev_CKTlastNode != ckt->CKTlastNode)` it prints "incomplete
  CKTunsetup()" and exits (`:474-477`). `OSDIunsetup()` deletes the nodes
  that the node mapping of the instance names (`osdisetup.c:614-630`),
  which are those of the last setup. The nodes of the setups before it stay
  in the list.
- `CKTpzSetup()` (`src/spicelib/analysis/cktpzset.c:27-43`) destroys the
  matrix, makes a new one, sets `CKTnumStates` to 0 and calls `DEVpzSetup`
  for every device type. It does not call `CKTunsetup()`, and it does not
  allocate the state vectors again: a device has to count the states it
  counted in the setup. `PZan()` calls it once for the poles and once for
  the zeros (`src/spicelib/analysis/pzan.c:68`, `:77`), behind its
  operating point.
- `sens_sens()` (`src/spicelib/analysis/cktsens.c:488-504`) sets
  `CKTnumStates` to the first state of one instance and calls `DEVsetup`
  for a list that holds that instance alone, with its matrix for the
  change. It compares `CKTlastNode` before and after and exits with "node
  allocation in DEVsetup()" when the device has made a node. For an AC
  sensitivity it also takes the setup down and makes it again at every
  frequency (`:380-386`), in front of these calls.

How the built-in devices live with that: 52 of the 53 device types that
have a `DEVpzSetup` register their normal setup for it, and the setup
makes a node only if the instance does not have it,
`else if(here->DIOposPrimeNode == 0)` in
`src/spicelib/devices/dio/diosetup.c:394`, `here->BJTcollCXNode == 0` in
`bjt/bjtsetup.c:451`. Their unsetup deletes the node and sets the member
to 0 (`diosetup.c:529-533`). The voltage source has a pole-zero setup of
its own with the same guard (`vsrc/vsrcpzs.c:33`). The loader had no such
guard and no member to carry it.

## Acceptance Criteria

1. On a circuit with a module that has nodes of its own, `pz` and then
   `ac`, `tran` or `op` run, any number of times, and each has its result;
   also when `reset` or `remcirc` stands between the `pz` and the analysis.
2. The pole-zero analysis finds the poles of such a module as before.
3. A transient behind a `pz` is the transient without it, for modules with
   events, kept variables, `transition()` and `absdelay()`.
4. `sens` runs on such a circuit, at DC and with `ac`, and has the
   derivatives; an analysis behind it runs.
5. A `pz` of a module with `absdelay()` does not lose the arrays of the
   delay.
6. Committed tests hold 1 to 4 in `tests/osdi`, whose driver tells an exit
   of ngspice from a pass.

## Resolution

The loader notes that an instance is set up: `is_setup` in
`OsdiExtraInstData`, set at the end of the setup of an instance in
`OSDIsetup()` and cleared in `OSDIunsetup()`. An instance that is set up
and is given another matrix gets the pointers into that matrix, those of
the module and those of the rows of its delays, and its place in the state
vector, and nothing else (`instance_new_matrix()` in
`src/osdi/osdisetup.c`). Two callers:

- `OSDIpzSetup()`, new, registered as `DEVpzSetup`. It does that for every
  instance and does not run `setup_model` or `setup_instance`.
- `OSDIsetup()`, for an instance that it finds set up, which is the call of
  the sensitivity analysis. A first setup is what it was.

The sensitivity analysis has the same cause as the pole-zero analysis and
is cured by the same change; it reaches the loader through `DEVsetup`, so
the guard is in `OSDIsetup()` and not only in the new function.

The tests, in `tests/osdi`:

| criterion | test |
| --- | --- |
| 1, 2 | `pz-lowpass.cmd`: two `leakyp` low passes in a row; the poles by their sum and product (-1.25e7, 2.5e13), `ac` at 1e7 rad/s to 1e-7, `tran` at one time to 1e-3; pz, ac, pz, tran, pz, `reset`, tran, pz, `remcirc`, ac |
| 3 | `pz-events.cmd`: `cross-sine.cir` (151 timepoints) and `absdelay.cir` (3228 timepoints): tran, pz, tran, the largest difference between the two transients is exactly 0 |
| 4 | `sens-divider.cmd`: `sens v(y)` for the parameter of a module with two nodes of its own, `sens v(mid)` of a divider at DC and at two frequencies, `op`, `pz`, `sens` once more |

All three ended with one of the two internal errors on the binary built
from `a3c6c8a14`. Criterion 5 is not held by a test, because `make check`
does not run valgrind: "source absdelay.cir, pz, remcirc" under valgrind
lost 71 bytes in 10 blocks before the change and 7 bytes in 2 blocks
after it. The two blocks that remain, 3 and 4 bytes, are the pole-zero
analysis's own and are lost on a circuit of built-in devices as well
(`tests/osdi/README`, "What a circuit leaves behind").

**What changes besides.** The second setup of an instance no longer runs
`setup_instance` with `INIT_HIDDEN_STATE` and no longer makes the state of
its transitions and events again. In a pole-zero analysis nothing is
evaluated behind that setup except the small-signal load. In a
sensitivity analysis `OSDItemp()` follows each such setup and runs
`setup_model` and `setup_instance` with the changed parameter, keeping the
hidden state that the operating point left.

One result of `sens` changes with that, from wrong to right, and no test
of the tree holds it. A module without a node of its own, whose
conductance is a kept variable that an event doubles (1/r at
`@(initial_step)`, 2/r once `above()` has fired), sits under 1 V behind
1 kOhm with V(a) = 0.3333333. `sens v(a)` had 1.111110e-04 for its `r`
before the change, the value of the conductance from before the event,
and has 2.222220e-04 now. By hand it is 2.2222e-04, and `altermod` to
r = 1001 with an `op` gives 2.22148e-04 on both binaries.

**Not changed.** The first of these and the last four are the same on
the binary from before the change. The second can only be seen since the
change: `sens` ended ngspice on these modules before.

- The pole-zero analysis of a module that has no small-signal transfer
  from its input to its output (the quantizer of `quant.va`, the detectors
  of `cross.va`) or that has an `absdelay()` is aborted with "The input
  signal is shorted on the way to the output". `OSDIpzLoad()` does not
  load the rows of a delay, and a delay is no ratio of polynomials.
- `sens v(y) ac` through `cubic` or `leakyp` of `idtref.va` has 0 for
  every parameter, the amplitude of the source among them, where `ac` has
  V(y) follow the source. Read, not proven:
  `sens_sens()` loads its AC point with `CKTload()` in the mode of the
  operating point; the line that sets `MODEINITSMSIG` is under
  `#ifdef notdef` (`cktsens.c:179-182`, `:399`). The AC sensitivity of a
  Verilog-A capacitor without a node of its own is right, before the
  change and after it.
- `sens ... ac lin` multiplies the frequency by its step where it has to
  add it: `sens v(mid) ac lin 2 1591549.43 4774648.29` has its second
  point at 2.533030e+12 Hz. `inc_freq()` (`cktsens.c:836-841`) compares
  the step type with `LINEAR`, which is 3, and is handed `SENS_LINEAR`,
  which is 15. On a divider of built-in resistors.
- The AC sensitivity of a built-in resistor is 0 behind the first
  frequency of a session: in the first `sens v(mid) ac dec 1 ...` over two
  frequencies it is -2.5e-4 at the first and 0 at the second, and in a
  second such analysis it is 0 at both. That of the Verilog-A resistor is
  -2.5e-4 at both, which `sens-divider.cmd` holds.
- `sens ... ac` under `.options klu` ends with a segmentation fault, exit
  status 139. On a divider of built-in resistors.
- A transient behind any `sens` has its independent voltage source dead.
  On a built-in RC behind a `pwl` source, "tran, sens, tran" has 3228
  timepoints and a largest V(in) of 1 in the first transient, 3208 and 0
  in the second. Read, not proven: `sens_setp()` (`cktsens.c`) writes
  each parameter of the source back, the port parameters `pwr` and `freq`
  among them, and `VSRCparam()` makes the source a port for each of the
  two (`vsrcpar.c:362-377`). A transient behind `sens` can therefore not
  be compared with one before it; `sens-divider.cmd` has an `op` there.
