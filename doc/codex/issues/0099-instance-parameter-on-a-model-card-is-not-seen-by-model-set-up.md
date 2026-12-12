# Issue: An Instance Parameter on a `.model` Card Is Not Seen by the Set-Up of the Model

## Status

Open, recorded 2026-12-12 on branch `ver_55`; nothing changed. Seen on
2026-12-12 by the session that works on the Verilog-A compiler and
measured here the same day on the build of `a7f92c7fa`, with a module
compiled by OpenVAF-Reloaded `8ea6a5ae`.

## Summary

A Verilog-A module may have a model parameter whose default reads an
instance parameter:

```
(* type="instance" *) parameter real w = 1;
parameter real p = 2*w;
```

ngspice takes an instance parameter on a `.model` card as the value for
every instance of that model. The instances get it; the default of `p`
does not:

| deck | `w` in the module | `p` in the module |
| --- | --- | --- |
| `.model m pdep w=4`, `n1 a 0 m` | 4 | 2 |
| `.model d pdep`, `n2 a 0 d w=4` | 4 | 2 |
| `.model d pdep`, `n3 a 0 d` | 1 | 2 |

In the first row `p` is 2, twice the default of `w`, where the instance
works with `w` = 4. The compiler session reports 8 for that row from
the other simulator it tests against (not measured here).

## Impact

- A model card that sets a geometry for all its instances gets model
  parameters that were derived from the default geometry, without a
  message.
- No model in the tree is known to depend on it. The compiler session
  says that from `5962000d` on the compiler works such a default out
  for each instance, so that the modules it builds no longer show the
  difference (not measured here).

## Root Cause

Not traced to its end. The loader writes a parameter of a model card
through `access(NULL, model, id, ACCESS_FLAG_SET)`
(`src/osdi/osdiparam.c`), and the instances then read 4. Whether the
value is missing where `setup_model` reads it because the loader fills
it in too late or into another place, or because the compiled set-up
code of `8ea6a5ae` reads the default, was not established.

## Acceptance Criteria

1. With an instance parameter on the model card, a model parameter
   whose default reads it has the value that follows from the card.
2. A deck that gives the parameter on the instance, or not at all,
   behaves as before.

## Resolution

None. Recorded; a change would be in how the loader fills a model
before its set-up runs, and no model is known that needs it.
