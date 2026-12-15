# Issue: A Sweep of the Temperature Switches a Tie, and the Circuit Stays as It Was Set Up

## Status

One defect, met while issue 0117 was done and measured on the build of
commit 7a78d0ede. It is not solved: the values are not made right, they
are only said to be in doubt. One case is made definite: a branch of the
module that comes on behind the setup is the module's from there on,
which is right where its equation is the tie and ends the sweep with the
error of issue 0117 where it is not.

| | defect | state on branch `ver_55`, 2026-12-14 |
| --- | --- | --- |
| 1 | In a sweep of the temperature, a module whose tie the temperature switches is solved with the nodes and the branches of the setup at every point, without a message | A warning names the first such instance of the module, the two nodes, which way the tie changed and both temperatures, once in a setup, and the values and the course of the analysis are what they were. A branch of the module that comes on behind the setup is followed from there on, without a warning, and the loads look at its equation |

The part of it that is a net inside the module, made one node with
another, is as old as the temperature routine of the loader, whose
comment said that it assumes that what is collapsed stays so, with a
TODO. The part that is a tie between two terminals came with the
branches of 0 V of issue 0105.

## Summary

```
module tie_hot(a, b, c);
    inout a, b, c;
    electrical a, b, c;
    branch (a, b) pb;
    analog begin
        if ($temperature < 350)
            V(pb) <+ 0;
        I(a, b) <+ V(a, b) / 9k + 1m;
        I(c) <+ 2.0 * I(a, b);
    end
endmodule
```

```
va a 0 dc 3
rb b 0 1k
vc c 0 dc 0
.model mh tie_hot
nh a b c mh
```

Up to 350 K the module has a wire from a to b, and b is at 3 V. Above,
9 kOhm and 1 mA are all that joins the two, and b is at 1.2 V.

A sweep of the temperature, `dc temp 27 127 100`, is one setup of the
circuit, at the temperature of the circuit. The nodes and the branches
of an instance are made in the setup. At each point of the sweep the
module is told the temperature and says anew which ties it has; the
circuit stays as it is.

Through `ngspice -p -n` with `set num_threads = 1`, KLU and Sparse
alike, before this change and after it. "fork" is the library of this
fork's compiler (`tests/osdi/tieres_cur.osdi`), "release" that of
OpenVAF-Reloaded v24.0.2mob (`tieres_up.osdi`, `coltemp_up.osdi`);
`col_temp` is the module below.

| library, module | set up at | analysis | v(b) at the points | right | now |
| --- | --- | --- | --- | --- | --- |
| fork, `tie_hot` | 27 | `dc temp 27 127 100` | 3, 3 | 3, 1.2 | the warning |
| fork, `tie_hot` | 27 | `dc temp 127 27 -100` | 3, 3 | 1.2, 3 | the warning |
| fork, `tie_hot` | 127 | `dc temp 127 27 -100` | 1.2, 1.2 | 1.2, 3 | the warning |
| release, `tie_hot` | 127 | `dc temp 127 27 -100` | 1.2, 1.2 | 1.2, 3 | 1.2, then the error of issue 0117 at 27 degrees: the sweep ends |
| release, `col_temp` | 27 | `dc temp 27 127 100` | 1.5, 1.5 | 1.5, 1 | the warning |
| release, `col_temp` | 127 | `dc temp 127 27 -100` | 1, 0 | 1, 1.5 | the warning |
| fork, `tie_hot` | 27, then 127 | `op`, `option temp=127`, `op` | 3, then 1.2 | 3, then 1.2 | nothing |
| fork, `tie_hot` | 127, then 27 | `op`, `option temp=27`, `op` | 1.2, then 3 | 1.2, then 3 | nothing |
| both, `tie_temp` | 27 | `dc temp 27 127 100` | 3, 1.5 | 3, 1.5 | nothing |
| both, `tie_temp` | 127 | `dc temp 127 27 -100` | 1.5, 3 | 1.5, 3 | nothing |

