# Receipt 03: the gates at the close

Code at `291b72566`, the last commit that touches `src/` or `tests/`.
Build `build-ver_54/` (`../configure --prefix=$PWD/stage
--with-readline=yes --enable-pss --enable-cider`), built and installed
after that commit. All heavy commands through `ngheavy`, `-j4`. No exit
137.

## make check

`env -u DISPLAY make -k check`, three runs:

| at | PASS | FAIL | the FAILs |
|---|---|---|---|
| `e56d981b2`, the baseline (opserver receipt 04) | 501 | 1 | `resource-keyword-case.cmd` |
| `a72e47bc2`, after group 01 | 502 | 2 | that one, and `identity.lint` (`find_lib()`; marked in `9a06e9712`) |
| `7cc6eba3b`, after the last pick | 506 | 2 | that one, and `identity.lint` (`dev.c`; marked in `291b72566`) |
| `291b72566`, final | **507** | **1** | `resource-keyword-case.cmd` |

0 SKIP in the final run. The one FAIL is the known one: the test needs
the owner's uncommitted edit (`2026-11-02-ver52-upstream-pull/LEDGER.md`).

Six tests are new, all PASS: `ex4a.cir`, `version-string-1.cir`,
`codemodel-after-circuit.cir` (upstream's), `secinc-2.cir`,
`binning-wnflag.cir`, `diode-area.cir` (the fork's). `secinc-1.cir` was
there at the baseline. Between the second and the third run the only
changes of a verdict are the four tests added and, in the final run,
`identity.lint`.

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
| the final build, `291b72566` | after group 01 | 0 |

`mc_r` and `mc_sky130` `identical_to_ref = yes` in every run: the draws
are bit for bit those of `/usr/bin/ngspice` 45.2. The draw logs are
unchanged. The outputs are not in the tree.

## The shared library

`build-ver_54-shared/` built and installed again; the client of opserver
receipt 03: **45 of 45 checks pass**.

## The request of the xschem session

`/home/analog/ngreq_opserver/repro/repro.sh` on the final binary: the 21
verdicts are those of `expected_ver54.txt` (13 FIXED, 6 REPRODUCED, 2 NOT
REPRODUCED); the text differs only in the times. F3a: `full .lib 0.11 s,
28 MB; the deck written by savedeck loads in 0.01 s, 20 MB`.

The IHP deck of that session with its OSDI model: output identical to its
run on the binary of `e56d981b2` (receipt 02, "OSDI").

## Not done

- Nothing was pushed. `origin/ver_54` is at `e91ed4fe8`.
- The 15 commits of section 4 of the triage (XSPICE event fixes,
  `osdi_bind`, JUNCAP2, the KLU update, `itl4`, comment cards) and the
  `binoutermax` default are not touched.
