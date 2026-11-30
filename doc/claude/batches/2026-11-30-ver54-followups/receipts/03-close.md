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
