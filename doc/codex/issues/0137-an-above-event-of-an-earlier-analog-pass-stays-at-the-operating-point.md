# Issue: An `above()` Event of an Earlier Analog Pass Stays Occurred at the Operating Point of a Circuit With Event-Driven Instances

## Status

Open. Found on 2026-12-21 by the review of the change of issue 0136
(`0136-display-tasks-print-in-every-iteration.md`), where it shows as a
line of a display task, and measured that day on the build with that
change and on the staged build of `91b914044`: the two print the same
bytes for the first deck below and its variants. By the history
of `src/xspice/evt/evtop.c` it is in the fork since `0bf5e3ca7`
(2026-12-09), which made `above()` occur in an operating point; that
build was not run. Nothing is changed.

## Summary

A circuit with XSPICE event-driven instances has its operating point
found by `EVTop()`: an event-driven pass, an analog pass, and so on
until no output of the event-driven part changes. Only the analog pass
that this ends with is the operating point. An `above()` event of a
Verilog-A module whose expression is positive in an earlier analog pass
has occurred from then on: its statement runs in every evaluation of
the later passes too, and what it assigns is in the operating point,
also where the expression is not positive there.

`abovemode` and `abovehold` of `tests/osdi/above.va` (library
`above_hs.osdi`): a conductance that an event switches from `goff` to
`gon`, and the sample and hold of the Verilog-AMS LRM (5.10.3.2) with a
count of its events. Both watch the node k, a fifth of the output c of
a `dac_bridge`:

    * above() beside event-driven instances
    va a 0 dc 1 ac 1
    r1 a m 1k
    .model md abovemode goff=1m gon=3m
    nm m 0 k md
    vin in 0 dc 0.7
    .model sh abovehold vth=0.5
    nh in k oh ch sh
    rk1 c k 4k
    rk2 k 0 1k
    vs s 0 dc 0.7
    aadc [s] [da] adc1
    .model adc1 adc_bridge(in_low=0.2 in_high=0.35)
    ainv da db inv1
    .model inv1 d_inverter(rise_delay=1n fall_delay=1n)
    adac [db] [c] dac1
    .model dac1 dac_bridge(out_low=0 out_high=5)
    .end

The first analog pass has c at 5 V and k at 1 V, above both thresholds
(0.5 V): the event-driven part has seen no solution yet. The second
pass, with which the passes end, has c and k at 0 V. Beside it, the
analog part alone with a source of 0 V at c
(`vc c 0 dc 0` in the place of `vs` and the three code models), which
is the circuit that the operating point is a solution of:

                                      with the bridge   c a source
    op          v(k)                  0                 0
                v(m)                  0.25              0.5
                v(oh), v(ch)          0.7, 1            0, 0
    ac lin 1 1k 1k        vm(m)       0.25              0.5
    noise v(m) va lin 1 1k 1k
                onoise_spectrum       1.017843e-09      2.035686e-09
    tran 1n 3n  v(m), first and
                last row              0.25, 0.25        0.5, 0.5
                v(oh), v(ch), row 0   0.7, 1            0, 0
    dc va 1 2 0.5         v(m)        0.25 0.375 0.5    0.5 0.75 1

So the conductance is `gon` and the sample and hold has its input on
its output and one event counted, at a point where the node that both
watch is at 0 V.

The other orders of the passes are right, with the same deck and
another `dac_bridge`:

- `out_low=5 out_high=0`, the expression positive in the last pass
  only (k at 0 V in the first, where `option noopalter` shows
  v(m) = 0.5, v(oh) = 0 and v(ch) = 0): v(k) = 1, v(m) = 0.25,
  v(oh) = 0.7, v(ch) = 1;
- `out_low=4 out_high=5`, positive in both passes (k at 1 V and then
  at 0.8 V): the same three values, the event counted once;
- `option noopalter` on the deck above, where the first pass is the
  only one: v(k) = 1 and the same three values.

As a line of a display task: `dispev` of `tests/osdi/disptask.va` with
`vth=0.75` on a node a that the same three code models hold at
0.863636 V in the first pass and at 0.636364 V in the second (0.7 V
through 50 Ohm, 1 kOhm to c). An `op` prints

    OSDI n1: EU 0.000000000000000e+00 in=0.636364
    OSDI n1: EA 0.000000000000000e+00 in=0.636364

and the second line is the task in the statement of
`@(above(V(in) - vth))`, with a voltage below the threshold. The staged
build of `91b914044`, which prints in every iteration, has that line in
each of the three evaluations of the second pass.

## Impact

- The operating point of such a circuit is that of a module whose event
  has occurred, where it has not: 0.25 V for 0.5 V in the circuit
  above. What is linearized there (ac, noise), the transient that
  starts from it, and a DC sweep, which begins with such a point, have
  it too. In the circuit above nothing sets the conductance back, so
  the transient ends as it began and every row of the sweep is off.
- A display task in the statement of the event prints a line at an
  operating point at which the event does not occur.
- It takes both: event-driven instances, and a Verilog-A module with
  `above()` whose expression is positive in an analog pass ahead of the
  last and not in the last. A circuit without event-driven instances
  has one pass, and is right.

## Root Cause

By the code and by the lines above; not looked at in a debugger.

The first analog pass of `EVTop()` (`src/xspice/evt/evtop.c`) is
`CKTop()`. `OSDIopBegin()` clears `occurred` and the trigger of every
event (`osdi_events_begin()` in `src/osdi/osdievent.c`), the point is
solved, and `CKTopEvents()` asks `OSDIopEvents()`: `events_solved()`
sets `occurred` and the trigger of each `above()` event whose
expression is positive in that solution, and the point is solved again
with the statements running. "The triggers stay set for every later
evaluation of the point", for the load that linearizes it.

A later analog pass is `NIiter()` from the solution of the pass before,
with `CKTopEvents()` behind it. Nothing ahead of it clears the events:
`OSDIopBegin()` is called by `CKTop()` alone. So the trigger of the
first pass is still 1 and the statement runs in every evaluation of
the later pass, and `events_solved()` passes over an event that has
`occurred` set, so its expression is not looked at in the new
solution. For the loader the later pass is one more evaluation of the
point of the first pass; it is another solution, with other outputs of
the event-driven part.

Where a later pass does not converge by `NIiter()`, `EVTop()` calls
`CKTop()` again, which does clear the events (read, not run). A named
event is kept in the same two members and is passed over in the same
way (read, not run).

## Acceptance Criteria

1. In the circuit above an `op` has v(m) = 0.5 V, v(oh) = 0 V and
   v(ch) = 0, and an ac, a noise, a transient and a DC sweep analysis
   have what the circuit with the source at c has.
2. An event whose expression is positive in the last pass only, and one
   whose expression is positive in every pass, occur once, as now
   (v(ch) = 1), and `option noopalter` is as now.
3. A display task in the statement of an event prints no line at an
   operating point at which the event does not occur (`dispev` as
   above: the line EU alone).
4. A circuit without event-driven instances is solved as now: the
   tests `above-*.cmd` and `display-accept-events.cmd` of `tests/osdi`
   pass.
5. A test of `tests/osdi` holds 1 to 3 and is shown to fail on the
   build as it is. It needs `digital.cm`, which
   `display-accept-mixed.cmd` shows how to load, and no new library.

## Resolution

None yet, and no cure was tried. The change of issue 0136 left the
events as they were: it prints what the last evaluation of the last
pass held, and this line is among it.
