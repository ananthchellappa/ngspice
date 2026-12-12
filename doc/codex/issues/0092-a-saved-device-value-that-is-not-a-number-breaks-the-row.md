# Issue: A Saved Device Value That Is Not a Real Number Breaks the Row, or Ends ngspice

## Status

Open. Filed 2026-12-12 on branch `ver_55`. Met on 2026-12-11 by the
implementer and the checker of `0bbd91d77` (a real device value in a
complex rawfile) and run again by hand on 2026-12-12 with the binary
built from that commit. Older than that commit and not changed by it.

## Summary

`save` and `.save` take the name of a value of a device, `@r1[resistance]`.
The output writer knows three kinds of such a value: a real number, an
integer and a complex number. It goes wrong for a value of another kind,
for a complex value in an analysis whose values are real, and for a
complex value that the device does not set.

| what is saved | analysis | result |
| --- | --- | --- |
| a complex value, `@r1[sens_cplx]` | `.op`, `ngspice -b -r`, binary | `double free or corruption (out)`, status 134 |
| the same | `.op`, `ngspice -b -r`, ASCII | status 134 in the run of 2026-12-12; in the checker's run status 0 and a line of two numbers in a file with `Flags: real` |
| the same | `.op`, `run` into a plot (`ngspice -p`) | segmentation fault, status 139 |
| a flag, `@q1[off]` | `.ac` and `.op`, `ngspice -b -r` | `OUTpData: unsupported data type` at every point; the row is one value short: 9 value lines for 4 variables and 3 points, and `load` answers `Error: bad rawfile`; in a binary file the value behind the flag stands in the flag's column |
| a text, `@ns[tag]` of an OSDI device | `.ac`, `run <file>` | the same |
| a complex value that the device does not set, `@r1[sens_cplx]`, `@m1[sens_l_cplx]` | `.ac` into a plot | numbers that nobody set, such as `(0.0003, 6.3e-310)`, different from run to run |

The decks:

```spice
* a complex value of a device saved in a real analysis
v1 in 0 dc 1 ac 1
r1 in out 2k
c1 out 0 1n
.options num_threads=1
.save v(out) @r1[sens_cplx] @r1[resistance]
.op
.end
```

```spice
* a flag of a device saved in an ac analysis and in an operating point
v1 in 0 dc 1 ac 1
rb in b 100k
rc in c 1k
q1 c b 0 qn off
c1 c 0 1n
.model qn npn bf=100
.options num_threads=1
.save v(c) @q1[off] @rc[resistance]
.ac dec 1 1k 100k
.op
.end
```

## Impact

- ngspice ends, with memory written behind a buffer, for a name that
  `save` accepts. The names with `sens` exist for resistor, capacitor,
  inductor, the controlled sources, diode, BJT and MOS in every build.
- A rawfile that cannot be loaded, or a binary rawfile whose columns
  hold the values of other columns without any message, for a saved flag
  or a saved text.
- A column of numbers without meaning for a complex value that only a
  build with `--enable-sense2` computes.
- Not affected: saved real and integer values, the complex values of the
  numerical devices of CIDER in an ac analysis, a name that the circuit
  does not have (one warning, zeros).

## Root Cause

In `src/frontend/outitf.c`, the device-value branch of the writers. By
reading; the workflow that fixes this confirms each point first.

1. **Complex value, real rows.** `getSpecial()` (`:1765`) leaves the type
   of the value as the device declares it. The file writer calls
   `fileAddComplexValue()` for `IF_COMPLEX` (`:862-863`) whatever
   `run->isComplex` says: two numbers on a line of an ASCII file whose
   header says `Flags: real`, and two numbers of 8 bytes into the row
   buffer of a binary file that has one slot for each column, so the
   buffer is overrun by 8 bytes. The plot writer calls
   `plotAddComplexValue()` (`:1436`), which writes into `v_compdata` of a
   vector that was made real.
2. **Another kind.** `getSpecial()` masks the type to real, complex or
   integer (`:1776`), so a flag or a text has the type 0, and the last
   `else` of the file writer prints `OUTpData: unsupported data type`
   and writes nothing (`:868-869`). The row is one value short.
3. **A value that is not set.** `RESask()`
   (`src/spicelib/devices/res/resask.c:128-137`) answers
   `RES_QUEST_SENS_CPLX` with `OK` and sets the value only if
   `ckt->CKTsenInfo` exists, which only a build with `--enable-sense2`
   makes. The writer hands over a value of its own stack that it has not
   set to anything. The other devices with such a value were not read.

## Acceptance Criteria

1. Each deck of the Summary ends with status 0 on the batch route, ASCII
   and binary, and on `ngspice -p` into a plot; valgrind has no error for
   them.
2. Every row of every rawfile has one value for each variable of its
   header, and `load` reads the file.
3. A value that the writer cannot hold in the plot or file of the
   analysis is treated like a name that the circuit does not have: one
   warning that names it, and zeros. A flag is written as 0 or 1, as an
   integer is.
4. A complex value that the device does not set is written as zeros or
   refused as in 3, the same in every run.
5. The rawfiles and plots of saved real, integer and CIDER complex
   values, and of runs without a saved device value, are byte for byte
   what they were.
6. Committed tests in `tests/regression/pipe` and
   `tests/regression/exitstatus` hold 1 to 4.

## Resolution

None yet.

## Also Met, Not Looked Into

- `RESask()` builds an error text with `tprintf()` every time a current
  of a resistor is asked for in an ac analysis (`resask.c:140`). With a
  saved `@r1[i]` that is once per frequency point. Who frees the text was
  not checked.
