# Issue: A Sweep of the Temperature Switches a Tie, and the Circuit Stays as It Was Set Up

## Status

One defect, met while issue 0117 was done and measured on the build of
commit 7a78d0ede. It was done in two steps. On 2026-12-14 the values
were not made right, they were only said to be in doubt, and one case
was made definite: a branch of the module that comes on behind the setup
is the module's from there on, which is right where its equation is the
tie and ends the sweep with the error of issue 0117 where it is not. On
2026-12-15 the sweep was made right: its values are those of an analysis
at each temperature alone, without a warning. In a third step of the
same day the warning went: a temperature or a parameter that changes
behind a setup without an announcement, in an analysis that is stopped,
ends that analysis with an error, see "A change that nothing announces
ends the analysis".

| | defect | state on branch `ver_55`, 2026-12-14 | 2026-12-15 |
| --- | --- | --- | --- |
| 1 | In a sweep of the temperature, a module whose tie the temperature switches is solved with the nodes and the branches of the setup at every point, without a message | A warning names the first such instance of the module, the two nodes, which way the tie changed and both temperatures, once in a setup, and the values and the course of the analysis are what they were. A branch of the module that comes on behind the setup is followed from there on, without a warning, and the loads look at its equation | Solved for `dc temp`. The modules are asked ahead of the sweep what they join at each of its temperatures, and the circuit is set up with a branch of the loader for each pair that is not the same throughout: a wire at the points at which the module joins the two nodes, nothing at the others. No warning in a sweep. A change of the temperature or of a parameter in an analysis that is stopped, which nothing announces, ends the analysis with an error where the module then joins two nodes otherwise than the circuit was set up for; the warning of 2026-12-14 is gone |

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

| library, module | set up at | analysis | v(b) at the points | right | 2026-12-14 | 2026-12-15 |
| --- | --- | --- | --- | --- | --- | --- |
| fork, `tie_hot` | 27 | `dc temp 27 127 100` | 3, 3 | 3, 1.2 | the warning | 3, 1.2 |
| fork, `tie_hot` | 27 | `dc temp 127 27 -100` | 3, 3 | 1.2, 3 | the warning | 1.2, 3 |
| fork, `tie_hot` | 127 | `dc temp 127 27 -100` | 1.2, 1.2 | 1.2, 3 | the warning | 1.2, 3 |
| release, `tie_hot` | 127 | `dc temp 127 27 -100` | 1.2, 1.2 | 1.2, 3 | 1.2, then the error of issue 0117 at 27 degrees: the sweep ends | the same |
| release, `col_temp` | 27 | `dc temp 27 127 100` | 1.5, 1.5 | 1.5, 1 | the warning | 1.5, 1 |
| release, `col_temp` | 127 | `dc temp 127 27 -100` | 1, 0 | 1, 1.5 | the warning | 1, 1.5 |
| fork, `tie_hot` | 27, then 127 | `op`, `option temp=127`, `op` | 3, then 1.2 | 3, then 1.2 | nothing | nothing |
| fork, `tie_hot` | 127, then 27 | `op`, `option temp=27`, `op` | 1.2, then 3 | 1.2, then 3 | nothing | nothing |
| both, `tie_temp` | 27 | `dc temp 27 127 100` | 3, 1.5 | 3, 1.5 | nothing | nothing |
| both, `tie_temp` | 127 | `dc temp 127 27 -100` | 1.5, 3 | 1.5, 3 | nothing | nothing |

"Set up at 127" is `option temp=127` ahead of the analysis. Every
analysis command sets the circuit up, at the temperature of the circuit
at that moment, which is why two operating points with `option temp`
between them are both right. The last column is the build of
2026-12-15, measured in the same way; "nothing" is the right values
without a message.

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

Of 2026-12-15, for the sweep:

8. A sweep of the temperature has, at each of its points, the values of
   an analysis at that temperature alone, where a module switches a
   pair that is not a branch of its own: two terminals, a terminal and
   the reference node, a net inside the module and a terminal. Up and
   down, from a setup at any temperature, with KLU and with Sparse,
   alone, around a second sweep and inside one.
