# Ledger: what the xschem OP Analyzer asked of ngspice, on ver_54 (2026-11-29)

**What:** the requests of `/home/analog/ngreq_opserver` (five requests and
four smaller items, written by the xschem session for a window that keeps
one ngspice running and solves one device again at every change), built on
a new branch `ver_54` off `ver_53` at `82dcfe84e`. A copy of that folder as
it stood when this ledger was written, with the response, is in
`doc/claude/feedback/xschem_opserver/`.

The features as built are specified in `doc/claude/specs/pipe-server.md`,
`saved-deck.md`, `alter-rebin.md`, `opvmax.md` and
`lib-section-includes.md`.

**Build:** `build-ver_54/`, `../configure --prefix=$PWD/stage
--with-readline=yes --enable-pss --enable-cider` (the flags of
`build-ver_53`). The shared library: `build-ver_54-shared/`, `../configure
--prefix=$PWD/stage --with-ngshared --enable-pss --enable-cider`.

## Rows

| # | request | commit | what | receipt |
|---|---------|--------|------|---------|
| 00 | - | `82dcfe84e` | baseline: 451 PASS, 33 FAIL with `DISPLAY` unset, all 33 in `tests/regression/pipe`; 483 PASS and 1 FAIL with that directory under a virtual X server. The request's `repro.sh` gives every verdict of its `expected_today.txt` | receipts/01-baseline.md |
| 01 | 1, 2 | `d45a63824` | `ngspice --pipe-server`; `endreply`; the guard of a circuit load; `reset` builds before it removes; `-p` without a terminal and a display no longer crashes; 9 new tests and the driver `tests/bin/check_server.sh` | receipts/02-commits.md |
| 02 | 5 | `5d02ce9ee` | `alter` of `w` or `l`: both sizes in the unit of the deck, `nf`, the parent model name, refusal when no bin fits, a warning for a device of a subcircuit; `rebin_version`; 1 new test | receipts/02-commits.md |
| 03 | item 7 | `34d62385d` | `circbyline .include` and `.lib` keep their case in a `.control` section; 1 new test | receipts/02-commits.md |
| 04 | 3 | `6dd4d08aa` | `savedeck`, `loaddeck`; the list of the files of each read; `savedeck_version`, `safereset_version`; 3 new tests | receipts/02-commits.md |
| 05 | item 6 | `47d3a5a9a` | an interrupt ends an operating point; the smallest step of the transient op in an op job; `.option opvmax`; `opvmax_version`; 1 new test | receipts/02-commits.md |
| 06 | item 9 | `7225a9294` | an `option` line of a sourced file acts on the loaded circuit; 1 new test | receipts/02-commits.md |
| 07 | 4 | `a4de6dd2f` | no code: 1 test keeps `print @dev[all]` and `csnumprec` | receipts/02-commits.md |
| 08 | - | `1a2fc9851` | the four specs, NEWS, the header in the Visual Studio projects | (the files) |
| 09 | 1 | `bdf5a4a22` | the pipe server ignores an interrupt between two commands | receipts/03-final.md |
| 10 | 3 | `a1e976e60` | the build that `loaddeck` checks also holds the size and time of the program file; `ngSpice_Reset` clears the state of a load that was given up; the watch test holds its input for 8 s, not 20 | receipts/03-final.md |
| 11 | - | this commit | this ledger, the receipts, the copy of the request and the response. Final check at row 10: **500 PASS, 1 FAIL** with `DISPLAY` unset (`resource-keyword-case.cmd`, as before), 17 of the PASS new; the shared library: 45 of 45 checks; the request's `repro.sh`: 13 FIXED | receipts/03-final.md |

| 12 | - | this commit | the reply of the xschem session after its own run on a copy of the binary of row 10 (same md5): its `repro.sh` gives the verdicts of `expected_ver54.txt`, its suites pass on the old path and on the new one, nothing is asked. It uses the pipe server, `endreply`, `savedeck`/`loaddeck` and the safe `reset`; it does not use the interrupt or `opvmax` yet. The figures are that session's | `doc/claude/feedback/xschem_opserver/REPLY.md` |