"Set up at 127" is `option temp=127` ahead of the analysis. Every
analysis command sets the circuit up, at the temperature of the circuit
at that moment, which is why two operating points with `option temp`
between them are both right.

```
module col_temp(a, b);
    inout a, b;
    electrical a, b;
    electrical n;
    analog begin
        if ($temperature < 350)
            V(a, n) <+ 0;
        else
            I(a, n) <+ V(a, n) / 1k;
        I(n, b) <+ V(n, b) / 1k;
    end
endmodule
```

With 3 V at a and 1 kOhm from b to the reference node, b is at 1.5 V
while n is at a, and at 1 V with n at 2 V above 350 K. Set up at 127
degrees and swept down, the instance has n as a node of its own, and at
27 degrees the module loads nothing between a and n: n and b are at
0 V and no current flows. The matrix is not singular, because n has its
resistor to b.

```
Warning: nh: module tie_hot: does not join a and b at 127 degrees C, and did in the setup, at 27.
    The circuit stays as it was set up, with the two joined: the values
    can be wrong where the module does not join them. An analysis at that
    temperature alone (option temp) sets the circuit up for it.
```

```
Warning: nh: module tie_hot: joins a and b at 27 degrees C, and did not in the setup, at 127.
    The circuit stays as it was set up, with the two not joined: the values
    can be wrong where the module joins them. An analysis at that
    temperature alone (option temp) sets the circuit up for it.
```

## Impact

1. **A wrong result without a message.** At the points of the sweep at
   which the module has other ties than at the temperature of the
   circuit, the instance is another circuit than its module: a wire
   where the module has none, or none where it has one.
2. **Which analyses.** A sweep of the temperature, `dc temp`, alone or
   around a second sweep. No other analysis changes the temperature
   behind its setup.
3. **Which modules.** A tie under a condition on `$temperature`, between
   two terminals, between a terminal and the reference node, or with a
   net inside the module: a resistance that the module collapses below a
   minimum, where the resistance has a temperature coefficient, is the
   case to expect in a compact model. Such a model can cross its
   threshold in a sweep with values that are right to the last digit
   that matters, which is why this is a warning and not an error.

## Root Cause

`setup_again()` (`src/osdi/osdisetup.c`) is the temperature routine of
the device. It calls `setup_model` and `setup_instance` of the module
again and keeps the nodes, the branches of 0 V and the matrix of the
setup.

- Two nets that `collapse_nodes()` made one node stay one.
- A branch of 0 V that `make_ties()` made for a tie between two
  terminals, with an unknown of the loader (`OsdiTie.branch != 0`), is
  loaded by `osdi_load_ties()` in every load, whatever the module says
  behind the setup.
- A tie that the setup did not have is not made.

One kind of tie does follow: a branch of the module among the ties
(`OsdiTie.branch == 0`, issue 0117). The current of that branch is a
node of the module and the module has its equation, as a tie and as
what it is otherwise. `tie_temp` of `tests/osdi/tieres.va` is 3 V and
1.5 V in a sweep from 27 to 127 degrees.

Set up at 127 degrees and swept down, `tie_temp` is 1.5 V and 3 V, which
is right as well: the current of its branch is an unknown of that setup
too, and the module's equation is the tie at 27 degrees. But no branch
stood among the ties for it, because the setup had no tie, and no load
looked at its equation. `tie_hot` of the release library says of its
pairs in that sweep what `tie_temp` says of its own. Its current is that
of the source beside the tie (issue 0117), the equation joins nothing,
and the sweep went on with 1.2 V at 27 degrees. Nothing in the library
tells the two apart; what the module loads does.

What `setup_instance` says of the pairs: it sets the flag of every pair
that is on, in the instance data, and clears none. That was read from
the modules of the three libraries of the tests, by calling it at 300.15
K and at 400.15 K on one instance: a flag that the first call set is
still set behind the second. `OSDIsetup()` does not
clear the flags ahead of its call either; they are 0 there because
`OSDIunsetup()` clears them and a new instance is allocated with zeros.
Nothing writes them between that call and the end of the setup:
`collapse_nodes()` and `make_ties()` read them. Behind the setup,
`setup_again()` clears the flags of the branches of the module that the
loads look at, ahead of each call, and no other.