9. No warning in such a sweep, and no message of a module more than
   without the look ahead.
10. A sweep that switches nothing keeps its setup: no value, unknown,
    name or number of iterations of an existing test changes.
11. Two instances that join the same two nodes are not a loop of two
    branches of 0 V.
12. What a sweep has found lasts for the setup of the circuit that it
    is in: an analysis behind it in the same run is right at the
    temperature of the circuit, a second sweep of the run keeps it, and
    the next analysis command has none of it.
13. The warning of criterion 4 is still printed where the temperature
    changes behind a setup and no sweep has announced it.

Of 2026-12-15, for a change that nothing announces. These take the
place of criteria 1, 3, 4 and 13:

14. What the module says of each pair is compared with what it said in
    the setup at every call of `setup_instance` behind the setup that
    is no look ahead, at any temperature. The one exception is the
    parameter that a sensitivity analysis moves (criterion 5 of issue
    0117).
15. An instance with a pair that differs, that the loads do not follow
    and whose two nodes the deck does not have at one node is off its
    setup, until the module says of its pairs what it said in the
    setup.
16. An analysis that was stopped and is resumed tells every module
    what `alter` has given its instances since, a parameter or a
    temperature, with a temperature update in between or without one.
17. No analysis goes on with an instance that is off its setup: one
    that is resumed ends ahead of its first load, with its plot as it
    was, and a load ends the job.
18. One error for a module in one setup, to stderr: what criterion 4
    names, without a temperature where the two are the same, that the
    analysis cannot go on, and what to do. No warning.
19. An analysis that is run anew behind the error has the values of
    the circuit as the instance now is.

## Resolution

The sections up to "Tests" are the step of 2026-12-14, the warning.
"The sweep made right, 2026-12-15" behind them is the second step, and
"A change that nothing announces ends the analysis, 2026-12-15" the
third, which takes the warning away: what the first two say of it is
how it was.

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

### The sweep made right, 2026-12-15

The sections above are the step of 2026-12-14. This one is what came on
top of it; where it changes what they say, it says so.

**What is asked ahead of the sweep.** `CKTdoJob()` calls `sweep_setup()`
(`src/spicelib/analysis/cktdojob.c`) for a `dc` job that starts, ahead
of its `an_init`. For each sweep variable of the job that is `temp` it
calls `OSDItempSweep()` (`src/osdi/osdisetup.c`) with the start, the
stop and the step of the card. That walks the temperatures with the
arithmetic of `DCtrCurv()` and, at each of them, calls `setup_again()`
in a look ahead, for every module that has a collapsible pair: the
module's messages are dropped (`quiet` of `OsdiNgspiceHandle`,
`osdi_log()`), an error of the module is left to the update that the
sweep makes at that point, and the flags of each instance are put back
to what they were. A pair that the module has otherwise than in the
setup, and that `pair_followed()` does not find, is put down in
`sw_pairs` of the instance. The temperature of the circuit is put back.

Where a pair was put down, `sweep_setup()` sets the circuit up once
more, as `CKTdoJob()` does for a run: `CKTunsetup()`, `CKTsetup()`,
`CKTtemp()`. This is ahead of everything that a job does with a setup:
the nodesets and initial conditions, which take their entries of the
matrix (`CKTic()`), the event nodes, the hidden state and the plot. A
sweep that switches nothing keeps the setup it has, with the unknowns
it had.

**The branch of a switched pair.** In that setup `OSDIsetup()` clears
the flags of the pairs of `sw_pairs` ahead of `collapse_nodes()` and
`make_ties()`, so that the two nodes of each stay two nodes of the
circuit and a net inside the module is a node of its own, and puts the
flags back. `make_switches()` gives each pair a branch of the loader,
an `OsdiTie` with `sw` set, named like the branch of a tie
(`tie:a:b#branch` of the instance). It has the four entries of a tie
and a fifth, its own diagonal. At each temperature update
`setup_again()` says whether the module joins the two nodes at that
temperature (`switch_says()`), and `osdi_load_ties()` loads the branch
as a wire, V(first) - V(second) = 0, or as nothing, its current = 0, in
the DC, the AC and the pole-zero load alike. The unknowns of the
circuit are the same at every point: nothing is renumbered inside the
sweep.