| 13 | item 10 | `e56d981b2` | `.lib <file> <section>` reads the `.include` files of the sections that are taken, not of every section of the library file: one sky130 corner in 0.13 s and 28 MB, where it took 2.5 s and 331 MB; 1 new test; `doc/claude/specs/lib-section-includes.md` | receipts/04-item-10.md |
| 14 | - | this commit | the request as it stands with item 10, the response with its answer, receipt 04. Final check at row 13: **501 PASS, 1 FAIL** with `DISPLAY` unset; the shared library: 45 of 45 checks; the request's `repro.sh`: 13 FIXED | receipts/04-item-10.md |

Row 11 names the commit it is part of, `dbe9f7f0f`; row 12 is `645ff6aa0`.
Item 10 was added to the request by the xschem session after row 12.

**Row 13 was replaced on the same day.** Upstream has its own commit for
item 10 (`3d4bf79ab`), and `e56d981b2` stopped on a library shape that
upstream's reads. `e56d981b2` is reverted (`519bc0e85`) and upstream's is
picked (`c88a3e391`), with one fix of the fork on top (`a72e47bc2`):
`../2026-11-29-ver54-upstream-pull/`, receipt 01. The figures of row 13
for sky130 hold; `doc/claude/specs/lib-section-includes.md` is written
again for the reader that is in the tree, and receipt 04 here describes
the reader that is gone.

Item 8 of the request (a native goal seek) is not done: the request's
README says it needs nothing.

## Identity lint

No entry was added to `tests/lint/identity.baseline`; the lint reports 264
comparisons and the baseline matches. Six comparisons of two runtime strings
are new, each marked on the line above it:

- `case-lint: neither`: two paths of the file system in `note_read_file()`
  (`inpcom.c`); two names of files for a message, twice, in `com_savedeck()`
  (`inp.c`); two texts that name a build in `com_loaddeck()`.
- `case-lint: keyword`: two values of `ngbehavior`, two names of a case
  mode, and the last line of the format, in `com_loaddeck()`.

## Decisions that the request left open

1. **A new flag, not a change of `-p`.** The request offered both. `-p`
   means "treat the pipe as a terminal" and front ends wait for its prompt;
   it only lost its crash. The flag is `--pipe-server`, not the `--serve` of
   the request, which `getopt_long` takes for `--server` on an older binary.
2. **`reset` keeps the old circuit**, the better of the two variants the
   request names, by building the new one first. The cost is the memory of
   two circuits during a reset.
3. **A failed load changes nothing only where that was asked:** `reset` and
   `loaddeck` in every mode, and every deck the pipe server loads. `source`
   outside the server still leaves a circuit with no ckt as the current one.
4. **A fatal error is trapped only outside an analysis.** Inside one the
   process still ends.
5. **The owner is watched by the reader of the standard output**, not by
   the standard input, whose end cannot be told from a script piped in.
6. **`loaddeck` checks the build**, as the xschem session asked: every
   saved deck is refused after ngspice is built again, and also after the
   binary is copied (the date of a build is set by `configure`, so the file
   of the program is part of the build on Linux).
7. **`opvmax` is an option of the deck.** Given with the `option` command
   it does not live through a `reset`, like every option given that way.

## Open

- `gillespie_src()` (`cktop.c`) ends with `CKTdiagGmin = CKTgmin`, so after
  an operating point that needed source stepping a conductance of gmin
  stays on every node for the rest of the session; the gmin methods leave
  `CKTgshunt` there. Seen while writing `opvmax.cir` (1e12 ohm read as
  5e11); the test uses values it cannot disturb. Not changed: it would move
  the numbers of every circuit that needs source stepping.
- The second forced-current case of the request (20 mA) still does not end
  by itself without `opvmax`; `opvmax.md` section 3.
- A fatal error inside an analysis ends the pipe server.
- No test in `make check` sends a signal. The interrupt of an operating
  point and of an idle server were tried by hand (receipt 03).
- The commands that a `.control` section runs before the parse
  (`pre_osdi`) are not in a saved deck.
- `spinit` and `.spiceinit` are not among the files a saved deck checks.
- `CLAUDE.md` and `AGENTS.md` do not mention `tests/regression/opserver`,
  `tests/regression/pipeserver` or `tests/bin/check_server.sh`; left to the
  owner, as the stb batch left its directories. *2026-11-30:* the owner
  asked for it; done in `9d1e57ef1`.
- Nothing was pushed.
