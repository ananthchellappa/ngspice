# Issue: Save of an Unknown With Parentheses in Its Name Saves Nothing

## Status

One defect, found on 2026-12-15 by a first run of a Verilog-A module
with a vector branch. It is not of that module and not of this branch:
the code is ngspice's own (`79a9fdbcd` of 2013-03-05 for the command;
the card's is older), and the build of `29122eb21` has it. An
ngspice-45.2 of upstream was not run with such a module.

| | defect | state on branch `ver_55`, 2026-12-15 |
| --- | --- | --- |
| 1 | `save` and `.save` take the name of an unknown that has parentheses of its own for a function around a name, and save something else or nothing | fixed |

## Summary

A voltage contribution to a branch gives a Verilog-A module one more
unknown, the current of that branch. The compiler names it `flow(br)`
for the branch `br` and `flow(a,b)` for a branch without a name, and
ngspice puts the name of the instance before it. With `tie_sw` and
`tie_par` of `tests/osdi/tiepar.va` (`tests/osdi/save-flow.cir`):

```
save ns0#flow(br) b0
op
display
```

`display` has `b0` and no `ns0#flow(br)`, and nothing is printed about
it. The same with `save v(ns0#flow(br))`, which is how a raw file
writes the name, and with the card `.save ns0#flow(br) v(b0)`. The card
`.save np0#flow(a,b) v(b0)` saves the nodes `a` and `b` in its place.

## Impact

Whoever names what a run keeps, as one does for a long transient of a
large circuit, cannot keep a current that a module solves for. The run
says nothing, and the vector is missed when the run is over. Without a
`save`, or with `save all`, the vector is kept.

## Root Cause

`copynode()` in `src/frontend/breakp2.c` serves the command. It takes
every word with a parenthesis for a function around a name, as `v(out)`
is, and keeps what stands inside the innermost pair: `ns0#flow(br)`
becomes `br`, a vector that no circuit has. `gettoks()` in
`src/frontend/dotcards.c` splits the words of the cards `.save`,
`.plot`, `.print` and `.four` and of a `.meas` in the same way, and at
a comma it makes two words: `np0#flow(a,b)` becomes `a` and `b`.

## Acceptance Criteria

- `save ns0#flow(br)`, `save v(ns0#flow(br))`, `save np0#flow(a,b)` and
  the card `.save ns0#flow(br)` keep the vector, and a vector that was
  not named is not kept.
- The functions around an ordinary name do what they did: `v(b0)`,
  `i(va0)`, `i(np0#tie:a:b)`.

## Resolution

`save_name_with_parens()` in `src/frontend/breakp2.c` tells such a name
from a function around a name by the `#` before its parenthesis, which
no function has, and returns the name without the functions that may
stand around it. `copynode()` and `gettoks()` ask it first and go on as
before when it finds nothing.

`tests/osdi/save-flow.cmd` holds the four forms. Each of its four parts
was run by itself on the build of `29122eb21` and failed with the
vector missing. Three changes of the test (a vector too many in a
`save`, an expected value changed, a word left out of a `save`) each
fail on the fixed build. A deck of ordinary words (`v(b0)`, `vdb(a0)`,
`mag(i(va0))`, `@ra[i]`, and `v( a0 , b0 )` in a card) keeps the same
vectors on both builds. By hand, with a module that has a vector
branch: `save n1#flow(br[1])` and `save v(n1#flow(br[1]))` keep the
vector.

The whole suite on the fixed build: 778 PASS and the one known FAIL
(`tests/regression/pipe/resource-keyword-case.cmd`).

## Not Changed

- In an expression a name with brackets needs quotes, as every name
  with brackets does in ngspice: `print "n1#flow(br[1])"`, and
  `print "d[1]"` for a net `d[1]`. Without them `d[1]` is element 1 of
  a vector `d`. ngspice-45.2 of upstream does the same with the net.
- The command `save v(a0,b0)` keeps a word `a0,b0`, and the analysis
  ends with "no data saved"; the card `.save v(a0,b0)` keeps both
  nodes. Both builds do this.
