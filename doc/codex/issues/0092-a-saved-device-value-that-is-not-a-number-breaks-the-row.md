# Issue: A Saved Device Value That Is Not a Real Number Breaks the Row, or Ends ngspice

## Status

Fixed 2026-12-12 on branch `ver_55`, filed the same day. Met on
2026-12-11 by the implementer and the checker of `0bbd91d77` (a real
device value in a complex rawfile) and run again by hand on 2026-12-12
with the binary built from that commit. Older than that commit and not
changed by it. See Resolution, which also has the saved array, found
after this issue was filed.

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

The three points of the Root Cause were confirmed on the binary built
from `730a62795` before anything was changed. The change is in
`getSpecial()` (`src/frontend/outitf.c`), which the four writers of a
saved value of a device ask: `OUTpData()` for a rawfile, `OUTpD_memory()`
for a plot, `InterpFileAdd()` and `InterpPlotAdd()` for `option interp`.
The writers are not changed, and no ask routine of a device is. What
`getSpecial()` hands a writer is a real number, an integer or, in a run
whose rows are complex, a complex number:

- **A flag** is the integer 1 or 0 and is written as an integer is: one
  number in a real row, `(1, 0)` in a complex row.
- **A complex value in a run whose rows are real, a text, an array** and
  whatever else is no number are a real 0 in every row, with one warning
  on the standard error when the first row is written:

  ```
  Warning: @r1[sens_cplx] is saved as 0: a complex value in an analysis whose values are real
  Warning: @ns[tag] is saved as 0: a text, not a number
  Warning: @v1[pwl] is saved as 0: an array, not one number
  ```

  and, for a kind that none of these is,

  ```
  Warning: @f1[control] is saved as 0: not a number
  ```

  The value `control` of a current controlled source is such a kind: it
  names the source whose current controls it. The device is not asked
  for a refused value again in that run: `refused` in `dataDesc`
  (`outitf.h`).
- **The value is all zero before the device is asked**, so that an answer
  which sets nothing is 0: `@r1[sens_cplx]` is `(0, 0)` at every point of
  an ac analysis.
- `OUTpData: unsupported data type` is not reached by a saved value of a
  device any more. The arms are left as guards.

**The array** is not in the table of the Summary. A saved array, such as
`@v1[pwl]` or an array parameter of a Verilog-A instance, gave no message
and no short row: the mask in `getSpecial()` kept the bit "real" of "an
array of reals", so the writer took the first eight bytes of the
descriptor of the array, the number of its elements, for a real number
and wrote `2.96e-323` for the six numbers of a pwl. And a device makes a
copy of the array each time it is asked (`VSRCask()`,
`osdi_read_param()`), which the one who asked frees (`parmtolist()` in
`spiceif.c`, `free_if_vec()` in `device.c`): the writer asked at every
row and freed nothing. It now frees the copy of the first row and does
not ask again.

**Who owns a text.** A string parameter of a Verilog-A instance is
answered with the module's own pointer (`osdi_param_access()` in
`src/osdi/osdiparam.c` copies the pointer out of the data of the
instance), so the writer frees nothing. A code model answers with a copy
(`MIFask()`), which no one who asks frees; the writer asks once, so that
is one copy for a run.

The tests:

| criterion | test |
| --- | --- |
| 1, 2, 3, 4 | `tests/regression/pipe/rawfile-device-kinds.cmd`: an operating point and an ac analysis into memory, an ASCII and a binary rawfile, with a real value, a flag that is 1, a flag that is 0, `@r1[sens_cplx]`, `@v1[pwl]`, a name that the circuit lacks and a second real value; the lines and the bytes of the rows are counted, the files are loaded, and the six plots are compared with what each column has to hold and with the plot in memory. Ended with a segmentation fault at the first `run`. |
| 1, 3 | `tests/regression/exitstatus/rawfile-op-complex.cir`: `-b -r`, binary, `@r1[sens_cplx]` in `.op`: status 0 and the one warning. Was 134. |
| 2, 3 | `tests/regression/exitstatus/rawfile-device-flag.cir`: `-b -r`, ASCII, two flags in `.ac` and `.op`: the line of each flag in both plots and nothing on the standard error. Had 8 lines of `unsupported data type` and no such line in the file. |
| 2, 3 | `tests/regression/exitstatus/rawfile-device-instance.cir`: `-b -r`, ASCII, `@f1[control]` in `.op`: status 0, the one warning, and in the file the 0 with the resistance behind it. Had one line of `unsupported data type` and a row of two values for three variables. With the arm "not a number" changed to hand the value on as it is, this test fails and the other four pass. |
| 2, 3 | `tests/osdi/save-text-array.cmd`: the text `@ns[tag]` and the array `@nsa[k]` of Verilog-A instances in a transient into a rawfile, read back; each warning once for 59 rows. Had 354 lines where 413 are due. |

