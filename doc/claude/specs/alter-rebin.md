# Spec: `alter` of `w` or `l` on a device with model bins

## Status

Implemented on `ver_54`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

Files:

| file | part |
| --- | --- |
| `src/frontend/device.c` (`if_set_binned_model`, `com_alter_common`) | the sizes for the bin search, the refusal, the warning |
| `src/frontend/spiceif.c` (`if_setparam_model`, `if_hasparam`) | the parent model name, the status |
| `src/spicelib/parser/inpgmod.c` (`INPmodHasBins`) | is a model one of a set of bins |
| `src/frontend/cpitf.c` | `rebin_version` |
| `tests/regression/opserver/alter-rebin-scale.cir` | the test; `tests/regression/case/alter-rebin-*.cir` are older |

## 1. Before

`alter m1 l = 1` changes the length of an instance. When the model is one
of a set of bins (`nch.1`, `nch.2`, each with `lmin lmax wmin wmax`) the
instance has to move to the bin of its new size, and `com_alter_common()`
asks `INPgetModBin()` for it.

It gave the search the size that stays as the device holds it and the new
size as typed. A device holds its sizes in metres: every model that has bins
multiplies what the deck wrote by `.option scale` when the parameter is set.
The typed size is in the unit of the deck, and `INPgetModBin()` multiplies
both by `scale`. With `scale=1u` the search got `w = 1e-6` (to be taken
times 1e-6 again) and `l = 1`, found no bin, printed

```
Error: no model available for w=  1.0000000e-06 l=  1.0000000e+00.
```

and the caller set the new length all the same. The device went on with the
new size and the old bin. One sky130 `nfet_01v8`, L 0.15 to 1: `id` 25 % low
and `gds` 42 % low against a device that was parsed at that size, and the
next `op` succeeded.

## 2. Now

1. Both sizes go to the bin search in the unit of the deck: the size that
   stays is divided by `scale`. `nf` goes along when the device has one, so
   that the bin is that of one finger where the parse took it so (`wnflag`).
2. When no bin covers the new size the device is left as it was. The message
   of the search is followed by

   ```
   Error: alter of l refused, the device m1 is unchanged.
   ```

   and the command counts as failed for `endreply`.
3. The parent model name is the name of the model without the number of its
   bin, `x1.x2:nch.3` to `x1.x2:nch`. It used to be cut at the first dot,
   which lost the name of a model in a subcircuit of a subcircuit.
4. A model that is not one of a set of bins (`INPmodHasBins()`: its card
   has no `lmin lmax wmin wmax`) is not looked up again.
5. A device that a subcircuit has made, `m.x1.mn`, gets one line:

   ```
   Warning: alter of l on m.x1.mn, a device inside a subcircuit: what the
   subcircuit computes from its parameters keeps its old value; alterparam
   and reset are exact.
   ```

   `alter` changes one parameter of one instance. It does not evaluate
   again what a PDK computes from the size inside the subcircuit: the other
   instance parameters, and model parameters such as a sheet resistance or a
   threshold shift that are expressions of `w`, `l` and `nf`. On sky130 that
   is 0.5 % of `id` for a change of W inside one bin, and 2 % for a change
   of L in the slow corner. `alterparam` with `reset` evaluates everything.

`rebin_version` is 1 when points 1 and 2 hold.

## 3. Limits

- The warning of point 5 is printed at each such `alter`.
- The sizes given by other instance parameters than `w`, `l` and `nf` play
  no part in the choice of a bin, as at the parse.

## 4. Tests

`alter-rebin-scale.cir`, under `.option scale=1u wnflag=1`: a length across
bins on a device of the top level and on one inside a subcircuit, a width
across bins, a length that no bin covers (refused, `l` unchanged,
`endreply` says `fail`), and a width on a device with `nf = 5` whose finger
moves to another bin.

With the sky130 library (`/home/analog/ngreq_opserver/repro`, not in the
tree): L 0.15 to 1 gives the `id` and `gds` of a device parsed at L = 1.