**Two wires between two nodes.** Two instances that join the same two
nodes at one temperature would be a loop of two branches of 0 V, and so
would a switched pair beside a tie of the setup. `close_switches()` runs
behind each temperature update: over the nodes of the circuit as the
ties of the setup and the branches of the modules that are on join
them, each switched branch that is on is closed only if its two nodes
are not joined yet. The current between the two nodes is then in one of
the branches and 0 in the other.

**How long it lasts.** The pairs are those of one setup of the circuit.
A run of several analyses is one setup, so a transient or a noise
analysis behind the sweep in one run has the branches, in the state of
the temperature of the circuit, which `DCtrCurv()` puts back at its
end. A second `.dc temp` card of the run keeps what the first found and
adds its own. The next analysis command sets the circuit up without
them (`free_setup_data()`), and `OSDIdelete()` frees them with the
instance.

**What the user sees.** No warning in a sweep of the temperature, and
at every point the values of an analysis at that temperature alone: the
last column of the table of the summary. The examples of "What the user
sees" above were sweeps and have no warning any more. The plot of such
a sweep has one more vector for each switched pair, the current of its
branch (`nh#tie:a:b#branch`), and a net inside the module that the
setup would have made one node with a terminal is a vector of its own
(`nc#n`). The warning of 2026-12-14 is still what a change of the
temperature gets that no sweep announces: `alter` of the `temp` of an
instance and `altermod` in a transient that is stopped. Its text is
unchanged, and the values there are still not made right.

**The library of the release, `tie_hot`.** As it was: the branch that
comes on behind a setup without it is the module's own (criterion 7),
it is followed and not switched, and the sweep ends with the error of
issue 0117 at 27 degrees.

**Not covered.** No module of the tests prints in its setup code: that
the look ahead is silent is read from the code and held by no test. A
module is told, ahead of the sweep, temperatures that it was not told
before. Two modules whose instance keeps something from call to call,
the samples of a `$table_model()` that the setup code writes and those
that the initial step assigns, are in part U since 2026-12-15, see
below, and two whose samples are in a file that the compiled library
reads itself are in `sweep-switch-file.cmd`; a module that keeps
something else was not tried. A sweep that is interrupted and resumed,
more than three
threads, and a build without KLU or without OpenMP were not run. Each
pair that switches is one unknown more; what that costs in a large
circuit was not measured. The compiler could mark the pairs whose
condition reads the temperature; the look ahead needs no such mark and
works with the libraries of both compilers.

**The build.** `osdidefs.h` again, the thirteen files of `src/osdi`,
and `cktdojob.c`. No warning. `src/osdi/osdi.h` is not touched.

**Tests.** `tests/osdi/sweep-switch.cmd`, with `tieres_cur.osdi` and
`coltemp_up.osdi`, each part with KLU and with Sparse and without a
plot ahead of it. `sweep-switch.absent` holds that no warning or error
of the loader, no "singular" and no "aborted" is printed.

- A. `tie_hot`, set up at 27 degrees and swept up: 3 V and 1.2 V at b,
  -2 mA and -2.4 mA in vc, 2 mA and none in the branch of the pair.
- B. Set up at 127 degrees and swept down: 1.2 V and 3 V.
- C. Set up at 17 degrees and swept from 27 over 77 to 127: 3 V, 1.2 V
  and 1.2 V.
- D. `col_temp`, up and down: 1.5 V and 1 V at b, 3 V and 2 V at n.
- H. `op` behind the sweep of D: 1.5 V, and n is not a vector.
- E. Two instances between the same two nodes: 3 V and 24/11 V, 1 mA in
  one of the two branches and none in the other at 27 degrees, none in
  both at 127.
