# Receipt 02: the commits, one by one

Every test was written before the code it tests, and each new test was run
against the `ver_53` binary (`/home/analog/dev/ngspice-ver_53/build-ver_53/src/ngspice`)
with the driver of its directory: all of them fail there but
`print-all-precision.cir`, which is a test of something that already works.
The logs are `build-ver_54/claude-check-c<n>-*.log`.

| # | commit | new tests | fail on `ver_53` | checked at the commit |
|---|--------|-----------|------------------|-----------------------|
| 1 | `d45a63824` | `pipeserver`: `serve-basic`, `serve-eof`, `serve-errors`, `serve-circuit`, `serve-fatal`, `serve-watch`, `pipe-noterm`; `opserver`: `endreply-count`, `reset-keeps-circuit` | 9 of 9 | opserver 2, pipeserver 7, lint 2, case 124, model 9, exitstatus 23, misc 54 PASS; pipe 32 PASS, 1 FAIL (the known one), with `DISPLAY` unset |
| 2 | `5d02ce9ee` | `alter-rebin-scale` | 1 of 1 | opserver 3, pipeserver 7, lint 2, case 124, casedist 36, model 9 PASS |
| 3 | `34d62385d` | `circbyline-include-case` | 1 of 1 | opserver 4, pipeserver 7, lint 2, parser 5, lib-processing 7 PASS |
| 4 | `6dd4d08aa` | `savedeck-loaddeck`, `capability-variables`, `serve-savedeck` | 3 of 3 | opserver 6, pipeserver 8, lint 2 PASS |
| 5 | `47d3a5a9a` | `opvmax` | 1 of 1 | the whole suite: 498 PASS, 1 FAIL |
| 6 | `7225a9294` | `option-in-script` | 1 of 1 | opserver 9 (with the deck of row 7), pipeserver 8, lint 2 PASS |
| 7 | `a4de6dd2f` | `print-all-precision` | passes there | opserver 9 PASS |
| 8 | `1a2fc9851` | - (docs) | - | - |
| 9 | `bdf5a4a22` | - | - | pipeserver 8, opserver 9 PASS; by hand, receipt 03 |

## The whole suite, as it grew

`env -u DISPLAY make -k check` in `build-ver_54`:

| state | log | PASS | FAIL |
|-------|-----|------|------|
| baseline | `claude-check-00-baseline.log` | 451 | 33 (all of `tests/regression/pipe`) |
| rows 1 to 3, without the variable `rebin_version` of row 2 | `claude-check-02-full.log` | 494 | 1 |
| row 5, without rows 6 and 7 | `claude-check-c5-full.log` | 498 | 1 |
| row 9 | `claude-check-final.log` | 500 | 1 |

The one FAIL is `resource-keyword-case.cmd` each time. The step from 451 to
494 is the 32 command files of `tests/regression/pipe` that now run without
a `DISPLAY`, and 11 new tests.

The first commit message gives the counts of the directories that were run
at that commit, and names the whole-suite run of the second line above; the
state of that run differs from row 3 by one variable in `cpitf.c`.

## How the first three commits were cut

The code of rows 1 to 3 was written and tested as one change and then cut
into three commits. For rows 1 and 2 the files of the later rows were put
back to their state without them (`device.c`, `spiceif.c`, `inpgmod.c`,
`inpdefs.h`, the stubs of `main.c`, two lines of `fteext.h`, one function
of `inpcom.c`), the tree was built, and the directories of the table were
run, before the commit was made.
