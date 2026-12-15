# Issue: The Current of a Source Beside a Tie Is Taken for the Current of the Tie

## Status

One defect, reported by the tests of the Verilog-A compiler. It is as
old as the branches of the module in this fork: `tie_of_flow()` came
with commit 855529840 (2026-12-13, issue 0105), and the build of the
commit before this one has it.

| | defect | state on branch `ver_55`, 2026-12-14 |
| --- | --- | --- |
| 1 | A module with a tie between two terminals and a source of flow between the same two, in a library of OpenVAF-Reloaded v24.0.2mob, is solved with the source in the place of the wire, without a message and with the exit status 0 | The analysis ends with an error that names the instance, the module, the current and the two terminals. Such a library is refused. It is not run: see "What is not solved" |

An ngspice-45.2 of upstream has no branch for a tie between two
terminals at all and leaves the two open (issue 0105). Measured with
the same library and the decks of the test, with `-n` and a home
directory of its own, KLU and Sparse alike: `tie_par` has v(b) = 0,
i(va) = 0 and i(vc) = 0 with `sense` 0 and 1, and `tie_sw` with
`tie=1` has v(b) = 0 and no current.

## Summary

```
module tie_par(a, b, c);
    inout a, b, c;
    electrical a, b, c;
    branch (a, b) pb;
    parameter integer sense = 0;
    analog begin
        V(pb) <+ 0;
        I(a, b) <+ V(a, b) / 9k + 1m;
        if (sense == 1)
            I(c) <+ 2.0 * I(a, b);
    end
endmodule
```

```
va a 0 dc 3
rb b 0 1k
vc c 0 dc 0
.model mp tie_par sense=1
np a b c mp
```

The module has a wire from a to b, and 9 kOhm with 1 mA beside it,
which are 1 mA while the wire holds the two together. b is at 3 V, the
source `va` gives the 3 mA of the 1 kOhm, and with `sense=1` the module
takes 2 mA at c.

Through `ngspice -p -n` with `set num_threads = 1`, `op`, KLU and
Sparse alike:

| library | before | now |
| --- | --- | --- |
| OpenVAF-Reloaded v24.0.2mob | v(b) = 1.2, i(va) = -1.2 mA, np#flow(a,b) = 1.2 mA; with `sense=1` i(vc) = -2.4 mA. No message | the error below, and no solution |
| the compiler of this fork at 1fb99d91 | v(b) = 3, i(va) = -3 mA, np#flow(a,b) = 1 mA, i(np#tie:a:b) = 2 mA; i(vc) = 0, and -2 mA with `sense=1` | the same |

1.2 V is the circuit without the wire: 9 kOhm and 1 mA from a to b,
and 1 kOhm from b to the reference node.

```
Error: np: module tie_par: the equation of the current flow(a,b) is not that of a branch of 0 V.
    The library says of this current what it says of the current of a tie, and
    the simulator took it for the current of the tie between a and b.
    That tie cannot be made from this library, and the analysis ends. Compile
    the model with a compiler that does not put the current of a source at the
    reference node.
```

In batch mode the deck with `.op` had the exit status 0 and the values
of the first row; it has the error and the exit status 1.

## Impact

1. **A wrong result without a message.** The instance is another
   circuit than its module: a source where the module has a wire. The
   operating point, every point of a sweep and every time point are
   those of that other circuit.
2. **It depends on the compiler.** The same source file is solved right
   from the library of one compiler and wrong from that of another, and
   nothing that ngspice prints tells the user which one was loaded.
3. **Which modules.** A tie between two connected terminals, or between
   one and the reference node, with a second branch between the same
   two whose current the compiler keeps as a node. A potential of zero
   on a branch with a name beside a contribution of flow on the branch
   without one is the case that was reported.

## Root Cause

A tie between two connected terminals is carried out with a branch of
0 V (issue 0105). Where the module has the current of that tie as a
node of its own, the loader makes no branch: `make_ties()`
(`src/osdi/osdisetup.c`) makes the node an unknown again, and the
module's own equation of that current is the branch.

The descriptor does not say which branch a current belongs to.
`tie_of_flow()` takes a node for the current of the tie between two
terminals if the Jacobian has the entries (end, flow) and (flow, end)
for the two, and if the pair of the two is on. `make_ties()` asks it of
every node that is a flow and whose pair with the reference node is on.