- F. An instance with `temp=27` on its line beside one that follows the
  sweep: 3 V at both points.
- G. A pair with the reference node: 0 V and 1.8 V at a.
- N. A sweep of the source inside the sweep of the temperature, and
  around it: 2, 3, 1.1, 1.2 V and 2, 1.1, 3, 1.2 V.
- P. With a nodeset at b: 3 V and 1.2 V.
- T. Two `.dc temp` cards in one run, the second of which finds a pair
  of another instance: 3 V at 27 degrees and 1.2 V at 147 at the b of
  both instances, in the sweep that runs last.
- R. `.dc temp` and `.tran` in one run: the transient has 3 V at 27
  degrees and, with `option temp=127`, 1.2 V.
- S. `.dc temp` and `.noise` in one run: `onoise_total` is below 1e-12
  at 27 degrees, where b is at the source through a wire, and 1.34e-7
  at 127.
- U. Added 2026-12-15, behind the change, with `swtable_cur.osdi`: a
  pair that switches at 340 K in front of a `$table_model()` whose
  samples the instance keeps. `sw_ttab` has them written by its setup
  code, of the temperature, and `sw_itab` at the initial step. With
  0.5 V across each, swept from 27 over 77 to 127 degrees: 1.50075 A,
  0.499857 mA and 0.499875 mA through the first, 1 A and twice
  0.499750 mA through the second; the same down, in an `op` at 127 and
  at 27 degrees behind the sweeps, and in a sweep behind those. The
  values are worked out by hand and held to 1e-11 A above 340 K.
- `sweep-switch-file.cmd`. Added 2026-12-15, behind the change, with
  `swfile_cur.osdi`: the same pair in front of a `$table_model()` whose
  samples are in a file, which the compiled library reads itself.
  `sw_ftab` names the file in the call and `sw_fname` in a string
  parameter, on one card a name with capitals. The test writes the
  files. With 0.5 V across each, swept from 27 over 77 to 127 degrees:
  1 A and twice 0.499750 mA with the samples (0, 0), (1, 2) and
  (2, 10), and 2 A and twice 0.499875 mA with (1, 4) in the other
  file; the same down, in a sweep from 0 to 50 degrees, which switches
  nothing, in an `op` at 127 and at 27 degrees behind the sweeps, and,
  with 3 A at 27 degrees, in a sweep behind a change of the first file
  to (1, 6).

On the build before the change the test fails in part A: "expected
v(b) = 3 at 27 degrees and 1.2 at 127 (off by 1.8)". Four changes of
the loader, each built, run against the test and taken back, fail it:
without the pairs of an earlier sweep in the setup of a later one, part
T; with every switched branch that is on closed, part E; with an open
branch loaded as a wire, part A; with the flags as they have piled up
taken for those of the temperature of the setup, part R.

`collapse-temp.cmd` had its warnings from sweeps, which have none any
more. Its parts A, B, E, F and H now come to the warning through a
transient that is stopped at 1 ms: `alter` gives the instance a
temperature, `altermod` of the model of a diode of the deck makes the
temperature update, and the transient is resumed to its end. The lines
of the warning that the test holds are the same eight, and the test as
rewritten passes on the build of 2026-12-14 as well. Parts D and G are
as they were, and so is `collapse-temp-up.cmd`.

Under valgrind 3.26 `sweep-switch.cmd` and `collapse-temp.cmd` have no
invalid read or write and no use of a value that is not set. The one
record of lost memory that `sweep-switch.cmd` adds is the expression
parser's: `i(nh#tie:a:b)` in a `let` loses 171 bytes each time, on the
build before the change as well, and `nh#tie:a:b#branch` loses none.
`sweep-switch.cmd` with three threads passes.

