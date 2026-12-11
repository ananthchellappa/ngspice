# Issue: The Integrated-Noise Plot Is Given a Reference Value That Was Never Set

## Status

Open. Found on 2026-12-11 by valgrind, in the check of two memory fixes
(`0333f625a`, `43664895a`). Older than both and not touched by them.

## Summary

`CKTnoise()` hands `OUTpData()` a reference value for every point it
writes. For the plot of the noise densities it sets the value to the
frequency. For the plot of the integrated noise it hands over the same
variable without having set it. The output code prints the reference value
as a progress line every quarter of a second, so now and then an arbitrary
number is printed, and valgrind reports the use of an uninitialised value.

## Impact

- In an interactive run a line ` Reference value : ...` with an arbitrary
  number can appear at the end of a noise analysis. It ends in a carriage
  return and is overwritten by what is printed next. One run of the check
  printed `Reference value :  1.00000e+06` there; another printed nothing.
- No result is affected as far as was seen: the integrated-noise plot has
  no reference vector, and the value is not stored in it.
- valgrind reports it (94 reports in one run of a deck with a noise
  analysis, none in another run of the same deck), which hides other
  reports in a run that is looked through by hand.

## Root Cause

- `src/spicelib/analysis/cktnoise.c:31` declares
  `IFvalue refVal; /* reference variable (always 0)*/` and does not
  initialise it.
- In the case `N_DENS` it is set, `refVal.rValue = data->freq` (`:109`),
  before `OUTpData()` is called (`:116`). In the case `INT_NOIZ` it is
  passed as it is (`:129`). A noise analysis that makes no density plot
  never sets it; one that does leaves the last frequency in it.
- `OUTpData()` prints the reference value where it stores a point in
  memory, when a quarter of a second has passed since the last print,
  without asking whether the plot has a reference
  (`src/frontend/outitf.c:880-893`). The branch that writes a file asks
  `run->refIndex != -1` first (`:746`).

## Acceptance Criteria

1. `CKTnoise()` passes no unset value: valgrind reports no use of an
   uninitialised value in a noise analysis, in a run long enough for the
   progress line to be printed.
2. The numbers of both noise plots are unchanged.

## Resolution

None yet.
