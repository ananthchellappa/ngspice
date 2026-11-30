# Receipt 03: the gates at the close

Code at `5bcdd9027`, the last commit that touches `src/` or `tests/`.
Build `build-ver_54/` (`../configure --prefix=$PWD/stage
--with-readline=yes --enable-pss --enable-cider`), built and installed
from that code. All heavy commands through `ngheavy`, `-j4`. No exit 137.

The gates were run twice: on the first pair of fixes, and again on the
pair that replaced it after the review (receipt 01, section 3). Both are
below; the second run is the one that counts.

## make check

`env -u DISPLAY make -k check`:

| at | PASS | FAIL | the FAIL |
|---|---|---|---|
| `87bbc6d92`, the close of the upstream pull | 509 | 1 | `resource-keyword-case.cmd` |
| the first pair (`d7dbd02a3`, taken back) | 511 | 1 | `resource-keyword-case.cmd` |
| `5bcdd9027`, final | **512** | **1** | `resource-keyword-case.cmd` |

0 SKIP. The three tests added are `binning-model-first.cir`,
`serve-fatal-binmodel.srv` and `secinc-3.cir`, all PASS; no other verdict
changed. No existing `.out` was changed. `tests/lint/identity.baseline`
was not touched and `identity.lint` passes.

## measure

`../../2026-11-02-ver52-upstream-pull/measure/run.sh`, 13 sky130 decks,
compared with `compare.sh` at 1e-9 against the run at `87bbc6d92`:

| build | run | values changed | messages |
|---|---|---|---|
| first pair | 1 | 0 | 4 lines of `sens.txt`: two lines of the standard error and the standard output came out glued together, a different pair than in the reference run. Every line of `sens.txt` that is not a message is identical |
| first pair | 2, 3 | 0 | 0 |
| final | 1 | 0 | 0 |

The same binary gave the three runs of the first pair, so the glued lines
are how two streams happened to arrive, not a change. The close of the
upstream pull saw the same in its baseline. `mc_r` and `mc_sky130`
`identical_to_ref = yes` in every run: the draws are bit for bit those of
`/usr/bin/ngspice` 45.2.

## The shared library

`build-ver_54-shared/` built and installed again, for each pair; the
client of opserver receipt 03: **45 of 45 checks pass**, both times.

## The request of the xschem session

`/home/analog/ngreq_opserver/repro/repro.sh` on each build: the 21
verdicts are those of `expected_ver54.txt` (13 FIXED, 6 REPRODUCED, 2 NOT
REPRODUCED).

The final binary: `build-ver_54/src/ngspice`, md5
`eae9fcead86bef84b7cfc6504dd5880e`. A deck saved by `savedeck` with an
earlier build is refused by this one, as after every build.

## Upstream, for the two reports

Plain upstream `8077acf20` in `/home/analog/dev/scratch/upstream-pm48`,
`env -u DISPLAY make -k check`:

| build | PASS | FAIL |
|---|---|---|
| plain | 79 | 1, `alter-1.cmd` |
| with both patches | 81 | 1, `alter-1.cmd` |

The two runs differ in `ex5a.cir` and `binning-wnflag-session.cir`, the
tests the patches add. Neither patch was run alone through `make check`;
the first was built alone and its deck run, the second on top of it. On
plain upstream both new tests fail: `Undefined parameter [rc1]`, and
`could not find a valid modelname` in both sequences. `8077acf20` is the
tip of `pre-master-48` by `git ls-remote` on 2026-11-30. The worktree is
at `8077acf20` again and its build is plain upstream.

The message of patch 1 was reworded after the review with `git
commit-tree` on the same tree; the code of the patch is what was built
and tested.

## Not done

- The commits of this batch are not pushed. `origin/ver_54` is at
  `dc39ce693`.
- Nothing was posted upstream.
- The proposal of receipt 02 is not written as code.
- The second pair of fixes was not reviewed by a second reader.

# The second round: gates at `ec05742ed`

Everything above is the state that was pushed as `8c8b56284`. The owner's
second round of answers added one commit to `src/` and `tests/`,
`ec05742ed`, the option card (receipt 04). The gates again, on the build
of that commit (md5 `2db9865d83429f45c729372fc82f0250`). The build was
made from the working tree before the commit; comments in three test
decks were reworded after it and no source file was.

| gate | result |
|---|---|
| `env -u DISPLAY make -k check` | **525 PASS, 1 FAIL** (`resource-keyword-case.cmd`), 0 SKIP. 512 before; the thirteen new option-card tests are the difference. `identity.lint` PASS, the baseline is not touched. No existing `.out` was changed |
| measure, 13 sky130 decks, against the run at `87bbc6d92` | two runs, 0 values changed in both; `mc_r` and `mc_sky130` identical to 45.2 |
| the shared library, the client of opserver receipt 03 | 45 of 45 checks pass |
| `repro.sh` of the xschem request | the 21 verdicts of `expected_ver54.txt` |

The same four gates were also run on the first, the second and the third
form of the change (518, 522 and 522 PASS, 1 FAIL each, the others as
here), each of which the review or my own reading then found wanting. A
green suite did not show any of the four defects: the suite had no deck
of those shapes. It has now.

## Upstream, the third report

Plain upstream `8077acf20`, `env -u DISPLAY make -k check`: 79 PASS, 1
FAIL (`alter-1.cmd`). With patch 3 alone: **80 PASS, 1 FAIL**, the one
more being `binning-model-first.cir`. That run was made twice, with the
first form of the patch's test (four cases) and with the final one
(three cases), the same counts both times. On the patched build: the
deck of the report loads on `x1:card.1`; the deck of the older form says
`Mismatch: 0 formal but 3 actual params`, status 1; the same with `m=`
loads. On plain upstream the test deck and the deck of the report end
with status 139.

Patch 3 after patch 2 does not apply as it is (`tests/regression/model/
Makefile.am`, one line); tried in a scratch worktree, which is removed.
The worktree `upstream-pm48` is at `8077acf20` and its build is plain
upstream again (the deck of report 3 ends it with status 139).

## Not done, second round

- `ec05742ed` and the documents of the second round are not pushed.
  `origin/ver_54` is at `8c8b56284`.
- Nothing was posted upstream.
- The text behind a `$` in a file that a command file includes: left
  recorded, on the owner's answer.