Part U passed when it was written: the look ahead is a setup of the
instance at each temperature of the sweep, a setup follows it before
the first point, and one at each point. No change of the loader was
built against it. That its checks hold something was seen on copies of
the part: with the sample of 127 degrees expected at 77 it fails by
1.8e-8 A, and with a vector that is not there it fails. The part alone
has nothing under valgrind. The compiler that the library was first
built with wrote the path of the source into it; it is built again
with one that names the file alone, see `tests/osdi/README`. With the part,
`tests/osdi` has its 115 PASS and the whole suite 747 PASS and the one
FAIL as before.

`sweep-switch-file.cmd` passed when it was written as well, and no
change of the loader was built against it. Copies of it fail: with the
file left as it was where the test changes it, by 2 A; with the second
file written under a name without capitals, since the library cannot
open the file that the card names; and with the current of the wire
expected above 340 K, by 1 A. The test alone has nothing under
valgrind, and a copy with three threads passes. 400 instances of
`sw_fname` on one file of 1.4 MB take 0.11 s for an operating point and
two sweeps, one of them across the switch: the file is not read once
for each instance. With the test, `tests/osdi` has 116 PASS and the
whole suite 748 PASS and the one FAIL as before.

Tried by hand on 2026-12-15 and held by no test: the two libraries of
the tables built with the compiler's commit 1fba6e71, which have other
bytes and with which both tests pass, and three modules of that
compiler with a quadratic spline (`"2"`) behind a pair that switches at
340 K, the samples written at each setup, assigned at the initial step,
and in a file. Every point of the sweeps, up, down, below and above the
switch, is that of an analysis at its temperature alone to 3e-15, with
KLU and with Sparse, and valgrind has nothing.

Also tried by hand on 2026-12-15 and held by no test: three modules of
the compiler's commit b9c028fc with a noise current whose power is a
table (`noise_table` with its pairs in the module, `noise_table_log`,
and `noise_table` with its pairs in a file) behind a pair that switches
at 340 K. A noise analysis before and after sweeps of the temperature
up, down, below and above the switch, at 27 and at 127 degrees C, has
at every frequency the value worked out by hand for the circuit of its
temperature to 3e-16, with KLU and with Sparse, 144 values, and
valgrind has nothing on the one run under it. The noise code of the
loader is not changed by this issue.

`make check` in `tests/osdi`: 115 PASS, 114 before and the new
test. The whole suite: 747 PASS and 1 FAIL, 746 and that
one before: `tests/regression/pipe/resource-keyword-case.cmd`.

### A change that nothing announces ends the analysis, 2026-12-15

The third step, on the owner's word of 2026-12-15. Where it changes what
the sections above say, it says so: the warning of 2026-12-14 is gone,
and so are `temp_told` and `warn_temp_pairs()`.

**What was left.** A sweep says its temperatures ahead of its first
point. In an analysis that is stopped, `alter` gives an instance a
temperature or another value of a parameter, and nothing says so ahead
of the setup. Measured on the build of commit 4afa8b47d, in a transient
that is stopped at 1 ms and resumed, KLU and Sparse alike:

| what is altered | resumed, before | right |
| --- | --- | --- |
| `tie_hot`, `temp` from 27 to 127 degrees, with `altermod` of a diode's model | the warning, and v(b) = 3 to the end | 1.2 |
| the same without `altermod` | no message, v(b) = 3: the module is not told | 1.2 |
| `col_res`, `r` from 0 to 1 kOhm, with `altermod` or without | no message, v(b) = 1.5 | 1 |
| `col_res`, `r` from 1 kOhm to 0, with `altermod` | no message, v(b) = 0 | 1.5 |
| `tie_res`, `r` from 0 to 1 kOhm, with `altermod` | v(b) = 1.5, the module's own branch | 1.5 |

The warning was for the temperature alone, and only where something
made a temperature update. A parameter that switches a tie had no
message at all.

**What is compared.** `setup_again()` holds what the module says of
each pair against what it said in the setup at every call that is no
look ahead, and no longer only at another temperature than that of the
setup. The one call that is left out is that of the sensitivity
analysis, which moves a parameter, loads the instance and puts the
parameter back: `CKTsensTemp` is set around it (`sens_temp()` in
`cktsens.c`), and at the temperature of the setup nothing is compared
there, as before.