## Acceptance Criteria

1. Where `setup_instance` is called again for an instance at a
   temperature that is not the one of its setup, what the module says of
   each pair is compared with what it said in the setup.
2. A pair that differs and that the loads do not follow is reported. Not
   reported are the pair of a branch of the module among the ties, and
   the pair of the two ends of such a branch.
3. At the temperature of the setup nothing is compared and nothing is
   said: the first temperature update of an analysis, and the parameter
   that a sensitivity analysis moves (criterion 5 of issue 0117).
4. One warning for a module in one setup of the circuit, to stderr: the
   first instance, the module, the two nodes of the pair, with "the
   reference node" where the pair has it, whether the module joins them
   now or did in the setup, both temperatures in degrees C, the number
   of such instances where there are more, that the circuit stays as it
   was set up, that the values can be wrong, and what to do.
5. The flags of the instance behind the call are what they were without
   the comparison. No value, unknown, name or number of iterations of an
   existing test changes.
6. Every kind of pair: two terminals, a terminal and the reference
   node, and a net inside the module with a terminal or with another
   such net.
7. A branch of the module that the module has at such a temperature and
   that is not among the ties of the instance, a current at the
   reference node with a tie between its two ends whose unknown the
   setup made, is put among them at that point. Its pairs are not
   reported. The loads look at its equation from there on, as issue 0117
   has it for a branch of the setup: values that are right where the
   equation is the tie, and the error of that issue, which ends the
   analysis, where it is the equation of a source.

## Resolution

### What is compared

`OSDIsetup()` keeps, for each instance, the flags of the pairs as
`setup_instance` has just set them and the temperature that it was told:
`keep_setup_pairs()`, `setup_collapsed` and `setup_temp` of
`OsdiExtraInstData` (`src/osdi/osdidefs.h`). They are freed where the
ties are, in `free_setup_data()`, which `OSDIunsetup()` and
`OSDIdelete()` call.

`setup_again()` computes the temperature of the instance with the
arithmetic of `OSDIsetup()`: the temperature of the circuit, or the
`temp` of the instance, plus its `dt`. Where it is not the temperature
that was kept, the flags are copied and cleared ahead of the call, so
that those which are set behind it are what the module says at this
temperature. The first pair of the library's list whose flag is not the
one of the setup, and that `pair_followed()` does not find among the
branches of the module, is the pair that is reported. Then the flags are
put back: each is on if it was on ahead of the call or if the call set
it, which is what they are without the comparison.

At the temperature of the setup none of this runs. A parameter that the
sensitivity analysis moves changes a pair at that temperature and says
nothing, and so does the temperature update that follows every setup.

### A branch of the module that comes on behind the setup

Ahead of the comparison, `take_own_branches()` goes through what the
module says at this temperature and looks for what `make_ties()` takes
for a branch of the module in a setup: a current whose pair with the
reference node is on, with a tie that is on between its two ends
(`tie_of_flow()`). Where that current is an unknown of the instance, as
it is when the setup did not have the tie, and no branch stands among
the ties for it, one is put there as `make_ties()` puts it: the pair,
the two ends, the entry of the Jacobian in the row and the column of the
current, and `on`. No node and no entry of the matrix is made, and the
list of what the circuit has tied is not touched (`add_tie()` with no
list): the module's equation is the branch.

From there on the branch is one of the setup's in everything.
`pair_followed()` finds its two pairs, so they are not reported;
`setup_again()` keeps `on` at each later point; and every load looks at
the entry, `ties_hold()` in `src/osdi/osdiload.c`, which is not changed.
`tie_temp`, set up at 127 degrees, has 1.5 V, 1.5 V and 3 V at 127, 77
and 27 degrees and the same backwards in a second sweep, with both
libraries and without a message. `tie_hot` of the release library has
1.2 V at 127 degrees and, at 27, the error of issue 0117, and the sweep
ends there:

