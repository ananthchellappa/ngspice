# Issue: Array Parameters of a Verilog-A Model: Wrong Cards and Commands That Are Still Accepted

## Status

Open. Filed 2026-12-12 on branch `ver_55`. Met on 2026-12-12 by the two
checkers of `913cc9b83` (an instance parameter array takes its values in
brackets) and run again by hand the same day with the binary built from
`9f4e21bbc` plus the fix named under Resolution. All of it is older than
`913cc9b83`; items 4 and 6 are forms that only that commit made readable.

## Summary

The decks use the modules of `tests/osdi`: `vecparam.va` (model arrays
`c` of four reals and `n` of three integers, the integer `im`; instance
array `k` of two reals, the integer `ii`) and `vecone.va` (instance array
`a` and model array `b` of one real each). The module prints its values at
the first point of a transient.

| no. | card or command | what happens |
| --- | --- | --- |
| 1 | `alter nsa k = [ 1 2 3 ]`, three values for an array of two | no message; `k` keeps its values `0.5 4` |
| 2 | `.model ms vecparam ... im=[4]`, brackets around a parameter that is no array | `Warning: ... unrecognized parameter ([4]) - ignored`, and `im` is 0: neither the 4 of the card nor the 7 the module has as its default |
| 3 | `k=[0.5 4` on an instance line, `a=[5` on a model card: a bracket that is not closed | read as `k=[0.5 4]` and `a=[5]`; `listing e` shows the card with the bracket closed |
| 4 | `.model mo vecone a=5 6`, two values for an array of one element of the instance | `a` is 5; the 6 is dropped without a word. On an instance line the same is refused: `array parameter a takes 1 value, 2 given` |
| 5 | `.model ms vecparam c=<1 2 3 4> ...` | refused, which is right, with `array parameter c takes 4 values in brackets, c=[v1 v2 ...]: 0 given without brackets`: the count 0 does not fit what was written |
| 6 | on a model card `k=[2 , , 3]`; `k=[2 3] 9`; `k=[2 3 ]]` | all three are read as `2 3`: the second comma and the 9 are dropped without a word, the second bracket draws `unrecognized parameter (])` |
| 7 | `.model m vecone b=5`, the one value of a model array without brackets | refused with a message that names the brackets, while `a=5` for the instance array of one element is read: by design of `913cc9b83` (a model array without brackets was never read right), but uneven |
| 8 | `show nst` and `showmod nst` before the first analysis, on an instance whose module has an array of strings without a value on the card (a scratch module; a single string parameter was not tried) | `(null)` for each text; the texts of the module's defaults after the first analysis. Beside it `_mfactor` and `m` are listed as 0 before the first analysis and as 1 after it |
| 9 | any model card with a model array, `c=[1 2 3 4] n=[5 6 7]` | valgrind: `32 bytes in 1 blocks` and `12 bytes in 1 blocks are definitely lost`, allocated through `realloc`: by size and allocator the two vectors that `INPgetValue()` made for the card |

None of them ends ngspice. Items 1, 2 and 4 leave a circuit that simulates
with other values than the user wrote, without an error.

A saved array (`.save @nsa[k]`) is not in this list: it belongs to issue
0092 (a number that means nothing in every row, and 16 bytes lost per
row).

## Impact

A user who gives an array the wrong number of values with `alter`, or
puts brackets around a single value on a model card, gets a simulation of
the old or a zero value. Item 2 is the more likely now that brackets are a
documented form for arrays. Items 3 and 6 accept what a stricter reader
would refuse; no deck is known to rely on them.

## Root Cause

1. `if_setparam()` (`src/frontend/spiceif.c`) calls `doset()` and drops
   its result. `OSDIparam()` does refuse the value (`E_PARMVAL`, the
   count differs from `OsdiParamOpvar.len`), and nobody reports it. The
   same holds for every device and every value that a device refuses.
2. `create_model()` (`src/spicelib/parser/inpgmod.c`) reads the value of
   an integer or real model parameter with `INPgetValue()`. By what is
   printed it finds no number in `[4]`, the parameter gets 0, and the
   word stays on the card and is then reported as a parameter that is
   not known. Not stepped through.
3. `inp_fix_param_values()` (`src/frontend/inpcom.c`) puts braces around
   the elements of `[...]` and writes the closing bracket itself, also
   when the card had none. `INPgetOsdiArray()` (`inp2n.c`) takes the end
   of the card for the end of an array whose bracket is not closed.
4. and 6. `create_model()` skips a word of a model card that is no
   parameter name when the word is a number ("want only the parameter
   names in output - not the values"). That is how every model card is
   read, not only one of a Verilog-A model.
5. The reader without brackets stops at the first word that is no
   number, here `<1`, before it has counted a value (by reading
   `INPgetOsdiArray()`, not stepped through).
8. `printvals()` (`src/frontend/device.c`) hands a string to `%s`
   without a check; the GNU C library prints `(null)` for a null
   pointer, others need not. A Verilog-A model sets the defaults of its
   parameters in its setup, which the first analysis runs.
9. `create_model()` does not free the vector behind `setModelParm()`,
   which copies the values.

## Acceptance Criteria

1. `alter` and `altermod` report a value that the device refuses, with
   the name of the device and of the parameter, and the circuit keeps
   its values. For an array of a Verilog-A model the message says how
   many values the array takes.
2. A single value in brackets on a model card is either read as that
   value or refused with a message that names the parameter; it is not
   read as 0.
3. A bracket that is not closed is refused with a message that names the
   card, on a model card and on an instance line, for a Verilog-A model
   and for a code model.
4. `a=5 6` on a model card for an array of one element is refused as it
   is on an instance line. Whether a stray number on a model card of
   another device stays silent is a separate decision.
5. The message for `c=<1 2 3 4>` does not name a count of 0.
6. `show` prints an empty field or a dash for a text that has no value
   yet, on every C library.
7. valgrind shows no block lost for a model card with arrays.
8. Each of these has a test in `tests/osdi` that fails before the change.

## Resolution

Open, with one exception. The reader of item 3 looked one character past
the end of a card whose bracket is not closed: `end_of_str + 1` behind a
loop that had stopped at the end of the string, in the branch for `[` and
in the one for `<`. What it read there was appended to the card, so that
such a card could come out as `a=[5] q ...` with a warning for `q`. Both
branches now stop at the end of the card (the commit that adds this
file). valgrind showed `Invalid read of size 1 ... 0 bytes after a block`
for `.model mu vecone a=[5` and for `nk sc sn sk si mk k=[0.5 4` before
the change and nothing after it. `make check` runs neither valgrind nor a
sanitizer, and what lies behind the card depends on the heap, so no test
of the suite holds it.

Fixed on the way and not part of this issue: reading an array back
(`print @nsa[k]`, `show`, `showmod`) ended ngspice with a segmentation
fault (`db50b748c`), and `showmod all` on a coupled-line model with a
double free (`b2df164a7`).