**Off its setup.** An instance with a pair that differs, that the loads
do not follow (`pair_followed()`) and whose two nodes are not one node
of the deck (`pair_is_one_node()`) is off its setup: `off_setup` of
`OsdiExtraInstData`, with the pair, which way it differs and the
temperature that the module was told. The mark is made anew at each
such call, so an instance that is given back what it was set up with is
not off its setup any more, and `keep_setup_pairs()` clears it in every
setup.

**The module is told at a resume.** `OSDIparam()` and `OSDImParam()`
put down that an instance was given something, `par_set`, and every
`setup_instance` that is no look ahead clears it. `CKTdoJob()` calls
`OSDIresume()` (`src/osdi/osdisetup.c`) for a job that goes on
(`reset` is 0), ahead of its `an_init`. For each module with such an
instance it makes the call of a temperature update, which keeps the
hidden state. Before, the module was told only if an `altermod` of some
model happened to make a temperature update of every device
(`if_setparam()`), and `alter` alone left it with the parameter written
and nothing derived from it.

**Where the analysis ends.** `OSDIresume()` then asks every module
whether an instance is off its setup, `osdi_off_setup()`. If one is,
the error is printed and the job is not gone on with: E_UNSUPP, "simulation
aborted". Nothing of the analysis has run, and its plot ends where it
was stopped. `OSDIload()` asks the same at every load, as it asks
`ties_hold()`, and returns E_UNSUPP: no load of a job can come to an
instance that is off its setup without ending the job. A sweep of the
temperature has asked ahead and does not come there, and an analysis
that is resumed is ended ahead of its first load, so this is for what
neither has foreseen.

**What the user sees.** Once for a module in a setup, with the first
such instance:

```
Error: nh: module tie_hot: does not join a and b at 127 degrees C, and did in the setup, at 27.
    The circuit is as it was set up, with the two joined, and the analysis
    cannot go on in it. Run the analysis again: that sets the circuit up for
    what the module is now.
doAnalyses: operation not supported
simulation aborted
```

Where the temperature is that of the setup, a parameter has changed,
and the first line names none: "Error: nj: module col_res: does not
join a and n now, and did in the setup." With more than one such
instance the line with their number follows, as it did in the warning.
An analysis command behind the error sets the circuit up with what the
instance was given: the transient run anew has 1.2 V for `tie_hot` and
1 V for `col_res`.

**No error.** A pair of a branch of the module's own, whose equation
follows the temperature or the parameter (criterion 7): `tie_res` set
up with 1 kOhm and given `r = 0` goes on with 3 V. An instance that is
given back what it was set up with. Another value of a parameter that
switches nothing: `col_res` from 1 kOhm to 3 kOhm goes on with 0.6 V. A
pair of two terminals that the deck has at one node, which had the
warning ("What the warning does not know"): the circuit is the same
with the tie and without it. A parameter that the sensitivity analysis
moves.

**Not covered.** The sensitivity analysis is as it was: what it has for
a parameter that switches a tie of the circuit is wrong without a
message ("Also Met, Not Changed"). `option temp` in an analysis that is
stopped changes nothing for any device, as before. A built-in device
that `alter` gives a temperature in a stopped transient is told as
little as before; only the Verilog-A instances are told at the resume.
A stopped sweep, AC or noise analysis that is resumed takes the same
way through `CKTdoJob()` and was not run. More than three threads, and
a build without KLU or without OpenMP, were not run.

Later on 2026-12-15 this changed for the transient analysis, which can
have a schedule of the temperature
(`doc/claude/specs/tran-temperature.md`). `option temp` in a transient
that is stopped is a step of the temperature now; where it changes what
a module joins, the transient ends at the resume with the error of this
section, which then has two more lines that name the schedule. They are
printed for that step alone: the error of a sweep, of a resume behind
`alter` and of an update of a schedule is the text above, which
`collapse-temp.absent` holds for `alter`. A transient with such a
schedule is no change that nothing announces: the modules are asked
ahead as for a sweep (`OSDItempAhead()`), and the run follows them
across the switch. A transient whose resume this section refuses has
ended, and the circuit is given the temperature of its task again
(`CKTdoJob()`), which a schedule may have changed. Part 2 of that spec
has all of it, with the tests `tests/osdi/sched-switch-*.cmd`.

