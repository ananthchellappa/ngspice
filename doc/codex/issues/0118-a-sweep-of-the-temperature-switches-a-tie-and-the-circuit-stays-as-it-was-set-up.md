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
ends the analysis". On 2026-12-16 one of the two things that were met
and left was done: the sensitivity analysis has the right value for a
parameter whose value in the deck makes a net inside the module one
node with another, see "The sensitivity to a parameter that takes two
nets apart". What is still open of it stands there under "Not covered",
and the other thing in "Also Met, Not Changed". Later that day the
lines of that step which no test reached were given modules of their
own and a test, `tests/osdi/sens-apart.cmd`: every value was right, and
no code changed. The case of two terminals was measured with its module
and is wrong, 0 where -0.75 mV per Ohm is right. It is open: its cause
and the cure that it needs stand under "Not covered". Open as well,
and measured there: in `sens ... ac` the analysis has 0 for such a
parameter where the module works out what stands between the two nets
in its evaluation. The review of that test, of the same day, found two
things more. Part D of the test did not hold the line that it was said
to hold: it does now, with the voltage of the inner net. And where the
ties of a module make a ring, the analysis prints a number that is
large and wrong for the parameter of each, 0.056 where 0 is right.
That is older than the test, what commit 69da1e354 cured for the
other pairs and not for these, and is open as well, measured under
"Not covered".

In a last step of 2026-12-16 two of these three were done, see "The
tie between two nodes of the circuit, the ring of ties, and a warning
where there is no number". The parameter of a tie between two
terminals has its value, -0.75 mV per Ohm in the measured case, and
the parameter of each tie of a ring has 0, with no rounding in it.
What is behind those two and is not worked out, one parameter under
all the ties of a ring and a tie among three terminals in a row for
two, has 0 and a warning that names the instance and the parameter,
where it had a wrong number without a word; the design of each and
its size stand there. Still open, as it was and without a warning:
`sens ... ac` of a parameter whose conductance the module works out
in its evaluation, which is no matter of the tie alone. That one is
issue `0123`, `sens ... ac` of any device at its operating point, and
is cured there, on the same day.

The review of that step, of the same day, found four things, and they
are done, see "The review of this step" at the end of that part. The
setup looked for the way between two nodes once for each tie that
found them joined, over all the instances and branches of the
circuit: an operating point of 20000 such instances took 16 s where
it had taken 0.4 s. The ways are found once in a setup now, in one
pass. A module with a current of its own for the tie, `tie_res`, had
the value of the resistance in series where another instance joins
the same two nodes and 0 is right, as it had before the step: it has
0 now. What the analysis had for a tie between two terminals before
the step is worded as it was measured, not always 0, and so is a
comment of `OSDIsensLoad()`. Met while that was done and left as it
is, older than the step: a module with a current of its own for the
tie has the value of a resistance in series where it is a tie of a
sweep of the temperature, of another instance, that holds its two
nodes together, -2.5e-04 in the measured deck where 0 is right. It
stands under "Not worked out" there.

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

Of 2026-12-16, for the sensitivity analysis:

20. `sens` has, for a parameter of a Verilog-A instance whose value in
    the deck makes a net inside the module one node with another and
    whose moved value does not, what the circuit with the two nets
    apart has: -0.75 mV per Ohm for `col_res` with r = 0 between 3 V
    and 1 kOhm. At DC and in `sens ... ac`, with KLU and with Sparse,
    with the node of the two held by a source, behind a resistor of
    the deck and at the reference node, and with a multiplier of the
    instance.
21. Every other value of the analysis is what it was, and so is every
    value of a circuit that has no such parameter.
22. The circuit is set up as before: no unknown more, no setup more
    and no solve more.
23. Nothing is compared and no error is said where the analysis moves
    a parameter, as criterion 14 has it.
24. The circuit is left as the analysis found it (issue 0108): a
    second analysis has the same values, an operating point behind
    them is that of the deck, and so is the analysis behind `reset`.
25. What the analysis has for such a parameter has nothing of the
    rounding of a number of the size of 1e6 S in it: it is the value
    worked out by hand to 1e-9 of it, also where no source holds the
    node of the two nets.
26. Criteria 20 and 25 hold in each way in which a module can have such
    a net: the tie written with the inner net first, the inner net at
    the reference node, more than one inner net behind the pair, the
    pair at an inner net that is a node of the circuit, and charges at
    the inner net. A charge beside the resistance is not in the value.
    At DC and in `sens ... ac`, with KLU and with Sparse, on one thread
    and on three. Where the pair is at an inner net that is a node of
    the circuit, the voltage of that node has its value too: the net
    that the node is named after stays, and the other one comes off.
27. At DC the analysis reads what the module has between the two nets
    behind an evaluation with the moved value: a conductance that the
    module works out in its evaluation counts as one that its setup
    code leaves.
28. Where two instances are a tie between the same two nodes of the
    circuit, the analysis has 0 for the resistance of each: the one
    that is not moved holds the two nodes together still.

Of 2026-12-16, for a tie between two nodes of the circuit, for a ring
of ties and for what is not worked out:

29. `sens` has, for a parameter of a Verilog-A instance whose value in
    the deck makes a tie between two terminals of the module that are
    two nodes of the circuit, or a terminal and the reference node,
    and that this instance alone holds together, what the circuit
    with that resistance in series has: -0.75 mV per Ohm for
    `ap_term` with r = 0 between 3 V behind 1 kOhm and 1 kOhm, to
    1e-9 of the value worked out by hand. At DC and in `sens ... ac`,
    with KLU and with Sparse, behind a resistor of the deck, at a
    source, behind a current source, with a terminal at the reference
    node, for two instances in series, one with a multiplier, and on
    one thread and on three.
30. Where something else holds the two nets together with the value
    moved, the analysis has 0 for the parameter, which is its value,
    with no rounding of a load in it and no message: another instance
    between the same two nodes (criterion 28) or around them in a
    ring, both terminals at one node of the deck, and a ring of ties
    inside a module with a parameter of its own under each. An
    instance in series with two that lean on each other has its
    value.
31. Where a parameter takes a tie away and the analysis does not work
    out what that does, it gives 0, with no rounding of a load in it,
    and one warning for the parameter of the instance in the
    analysis, to stderr, which names the instance, the module and the
    parameter and says that 0 is given: one parameter under all the
    ties of a ring, a tie among three terminals in a row, a tie
    between two nodes, with a branch of the loader, in a setup with a
    branch that a sweep of the temperature switches. A `sens ... ac`
    of several frequencies has one warning for the parameter, not one
    at each.
32. No warning where 0 is the value (criterion 30), where the module
    has nothing between the two nets with the moved value, for a
    parameter that had its value before this step, and for any other
    device.
33. The circuit is set up as before, but for one flag at a branch of
    0 V, the loader's or the module's, which no load reads: no
    unknown, no branch and no entry of the matrix more. `op`, `dc`,
    `ac`, `tran` and `noise` print what they printed, and criteria 21
    to 24 hold on.
34. Criteria 28 and 30 hold for a module that has a current of its
    own for the tie as well, whose branch of 0 V is the module's
    equation and is followed by the loads: where another instance
    leans on that branch, the analysis has 0 for the parameter, with
    no message. Two `tie_res` between the same two nodes, and a
    `tie_res` beside an `ap_term` whichever of the two has the
    branch, at DC and in `sens ... ac`, with KLU and with Sparse. One
    `tie_res` alone has its value as before, and so has one in series
    with two that lean on each other.
35. What the setup works out for that flag takes the time of one pass
    over the instances, the branches of 0 V and the unknowns of the
    circuit, once for a module in a setup, whatever the number of the
    ties that find their two nodes joined: the operating point of
    40000 instances that are a tie between the same two nodes takes no
    longer than ten times that of 40000 with a node of its own each,
    and two seconds.

## Resolution

The sections up to "Tests" are the step of 2026-12-14, the warning.
"The sweep made right, 2026-12-15" behind them is the second step, and
"A change that nothing announces ends the analysis, 2026-12-15" the
third, which takes the warning away: what the first two say of it is
how it was. "The sensitivity to a parameter that takes two nets apart,
2026-12-16" is the fourth, for the sensitivity analysis alone. Its
last part, "The tie between two nodes of the circuit, the ring of
ties, and a warning where there is no number", is a fifth step of
that day: what the parts ahead of it say is open of those three is
how it was before that step.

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
message ("Also Met, Not Changed"; done on 2026-12-16 for a net inside
the module, see the section behind this one). `option temp` in an
analysis that is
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

### The sensitivity to a parameter that takes two nets apart, 2026-12-16