The library of v24.0.2mob has, for `tie_par`: the nodes a, b, c and
flow(a,b); the pairs (a, b) and (flow(a,b), reference node); the
entries (a, flow), (b, flow), (c, flow), (flow, a), (flow, b) and
(flow, flow). flow(a,b) is the current of the source on the branch
without a name, with the equation flow - V(a, b) / 9k - 1m = 0. The
tie on the branch `pb` has no current in the library. For a branch
that is a tie or 1 kOhm by a parameter and whose current the module
reads (`tie_sw` of `tests/osdi/tiepar.va`, `col_sense_br` of
`collapse.va`) the same compiler writes the same nodes, pairs and
entries, with flow(br) the current of the tie and the equation
V(a, b) = 0 while the tie is on. Nothing that the loader reads in its
setup tells the two apart.

So the node of the source was made an unknown, its equation stood where
the branch of 0 V belongs, and no branch was made between a and b.

The library of the fork's compiler has the pair (a, b) alone for
`tie_par`. flow(a,b) is a node like any other there, and the tie gets
a branch of the loader.

## Acceptance Criteria

1. With the library of v24.0.2mob, an operating point of `tie_par`
   ends with the error, with `sense` 0 and 1, with KLU and with Sparse,
   and its plot has no point. So do a dc sweep and a transient, with
   and without `uic`.
2. The error names the instance, the module, the current and the two
   terminals, and says what to do. It is printed once for a setup of
   the circuit, for one instance, however many loads and instances
   there are.
3. A current that is the current of a tie is taken as before: a branch
   that is a tie or 1 kOhm by a parameter of the instance, with the
   tie, without it, and with the parameter altered between two
   analyses. The modules of `collapse.va` keep their unknowns, names
   and values.
4. With the library of the fork's compiler nothing changes.
5. No false error for a branch that was a tie when the circuit was set
   up and is a resistor in a load behind that: in a sensitivity
   analysis of a tie that a real parameter switches, and in a sweep of
   the temperature over a tie that the temperature switches.
6. A branch whose tie the module takes back and has on again in one
   setup is looked at again. With the library of v24.0.2mob, a sweep of
   the temperature that begins where the tie is off and comes to where
   it is on ends at that point with the error.
7. No change of the descriptor or of `src/osdi/osdi.h`, no evaluation
   in the setup, and no branch of the loader beside the node of the
   module.

## Resolution

### A value tells the two apart

The equation of a branch of 0 V, V(pos) - V(neg) = 0, does not have its
current in it: what the module loads into the matrix in the row and the
column of that current is exactly 0. The equation of a source,
flow - f(V) = 0, has 1 there. That value is known behind a load, not in
the setup.

`make_ties()` keeps what it did. For a branch of the module it now
lists, in `OsdiTie` (`src/osdi/osdidefs.h`), the entry (flow, flow) of
the module's Jacobian by its index, and the two terminals that
`tie_of_flow()` found. A current that has no such entry has none
listed and is not looked at: there is nothing to read.

`ties_hold()` (`src/osdi/osdiload.c`) reads that entry behind the load
of the instance, in `OSDIload()`, in the arm with OpenMP and in the one
without: in every load of an operating point, of a dc sweep and of a
transient. The row and the column of the unknown are the instance's
alone, and `CKTload()` clears the matrix before the devices load, so
what stands there is what this load wrote. It is read through the
pointer that the module itself loads through, `jacobian_ptr_resist` of
the instance, which `OSDIbindCSC()` has bound to the matrix of KLU
where that is the solver. A value that is not 0, or not a number, is
the error. The first instance of a load that has it is named, the load
of the other instances goes on, and `OSDIload()` returns `E_UNSUPP`
behind them.

The loads of the small-signal analyses (`osdiacld.c`, `osdipzld.c`) are
not changed. Each of them follows an operating point of its analysis:
ac, noise, sp, stb, pole-zero, transfer function, distortion and
sensitivity all begin with `CKTop()`. `option noopac`, which lets an ac
analysis go without one, holds for a circuit of R, L, C, sources and
controlled sources only (`cktislinear()`, `src/frontend/inp.c`), which
one with a Verilog-A instance is not.

### What the user sees