**The build.** `osdidefs.h` and `osdiitf.h`, `osdisetup.c`,
`osdiload.c`, `osdiparam.c`, and `cktdojob.c`. No warning in these.
`src/osdi/osdi.h` and `dctran.c` are not touched.

**Tests.** `tests/osdi/collapse-temp.cmd`, which held the warning and
that the transient went on, holds the error and that the transient ends
where it was stopped: its parts A, B, E, F and H, with the lines of the
error in `collapse-temp.once` and `collapse-temp.expect`, and no warning
in `collapse-temp.absent`. Parts D and G are as they were. New, with
`collapse-temp-stop-res.cir` and `collapse-temp-stop-same.cir`:

- A and K run the transient anew behind the error: 1.2 V for `tie_hot`
  at 127 degrees, 1 V for `col_res` with 1 kOhm.
- I. `alter` of the temperature alone, with no temperature update ahead
  of the resume: the same error.
- J. The instance is given 127 degrees and then 27 again: no message,
  the transient goes on, 3 V at its end.
- K. `col_res`, set up with `r = 0` and given 1 kOhm with `alter`
  alone, and set up with 1 kOhm and given 0 with a temperature update:
  the error, without a temperature, both ways.
- L. `col_res` from 1 kOhm to 3 kOhm with `alter` alone: no message,
  0.6 V at the end.
- M. `tie_hot` with a and b at one node of the deck, given 127 degrees:
  no message, 2 mA at c throughout.
- N. `tie_res`, set up with 1 kOhm and given `r = 0` with `alter`
  alone: no message, 3 V at the end.

A, B, D, E, G, I, J, L, M and N with KLU and with Sparse.

On the build before the change the test fails in part A: "the
transient has gone on to 0.002 s, in a circuit that is not what the
module is". Seven changes of the loader, each built, run against the
test and taken back, fail it: without the mark and so with nothing
that ends an analysis, part A; with the resume not refused and the
load left to end the transient, the line "doAnalyses: operation not
supported", since the transient then ends behind the error with
"Timestep too small"; without the call at a resume, part I; compared
at another temperature only, as before, part J; with an instance that
stays off its setup once it was, part J; with two terminals at one
node of the deck taken for a switch, part M; with the parameter of a
sensitivity analysis compared, the line "Error: nq:" of part G. An
eighth, a look ahead of the sweep that finds nothing, fails
`sweep-switch.cmd` in part A with the error at 127 degrees and a sweep
of one point, where the build of 2026-12-14 had a second point with
3 V and the warning: the load is what is left where the sweep has not
asked. The binary that was built behind the eight is the one that was
built ahead of them.

Under valgrind 3.26 `collapse-temp.cmd` has no invalid read or write
and no use of a value that is not set. A resume that is refused loses
what any analysis that is stopped and not resumed loses, on the build
before the change as well: the description of its run, 176 bytes and
what hangs on it, about 1 kB for a transient of the test. The three
other records of lost memory, 124 bytes in 11 blocks, are those of the
parts that both builds run alike, with the same sizes on both. A copy
of the test with three threads passes.

`make check` in `tests/osdi`: 116 PASS, as before. The whole suite: 748
PASS and 1 FAIL, as before:
`tests/regression/pipe/resource-keyword-case.cmd`.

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
  is not printed there, and the error of 2026-12-15 is not said there
  either: nothing is compared where that analysis moves a parameter.
- **The instance parameter for a difference of temperature is `dt`.**
  `dtemp=10` on the line of an instance of a module that has no
  parameter of that name is "unknown parameter (dtemp)".
