# Spec: `region`, the region of operation of a BSIM4 transistor

## Status

Implemented on `ver_55`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

Files:

| file | part |
| --- | --- |
| `src/spicelib/devices/bsim4/b4.c`, `bsim4v5/b4v5.c`, `bsim4v6/b4v6.c`, `bsim4v7/b4v7.c` | the entry `region` in the table of instance parameters |
| `src/spicelib/devices/bsim4/b4ask.c`, `bsim4v5/b4v5ask.c`, `bsim4v6/b4v6ask.c`, `bsim4v7/b4v7ask.c` | the rule: `BSIM4region()`, `BSIM4v5region()`, `BSIM4v6region()`, `BSIM4v7region()` |
| `src/spicelib/devices/bsim4/bsim4def.h`, `bsim4v5/bsim4v5def.h`, `bsim4v6/bsim4v6def.h`, `bsim4v7/bsim4v7def.h` | the number of the parameter, 1015 |
| `tests/regression/pipe/bsim4-region.cmd`, `bsim4-region.cir` | the test |

## 1. What it is

An output value of a BSIM4 instance, beside `vth`, `vdsat`, `gm` and the
others of the operating point. It is an integer and it is read only:

| value | region |
| --- | --- |
| 0 | off |
| 1 | triode (linear) |
| 2 | saturation |
| 3 | subthreshold |

This is the numbering other simulators use for a MOS transistor. Their 4,
breakdown, is never reported.

It is read as every such value is:

```
op
print @m1[region]
print @m.x1.m1[region]
show m1 : region
save @m1[region]
```

`show m1` lists it behind `vth`, `print @m1[all]` among the others, and a
saved `@m1[region]` has one value for each point of a sweep or of a
transient. `print` writes a vector, so the value appears there as
`2.000000e+00`; `show` writes `2`. With `option interp`, which writes a
transient on the grid of its print step, the value is not interpolated:
a point of the grid has the value of the nearer of the two computed
timepoints around it, and of the newer one at equal distance
(`tests/regression/pipe/interp-integer.cmd` and, for the equal distance,
`interp-integer-tie.cmd`).

## 2. The rule

The voltages are the ones the model itself works with.

- They are of the sign of the device: `vgs`, `vds`, `vth` and `vdsat` of a
  p-channel transistor that conducts are positive, as the parameters of
  these names report them. The rule reads the same for both channel types.
- Source and drain are taken as the model takes them. With `vds < 0` the
  model evaluates the transistor from its other end (its mode is reverse):
  the gate voltage is then `vgs - vds`, which is `vgd`, and the drain
  voltage is `-vds`.
- `vth` is the threshold the model computed at this bias, with the body
  effect and the influence of the drain in it, and `vdsat` the saturation
  voltage it computed. Both are what `@m1[vth]` and `@m1[vdsat]` report.

With `vgs` and `vds` taken so:

| condition | value |
| --- | --- |
| `vgs > vth` and `vds >= vdsat` | 2 |
| `vgs > vth` and `vds < vdsat` | 1 |
| `vgs <= vth` and `vgs > 0` | 3 |
| `vgs <= vth` and `vgs <= 0` | 0 |

The value is computed when it is asked for, from what the instance holds
of its last evaluation: the stored `vgs` and `vds`, `vth` and `vdsat`.
Nothing is added to the instance, and no other value changes.

## 3. Which devices have it

The four BSIM4 variants, which a model card of level 14 or 54 selects by
its version: 4.0 to 4.5 (`BSIM4v5`), 4.6 (`BSIM4v6`), 4.7 (`BSIM4v7`), and
4.8 or no version (`BSIM4`). The transistors of the sky130 and GF180 kits
are among them.

No other model has it: not BSIM3, not the older MOS levels, not BSIMSOI or
HiSIM. A model that is loaded as an OSDI file, as PSP is, reports what its
Verilog-A source declares, and the simulator adds nothing to that. Where
the value does not exist `print @m1[region]` answers
`Error: no such parameter region.` and `show` prints question marks.

## 4. Limits

- It is a label on a model that has no regions. BSIM4 is one expression
  for all of them, and the current does not change its law where the value
  changes. Near a boundary, in moderate inversion or at the knee of the
  output curve, the value says on which side of the line the bias is and
  no more.
- A transistor with a negative threshold is never called subthreshold:
  below its threshold its gate voltage is negative, and that is off.
- The voltages are those of the internal nodes, behind the series
  resistances of source and drain if the model has them, and of the last
  evaluation. `vgs` and `vds` report the same numbers. For a transistor
  that carries no current they can differ from the node voltages by what
  the limiting of a Newton step held back (a stored `vds` of -0.5 V was
  seen where the nodes give -0.6 V). The region is that of the stored
  numbers.
- Before the first analysis of a circuit there is no bias and no value:
  `print @m1[region]` is an error, as for every value of a device that can
  only be read (`vgs`, `vdsat`, `gm`). `show m1` leaves it out, and
  `show m1 : region` prints dashes in its place.
- In an ac analysis it is the value of the operating point, at every
  frequency.

## 5. Tests

`bsim4-region.cmd` runs under `ngspice -p` and ends with status 1 if a
check fails. Its circuit has an n-channel and a p-channel transistor of
each variant with model cards of defaults, each once more with drain and
source exchanged, and two transistors inside a subcircuit, one of them of a
model card without a version. It asserts:

- before an analysis the read is an error and gives no value, in each
  variant;
- at four operating points, one in each region and 0.1 V or more from its
  boundaries, every transistor reports that region, the ones with drain and
  source exchanged (`vds` of -1.8 V) as the others;
- `show` lists the value, among the others and asked by name, as an
  integer, and names the variant the model card selected;
- in a sweep of both voltages, 456 points saved with `save`, the saved
  value equals at every point 20 mV or more from a boundary what the rule
  gives for the saved `vth`, `vdsat`, `vgs` and `vds` of that point, and
  the sweep reaches all four regions.