The error is printed once for a setup of the circuit: `told` of the
`OsdiTie`, which the setup clears. Every analysis command sets the
circuit up, so each has its line; `run` with the analyses of a deck is
one setup and has one line for all of them, and each of them fails.

After `op`, with the default settings:

```
Error: np: module tie_par: the equation of the current flow(a,b) is not that of a branch of 0 V.
    (five lines more, see the summary)
Note: Starting dynamic gmin stepping
Warning: Dynamic gmin stepping failed
Note: Starting true gmin stepping
Warning: True gmin stepping failed
Note: Starting source stepping
Warning: source stepping failed
Note: Transient op started
Error: Transient op failed, timestep too small

Error: The operating point could not be simulated successfully.
    Any of the following steps may fail.!

DC solution failed -
(the table of the last node voltages)
doAnalyses: OP:  Timestep too small; cause unrecorded.

op simulation(s) aborted
```

A load that returns an error is an iteration that did not converge,
and the operating point goes through its other methods, each of which
fails in its first load. The last line is that of the last method.
With those methods taken away (`optran 1 0 0 0 0 0`) the analysis ends
with the error of the load: `doAnalyses: operation not supported`. A
`$fatal` in an evaluation goes the same way (`fatal-load.cmd`).

`tran 1n 10n`, with and without `uic`, and `dc va 1 3 1` have the
error and the same lines, and end with "tran simulation(s) aborted"
and "dc simulation(s) aborted". The plot of each has no point.

### A tie that the module takes back

The setup decides what the nodes of an instance are, and they stay so
until the next setup. What the module loads does not: two things move
it in a setup that has the tie.

- A dc sensitivity analysis loads one instance at a time, moves a
  parameter by 1e-6 of its value or by 1e-6, and loads the instance
  once more. Where the parameter is what makes the branch a tie, a
  resistance that is 0, the second load is that of a resistor.
- A sweep of the temperature, `dc temp 27 127 100`, is one setup, at
  the temperature of the circuit. A branch that is a tie up to 350 K is
  one in that setup and a resistor at the second point.

In both the module's equation is the branch as before, the entry
(flow, flow) has the resistance in it and is not 0, and the result is
right:
`tie_res` of `tests/osdi/tieres.va` has -3 mV per Ohm in `sens v(b)`,
and `tie_temp` 3 V at 27 degrees and 1.5 V at 127, before this change
and after. A check of the value alone printed the error for both, and
ended the sweep at its second point.

Both go through the temperature routine of the device, `setup_again()`
(`src/osdi/osdisetup.c`), which calls `setup_instance` of the module
again. That call sets the flag of every pair that is on. `OsdiTie` now
has the pair that says of the current that it is the reference node,
`setup_again()` clears the flags of these pairs before the call and
keeps what the call says of each: `on` of the `OsdiTie`. While the
module has taken the tie back the loads do not look at that branch.
They do again from where the module has the tie on once more.

`tie_par` keeps its pair on at every temperature, and has the error in
a sweep of the temperature too, at its first point, wherever the sweep
starts. `tie_hot` of `tieres.va` is `tie_par` with its tie up to 350 K
only. In `dc temp 127 27 -100` the circuit is set up with the tie. At
127 degrees the module has taken it back, the source alone joins a and
b, and 1.2 V at b is right. At 27 degrees the module has the tie again,
and the sweep ends there with the error and one point. A guard that
stopped looking at a branch for good at the first take-back let that
sweep through with 1.2 V at both points, as the build before the
change has it.

The sensitivity analysis loads the instance twice into a matrix that
it does not clear between the two. For a tie that stays one the entry
is 0 and 0.

### What is not solved

A library of this kind is refused, not run. The loader cannot make the
tie from it: the library has no equation for the wire and no node for
its current, and a branch of the loader beside the module's node would
be a second structure that no module of the tests needs. The model has
to be compiled with a compiler that does not put the current of a
source at the reference node; the library of the fork's compiler is
solved.

### The build

`osdidefs.h` is included by the thirteen files of `src/osdi`, which
`make -j1` compiled, and nothing else. No warning.

### Tests

`tests/osdi/tie-source.cmd`, with `tiepar.va` built by v24.0.2mob
(`tiepar_up.osdi`) and `tieres.va` built by the same
(`tieres_up.osdi`); `tests/osdi/README` has the compilers and what
each wrote. Every round but the last two runs with KLU and with
Sparse.