```
Error: nh: module tie_hot: the equation of the current flow(a,b) is not that of a branch of 0 V.
    The library says of this current what it says of the current of a tie, and
    the simulator took it for the current of the tie between a and b.
    That tie cannot be made from this library, and the analysis ends. Compile
    the model with a compiler that does not put the current of a source at the
    reference node.
```

This runs at every temperature update away from the temperature of the
setup, also behind the warning of the module. The branch lasts as the
ties do, to the next setup.

### Who comes here

Every caller of `setup_again()` hands in the temperature of the circuit
as it is at that moment:

- `OSDItemp()`, the temperature routine of the device, from `CKTtemp()`:
  behind the setup of an analysis command (`CKTdoJob()`); at the start
  of a sweep of a resistor, and at the start of a sweep of the
  temperature, at each of its points and at its end, where the
  temperature of the circuit is put back (`DCtrCurv()`); behind
  `altermod` in a transient that is stopped (`if_setparam()`); behind
  the setup of `snload`; and behind the setup that the sensitivity
  analysis makes for each frequency.
- `OSDItemp()` from `sens_temp()` of the sensitivity analysis, for the
  one instance whose parameter is moved.
- `osdi_reset_hidden_state()`, for a module with hidden state: where an
  analysis starts (`OSDIanalysisStart()`) and where a sweep starts
  (`OSDIsweepStart()`).

Of these, the points of a sweep of the temperature are the ones at
another temperature than the setup. An instance with `temp` on its line
keeps its temperature through the sweep, is not compared and is right.
One with `dt=10` is named with its own temperatures, 137 and 37 degrees
in the sweep above.

### What the user sees

One warning for a module in a setup: `temp_told` of the instances, which
the setup clears and the warning sets for all of them. Every analysis
command sets the circuit up, so each sweep has its line; `run` with a
`.dc temp` card and a `.tran` card is one setup and has one. A sweep of
three points, and a sweep of a source inside a sweep of the temperature,
have one. Two instances of `tie_hot` and one of `tie_temp` in one
circuit:

```
Warning: nh1: module tie_hot: does not join a and b at 127 degrees C, and did in the setup, at 27.
    The circuit stays as it was set up, with the two joined: the values
    can be wrong where the module does not join them. An analysis at that
    temperature alone (option temp) sets the circuit up for it.
    This is one of 2 instances of the module that differ so from the setup.
```

A sweep that does not cross 350 K, a sweep of a source and a transient
behind a sweep of the temperature have none.

### What the warning does not know

- **Whether the values are wrong.** It is said for a pair, from what the
  library says, and nothing is evaluated for it.
- **Two terminals that the deck has at one node.** With the fork's
  library `nh a a c mh` has the warning at 127 degrees, and the circuit
  is the same with the tie and without it: i(vc) is -2 mA at both
  points. With the release library the same deck has the warning too,
  and there the values are wrong, see "Also Met, Not Changed".

### The build

`osdidefs.h` is included by the thirteen files of `src/osdi`, which
`make -j1` compiled, and nothing else. No warning.

### Tests

`tests/osdi/collapse-temp.cmd`, with `tieres.va` built by the fork's
compiler (`tieres_cur.osdi`) and `coltemp.va` built by v24.0.2mob
(`coltemp_up.osdi`), and `tests/osdi/collapse-temp-up.cmd`, with
`tieres_up.osdi`. A card finds a module by its name, so the two
libraries of `tieres.va` cannot be loaded into one ngspice, and each has
a test of its own. `tests/osdi/README` has the compilers and what each
wrote. Every part but F and H runs with KLU and with Sparse; the round
with Sparse has its hot end at 137 degrees, so that its lines are other
lines and each can be held to be there once. Both command files have
`set norefvalue`: a run that is slow, under valgrind for one, prints how
far a sweep is on a line without an end, and a warning behind it is not
at the start of a line.

