# Issue: The Sensitivity to a Verilog-A Model Parameter Whose Default Reads an Instance Parameter Is Wrong, Without a Word

## Status

Open. Found on 2026-12-16 on branch `ver_55`, on the build of
`48f5216ee`, while issue `0099` was looked into, and written down the
same day. Measured with the module `pdep` of `tests/osdi/pdep.va` in
`tests/osdi/pdep_compact.osdi`, which OpenVAF-Reloaded `e0a8ad69`
compiled, with Sparse and with KLU. Nothing is changed, and no test
holds it: a test of it fails as long as it is open.

It shows with a library that works such a default out for each
instance, which that compiler is said to do from its commit `5962000d`
on (issue `0099`). That the analysis asks the model for the value of a
model parameter is old, and upstream's. How it was with a library of an
older compiler was not measured: none was at hand.

## Summary

A Verilog-A module may have a model parameter whose default reads an
instance parameter:

```
(* type="instance" *) parameter real w = 1;
parameter real p = 2*w;
```

An instance with `w` = 4 works with `p` = 8. The model data of the
module has a `p` of its own, which is 2 where no card gives `p`: twice
the default of `w`, whatever `w` a card gives (issue `0099`, "Limits").
The sensitivity analysis takes the 2 of the model for the value of `p`,
and prints the effect of a step from what the instance works with to
2.000002, divided by 0.000002.

The deck is that of the test of `0099`,
`tests/osdi/instparam-default.cir`. Each instance has a source of 1 V
at its terminal a, where the module draws `p` siemens: the current of
the source `va<k>` is -`p` ampere, and its sensitivity to `p` is -1.

```
set num_threads = 1
osdi pdep_compact.osdi
source instparam-default.cir
sens i(va1)
print n1:p n1_w
```

and so on for the other five, with `option sparse` or `option klu`
behind the `source`, as commands of `ngspice -p -n` in the
environment that `tests/osdi/README` gives for a run by hand
(`ngspice_vpath` and `NGSPICE_OSDI_DIR` name `tests/osdi`):

| instance | `w` from | `p` in the module | `@model[p]` | `n<k>:p` of `sens i(va<k>)` | right |
| --- | --- | --- | --- | --- | --- |
| n1 | the model card, 4 | 8 | 2 | 2.999999e+06 | -1 |
| n2 | its own line, 4 | 8 | 2 | 2.999999e+06 | -1 |
| n3 | no card | 2 | 2 | -1 | -1 |
| n4 | the model card, 4 | 8 | 2 | 2.999999e+06 | -1 |
| n5 | its own line, 3, beside the 4 of the card | 6 | 2 | 1.999999e+06 | -1 |
| n6 | the model card, 4, and `p=5` on it | 5 | 5 | -1 | -1 |

Sparse and KLU have the same numbers. The small-signal form has them
too: with `ac 1` on the source, `sens i(va4) ac lin 1 1k 1k` has
2.999999e+06 for `n4:p`, and `sens i(va3) ac lin 1 1k 1k` has -1 for
`n3:p`.

There is no message. The other vectors of the same plots are right:
the sensitivity to `w` (`n<k>_w`) is -2, and 0 for n6, whose `p` is
given. The circuit is as it was behind the analyses: an `op` has 8, 8,
2, 8, 6 and 5 again, and `@model[p]` is 2, and 5 for the model of n6.

## Impact

- A sensitivity that is wrong in sign and by six orders of magnitude,
  in a plot whose other numbers are right, for every instance that
  works with another value of such a parameter than its model answers:
  every instance whose instance parameter is not the default, where no
  card gives the model parameter.
- A model parameter that a card gives, and an instance that has the
  default of the instance parameter, are right.
- Which models have such a parameter was not looked up. A default of a
  model parameter that reads the width or the length of the instance is
  of this kind.

## Root Cause

In what the analysis takes for the value of a model parameter. With
this library it has nothing else to take.

- The analysis takes one instance at a time, alone with its model
  (`sgen_next()`, `src/spicelib/analysis/cktsgen.c`), and for a model
  parameter asks the model: `sens_getp()`
  (`src/spicelib/analysis/cktsens.c`) calls `OSDImAsk()`
  (`src/osdi/osdiparam.c`), which is
  `access(NULL, model, id, ACCESS_FLAG_READ)`. For `p` that is the `p`
  of the model, 2.
- It loads the instance as it is, with the 8 that `setup_instance`
  worked out. Then it gives the model the value plus a millionth of it,
  2.000002, through `OSDImParam()`,
  `access(NULL, model, id, ACCESS_FLAG_SET)`, which makes `p` a given
  parameter of the model, has the module set up again, and loads once
  more. `setup_instance` copies a given `p` of the model into the
  instance (issue `0099`, "Root Cause"), so that load is one with
  2.000002.
- The difference of the two loads is taken for the effect of 0.000002:
  (8 - 2.000002) / 0.000002 is 2.999999e+06, and
  (6 - 2.000002) / 0.000002 is 1.999999e+06 for n5. Where the instance
  works with the 2 of the model, n3, and where the card gives `p`, n6,
  the step is 0.000002 and 0.000005 and the number is right.
- Behind the second load the analysis puts back what the two calls
  changed in the model and in the instance (`struct kept`), so `p` is
  no longer given and the circuit is as it was.
- The library does not hand out the `p` of an instance: `access()`
  returns the `p` of the model for that parameter, and `NULL` with
  `ACCESS_FLAG_INSTANCE` (issue `0099`, `tests/osdi/README`). So
  ngspice cannot ask what the instance works with.

Not measured: a module in which a second model parameter reads the
first (`next = 3 * fixed`, `fixed = 2 * w`), a `.sens` card in a batch
run, more than one thread, and the shared library.

## Acceptance Criteria

1. The sensitivity to a model parameter whose default reads an instance
   parameter is the derivative at the value that the instance works
   with: -1 for `n<k>:p` of every instance of the deck above, in the
   operating-point form and in the small-signal form, with KLU and with
   Sparse. Where ngspice cannot know that value, it says so, and the
   plot has no wrong number in the place.
2. The numbers that are right now are the same: `n3:p` and `n6:p`, and
   the sensitivities to `w`.
3. The circuit behind the analysis is as it was before it.

## Resolution

None so far. The deck and the commands above are the test to write
first: `sens i(va1)` on `tests/osdi/instparam-default.cir` with -1
expected for `n1:p` fails today with 2.999999e+06.

What a cure can stand on, not tried:

- The value of the instance. The compiled library would have to hand
  out the `p` that an instance works with (`access()` with
  `ACCESS_FLAG_INSTANCE`), and the analysis would have to ask the
  instance for such a parameter and step from that value. This needs
  the session that works on the compiler.
- Without it, in ngspice alone: the analysis can give the model the
  value that it read, unchanged, as a given one, load, and take the
  difference to the load with the stepped value. Both loads then have a
  given `p`, and the quotient is a derivative: -1 here. It is the
  derivative at the `p` of the model, 2, and not at the 8 of the
  instance, which is the same number in this module and is not in a
  module that is not linear in `p`. The load with the given value can
  also be compared with the load of the circuit as it is: where the two
  differ, the model does not answer what the instance works with, and a
  warning can name the instance and the parameter.