- `tie_par` with `sense` 0 and 1, KLU and Sparse: the plot of `op` has
  no point, and the lines of the error are there for both instances.
- Two instances in one circuit: the error once, for the one that the
  load comes to first, and no line for the other.
- `tie_sw`, a branch that is a tie or 1 kOhm with its current sent out
  at c, with `tie` 1 and 0: 3 V and 3 mA, 1.5 V and 1.5 mA, no error.
- `tie_res` with r = 0 in `sens v(b)`: -3 mV per Ohm, no error.
- `tie_temp` in `dc temp 27 127 100`: 3 V and 3 mA, then 1.5 V and
  1.5 mA, no error.
- `tie_hot` in `dc temp 127 27 -100`: 1.2 V at 127 degrees, the error
  for the point at 27, and a plot with one point.
- `tie_par` with the first iteration alone: `doAnalyses: operation not
  supported`, once.

On the build before the change it fails at its first check: "tie_par
with sense = 0, klu: the operating point analysis has a solution",
with b = 1.200000e+00 printed. On a build with the check and without
the part of `setup_again()` it has the error for `nr` in the
sensitivity analysis and for `nt` in the sweep, which ends at
temp = 127, and fails with "tie_temp, klu: expected v(b) = 3 at 27
degrees and 1.5 at 127". On a build that stops looking at a branch for
good once the module has taken its tie back it fails with "tie_hot,
klu: the sweep has a point at 27 degrees".

`tests/osdi/tie-source-cur.cmd` has the decks of `tiepar.va` with the
library of the fork's compiler (`tiepar_cur.osdi`): the values of the
second row of the table, for one instance and for two in one circuit,
and those of `tie_sw`, with no instance named in an error or a
warning. It passes before and after.

`make check` in `tests/osdi`: 112 PASS, 110 before and the two new
tests. The whole suite: 744 PASS and 1 FAIL, 742 and that one before:
`tests/regression/pipe/resource-keyword-case.cmd`, which is older than
this change and not of it. The error of this change is printed in
`tie-source.cmd` and in no other test.

## Also Met, Not Changed

- **An error of a load does not end an operating point at once.** The
  search goes through dynamic gmin stepping, true gmin stepping, source
  stepping and the transient method, each of which fails in its first
  load, and what the front end prints at the end is the message of the
  transient method, "Timestep too small; cause unrecorded", not the
  error of the load. `$fatal` in an evaluation has the same lines.
- **In the library of the fork's compiler `tie_sw` has no pair.** The
  module has the equation of its branch with the tie on as with the
  tie off, the simulator is not told of a tie, and the values are
  right. So with that library the branch of the module in
  `make_ties()` is not reached by `tie_sw`.
- **A temperature update does not make the nodes of an instance
  again.** `setup_again()` says of itself that it assumes that what is
  collapsed stays so, and has a TODO for it. A branch of the module
  follows the temperature all the same, because the module's equation
  is the branch (`tie_temp` above). A tie that the module has at a
  point of a sweep and that the setup did not have is not made:
  `tie_hot` with `option temp=127` and `dc temp 127 27 -100` has 1.2 V
  at both points, where 3 V is right at 27 degrees, without a message,
  on the build before this change and after it. `tie_temp` in the same
  sweep has 1.5 V and 3 V. A tie that the loader carries out with a
  branch of its own, and two nodes that were made one, where the module
  takes the tie back in a sweep, are measured in issue 0118, which has
  a warning for these and leaves their values as they are. The sweep of
  `tie_hot` above ends at 27 degrees with the error of this issue since
  then, and `tie_temp` in it has no message.
- **`alter` in a stopped transient.** `alter` of the parameter `tie` of
  `tie_sw` in a transient that `stop when time > 2n` has stopped, and
  `resume`, ends with "Timestep too small; time = 2.008e-09, timestep =
  1e-22: trouble with node "b1"", with KLU and with Sparse, on the build
  before this change and after it. The error of this change is not
  printed there.
- **`display` lists the current of a module as a voltage.**
  `np#flow(a,b)` is "voltage, real, 1 long" in the list of the plot,
  with both libraries; the branch of the loader, `np#tie:a:b#branch`,
  is a current.
