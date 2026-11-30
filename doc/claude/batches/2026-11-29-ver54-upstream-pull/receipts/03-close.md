# Receipt 03: the gates at the close

Code at `87bbc6d92`, the last commit that touches `src/` or `tests/`: the
fix round after the review (receipt 02). The gates were run at
`291b72566` first and then again at `87bbc6d92`; both are below.
Build `build-ver_54/` (`../configure --prefix=$PWD/stage
--with-readline=yes --enable-pss --enable-cider`), built and installed
after that commit. All heavy commands through `ngheavy`, `-j4`. No exit
137.

## make check

`env -u DISPLAY make -k check`, four runs:

| at | PASS | FAIL | the FAILs |
|---|---|---|---|
| `e56d981b2`, the baseline (opserver receipt 04) | 501 | 1 | `resource-keyword-case.cmd` |
| `a72e47bc2`, after group 01 | 502 | 2 | that one, and `identity.lint` (`find_lib()`; marked in `9a06e9712`) |
| `7cc6eba3b`, after the last pick | 506 | 2 | that one, and `identity.lint` (`dev.c`; marked in `291b72566`) |
| `291b72566`, before the review | 507 | 1 | `resource-keyword-case.cmd` |
| `87bbc6d92`, final | **509** | **1** | `resource-keyword-case.cmd` |

0 SKIP in the final run. The one FAIL is the known one: the test needs
the owner's uncommitted edit (`2026-11-02-ver52-upstream-pull/LEDGER.md`).

Eight tests are new, all PASS: `ex4a.cir`, `version-string-1.cir`,
`codemodel-after-circuit.cir` (upstream's), `secinc-2.cir`,
`binning-wnflag.cir`, `diode-area.cir`, `binning-wnflag-session.cir`,
`binning-wnflag-case.cir` (the fork's). `secinc-1.cir` was there at the
baseline. From run to run the only changes of a verdict are the tests
added and `identity.lint`.

No existing `.out` was changed. `tests/lint/identity.baseline` was not
touched; the lint reports 264 comparisons and the baseline matches.

## measure

`../../2026-11-02-ver52-upstream-pull/measure/run.sh` (13 sky130 decks:
operating points, ac, noise, sens, transient, Monte Carlo and the draw
log), compared with `compare.sh` at 1e-9:

| run | against | values changed |
|---|---|---|
| baseline, the binary of `e56d981b2` | `after-13` of the `ver_52` pull | 0; two messages (a line number, and two lines of the standard error and output that came out interleaved) |
| after group 01 | baseline | 0; one line number in a message |
| after the two `wnflag` picks | after group 01 | 0 |
| after the last pick | after group 01 | 0 |
| the build of `291b72566` | after group 01 | 0 |
| the final build, `87bbc6d92` | after group 01 | 0 |

`mc_r` and `mc_sky130` `identical_to_ref = yes` in every run: the draws
are bit for bit those of `/usr/bin/ngspice` 45.2. The draw logs are
unchanged. The outputs are not in the tree.

## The shared library

`build-ver_54-shared/` built and installed again, at `291b72566` and at
`87bbc6d92`; the client of opserver receipt 03: **45 of 45 checks pass**,
both times.

## The request of the xschem session

`/home/analog/ngreq_opserver/repro/repro.sh`, at `291b72566` and again on
the final binary: the 21 verdicts are those of `expected_ver54.txt` (13
FIXED, 6 REPRODUCED, 2 NOT REPRODUCED); the text differs only in the
times. F3a: `full .lib 0.11 s, 28 MB; the deck written by savedeck loads
in 0.01 s, 20 MB`, then `0.13 s, 28 MB` and `0.02 s, 21 MB`.

The IHP deck of that session with its OSDI model, on the final binary:
output identical to its run on the binary of `e56d981b2` (receipt 02,
"OSDI").

The final binary: `build-ver_54/src/ngspice`, md5 `01af0f8e5b98fb704af83268dbf70934`.

## Not done

- Nothing was pushed. `origin/ver_54` is at `e91ed4fe8`.
- The 15 commits of section 4 of the triage (XSPICE event fixes,
  `osdi_bind`, JUNCAP2, the KLU update, `itl4`, comment cards) and the
  `binoutermax` default are not touched.

*2026-11-30:* pushed on the owner's word, `origin/ver_54` at `dc39ce693`.
The receipt above stays as written.