Criterion 5: the rawfiles, ASCII and binary, of `tests/general/rc.cir`,
`tests/general/rtlinv.cir`, `tests/filters/lowpass.cir`, of
`rawfile-ac-device.cir` and `rawfile-ac-device-cider.cir` with their
saves, of a transient with saved real and integer values, `@temp` and a
name that the circuit lacks, and of the same with `option interp`, and
the plots of the last four in memory, are byte for byte what the binary
before the change wrote, the `Date:` lines aside.

valgrind is not run by `make check`. With it, before the change:
`.save v(out) @v1[pwl] @r1[resistance]` in `.tran 1u 3u`, 66 rows, into
an ASCII rawfile lost 3,168 bytes in 66 blocks, one block for each row,
and used uninitialised values in 147 places. After it that run, the
binary operating point with `@r1[sens_cplx]`, and two sessions of
`ngspice -p` with the decks of the Summary, `option interp`, the text
and the array, into plots and files, have no invalid read or write, no
use of an uninitialised value, and no block that is lost while a row is
written. A session does lose blocks elsewhere, 216 bytes in 5 blocks
for the one with the Verilog-A instances; the binary before the change
loses the same five in that session with only real values saved.

**What changes besides.**

- With `option interp` a flag, a complex value and an array were written
  as what the stack held, 2000 behind a saved resistance of 2 kOhm. They
  follow the rule above.
- A real value that the device does not set, such as `@r1[sens_mag]`
  without a sensitivity analysis, is 0 and no longer what the stack
  held, `6.95e-310` in an operating point.
- An ac analysis in which only values of devices are saved, no voltage
  and no current, has real rows: its header says `Flags: real`. A complex
  value of a numerical device of CIDER is a 0 with the warning there. It
  was two numbers on a line of the ASCII file, and in the binary file its
  imaginary part stood in the column behind it. With a voltage or a
  current saved the rows are complex and the value is written as it was.
  The warning calls this an analysis whose values are real; it is the
  rows of that plot that are real. `fileInit()` and `plotInit()` take the
  rows for complex when a column that is no value of a device is complex.
  That is left as it is: with the rows of every ac analysis complex, a
  file that holds real values of devices alone would change its header
  to `Flags: complex`.

**Not changed.** A name that the circuit does not have is, in a plot in
memory, a vector without a value and without a warning; in a rawfile it
is one warning and zeros. A refused value is zeros and a warning in a
plot too, so the two differ in a plot and are alike in a file. The note
under "Also Met" stands.

## Also Met, Not Looked Into

- `RESask()` builds an error text with `tprintf()` every time a current
  of a resistor is asked for in an ac analysis (`resask.c:140`). With a
  saved `@r1[i]` that is once per frequency point. Who frees the text was
  not checked.
- A deck with two `.sens` cards ends a batch run with a signal:
  issue 0096. Met by the checker of this change in a probe without a
  saved value of a device; the same on the build before the change.
- The preprocessor of the code models declares an instance variable of
  the type `pointer` as a text (`write_pTable()` in
  `src/xspice/cmpp/writ_ifs.c`), and `MIFask()` answers a text with a
  copy that `MIFcopy()` makes of it (`src/xspice/mif/mifask.c`). A saved
  name of such a variable lets `MIFcopy()` read as a text what is none.
  The checker saved `@a2[table]` of the code model `xfer`: the warning
  "a text, not a number" and whole rows. The writer asked for it at every row and
  asks once in a run now.