**What was left.** `sens v(b)` had 0, without a message, for the r of
`col_res` with r = 0, where -0.75 mV per Ohm is right ("Also Met, Not
Changed" as it stood). Measured on the build of commit df6d8bcc3, with
KLU and with Sparse alike, and on the build with this change:

| deck | parameter | before | right | now |
| --- | --- | --- | --- | --- |
| `collapse-temp-res.cir`: 3 V at a, 1 kOhm from b to the reference node | `nq_r` | 0 | -0.75 mV per Ohm | -7.50000e-04 |
| `sens-collapse.cir`: the same behind 1 kOhm of the deck, `rs` | `nq_r` | 5.463759e-02 | what `rs` has, -3.33333e-04 | -3.33333e-04 |
| the same in `sens v(b) ac`, at 1e3 rad/s | `nq_r` | 0 | (-1.005917e-04, 4.142012e-05) | (-1.00592e-04, 4.142012e-05) |
| `sens-collapse-two.cir`: two in series, the first with m=2 | `nq1_r`, `nq2_r` | 0 and 5.796552e-02 | -0.24 and -0.48 mV per Ohm | -2.40000e-04 and -4.80000e-04 |
| `sens-collapse-ref.cir`: a at the reference node, 1 mA into b | `nq_r` | 0 | 0.25 mV per Ohm | 2.500000e-04 |

So it was not always 0: where no source holds the node of the two
nets, the analysis had a number that is 160 times too large and has
the wrong sign.

**The cause.** `sens_sens()` of `cktsens.c` takes the effect of a
parameter from two loads of the instance into a matrix and a
right-hand side of its own, `delta_Y` and `delta_I`: one with the
value of the deck, which it negates, and one with the value moved by
1e-6. The setup has n at a, one unknown. With r = 1e-6 the module
takes its tie back in `setup_instance` and has 1e6 S from a to n. Its
four entries of that, (a, a), (a, n), (n, a) and (n, n), lead to one
element of the matrix, where they are 0 together, and its current is
1e6 S times a voltage between a node and itself. So behind the second
`sens_load()` the two hold nothing of r. What they do hold is the
rounding of that load: the entry (n, n) is 1000000.001, the 1 mS to b
beside 1e6 S, with seven of its digits gone, and the right-hand side
of the instance is off by 2.5e-10 A (measured with the library in a
harness: 2.4586915966726131e-10). Where a source holds the node that
is nothing, 0; where none does, it is taken for the effect of r,
0.0546 V per Ohm.

**Why the circuit is not set up otherwise.** The plan was that of the
sweep: ask ahead which pairs the moved value would switch, and set the
circuit up with a branch for each, so that the two nets can come
apart. That alone cannot give the value. The analysis is of first
order: it solves the matrix of the deck with what the load changed,
`Y^-1 (delta_I - delta_Y E)`. With n an unknown of its own and a wire
from a to n, the moved value takes the wire away and puts 1e6 S in
its place, which is no small change of the matrix. For the divider of
the measured case, with numbers: that formula has 750 V per Ohm. With
the change written as a voltage across the wire, V(a) - V(n) = dr i,
it has -0.00075, and the circuit solved with r = 1e-6 has
-0.00075000006. So a setup that can switch would still need the effect
put as a voltage and not as the load of the module, and with the
effect put as a voltage no unknown is needed for it. That is what is
built, without the look ahead and without a second setup.

**What is built.** Nothing of the setup changes.

- `setup_again()` of `osdisetup.c`, the temperature update, reads what
  the module says of its pairs where the sensitivity analysis moves a
  parameter (`CKTsensTemp`, at the temperature of the setup): the
  flags are cleared ahead of `setup_instance` and joined with what
  they were behind it, so they are what they were without this.
  Nothing is compared and no instance is off its setup there, as
  before. `note_apart()` puts down, in `sens_apart` and `sens_moved`
  of the instance (`osdidefs.h`), each pair that the setup made one
  node, that the module does not join with the new value, that the
  loads do not follow (`pair_followed()`), and behind which a part of
  the module floats: `floating_side()`, nets that have nothing the
  circuit knows, not the reference node, no connected terminal and no
  net that an unknown is named after. That is the net inside a
  compact model that stands at a terminal while a resistance is 0.
  The note lasts to the next update, which the analysis makes with
  the value of the deck.
- `sens_sens()` has what the instance holds in the entries of its
  Jacobian with the values of the deck: `OSDIsensKeep()`, once for an
  instance in a pass of the analysis, where it asks the parameters of
  the instance behind its first load of it (`ask_all()`), and only
  for a Verilog-A instance with a pair that the setup has made one
  node. The entries are kept with the answers, `jac` of
  `struct answers`. Every parameter is put back behind its load
  (issue 0108), so they hold for all the parameters of the instance.
- `sens_sens()` asks `OSDIsensApart()` behind the update with the new
  value, of an instance that has such entries. Where it says yes, the
  analysis clears `delta_Y` and both right-hand sides and calls
  `OSDIsensLoad()` in the place of the second load. For every other
  parameter and every other device the two loads are made as before.
- `OSDIsensLoad()` evaluates the instance with the new value at the
  operating point, as the load did, and nothing in an ac analysis, as
  the load of that analysis. It reads the entries of the Jacobian
  with the new value by leading the pointers of the instance to a
  place of its own for the two calls of the module
  (`jacobian_values()`, as `OSDIsensKeep()` does), which is the same
  with KLU and with Sparse. For each pair, `load_apart()`: y is what
  the new value has put between the two nets, the entry of the one
  net in the row of the other less what it was with the value of the
  deck, 1e6 S; i is the current into the part that floats, the sum of
  the residuals of its nets, or in an ac analysis their rows of the
  Jacobian times the solution; the part is lower by i / y, which is
  dr times i; and each row of the circuit is given that voltage times
  the entries of the row in the columns of the part. The analysis
  divides by dr as for any parameter.
- Every entry in these sums is one of the deck's value, in which the
  pair is a tie and has nothing. y alone is read with the new value.
  With that value the module has the 1e6 S and what else stands at
  the net in one number, 1000000.001 for the 1 mS of `col_res`, and
  the second is known there to half a unit in the last place of the
  first, 5.8e-11 S, whatever its size. As this step was first built
  it took the entry of the net from there, less y, and
  `sens-collapse.cir` had -3.3333331750084961e-04 for r where
  -3.3333333333333333e-04 is right: off by 4.75e-8 of it, which is
  (1000000.001 - 1e6) / 1e-3 - 1. A net with 1 uS at it would have
  been off by up to 6e-5 of the value and one with 1 nS by up to 6
  percent. It has -3.3333333333333338e-04 now. At DC, where a
  source holds the node of the two nets or the node is the reference
  node, that entry stands in no row that v(b) hangs on, and the
  value was right to 1e-15 of it before as well.
- What the module has in parallel to the 1e6 S with the new value, a
  charge between the two nets for one, is not in y, which is a real
  number: the voltage across a resistance that goes to 0 is the
  resistance times the current, whatever stands beside it.
- No variable of the program is added. What is put down is in the
  instance, is cleared in each setup (`keep_setup_pairs()`) and is
  let go with the setup (`free_setup_data()`), so `reset` and a
  second circuit begin without it. The entries of the deck's value
  are the analysis's own, for one instance at a time, and are let go
  where its answers are (`ask_forget()`): at the start of each pass,
  at the end of the analysis and where an error ends it.

**What it costs.** For a device that is no Verilog-A module, one call
for each instance in a pass, which returns at its first line, and
the test of a pointer for each parameter. For an instance of a
module with pairs, in each update of the analysis: one flag for each
pair copied, cleared and joined. For an instance with a pair that
the setup has made one node, in addition: once in a pass, two calls
of the module that write its Jacobian, into 16 bytes for each entry,
which the analysis holds for one instance at a time; and for each
parameter one call that reads a flag of the instance. For a
parameter that takes a pair apart: the one evaluation that the load
made before, two calls of the module that write its Jacobian, and
two passes over its entries. No unknown more, no setup more and no
solve more, for any circuit. A transistor model with rs, rd and rg at
0 has three such parameters in each instance, and each of the three
costs what is said here; its other parameters cost the flags and
that one call. Once for an instance in a setup, the array
`sens_apart` is allocated; the pointer is a
word of the instance that the update has changed, so `keep_moved()`
of issue 0108 asks the parameters of the instance once more
(`set_again()`), finds them all as they were and sets none.

**Not covered.**

- A pair of two nodes of the circuit: two terminals, or a terminal
  and the reference node, which a branch of 0 V of the loader holds
  (issue 0105). Neither side floats, the analysis loads the instance
  as before, and what it has for the parameter is 0, without a
  message. **Cured on 2026-12-16**, in the step that stands last in
  this section, "The tie between two nodes of the circuit, the ring
  of ties, and a warning where there is no number". The design that
  follows here was held against the code there and is built with four
  changes. What stands in this point is how it was before that step.
  It was measured on 2026-12-16 with the module
  that was missing, `ap_term` of `tests/osdi/sensapart.va`:

  ```
  module ap_term(a, b);
      inout a, b;
      electrical a, b;
      (* type = "instance" *) parameter real r = 0 from [0:inf);
      analog begin
          if (r > 0)
              I(a, b) <+ V(a, b) / r;
          else
              V(a, b) <+ 0;
      end
  endmodule
  ```

  On the build of commit d6e364bb9, with KLU and with Sparse alike.
  The last column is the same deck with a resistor of the deck of
  1 mOhm in the place of the instance, and what the analysis has for
  that resistor:

  | deck | `sens` for r | right | a resistor there |
  | --- | --- | --- | --- |
  | 3 V behind 1 kOhm at a, 1 kOhm and 1 uF from b to the reference node, `sens v(b)` | 0 | -3 * 1k / 2k^2 = -0.75 mV per Ohm | -7.49998e-04 |
  | the same in `sens v(b) ac` at 1e3 rad/s, zb the two at b | (0, 0) | -zb / (1k + zb)^2 = (-2.8e-4, 4e-5) | (-2.79999e-04, 4.000002e-05) |
  | 3 V at a, 1 kOhm and 1 uF from b, `sens v(b)` | 0 | -3 / 1k = -3 mV per Ohm | -2.99999e-03 |
  | 1 mA into a, 1 kOhm from b, `sens v(a)` | 0 | 1 mV per Ohm | 9.999990e-04 |
  | 1 mA into a and 1 kOhm from a, b at the reference node, `sens v(a)` | 0 | 1 mV per Ohm | 9.999970e-04 |
  | the first deck with two instances between a and b | 0 and 0 | 0 and 0 | |

  The 0 is printed as 0.000000e+00 or as -0.000000e+00, and so it is
  in `sens ... ac` of each of these decks.

  The cause. The two terminals are two nodes of the circuit, and the
  setup holds them together with a branch of 0 V of the loader,
  `nt#tie:a:b#branch`, which every load loads whatever the module says
  behind the setup. With r moved the module has 1e6 S between the two
  beside that branch. So the second load of `sens_sens()` has 1e6 S
  more in four entries of `delta_Y`, between two nodes that the
  solution has at one voltage, and nothing more in the right-hand
  side: `delta_I - delta_Y E` is 0. `note_apart()` does not put the
  pair down, as each of its two parts has a terminal
  (`floating_side()`), and `OSDIsensLoad()` is not asked.

  The cure is the same voltage, in the equation of the branch:
  V(pos) - V(neg) = i / y, with i the current of the branch, which the
  solution has, and y what the module has between the two nodes with
  the new value, as `load_apart()` reads it. That is one number in the
  right-hand side, in the row of the branch, and it is within what is
  built: `note_apart()` puts the pair down where a branch of the
  loader of this instance stands between its two nodes of the circuit
  and each of the two parts is one node of the circuit, and
  `OSDIsensLoad()` writes the number. About 60 lines, by estimate.

  It is not built, because by itself it is wrong for a circuit that
  has the right value today: the last row of the table. Two instances
  between the same two nodes have one branch, that of the instance
  which is set up first (criterion 11), `nt2#tie:a:b#branch` in the
  deck that was run, and the other has none. 0 is right for both: the
  one that is not moved holds the two nodes together still. With the
  number above, the instance that has the branch would have -0.75 mV
  per Ohm, the current of both through its r. Nothing in that
  instance says that another one leans on its branch, and the
  analysis cannot look for one: it comes to the loader with the lists
  of the devices cut down to the instance whose parameter it moves
  (`sgen_next()`), in `setup_again()`, `OSDIsensKeep()`,
  `OSDIsensApart()` and `OSDIsensLoad()` alike, so the other instances
  of the module are out of reach there. The setup knows it:
  `make_ties()` is where the second instance finds the two nodes tied
  and makes no branch.

  So the cure needs the setup to keep one thing more, which was
  outside this step. The design: a flag in `OsdiTie` (`osdidefs.h`),
  "another instance joins two nodes through this branch and has none
  of its own". `make_ties()` sets it wherever it makes no branch
  between two nodes that are two nodes of the circuit, in its loop for
  the branches of the module and in the one for those of the loader,
  on the branches of 0 V of the circuit that are in the part of those
  two nodes (`tied_nodes()` has the parts; the branches on the way
  between the two would be enough, and those of the whole part are on
  the safe side). `note_apart()` puts a pair down only where the
  branch is not flagged; a pair with a flagged branch stays as it is,
  0, which is right for a branch on the way between two such nodes
  and is what the analysis has today for any other. A part with more
  than one node of the circuit, three terminals tied in a row, stays
  as it is too: the branches of such a group run from its first
  terminal and not along the pairs, so the current through a pair is
  a sum of them. Together about 130 lines in `osdisetup.c`, by
  estimate, and one member in `osdidefs.h`: no unknown, no branch and
  no entry of the matrix more, and nothing in
  `src/spicelib/analysis`. Its test is the table above, each row to
  1e-9 of the value, with the last row at 0 for both instances. That
  last row is held from now on, part G of `sens-apart.cmd`, so that a
  cure which takes the current of the branch for the current of its
  instance fails there.

  `tie_res`, which has the current of its branch as a node and r in
  the equation of that branch, has -3 mV per Ohm as before
  (`tie-source.cmd`, part D of `collapse-temp.cmd`).
- A pair that a sweep of the temperature has switched in the same
  setup (`sw_pairs`): the loads follow it, and the analysis is as
  before.
- Whatever else the new value changes in the instance is not in the
  result: beside 1e6 S it cannot be told from rounding in a load.
  From the last step of 2026-12-16 on that is so for every pair which
  the moved value takes apart, also one of two nodes of the circuit
  and one of a ring, for which the analysis made its two loads until
  then.
- In an ac analysis nothing is evaluated. The module of the test has
  what stands between the two nets from its setup code, which
  `setup_instance` runs. A module that has it from its evaluation
  alone has 0 for the parameter there, as before. **Open still.** It
  was sized in the last step of 2026-12-16 and left as it is, without
  a warning: the size and the reason stand in the last part of this
  section. Measured
  on 2026-12-16 with `ap_eval` of `sensapart.va`, whose conductance
  between the two nets is (1 + 2 V(a, n)) / r, in the deck of
  `sens-collapse.cir`, with KLU and with Sparse alike: at DC
  -3.3333333333333338e-04, which is right and is held (part F of
  `sens-apart.cmd`); in `sens v(b) ac` (0, 0) at 1e3 and at 1e4 rad/s,
  where (-1.0059171597633136e-04, 4.1420118343195269e-05) and
  (-4.8361738631404619e-06, 2.4091199837399335e-05) are right, which
  is what `ap_rev` has in the same deck. `load_apart()` reads 0
  between the two nets there, which is what the evaluation of the
  operating point left with the value of the deck, and returns. Not
  cured in this step, and no test holds the 0. Cured on 2026-12-16 by
  the change of issue `0123`, which evaluates the instance with the
  moved value ahead of that call: the analysis has those two values,
  to the last digit, and part B of `tests/osdi/sens-ac-bias.cmd`
  holds them.
- With nothing between the two nets with the new value, the result is
  0.
- The lines that no number of a test held, as no module of
  `tests/osdi` had what they are for under a real parameter, are held
  from 2026-12-16 on, see "The lines that no test reached" below. Still
  reached by no test, from reading the code: a y that is no number,
  which `load_apart()` leaves out as it leaves out a y of 0.
- A pair whose two nets other pairs of the setup join still, a ring
  of ties. **Cured on 2026-12-16 for a ring with a parameter of its
  own under each tie**, which has 0 now; **one parameter under all
  the ties of a ring has 0 and a warning** in the place of its wrong
  number, and its value is not worked out. Both in the step that
  stands last in this section. What stands in this point is how it
  was before that step; the module is in `tests/osdi/sensapart.va`
  now. The review of `sens-apart.cmd` measured it on
  2026-12-16, and it was measured again behind the review with the
  same numbers. `floating_side()` says that nothing floats where the
  two ends of the pair are in one part without it, `note_apart()` does
  not put the pair down, and the analysis makes its two loads, as it
  did for every such pair before commit 69da1e354. The second load has
  1e6 S between two nets of one node, and what is printed is the
  rounding of that load. The module is in no library of the tree. It
  is `ap_two` with a third tie from a to n2:

  ```
  module rp_ring(a, b);
      inout a, b;
      electrical a, b;
      electrical n1, n2;
      (* type = "instance" *) parameter real r1 = 0 from [0:inf);
      (* type = "instance" *) parameter real r2 = 0 from [0:inf);
      (* type = "instance" *) parameter real r3 = 0 from [0:inf);
      analog begin
          if (r1 > 0)
              I(a, n1) <+ V(a, n1) / r1;
          else
              V(a, n1) <+ 0;
          if (r2 > 0)
              I(n1, n2) <+ V(n1, n2) / r2;
          else
              V(n1, n2) <+ 0;
          if (r3 > 0)
              I(a, n2) <+ V(a, n2) / r3;
          else
              V(a, n2) <+ 0;
          I(n1, b) <+ V(n1, b) / 2k;
          I(n2, b) <+ V(n2, b) / 1k;
      end
  endmodule
  ```

  In the deck of `sens-apart-two.cir`, 3 V behind 1 kOhm at a and
  1 kOhm with 1 uF from b to the reference node, with the three at 0,
  on the build of commit d6e364bb9, with KLU and with Sparse alike:

  | `sens v(b)` | printed | right |
  | --- | --- | --- |
  | r1 | 5.64468791939285e-02 | 0 |
  | r2 | 4.19095158967278e-02 | 0 |
  | r3 | 4.61004675189267e-02 | 0 |
  | the 1 kOhm of the deck, for comparison | -4.2187457814865941e-04 | -27/64 mV per Ohm |

  0 is right for each of the three: with one of them moved the other
  two hold the nets together still, and no current goes through the
  one that is moved. In `sens v(b) ac` r1 has (6.386e-03, -5.793e-03)
  at 1e3 rad/s and (8.28e-05, -1.143e-03) at 1e4, and r2 and r3 have
  (0, 0), which is right. It was not measured on a build before commit
  69da1e354: by the code the two loads are those of that time.

  The same ring with one parameter under its three ties, r for r1, r2
  and r3, is another case, and its right value is no 0: with r moved
  nothing holds the nets together. n1 and n2 are lower than a by
  r (2 i1 + i2) / 3 and r (i1 + 2 i2) / 3, with i1 and i2 the currents
  that leave the module's two nets through the 2 kOhm and the 1 kOhm,
  which makes 14/27 Ohm in series for each Ohm of r:
  -(14/27) * 27/64 = -7/32 mV per Ohm = -2.1875e-04. Three resistors of
  the deck of 1 mOhm in the place of the ties have -2.1874969e-04
  together. The analysis prints 4.61004674376115e-02 for r, and (0, 0)
  in `sens v(b) ac`, where (-7.0109e-05, 2.41552e-05) is right at
  1e3 rad/s. The same build, both solvers.

  Not cured in this step, and no test holds a number of it: the cure
  is a decision that was not taken here. For the ring with a parameter
  of its own under each tie it is small. A pair that the module takes
  apart and whose two nets it joins still through other pairs has
  nothing, and its instance is to be loaded by `OSDIsensLoad()` all the
  same, in the place of the second load, so that the rounding is not
  in the result: `note_apart()` would say that the instance is moved
  (`sens_moved`) and put no pair down for it. Whether the other pairs
  join the two nets still has to be asked of what the module says with
  the moved value (`collapsed`), not of the setup: by the setup, one
  parameter under all three would have 0 as well, which is wrong.
  About 30 lines in `osdisetup.c`, by estimate, with a module and a
  test of their own. One parameter under all the ties of a ring needs
  more than `load_apart()` has: not one voltage i / y, but the voltages
  of the nets of the node against each other, from the entries of
  1e6 S among them, a small set of equations for each instance. That
  was not sized.
- One parameter that takes two pairs of an instance apart at once, in
  a row and not in a ring: `OSDIsensLoad()` works each out by itself,
  with the other one a tie, and the two are added. It is right, and
  no test holds it, as no library of the tree has such a module. It
  was measured with the ring above, in the review and behind it:
  `ap_two` with one parameter r for r1 and r2 has
  -6.0937500000000022e-04 with KLU and -6.0937500000000000e-04 with
  Sparse, where 13/9 of the -27/64 mV per Ohm of r1 alone, -39/64 mV
  per Ohm = -6.09375e-04, is right; and in `sens v(b) ac` the value
  is 13/9 of -zb / (zb + 1k + 2k/3)^2 to 1e-15 of it at 1e3 and at
  1e4 rad/s.
- The current of a branch that the setup has at the reference node
  counts as a part that floats: `floating_side()` asks which nodes of
  the module the circuit knows, and the node of such a current is
  none of them. `tie_res` with r = 0 and both terminals at one node
  of the deck (`nt a a mt r=0`) is that case with the libraries that
  are there. No branch is made between two terminals that the deck
  has at one node, the current of the module's branch is at the
  reference node, and with r moved the module takes it from there.
  The pair of that current and the reference node, (flow(br), R) in
  the list of `tests/osdi/README`, has the node that floats as its
  first. The analysis has 0 for r. That is right, as there is no
  voltage across a resistance between a node and itself, and it is
  what the analysis had before this step: with `tieres_cur.osdi` and
  with `tieres_up.osdi`, with KLU and with Sparse, at DC and in
  `sens ... ac`. The one difference in what is printed is the sign
  of the zero in the ac rows with Sparse, -0 before, which is how it
  is known that `OSDIsensLoad()` stands in the place of the load
  there. No test holds it: a check on 0 could not fail on these
  lines.
- The shared library was not built or run, and more than three
  threads were not run. Three threads were, for `sens-collapse.cmd` in
  a copy and in part H of `sens-apart.cmd`.

**The build.** `osdidefs.h`, `osdiitf.h`, `osdisetup.c` and
`cktsens.c`; `cktdojob.c` is not changed. No warning in these.
`src/osdi/osdi.h` and `dctran.c` are not touched.

**Tests.** `tests/osdi/sens-collapse.cmd`, with `coltemp_up.osdi` and
the decks `collapse-temp-res.cir`, `sens-collapse.cir`,
`sens-collapse-two.cir` and `sens-collapse-ref.cir`, each part with
KLU and with Sparse and held to 1e-4 of the value. What the analysis
has for r is no difference of two loads, and in B, C and D, where no
source holds the node of the two nets, it is held to 1e-9 of the
value worked out by hand as well:

- A. The measured case: -0.75 mV per Ohm for r, 0.5 for the source
  and 0.75 mV per Ohm for the resistor of the deck. A second analysis
  has the same r to 1e-12, an operating point behind them has 1.5 V
  at b, and the analysis behind `reset` has the same r.
- B. Behind 1 kOhm of the deck: for r what the analysis has for that
  resistor, which is in series with it, -1/3 mV per Ohm; and for r
  that value to 1e-9 of it. What the analysis has for the resistor
  is off by 1e-6 of it, the step that it moves a parameter by.
- C. `sens v(b) ac` at 1e3 and 1e4 rad/s with 1 uF at b: for r and
  for the resistor -zb / (zb + 2k)^2 at both, to 1e-8; and for r to
  1e-9 of it at both.
- D. Two instances in series, the first with m=2: -0.24 and
  -0.48 mV per Ohm; and both to 1e-9 of them.
- E. The terminal a at the reference node and 1 mA into b:
  0.25 mV per Ohm.

On the build before the change the test fails in part A: "expected a
sensitivity of v(b) to r of -0.75m (off by 1 of it)". A copy that goes
on behind each failure fails there in A, B (off by 164.913), C, D and
E for r alone, with both solvers; the other values of each part, the
second analysis, the operating point and `reset` pass on that build.

On the build of this step as it was first made, with the entry of the
inner net read with r moved, the test fails in part B: "expected a
sensitivity of v(b) to r of -1/3 m to 1e-9 of it, as it is no
difference of two loads (off by 4.74975E-08 of it)". Measured on that
build, with both solvers: B off by 4.75e-8 of the value, C by 3.4e-8
and 4.7e-9 at the two frequencies, the r of the second instance of D
by 2.4e-8; A, E and the r of the first instance of D right to 1e-15.
Now every one of them is right to 1.1e-15 of it. The r of `col_res`
is the third parameter of its instance that the analysis moves,
behind `$mfactor` and `m`: the entries that are kept ahead of the
first are those that the third is worked out with.

No test held the 0: part G of `collapse-temp.cmd` holds the 0.5 of the
source and that nothing is said, and only its comment is changed. The
whole printed output of `sens v(b)`, `sens v(b) ac` and `op` for the
decks of A and B was compared between the two builds: the lines of
`nq_r` differ and no other, but for the sign of a zero in the ac rows
of `nq_r` with Sparse.

Under valgrind 3.26 with `--leak-check=full` the test has no invalid
read or write and no use of a value that is not set. It has five
records of memory that is lost at the end, 528 bytes in 45 blocks of
2 to 32 bytes each; none is of the 112 bytes that the analysis keeps
for an instance of `col_res`. The program is built without symbols,
so the records name no function, and they were not held against the
build before this step. A copy of the test with three threads
passes.

`make check` in `tests/osdi`: 127 PASS, the 126 of before and the new
one. `tests/regression/sens` 4 PASS, `tests/regression/model` 14 PASS,
`tests/regression/casedist` 44 PASS, `tests/lint` 2 PASS,
`tests/regression/pipe` 100 PASS and the 1 FAIL of before,
`resource-keyword-case.cmd`. The whole suite was not run for this
step. `tests/sensitivity` and `tests/general` are not among the
directories of `make check` (`DIST_SUBDIRS` alone) and fail with
either build, 1 of 1 and 8 of 8, against references of another time;
what their nine decks print is the same with both builds, behind the
filter of `check.sh`.

**The lines that no test reached, 2026-12-16.** "Not covered" named
four kinds of module that the lines of this step are for and that no
library had. `tests/osdi/sensapart.va` has one for each, and `ap_term`
and `ap_eval` for the two open points there;
`sensapart_compact.osdi` is built of it with OpenVAF-Reloaded at its
commit ab1a0664 (`tests/osdi/README`). No value was wrong and no code
changed. On the build of commit d6e364bb9, in decks that are
`sens-collapse.cir` with the module, 3 V behind 1 kOhm at a and 1 kOhm
with 1 uF from b to the reference node, but for `ap_ref`, which has
1 mA into b and 6 kOhm there:

| deck | parameter | what it is for | by hand | `sens v(b)` with KLU |
| --- | --- | --- | --- | --- |
| `sens-apart-rev.cir` | r of `ap_rev` | the tie written `V(n, a) <+ 0`: the first node of the pair floats, and `load_apart()` takes the two as the descriptor has them | -3 * 1k / 3k^2 = -1/3 mV per Ohm | -3.3333333333333338e-04 |
| `sens-apart-ref.cir` | rth of `ap_ref` | an inner net at the reference node: y is the entry of the net in its own row | (1.5 / 1k + 1.5 / 2k) * 1.5k / 2k = 1.6875 mV per Ohm | 1.6875000000000002e-03 |
| `sens-apart-two.cir` | r1 of `ap_two` | a part of two nets: `floating_side()`, and the sums of `load_apart()` over its nets | -3 * 1k / (8k/3)^2 = -27/64 mV per Ohm | -4.2187500000000005e-04 |
| the same | r2 of `ap_two` | the second net alone, behind the first | 4/9 of that, -3/16 mV per Ohm | -1.8750000000000000e-04 |
| `sens-apart-inner.cir` | r2 of `ap_two` with r1 = 1 kOhm | a pair of two inner nets, of which one is known by an unknown that is named after it, `names_unknown()`: this value is reached through that line and does not hold it, see "The inner net that is a node of the circuit" below | -(4/9) * 3 * 1k / (11k/3)^2 = -12/121 mV per Ohm | -9.9173553719008220e-05 |
| `sens-apart-cap.cir` | r of `ap_cap` | charges at the inner net and 1 F beside r, at DC | -1/3 mV per Ohm | -3.3333333333333338e-04 |
| `sens-apart-eval.cir` | r of `ap_eval` | the evaluation with the moved value in `OSDIsensLoad()` | -1/3 mV per Ohm | -3.3333333333333338e-04 |

In `sens v(b) ac` at 1e3 rad/s, with zb the 1 kOhm and the 1 uF at b:

| deck | parameter | by hand | `sens v(b) ac` with KLU |
| --- | --- | --- | --- |
| `sens-apart-rev.cir` | r | -zb / (zb + 2k)^2 = (-1.0059171597633136e-04, 4.1420118343195256e-05) | (-1.0059171597633136e-04, 4.1420118343195269e-05) |
| `sens-apart-ref.cir` | rth | (0.5 / 1k + 1m zt / 2k) zt / 2k, zt the 6 kOhm, the 2 kOhm of the module and the 1 uF at b = (4.881656804733725e-05, -3.328402366863906e-04) | (4.8816568047337258e-05, -3.3284023668639058e-04) |
| `sens-apart-two.cir` | r1 | -zb / (zb + 1k + 2k/3)^2 = (-1.3521020073223078e-04, 4.65850271430375e-05) | (-1.3521020073223083e-04, 4.6585027143037521e-05) |
| the same | r2 | 4/9 of that = (-6.009342254765813e-05, 2.0704456508016668e-05) | (-6.0093422547658120e-05, 2.0704456508016658e-05) |
| `sens-apart-inner.cir` | r2 | (4/9) * -zb / (zb + 2k + 2k/3)^2 = (-2.723155588020454e-05, 1.3907962016070125e-05) | (-2.7231555880204535e-05, 1.3907962016070122e-05) |
| `sens-apart-cap.cir` | r | -zn / (1k + zn)^2 * zb / zs = (-1.332234313562848e-04, 1.0447057270337156e-05), zs the way from n over the 1 kOhm and the 0.5 uF to b and on over zb, zn that beside the 0.25 uF | (-1.3322343135628483e-04, 1.0447057270337136e-05) |

With Sparse the same, and the same at 1e4 rad/s: of the 50 values of
parts A to F and H of the test, with both solvers, the one that is
furthest from the value by hand is off by 2.4e-15 of it.

The inner net that is a node of the circuit. The row of
`sens-apart-inner.cir` in the two tables does not hold
`names_unknown()`, though its lines are reached there. In that deck
the line decides one thing, which of n1 and n2 is the net that comes
off the node of the two, and with either of them b, a and every node
outside the instance have the same values. The node of the two itself
has not: it is named after n1, `nq#n1`, and it is n2 that r2 takes
off it. So what holds the line is the voltage of that node. It is
lower than the source by the current through the 2 kOhm ahead of it,
the 1 kOhm of the deck and r1:

| analysis | r2 by hand | with KLU | on a ngspice whose `names_unknown()` says no for every net |
| --- | --- | --- | --- |
| `sens v(nq#n1)` | (4/9) * 3 * 2k / (11k/3)^2 = 24/121 mV per Ohm = 1.98347107438016522e-04 | 1.98347107438016468e-04 | -3.4710743801652912e-04, which is -42/121 mV per Ohm: the node lower by the 6/11 mA through r2 |
| `sens v(nq#n1) ac` at 1e3 rad/s | (4/9) * 2k / (zb + 2k + 2k/3)^2 = (8.22790357925493607e-05, 2.66471877282688338e-05) | (8.22790357925493065e-05, 2.66471877282688270e-05) | (-1.2312636961285620e-04, -5.7852447041636057e-06) |
| `sens v(b)` | -12/121 mV per Ohm = -9.9173553719008264e-05 | -9.9173553719008220e-05 | -9.9173553719008329e-05 |

With Sparse the same to 15 digits in each column. The three values of
the first two rows are off by 3.3e-16 of the value at DC and by
6.6e-16 at most at the two frequencies, with both solvers.

The charge beside the resistance. `load_apart()` takes y for a real
number, on the argument that stands under "What is built". It is a
measurement now. `ap_cap` has cp beside the r Ohm, 1 F in the deck.
With r moved, the entry of the module in the row of a and the column
of n has -1e6 S and -1 F, and the analysis has the value of the table,
which has no cp in it: r Ohm with cp beside it are
r / (1 + jw r cp), and the derivative of that at r = 0 is 1. With
cp = 1k in the deck, as much at 1e3 rad/s as the 1e6 S, it has the
same value to the last digit. With the reactive part in y it would
have the quotient of the step of 1e-6 in the place of the derivative,
the value over 1 + jw 1e-6 cp: off by 1e-3 of it at 1e3 rad/s and by
1e-2 at 1e4, and the test fails by just that when its expectation is
changed so. A circuit of devices of the deck with 1 nOhm and 1 F
beside it in the place of the instance has
(-1.33226e-04, 1.04504e-05) for that resistor with KLU and
(-1.33213e-04, 1.04316e-05) with Sparse: the value to 1e-4, and no
closer with 1e9 S in the matrix.

How each was shown to be reached. Not by a build with the arm changed,
of which there was to be none, but by a ngspice with lines in
`floating_side()` and `load_apart()` that print which arm runs, built
in the build tree, run once and built back; the program has the
checksum that it had before. The four decks of `sens-collapse.cmd`
print the same in every analysis: the second end of the pair floats, a
part of 1 net, the two nodes swapped, y from the entry (in, out), and
no reactive entry that is not 0. The new decks print: `ap_rev` "the
first node floats, the two as the descriptor has them"; `ap_ref` "a
net with the reference node" and y "from the entry (out, out)";
`ap_two` "a part of 2 nets" for its first pair; `ap_two` with r1 =
1 kOhm "known by the unknown of the inner net n1" for the first end of
its second pair; `ap_cap`, in `sens ... ac`, the reactive entries
(n, b) and (n, n) in the current into the part and (b, n) and (n, n)
in the voltage out of it, -0.5 uF and 0.75 uF; and `ap_eval` y =
1000000 at DC and y = 0 in `sens ... ac`.

`tests/osdi/sens-apart.cmd` holds each value of the two tables to
1e-9 of the one by hand, at DC and at 1e3 and 1e4 rad/s, with KLU and
with Sparse; where the parameter is in series with the 1 kOhm of the
deck, also to 1e-4 of what the analysis has for that resistor; in
part D the voltage of the inner net `nq#n1` as well, to 1e-9 of
24/121 mV per Ohm and of (4/9) * 2k / (zb + 2k + 2k/3)^2 at the two
frequencies; and,
part H, four instances in series, two of `ap_rev` and two of
`ap_two`, on one thread and on three (`osdi_threads_from = 1`), with
the same numbers, -27/256 mV per Ohm of each r and r1 and -3/64 mV
per Ohm of each r2. Part G holds what is right today of `ap_term`:
two instances between the same two nodes have 0 each, at DC and at
the two frequencies, beside -0.75 mV per Ohm for the 1 kOhm of the
deck. The r of `ap_eval` is held at DC alone, and the r of one
`ap_term` alone is not held.

What RED is here. Every part passed on the build that it was written
on, so none could be seen to fail there. Each check of the file was
seen to fail in a copy of the test with its expectation changed, run
through `tests/bin/check_osdi.sh`: 48 copies, one line changed in
each. The value by hand moved by about 1e-6 of it, in each part, at
DC and at the two frequencies; the 0.25 uF at the inner net moved by
1e-6 of it; the 1 F taken into y; -0.75 mV per Ohm expected of the
one and of the other instance of part G; the values of three threads
held against those of one moved by 1e-6; what is expected of the
resistor in series moved by 1e-3; and each of the 15 analyses made
one that does not run. Each ended with exit status 1 at the check
that was changed, with the message of its part: "ERROR: A, klu:
expected a sensitivity of v(b) to r of -1/3 m to 1e-9 of it (off by
1E-06 of it)" for the first, and "(off by 0.01 of it)" for the 1 F in
y.

What the test fails on, seen. The review of the test went further
than its expectations: it built a ngspice in which one line of the
loader at a time is switched off by a variable of the environment,
in the build tree, ran `sens-apart.cmd` and `sens-collapse.cmd` on it
through `make check` with each line off in turn, and built the
program back. `sens-collapse.cmd` passed with every one of them, so
none of these lines was held before. `sens-apart.cmd`:

| line switched off | `sens-apart.cmd` |
| --- | --- |
| `floating_side()` looks at the second end of a pair alone | FAIL, "ERROR: A, klu: expected a sensitivity of v(b) to r of -1/3 m to 1e-9 of it (off by 164.913 of it)" |
| `load_apart()` without its arm for a pair with the reference node | FAIL, "ERROR: B, klu: ... rth of 1.6875m to 1e-9 of it (off by 1 of it)" |
| `load_apart()` takes the current into the net of the pair alone | FAIL, "ERROR: C, klu: ... (off by 0.666667 of them)" |
| `load_apart()` gives the voltage to the column of the net of the pair alone | FAIL in C, off by 0.666667 |
| `load_apart()` leaves the reactive entries out of the current | FAIL, "ERROR: E, klu: ... (off by 0.991975 of it)" |
| `load_apart()` takes the reactive part into y | FAIL in E, off by 0.0099995, the 1e-2 at 1e4 rad/s of above |
| `OSDIsensLoad()` without the evaluation at DC | FAIL, "ERROR: F, klu: ... (off by 1 of it)" |
| `names_unknown()` says no for every net | PASS |

The last row is the test as it then stood: its part D asked for v(b)
alone. With the voltage of the inner net in part D, the same ngspice
was built once more behind the review, `names_unknown()` alone
switched off: the test as it stood passed on it again, and the test
as it stands fails, "ERROR: D, klu: expected a sensitivity of
v(nq#n1), the inner net that r2 leaves where it is, to r2 of 24/121 m
to 1e-9 of it (off by 2.75 of it)". A copy without that check fails on
it at the check of `sens v(nq#n1) ac`, off by 2.40442 of the value.
`sens-collapse.cmd` passes on it. The program was built back and has
the checksum that it had. The two new checks were also seen to fail
in four copies with one line changed, on the program as it is: the
value by hand moved by 1e-6 of it at DC and at the two frequencies,
and each of the two analyses made one that does not run. Not seen to
fail on a changed ngspice: part G, for which the ngspice would be one
with the cure of the two terminals built the plain way, and part H.

`make check` in `tests/osdi`: 131 PASS, the 130 of before and the new
one, with the test as it stands, the two checks of the inner net in
part D among its checks. No other directory was run: no source file
changed, and `build-ver_55/src/ngspice` is what it was. Under valgrind
3.26 with `--leak-check=full` the test as it stood before those two
checks, which are two analyses more of the deck of part D, has no
invalid read or write and no use
of a value that is not set. It has five records of memory that is
lost at the end, 1222 bytes in 113 blocks of 2 to 32 bytes each; none
is of the 64, 112 or 192 bytes that the analysis keeps for an
instance of these modules.

**The tie between two nodes of the circuit, the ring of ties, and a
warning where there is no number, 2026-12-16.** The three points that
"Not covered" had as open were taken up in a last step of that day.
Two are cured: the tie between two terminals, and the ring of ties
with a parameter of its own under each. What stands behind those two
and is not worked out has 0 and a warning, where it had a wrong
number and no word. `sens ... ac` of a conductance that the module
has from its evaluation alone is as it was; why, stands at the end.

What was measured first, on the build of commit 6c5f93fe4, with KLU
and with Sparse: 0 for r in each row of the table of `ap_term` above,
at DC and in `sens ... ac`; the three numbers of `rp_ring` above, to
the last digit, with the module in the library; for the r of `rp_one`,
the ring with one parameter as `tests/osdi/sensapart.va` has it,
6.91507012783899866e-02 at DC and (0, 0) in `sens ... ac` (the
4.61e-02 above was of a module with one `if` around the three ties);
and 0 for r1 and r2 of `ap_row`, three terminals tied in a row, where
-0.72 mV per Ohm is right for each. In batch mode, `ngspice -b` with
a `.sens` card, a deck with `rp_one` and behind it an `ap_term` from
a node to the reference node has -9.64167e-02 and -0 for the two, and
nothing on stderr.

The cause, in the code. `note_apart()` of `osdisetup.c` put a pair
down, and set `sens_moved` of the instance, only where
`floating_side()` found a part of the module that floats without the
pair. For every other pair that the moved value takes apart,
`OSDIsensApart()` said no, and `sens_sens()` made its two loads. The
second of them has 1e6 S between two nets that the circuit holds at
one voltage. Between two nodes that a branch of 0 V holds that is
nothing, and the analysis had 0 where the module has nothing else at
the two nodes. Where it has, it had the rounding of that load, as
for a net inside the module: with r1 at 0 and r2 at 1 kOhm, `ap_row`
has the 1 mS of r2 beside the 1e6 S in its entry of the middle
terminal, and the analysis had 3.25962900334791916e-03 for r1 where
-0.375 mV per Ohm is right, nine times the size and the other sign,
with both solvers (the review of this step measured it; the deck is
that of part K of `sens-terminal.cmd`). Between two nets of one node
the four entries of the 1e6 S are one element of the matrix, and what
is left is the rounding of that load, 0.056.

*The design, held against the code.* The design under "Not covered"
holds in its main line: a flag at the branch, which `make_ties()`
sets where it makes no branch, and the voltage i / y in the row of
the branch. Four things of it do not hold as they are written there
and are built otherwise, and one thing is added.

- Which branches are flagged. The design has the branches of the
  whole part of the two nodes flagged, "on the safe side". That side
  is not safe. A branch of the part that is not on the way between
  the two nodes carries the current of its own tie alone, and with
  the flag its instance has 0 where it has a value. Two instances
  from a to m and a third from m to b are that case: with the whole
  part flagged the third has 0, where -0.75 mV per Ohm is right
  (seen, row 12 of the table under "Tests" below). So the branches on
  the way between the two nodes are flagged and no other. The
  branches of 0 V that join nodes are a forest, as none is made
  between two nodes that are joined, so there is one way.
- Whose branches are flagged. Those of other instances alone. A
  second tie of the same instance that finds its two nodes joined by
  the instance's own branches is no holder that stays when the
  parameter moves, if it hangs on the same parameter. What the ties
  of one instance do to each other is asked of what the module says
  with the moved value, as the design of the ring has it, and not of
  the setup.
- "A pair with a flagged branch stays as it is." As it was, that is
  the two loads, which have 0 for as long as the solution has the two
  nodes at one voltage to the last bit. Such a pair now sets
  `sens_moved` as any other does and has nothing put down, so that
  `OSDIsensLoad()` stands in the place of the load and loads nothing:
  0, with no load in it. So does an instance that has no branch of
  its own between the two nodes, and one whose two terminals the deck
  has at one node.
- "Each of the two parts is one node of the circuit." What is asked
  is that every other pair which the module joined in the setup is
  within one node of the circuit. For the two sides of the pair that
  is the same thing, and it also keeps out an instance whose own
  second tie hangs on the branch.
- Added: a branch that a sweep of the temperature switches ("The
  sweep made right"). It stays open where its two nodes are joined
  without it (`close_switches()`), and at the points of the sweep at
  which its module has the tie its instance leans on what joins them,
  as an instance without a branch does. No flag of the setup can say
  that: it changes from point to point. So in a setup that has such a
  branch (`live_switches`), a tie between two nodes is not worked
  out.

*What is built.* In the setup, one flag and nothing else.

- `OsdiTie` has `leant` (`osdidefs.h`): another instance joins two
  nodes of the circuit through this branch and has no branch of its
  own. `make_ties()` puts a tie down, in a list of `OSDIsetup()`, at
  its two places where it makes no branch because the two nodes are
  joined, where they are two nodes. Behind the last instance of the
  module `lean_on()` finds, for each tie of the list, the way from
  the one node to the other over the branches of the instances that
  are set up, and flags those on it that are another instance's. (As
  the step was first built, `make_ties()` called `lean_on()` there
  and then, for each such tie by itself; see "The review of this
  step" for what that cost.) A branch that is made behind a tie of
  the list joins two trees and is on no way that was there, so the
  flags are those of that moment. No load reads the flag. It is in
  the list of the ties of the instance, which is the loader's memory
  and not the module's, starts as false with each tie (`add_tie()`)
  and goes with the list (`free_setup_data()`): `reset`, a second
  circuit and each setup of a `sens ... ac`, which sets the circuit
  up at every frequency, begin without it.
- `note_apart()` sets `sens_moved` for every pair that the module
  joined in the setup, does not join with the moved value and that
  the loads do not follow, so `OSDIsensLoad()` stands in the place of
  the second load for all of them. Then, for each: `still_joined()`
  says whether the two nets are held together without the pair, over
  the other pairs that the module joined in the setup and joins with
  the moved value, and over terminals that the deck has at one node
  or at the reference node; if they are, nothing is put down. A part
  that floats is put down as before. Else `apart_nodes()` says which
  of three it is. The one tie of the instance between two nodes of
  the circuit, with a branch of the loader that is its own and that
  nothing leans on: put down. A tie between two nodes that another
  instance holds still, as this one has no branch between them or a
  flagged one: nothing is put down. Anything else: put down as a pair
  without a number, in a second row of flags behind the first in
  `sens_apart`. A pair that the loads follow, of a branch of the
  module's own, sets `sens_moved` as well where that branch is
  flagged, with nothing put down: 0, where the load of the instance
  would be the current of both instances through the resistance of
  the one (added behind the review).
- `OSDIsensLoad()`. For a pair with a branch, `load_branch()` adds
  i / y to the row of the branch in the right-hand side: i is the
  current of the branch in the solution, with its imaginary part in
  an ac analysis, and y what the moved value has put between the two
  nodes. `pair_conductance()` reads y; it is the lines of
  `load_apart()` that did, taken out for both. For an instance with a
  pair without a number between whose two nets the moved value has
  put something, nothing is loaded, its other pairs neither, and 1 is
  returned. A pair without a number that has nothing between its nets
  does nothing, as a pair with a number does not.
- `sens_sens()` prints the warning where `OSDIsensLoad()` returns 1,
  at the first frequency of the analysis. It comes by there once for
  a parameter at each frequency, so no flag is kept for the warning,
  and it has the name of the parameter there, which the loader has
  not.

*The warning.* To stderr, as the warnings of `src/osdi`, for the r of
`nq` of `rp_one`:

```
Warning: nq: module rp_one: the sensitivity to r is not worked out, and 0 is given for it.
    With its value in the deck the module has a tie that it does not have with
    the value moved. The analysis works out what that does where the tie alone
    holds a net inside the module, or alone joins two nodes of the circuit,
    and this one does neither. With a value at which the module has no tie,
    the parameter is worked out as any other.
```

One for a parameter of an instance in an analysis. A deck with a
`.sens` card whose control section runs a second `sens` has it twice,
once in each.

*What the analysis has for a parameter that takes a tie away*, with
both solvers, at DC and in `sens ... ac`:

| the tie | before | now |
| --- | --- | --- |
| holds a net inside the module, behind which a part of the module floats | its value (commit 69da1e354) | the same, to the last digit |
| alone joins two nodes of the circuit, or a node and the reference node: `ap_term` | 0, or the rounding of a load where the module has something else at one of the two nodes: 3.3e-03 for r1 of `ap_row` with r2 at 1 kOhm, where -3.75e-04 is right | its value |
| between two nodes that another instance joins as well, or that others join around it in a ring, with a branch of the loader or none | 0, of two loads | 0, with nothing loaded; no warning |
| the same with a branch of the module's own, which the loads follow: `tie_res` | the value of the resistance in series for the instance that has the branch, -0.75 mV per Ohm where 0 is right, and 0 for the other | 0, with nothing loaded; no warning |
| alone between two nodes, with a branch of the module's own: `tie_res` | its value, of two loads | the same, to the last digit |
| between two terminals that the deck has at one node | 0 | 0; no warning |
| one of a ring inside the module, with a parameter of its own: `rp_ring` | the rounding of a load, 0.056, and 0 in `sens ... ac` but for r1 | 0; no warning |
| all of a ring under one parameter: `rp_one` | the rounding of a load, 0.069, and 0 in `sens ... ac` | 0 and the warning; -7/32 mV per Ohm is right |
| one of two among three terminals in a row: `ap_row` | 0 | 0 and the warning; -0.72 mV per Ohm is right |
| between two nodes, with a branch of the loader, in a setup with a branch that a sweep switches | 0 | 0 and the warning |
| between two nodes, with a branch of the module's own, in such a setup | its value of two loads, also where the tie of the sweep holds the same two nodes and 0 is right (-2.5e-04 in the deck under "Not worked out") | the same |
| any of these, where the module has nothing between the two nets with the moved value: `rp_open` | 0 | 0; no warning |

*Not worked out, and the design of each.* None of the three is built;
the first two were not to be in this step.

- One parameter under all the ties of a ring, and any other set of
  pairs within one node of the circuit that the moved value takes
  apart together and that hold each other. The value is no 0, see
  above. The design: the nets that these pairs joined are a group,
  of which one net is the one that stays, a terminal or the net that
  the unknown is named after. With the moved value the module has
  1e6 S between the nets of the group, a matrix G of the size of the
  group less one, read entry by entry as `pair_conductance()` reads
  one. The currents into the nets from the rest of the module are
  what `load_apart()` sums for a part, here one for each net. G v = i
  has the voltage of each net against the one that stays, and each
  row of the circuit is given the v of each net times its entry in
  the column of that net. `load_apart()` is this for a group of two.
  A dense matrix of two or three unknowns for an instance, solved
  with a pivot, as G has no inverse where the moved value leaves the
  group in pieces. About 150 lines in `osdisetup.c`, by estimate,
  none elsewhere and nothing in the setup. Its test is part A of
  `sens-unworked.cmd` with -7/32 mV per Ohm in the place of the 0,
  and (-7.0109e-05, 2.41552e-05) at 1e3 rad/s.
- A tie among three or more terminals tied in a row. The branches of
  such a group all run from its first terminal: `ap_row` between a, m
  and b has `tie:a:b#branch` from a to m and `tie:a:c#branch` from a
  to b, with 0.6 mA and 1.2 mA in the deck of the test, where 1.8 mA
  flow through the tie from a to m and 1.2 mA through the one from m
  to b. The design: the pair that is moved cuts the terminals of the
  group in two sides, by the other pairs that the module joins still.
  The current through the pair is the sum of the currents of the
  branches of the instance that run from the one side to the other,
  each with its sign, and i / y belongs in the row of each of those
  branches, with the same sign. For the tie from m to b that is the
  one branch from a to b, for the tie from a to m it is both. It
  holds where the pairs of the group are no ring, each has a branch
  of this instance, no branch that crosses is flagged, and the setup
  has no branch that a sweep switches. About 80 lines in
  `osdisetup.c`, by estimate, nothing in the setup. Its test is part
  B of `sens-unworked.cmd` with -0.72 mV per Ohm for r1 and for r2.
- A tie between two nodes in a setup with a branch that a sweep of
  the temperature switches. That is a run with a `.dc temp` card and
  a `.sens` card and a module whose tie the sweep switches, whether
  the two modules have a node in common or not: in part C of
  `sens-unworked.cmd` they have none, and -0.75 mV per Ohm would be
  right. To give it, `close_switches()` would have to say at each
  point which open branch leans on which, which is code of the sweep
  and not of this analysis. Not sized.
- From reading the code, reached by no test: a tie between two nodes
  whose branch is the module's own (`branch == 0`) while another of
  its pairs is the one that is moved, which `apart_nodes()` has
  without a number. A pair of such a branch itself is followed by the
  loads and does not come here.
- A branch of the module's own that a tie of a sweep leans on. A pair
  that a sweep of the temperature switches gets a branch which stays
  open where its two nodes are joined without it
  (`close_switches()`), and no flag says which branch it leans on
  then. For a branch of the loader the analysis gives 0 and the
  warning in such a setup, see above. A branch of the module is
  followed by the loads there as anywhere, with no warning: right
  where the two modules have no node in common (-0.75 mV per Ohm for
  a `tie_res` in the deck of part C of `sens-unworked.cmd`), and the
  value of a resistance in series where the tie of the sweep is
  between the same two nodes and holds them still. Measured: `tie_res`
  and `tie_hot` both from a to b, 3 V behind 1 kOhm at a and 1 kOhm at
  b, `.dc temp 27 127 100` and `.sens v(b)`: -2.5e-04 for the r of
  the `tie_res`, where 0 is right, with both solvers, on the program
  before this step and on this one alike. Not cured: a warning for
  every branch of a module in a setup with such a sweep would take
  the right value from the first case, and which of the two it is
  cannot be seen from the instance.
- From reading the code, with no module in the tree for it: one
  parameter under two branches of a module's own, of which another
  instance leans on one and not on the other. The analysis loads such
  an instance as before the step, and has the current of each branch
  through its resistance: right for the one, and the value of a
  resistance in series for the other, where 0 is right.

A warning where the value is 0 after all is possible in these cases,
since what else holds the two nets is not looked for there: a ring
under one parameter between two nodes that another instance joins as
well, for one. No such deck was run.

*`sens ... ac` of a conductance that the module has from its
evaluation alone*, `ap_eval`: (0, 0) as before, and no warning. It
was sized and is not built. To have y there, the instance has to be
evaluated with the moved value at the operating point before
`load_apart()` reads it. In an ac pass that point is not at hand
inside `OSDIsensLoad()`: `CKTrhsOld` holds the ac solution there, and
the solution of the operating point is in a vector of `sens_sens()`.
So the cure is one argument more for the function, in
`src/include/ngspice/osdiitf.h` and at its call, about 45 lines in
`osdisetup.c` for the evaluation with everything that it changes put
back, and it does not stay inside `OSDIsensLoad()` and
`load_apart()`. And it would be right for the tie alone. The same
module with r = 1 kOhm, where it has no tie, has (0, 0) for r in
`sens v(b) ac` as well, with both solvers, on the build of commit
6c5f93fe4 and on this one: in an ac pass the analysis loads the
instance twice with what its last evaluation left, with the value of
the deck, and a parameter whose effect is in the evaluation has
nothing there. That is how `sens ... ac` is for any such parameter of
a Verilog-A instance, with a tie or without, and no matter of this
issue. A value for r = 0 beside (0, 0) for every other r would be no
cure. It is issue `0123`, and is cured there on the same day, in
`sens_sens()` and for every kind of device: the one device is
evaluated with the moved value at the operating point between the two
loads of the analysis, and `ap_eval` has its value with r = 0 and with
r = 1 kOhm. Nothing of what is sized above was needed for it.

*What it costs.* In the setup: for a tie that finds its two nodes
joined, where they are two nodes, 16 bytes in a list. Once for a
module whose setup has such a tie: one pass over the instances of the
circuit that are set up and over their branches of 0 V, and six
arrays of the size of the unknowns or of the branches, which are let
go at once. Each branch on a way is flagged once, and what a tie
climbs beside those that it flags are branches of its own instance,
so the whole is one pass whatever the number of the ties. A circuit
without two ties between the same nodes has none of it. In the
analysis, for each pair that the moved value takes apart: one pass
over the pairs and the terminals of the instance in `still_joined()`
and one over its pairs and ties in `apart_nodes()`; for a pair that
the loads follow, one pass more over the ties of the instance.
Nothing for a device that is no Verilog-A module and nothing for a
parameter that takes no tie away, beyond what "What it costs" above
has.

Measured, N instances of `ap_term` from one node to the reference
node, 1 mA and 1 kOhm at that node, one operating point with KLU on
one thread: the whole run of `ngspice -p`, on the program of commit
6c5f93fe4, on this step as it was first built, and on this step now.
The machine had a load of 10 to 24 on 20 processors.

| N | before the step | as first built | now |
| --- | --- | --- | --- |
| 5000 | 0.05 s | 0.30 s (0.41 s in the review) | 0.05 s to 0.06 s |
| 10000 | 0.08 s to 0.09 s | 1.95 s (the review) | 0.09 s to 0.10 s |
| 20000 | 0.14 s to 0.16 s | 12.4 s (15.9 s in the review) | 0.14 s |

The operating point alone, of 40000 such instances in subcircuits
(`tie-many-same.cir`): 0.05 s to 0.07 s before the step, 45 s, 62 s
and 75 s as first built, 0.11 s now; the same 40000 with a node of its
own each, which have 80002 unknowns, take 0.21 s to 0.25 s on all
three. And 20000 instances in a row with 20000 more across the whole
row, each of which has the longest way that the circuit has: 0.233 s
for the operating point before the step and 0.238 s now.

*The build.* `osdidefs.h`, `osdisetup.c` and the branch of
`cktsens.c` that commit 69da1e354 added. No warning of the compiler
in these. `osdiitf.h`, `osdi.h` and `dctran.c` are not touched;
`OSDIsensLoad()` returns 1 now where it has no number, which its
declaration there, an `int`, has room for. The comment of that
declaration in `osdiitf.h` is behind what the function does: it
speaks of two nets that are one node alone, and neither of the value
that is returned nor of the solution that is read at DC. The file was
outside the limits of this step and is left to be worded.

*Tests.* Five new ones in `tests/osdi`, each part with KLU and with
Sparse but for the last, and four modules more in
`tests/osdi/sensapart.va`: `rp_ring` as it stands above, `rp_one`,
`rp_open` and `ap_row`. Three of the tests are of the step as it was
first built; `sens-lean.cmd`, `tie-many.cmd` and parts I to K of
`sens-terminal.cmd` came with the review.
`sensapart_compact.osdi` is built again with OpenVAF-Reloaded at its
commit ab1a0664, which has no warning for the source: 90616 bytes,
sha256
ed7ee9dfe9e2ea941c820286caa434b3a5d9a1f9542c9f253c79cf1e6580d3a2, the
same from two builds in two directories; it was 59592 bytes, sha256
5ce0f8b8fe9fff5c9c40a48bca1d70df00b4932b6472c357fdab536220548a38. The
first six descriptors say what they said (`tests/osdi/README`), and
`sens-apart.cmd` passes with it on the build before this step and on
this one.

- `sens-terminal.cmd`, `ap_term`, each value to 1e-9 of the one by
  hand, at DC and at 1e3 and 1e4 rad/s. A: behind the 1 kOhm of the
  deck, -0.75 mV per Ohm and -zb / (zb + 1k)^2, and to 1e-4 of what
  the analysis has for that resistor. B: at the source, -3 mV per Ohm
  and -1 / zb. C: 1 mA into a, 1 mV per Ohm of v(a). D: the terminal b
  at the reference node, 1 mV per Ohm. E: both terminals at one node
  of the deck, 0. F: two in series, the second with m=2, -0.75 and
  -0.375 mV per Ohm, on one thread and on three
  (`osdi_threads_from = 1`) with the same numbers. G: two between the
  same two nodes and a third in series with them, 0, 0 and -0.75 mV
  per Ohm. H: three in a ring over three nodes, 0 for each. I: an
  `ap_term` and a `tie_res` between the same two nodes, with
  `tieres_cur.osdi` loaded behind the library, so that `ap_term` has
  the branch and `tie_res` leans on it: 0 for each. J: three in a
  star around a node h and a fourth across two ends of the star,
  which is set up last and has no branch: 0 for the three of the
  ring, and -0.75 mV per Ohm for the third arm, whose branch is not
  on the way between the two ends. K: `ap_row` with r1 at 0 and r2 at
  1 kOhm, a tie between two terminals of a module that has something
  else at one of them: -0.375 mV per Ohm for r1, and
  -zm / (zm + 1k)^2 * zb / (zb + 1k) at the two frequencies, zm being
  what the node of the tie has to the reference node.
- `sens-lean.cmd`, `tie_res` of `tieres_cur.osdi`, which is loaded
  ahead of `sensapart_compact.osdi` there, so that `tie_res` is set
  up first. A: two `tie_res` between the same two nodes, 0 for each.
  B: a `tie_res` and an `ap_term` between the same two nodes, where
  `tie_res` has the branch, 0 for each. C: one `tie_res` alone, -0.75
  mV per Ohm and -zb / (zb + 1k)^2 to 1e-9. D: two between the same
  two nodes and a third in series, 0, 0 and -0.75 mV per Ohm. At DC
  and at the two frequencies.
- `tie-many.cmd`: the operating point of 40000 `ap_term` from one
  node to the reference node, written as subcircuits of ten
  (`tie-many-same.cir`), against that of the same 40000 with a node
  of its own each (`tie-many-own.cir`), with KLU: the first is to
  take no longer than ten times the second and two seconds. Both
  times are read from `rusage totalcputime` in the one run, so a
  machine that is slow or busy is so for both; the bound is 4 s to
  4.5 s here, where the first takes 0.11 s now and took 45 s to 75 s.
  It also holds 0 V and 1 V at the node of the source.
- `sens-ring.cmd`, `rp_ring` in the deck of `sens-apart-two.cir`: r1,
  r2 and r3 below 1e-12 of what the 1 kOhm of the deck has, at DC and
  at the two frequencies, and that resistor at -27/64 mV per Ohm.
- `sens-unworked.cmd`: 0, held in the same way, and the warning. A:
  `rp_one`. B: `ap_row`, r1 and r2. C: `ap_term` in a run with a
  `.dc temp` card that switches the tie of a `tie_hot`, and a `.sens`
  card. D: `rp_open`, 0 and no warning. Each analysis has a circuit of
  its own, written with `circbyline`, so that the instance has the
  name of its analysis. `sens-unworked.once` has the 14 lines, each to
  be printed once: an ac analysis of two frequencies has one for a
  parameter. `sens-unworked.absent` has that no other parameter, no
  device of the deck, the `tie_hot` and the `rp_open` have one.
- `sens-terminal.absent`, `sens-ring.absent`, `sens-lean.absent`, and
  new for the two tests that were there, `sens-apart.absent` and
  `sens-collapse.absent`: no line says of a parameter that it is not
  worked out.

RED. On the program of commit 6c5f93fe4, with the tests and the
library as they are now, through `tests/bin/check_osdi.sh`:
`sens-terminal.cmd` ends with "ERROR: A, klu: expected a sensitivity
of v(b) to r of -0.75m to 1e-9 of it (off by 1 of it)";
`sens-ring.cmd` with "ERROR: klu: expected a sensitivity of v(b) of 0
to r1, r2 and r3 of a ring of three ties, as the other two hold the
nets together still (their magnitudes are 342.417 of that of rs
together)"; `sens-unworked.cmd` with "ERROR: A, klu: expected 0 for
the sensitivity of v(b) to r, one parameter under the three ties of a
ring, which is not worked out (its magnitude is 163.913 of that of
rs)", and a copy of it that goes on has "FAILED: 0 lines printed
match, not one" for each of the 14 lines. A copy of
`sens-terminal.cmd` that goes on fails there in A, B, C, D, F and for
the third instance of G, with both solvers; E, H and the two 0 of G
pass there. `sens-apart.cmd` and `sens-collapse.cmd` pass on that
program with their new `.absent` files.

RED of the tests that came with the review, on the program of this
step as it was first built (its ngspice had the sha256 e4ab71da...),
through `tests/bin/check_osdi.sh`. `sens-lean.cmd` ends with "ERROR:
A, klu: expected a sensitivity of v(b) of 0 to the r of each of two
instances of tie_res between the same two nodes, as the other one is
a tie still (their magnitudes are 0.00075 together)". `tie-many.cmd`
ends with "ERROR: the operating point of 40000 ties between the same
two nodes took 44.538 s, where that of 40000 ties between nodes of
their own took 0.191 s: expected no more than ten times that and two
seconds, 3.91 s" (62.022 s and 0.248 s in a run sixteen minutes
before, with the machine busier and the bound at four times and a
second, as the test first had it); on the program of commit
6c5f93fe4, which has no flag, it passes with 0.068 s and 0.213 s.
Parts I, J and K of `sens-terminal.cmd` pass on the program as first
built: I and J hold what that program had right, and what they fail
on stands in the table below. K holds what the step cured and no test
had: on the program of commit 6c5f93fe4 the r1 of its deck is
3.25962900334791916e-03, and that program fails the test in part A
ahead of it.

What the analysis has now, 17 digits, for r of `ap_term`:

| deck | by hand | KLU | Sparse |
| --- | --- | --- | --- |
| behind 1 kOhm, `sens v(b)` | -7.5e-04 | -7.5000000000000002e-04 | -7.5000000000000002e-04 |
| the same, 1e3 rad/s | (-2.8e-04, 4e-05) | (-2.8000000000000008e-04, 4.00000000000000304e-05) | (-2.7999999999999998e-04, 3.99999999999999897e-05) |
| the same, 1e4 rad/s | -zb / (zb + 1k)^2 | (-2.8106508875739640e-05, 9.24556213017751593e-05) | (-2.8106508875739444e-05, 9.24556213017751729e-05) |
| at the source, `sens v(b)` | -3e-03 | -3.0000000000000001e-03 | -3.0000000000000001e-03 |
| the same, 1e3 and 1e4 rad/s | (-1e-03, -1e-03), (-1e-03, -1e-02) | (-1.0000000000000000e-03, -1.0000000000000000e-03), (-1.0000000000000000e-03, -1.0000000000000002e-02) | (-1.0000000000000005e-03, -1.0000000000000005e-03), (-1.0000000000000005e-03, -1.0000000000000005e-02) |
| 1 mA into a, `sens v(a)`, DC and both frequencies | 1e-03 | 1.00000000000000002e-03 | 1.00000000000000024e-03 |
| b at the reference node, `sens v(a)`, DC and both frequencies | 1e-03 | 1.00000000000000002e-03 | 1.00000000000000002e-03 |

r1, r2 and r3 of `rp_ring` are 0.00000000000000000e+00 at DC and at
both frequencies with both solvers, and the 1 kOhm of that deck has
-4.2187457814865941e-04 as before. The 0 of a parameter that is not
worked out is printed as 0 or as -0, as the 0 of `ap_term` was. Three
resistors of the deck of 1 mOhm in the place of `ap_row` have
-7.19998e-04 each, which is the -0.72 mV per Ohm by hand.

What the tests fail on, seen. A ngspice in which one line of this
step at a time is changed by a variable of the environment was built
in the build tree, the four tests were run on it through `make check`
with each change in turn, and the program was built back; it has the
checksum that it had. With no change the four pass.

| | the change | what fails |
| --- | --- | --- |
| 1 | `lean_on()` flags nothing | `sens-terminal.cmd` and `sens-apart.cmd`, both in G: "expected a sensitivity of v(b) of 0 to the r of each of two instances between the same two nodes, as the other one is a tie still (their magnitudes are 0.00075 together)" |
| 2 | `apart_nodes()` does not read the flag | the same two, in the same way |
| 3 | `still_joined()` says no | `sens-terminal.cmd` and `sens-ring.cmd`: a warning is printed, "FAILED: something printed matches" |
| 4 | `apart_nodes()` does not look at the other pairs of the instance | `sens-unworked.cmd`, B: "(their magnitudes are 0.166667 of that of rs together)" |
| 5 | no look at the branches that a sweep switches | `sens-unworked.cmd`, C: "(its magnitude is 1 of that of rs)" |
| 6 | `OSDIsensLoad()` never returns 1 | `sens-unworked.cmd`: each of the 14 lines is missing |
| 7 | the warning at every frequency | `sens-unworked.cmd`: "FAILED: 2 lines printed match, not one" for the six lines of its ac analyses |
| 8 | `sens_moved` only for a pair that has a number | `sens-ring.cmd`, 342.417 of rs, and `sens-unworked.cmd`, A, 163.913 of rs: the instance is loaded |
| 9 | `load_branch()` without the imaginary part | `sens-terminal.cmd`, A: "to 1e-9 of it at each of two frequencies (off by 0.316228 of it)" |
| 10 | a pair within one node of the circuit is taken for one that does nothing | `sens-unworked.cmd`: the four lines of `rp_one` are missing |
| 11 | an instance without a branch of its own is taken for one without a number | `sens-terminal.cmd` and `sens-apart.cmd`: a warning is printed |
| 12 | the branches of the whole part flagged, as the design had it | `sens-terminal.cmd`, G: "expected a sensitivity of v(b) of -0.75m to the r of the instance in series with the two, which has a branch of its own, to 1e-9 of it (off by 1 of it)" |
| 13 | a pair without a number counts whatever is between its nets | `sens-unworked.cmd`: `^Warning: no[a-z]*: module` matches, the line of D |
| 14 | an instance with a pair without a number is loaded all the same | `sens-unworked.cmd`: the lines are missing |
| 15 | `lean_on()` climbs the way from one of its two ends alone | `sens-terminal.cmd` and `sens-apart.cmd` in G, `sens-lean.cmd` in A: "(their magnitudes are 0.00075 together)" |
| 16 | `lean_on()` flags every branch between each of the two nodes and the root of their tree | `sens-terminal.cmd`, J: "expected a sensitivity of v(b) of -0.75m to the r of the third arm of the star, which is not on the way between the two ends of the others, to 1e-9 of it (off by 1 of it)" |
| 17 | `note_apart()` takes every branch of a module's own for one that is leant on | `sens-lean.cmd`, C: "expected a sensitivity of v(b) to the r of one tie_res alone of -0.75m to 1e-9 of it (off by 1 of it)", and `tie-source.cmd`: "expected a sensitivity of v(b) to r of -3m (off by 1 of it)" |

Rows 15 to 17 are of the review: one ngspice with the three changes
behind a variable of the environment, built in the build tree and
built back to the checksum that it had; with none of the three,
`sens-terminal.cmd`, `sens-lean.cmd`, `sens-apart.cmd` and
`tie-source.cmd` pass on it. A `note_apart()` that does not read the
flag of a branch of the module is the program as it was first built:
the RED of `sens-lean.cmd` above.

Not seen to fail on a changed ngspice: parts E and H of
`sens-terminal.cmd` by themselves, whose 0 the program before this
step has as well.

What else was run, on this build against the program of commit
6c5f93fe4, with both solvers and 17 digits. `op`, `dc`, `ac` and
`tran` of seven decks with `ap_term`, those of parts A and D to H of
`sens-terminal.cmd` and of part G of `sens-apart.cmd`, print the same,
2889 lines with numbers; so does `noise` of three of them. `sens`
twice, `sens ... ac`, `op` and `ac` behind them, and `sens` and `op`
behind `reset`, of the decks of A and G and of `sens-ring.cir`: the
second analysis prints what the first printed; the two programs
differ in the rows of the parameters of this step and in no other
line; `op` and `ac` behind the analyses are the same on both. Behind
`reset` with KLU the sign of 54 zeros and the last three digits of
the row of the source differ from the first analysis, on both
programs alike. In batch mode, `ngspice -b` with a `.sens` card and
a `sens ... ac` in its control section, the deck that was measured
first has 0 for the r of `rp_one` with one warning in each of the two
analyses, on stderr, and 2.662722e-04 for the r of the `ap_term` to
the reference node, which is the value by hand,
(1/4) * 3 * (5k/3) / (5k/3 + 500)^2.

Under valgrind 3.26 with `--leak-check=full`, copies of the three
tests with KLU alone that go on to their end have no invalid read or
write and no use of a value that is not set. The records of memory
that is lost at the end are the same on this program and on the one
before the step, in number and in size: 687 bytes in 66 blocks for
`sens-terminal.cmd`, 53 bytes in 7 for `sens-ring.cmd`, 216 bytes in
21 for `sens-unworked.cmd`.

`make check` in `tests/osdi`, as the step was first built: 134 PASS,
the 131 of before and the three new ones. `tests/regression/sens` 4
PASS, `tests/regression/model` 14 PASS, `tests/lint` 2 PASS,
`tests/regression/pipe` 101 PASS and the 1 FAIL of before,
`resource-keyword-case.cmd`. Behind the review: `tests/osdi` 136
PASS, with the two tests that came with it, `tests/regression/sens`
4 PASS and `tests/lint` 2 PASS; the other two directories were not
run again. The whole suite was not run in this step. Not built or
run: the shared library, and more than three threads.

*The review of this step, 2026-12-16.* It found four things. Each was
seen again before anything was changed, and each is done.

- The time of the setup. As the step was first built, `make_ties()`
  called `lean_on()` for each tie that found its two nodes joined,
  and each call went twice over all the instances of all the modules,
  filled an array of the size of the unknowns and passed over all the
  branches, as often as the way was long. N instances between the
  same two nodes are N such calls: the table under "What it costs"
  above, 12 s to 16 s for an operating point of 20000 where the
  program before the step takes 0.15 s. Every setup paid it, that of
  `op`, `ac` and `tran` as that of `sens`, and `sens ... ac` at each
  frequency, though the sensitivity analysis alone reads the flag.
  What was printed was right. Now `make_ties()` puts such a tie down
  in a list of `OSDIsetup()` (`note_leaning()`), and `lean_on()` runs
  once behind the last instance of the module, if the list has
  anything: it lists the branches of the instances that are set up,
  gives each tree of them a root, and climbs the way of each tie from
  both of its nodes to where the two meet, the deeper one first. A
  branch that is flagged is passed over from then on. The flags are
  those of before. A branch that is made behind a tie joins two trees
  and is on no way that was there. And it was held against the
  program as first built: `sens-terminal.cmd` G and H and
  `sens-apart.cmd` G pass as they did, and 30 decks made at random, 4
  to 10 instances of `ap_term`, of two models, and of `ap_row`
  between 4 to 7 nodes and the reference node, some between the same
  two nodes and some with a resistance of 1 kOhm, with an operating
  point and two sensitivity analyses each, print the same 12888 lines
  on both programs, 17 digits, 514 of them the sensitivity to an r of
  an instance, of which 66 are not 0, and 60 warnings. With change 15 or
  16 of the table above the same decks differ in 41 and in 25 lines.
  `tie-many.cmd` holds the time, and part J of `sens-terminal.cmd` a
  way of two branches that meets a third.
- A module with a current of its own for the tie, beside another
  instance. Measured by the review and again, with both solvers. Two
  `tie_res` from a to b in the deck of part A of `sens-terminal.cmd`:
  0 for the one that has no branch and -7.5000000000000002e-04 for
  the one that is set up first and has it, where 0 is right for
  both. A `tie_res` beside an `ap_term`, with `tieres_cur.osdi`
  loaded first: 0 for the `ap_term` and -7.5000000000000002e-04 for
  the `tie_res`, (-2.7999999999999998e-04, 3.99999999999999829e-05)
  at 1e3 rad/s; with the libraries loaded the other way round, where
  `ap_term` has the branch, 0 for both. The same on the program of
  commit 6c5f93fe4: it is older than the step and was not made worse
  by it, but criteria 28 and 30, the table above and NEWS said 0 for
  "another instance" without that limit. `lean_on()` did flag the
  branch of the module. Nothing read the flag there: the pair of such
  a branch is followed by the loads (`pair_followed()`), and
  `note_apart()` passed it by, so the analysis made its two loads,
  which have the current of the branch, that of both instances,
  through the r of the one. Now `note_apart()` asks of a pair that
  the loads follow whether its branch is flagged (`module_branch()`,
  the lines of `pair_followed()` that find it). If it is, the
  instance is moved (`sens_moved`) with nothing put down, and
  `OSDIsensLoad()` stands in the place of the load: 0, with no
  warning. Not so where the moved value takes another pair apart
  that the loads are to follow: such an instance is loaded as it was
  (the last point under "Not worked out" above). Each of the three
  decks has 0 for both instances now, at DC and at both frequencies;
  one `tie_res` alone has -7.5000000000000002e-04 as before, and
  `tie-source.cmd` its -3 mV per Ohm. `sens-lean.cmd` holds it, and
  part I of `sens-terminal.cmd` the other order of the libraries.
- What the analysis had before the step for a tie between two
  terminals was said to be 0, in the cause above, in the table and
  in NEWS. It was 0 only where the module has nothing else at the two
  nodes: 3.25962900334791916e-03 for r1 of `ap_row` with r2 at
  1 kOhm, between 3 V behind 1 kOhm, 2 kOhm at the node of the tie
  and 1 kOhm with 1 uF at b, where -3.7500000000000001e-04 is right
  and is what the step has; in `sens v(b) ac` at 1e3 rad/s it had
  (0, 0) and has (-9.9987375331397530e-05, 5.12561545259436886e-05)
  now, where a resistor of the deck of 1 uOhm in the place of the tie
  has (-9.9987264511375412e-05, 5.12560971516092792e-05) by the
  review's run. The three places say so now, and part K of
  `sens-terminal.cmd` holds the value. No code.
- The comment of `OSDIsensLoad()` said that the solution is read in
  an ac analysis only. `load_branch()` reads its real part at DC,
  where it is the operating point: the comment says so now.

What else was run behind the review, on the program as first built
against this one. `op`, `sens` of v(b) and of v(a), `sens ... ac`,
`ac`, `tran`, `dc` and `noise` of the 26 decks of
`sens-collapse.cmd`, `sens-apart.cmd`, `sens-terminal.cmd`,
`sens-ring.cmd` and `sens-lean.cmd`, with both solvers, 17 digits,
with `tieres_cur.osdi` loaded ahead of `sensapart_compact.osdi` and
behind it: 52679 lines, of which 24 differ in the first order of the
libraries and 16 in the second, all of them the r of a `tie_res`
whose branch another instance leans on, which is 0 now. Under
valgrind 3.26 with `--leak-check=full`, the decks of part A, B and D
of `sens-lean.cmd` and of parts H, J and K of `sens-terminal.cmd`
with `sens`, `sens ... ac`, `op` and `sens` behind `reset`, and the
30 decks made at random: no invalid read or write and no use of a
value that is not set; the memory that is lost at the end of the
first of these runs is 712 bytes in 65 blocks on both programs.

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
- **A sensitivity analysis does not take a net apart either.** Done on
  2026-12-16 for a net inside the module, see "The sensitivity to a
  parameter that takes two nets apart": `sens v(b)` has -0.75 mV per
  Ohm for the r of `col_res`. As it was met: `col_res`
  of `tests/osdi/coltemp.va` is `col_temp` with r Ohm from a to n and n
  at a with r = 0. `sens v(b)` with r = 0 moves r by 1e-6 in the setup
  that has n at a, the two stay one node, and the analysis had 0 for r
  where -0.75 mV per Ohm is right, without a message, with KLU and with
  Sparse, up to the build of commit df6d8bcc3. What it has for
  the source and for the resistor of the deck, 0.5 and 0.75 mV per Ohm,
  is right. `tie_res`, whose branch is the module's, has -3 mV per Ohm,
  which is right. Nothing is compared and no error is said where that
  analysis moves a parameter, then as now. Done on that day as well,
  in a later step: a parameter that takes two nodes of the circuit
  apart, two terminals of a module that has no current of its own for
  the branch. `ap_term` of `tests/osdi/sensapart.va` is such a module:
  it had 0 where -0.75 mV per Ohm is right, and has that value now,
  see "The tie between two nodes of the circuit, the ring of ties,
  and a warning where there is no number" there.
- **The instance parameter for a difference of temperature is `dt`.**
  `dtemp=10` on the line of an instance of a module that has no
  parameter of that name is "unknown parameter (dtemp)".