- A. `tie_hot`, set up at 27 degrees and swept up: two points, 3 V at
  the first, and the warning "does not join a and b", once.
- B. `tie_hot`, set up at the hot end and swept down: two points, 1.2 V
  at the first, and the warning "joins a and b", once.
- C. The sweep of B with the release library, in
  `collapse-temp-up.cmd`: 1.2 V at the first point, no second point, the
  error of issue 0117 and "dc simulation(s) aborted", and no warning.
- D. No warning: `tie_hot` in `op`, `option temp`, `op`, 3 V and 1.2 V;
  `tie_temp` in the sweep of A, 3 V and 1.5 V, and in the sweep of B,
  1.5 V and 3 V, each with both libraries and without an error;
  `tie_res` in `sens v(b)`, -3 mV per Ohm.
- E. `col_temp`, set up at 27 degrees and swept up: two points, 1.5 V at
  the first, and the warning that names a and n, once.
- F. Two instances of `tie_hot` and one of `tie_temp`: one warning,
  which names the first instance and says that it is one of 2.
- G. `col_res`, which is `col_temp` under a real parameter, in
  `sens v(b)`: no warning. `tie_res` cannot hold criterion 3, because
  its pairs are those of a branch of the module and are not reported at
  any temperature.
- H. `tie_hot`, set up at 17 degrees and swept from 27 over 77 to 127:
  three points, 3 V at the first, and one warning, whichever of the two
  later points it names. With the warning of every point let through,
  the test fails with "2 lines printed match, not one".

No value at a point of a warning is held: it is the one that can be
wrong.

On the build before the change `collapse-temp.cmd` fails because
nothing printed matches the lines of the warning, with every check of
the command file passed: the values are those of the table.
`collapse-temp-up.cmd` fails in part C, whose sweep has its point at 27
degrees there. With the warning alone, and no branch taken behind the
setup, `collapse-temp.cmd` fails because a warning names nt, and
`collapse-temp-up.cmd` in part C as before.

`make check` in `tests/osdi`: 114 PASS, 112 before and the two new
tests. The whole suite: 746 PASS and 1 FAIL, 744 and that one before:
`tests/regression/pipe/resource-keyword-case.cmd`, which is older than
this change and not of it. The warning of this change is printed in the
two new tests and in no other test of `tests/osdi`.

## Also Met, Not Changed

- **With the release library, a source beside a tie whose two ends the
  deck has at one node reads 0.** `nh a a c mh` with `tieres_up.osdi`
  has i(vc) = 0 in `op` at 27 degrees and at both points of
  `dc temp 27 127 100`, where -2 mA is right; `op` at 127 degrees in a
  setup of its own has -2 mA. The library has the current of the source
  at the reference node while the tie is on (issue 0117). No branch is
  made between two terminals that the circuit has as one node, so
  nothing stands among the ties, no load looks at an equation, and the
  error of issue 0117 is not printed. The warning of this change is
  printed in the sweep, at 127 degrees. With the fork's library the
  deck has -2 mA throughout.
- **A sensitivity analysis does not take a net apart either.** `col_res`
  of `tests/osdi/coltemp.va` is `col_temp` with r Ohm from a to n and n
  at a with r = 0. `sens v(b)` with r = 0 moves r by 1e-6 in the setup
  that has n at a, the two stay one node, and the analysis has 0 for r
  where -0.75 mV per Ohm is right, without a message, with KLU and with
  Sparse, on the build before this change and after it. What it has for
  the source and for the resistor of the deck, 0.5 and 0.75 mV per Ohm,
  is right. `tie_res`, whose branch is the module's, has -3 mV per Ohm,
  which is right. The warning of this change is for the temperature and
  is not printed there.
- **The instance parameter for a difference of temperature is `dt`.**
  `dtemp=10` on the line of an instance of a module that has no
  parameter of that name is "unknown parameter (dtemp)".
