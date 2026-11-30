# Batch ledger: upstream on ver_54, the library reader and fifteen fixes (2026-11-29)

**Branch** `ver_54`, worktree `/home/analog/dev/ngspice-ver_54`, from
`3f829fdee`. **Upstream** `refs/upstream/pre-master-48` at `8077acf20`.
**Triage:** `../2026-11-29-upstream-triage/receipts/01-triage.md`.
**Trigger:** the owner, on the triage's four questions: "proceed with 1
and 2". So: upstream's reader of library sections instead of the fork's
(section 1 of the triage), and the fifteen fixes of its section 3.
Sections 4 and 5 and the `binoutermax` default are not touched.

Rules: those of `../2026-11-02-ver52-upstream-pull/PLAN.md`. `git
cherry-pick -x`, upstream's order; a clean pick keeps its message and has
no trailer; a pick resolved by hand says what was resolved and has it.

## Items

| # | group | commits | outcome | make -k check | receipt |
|---|---|---|---|---|---|
| 00 | baseline | - | the binary of `e56d981b2`; `measure/` equals the close of `ver_52` in every value | 501 PASS, 1 FAIL | `receipts/03-close.md` |
| 01 | the reader of library sections | `519bc0e85` revert of `e56d981b2`; `c88a3e391` upstream's `3d4bf79ab`; `6903f529a` the fork's test back; `a72e47bc2` fix of a defect of upstream's reader; `9a06e9712` lint | landed. The case `e56d981b2` broke loads again. One defect of upstream's commit found and fixed: a section line with a comment behind the name | 502, 2 (lint, then marked) | `receipts/01-lib-section.md` |
| 02 | fifteen fixes | 15 picks, 10 clean and 5 by hand; `4b2be9655`, `8f7f94605` two tests of the fork; `291b72566` lint | landed, none dropped | 506, 2 (lint, then marked) | `receipts/02-fixes.md` |
| 03 | close | `f40712dee`: spec, NEWS, ledgers, receipts, the decks | 507 PASS, 1 FAIL (the known one); `measure/` 0 values changed; shared library 45 of 45; the xschem request's `repro.sh` as expected | 507, 1 | `receipts/03-close.md` |
| 04 | review of the fork-written code, and its fix round | `87bbc6d92` | an independent reviewer found two defects in the hand resolution of `faf926c6f`, none in the other four commits it read. Both fixed, with two tests. One of them was a regression against `ver_53` that the pick had brought, upstream's own | **509 PASS, 1 FAIL** | `receipts/02-fixes.md`, "Review, and the fix round" |
| 05 | final close | this commit | the gates again at `87bbc6d92`: `measure/` 0 values changed; shared library 45 of 45; `repro.sh` as expected | 509, 1 | `receipts/03-close.md` |

26 commits on `3f829fdee`: 16 picks, 8 of the fork with code or tests, and
two of documents.

## Driver's calls

- **`e56d981b2` is reverted, not rewritten.** It was pushed.
- **The comment fix (`a72e47bc2`) is a change of the fork to upstream's
  reader.** Without it a library whose section line carries a comment
  loads on `ver_53` and stops on `ver_54`. Six lines, in the one place
  where the reader tests a line.
- **gf180 stays slower** (0.12 s where 0.02 s) rather than change
  upstream's reader a second time. The way to get it back is in
  `doc/claude/specs/lib-section-includes.md` section 5.
- **`faf926c6f` on the fork's two-pass pruner:** with `wnflag` on a MOS
  line the two widths are followed apart, so that a size on the top edge
  of the bin table keeps its card. Receipt 02.
- **Two tests written for picks that came without one** (`wnflag`, the
  diode area), none for the endless loop of `logicexp.c`: a test that does
  not end is worse in `make check` than no test.
- **The two lint reports are marked on the line**, in commits of their
  own; the baseline is not touched.
- **The review's first finding is fixed without leaving upstream's design**
  (an `.option wnflag` becomes a variable of the session): the pruner
  reads that variable and no longer the options of the circuit loaded
  before. Whether the option should stay a variable at all is question 1
  below.

## Waiting on the owner

1. **`.option wnflag` now stays set for the decks after it** (hs modes
   only; receipt 02, "Found, not fixed" 2). New with `faf926c6f`, upstream's
   design, the same as `.option scale` has always done. Accept it, or have
   the fork scope both options to their deck.
2. **The defect of upstream's reader** (a comment behind a section name)
   is at upstream's tip. Whether to report it there, with
   `tests/regression/lib-processing/secinc-2.cir` as the deck.
3. **`alter` of w or l does not see `wnflag` on the device's own line**
   (receipt 02, "Found, not fixed" 1). In `ver_54`'s `alter` since
   `5d02ce9ee`, not from this batch.
4. **A subcircuit whose first card is a binned `.model` that is dropped
   ends ngspice with a segmentation fault** under hs and spe (receipt 02,
   "Found, not fixed" 4). On `ver_53` and on upstream as well; found by the
   reviewer; a few lines to fix, with a test. In the pipe server it ends
   the server.
5. Still open from the triage: its section 4 (by need), and the
   `binoutermax` default.
6. Nothing is pushed.

### Answered 2026-11-30

The owner answered all six; `../2026-11-30-ver54-followups/LEDGER.md` has
the answers and what was done.

1. Accepted as upstream has it. No change.
2. Report it: a text with a patch is written, not posted
   (`../2026-11-30-ver54-followups/upstream/SUBMIT.md`).
3. Left recorded. No change.
4. Fixed, `351c6cd49`. On the fork the fault needs a subcircuit with no
   parameter; on upstream's tip a valid deck reaches it. Receipt 01 of
   that batch.
5. Section 4: none for now. `binoutermax`: the fork's rule stays.
6. Pushed 2026-11-30, `origin/ver_54` at `dc39ce693`.

## Scratch

`/home/analog/dev/scratch/upstream-pm48` (plain upstream, built) and
`/home/analog/dev/scratch/ver54-pulltest` are still there; the first was
used here to compare, the second is no longer needed.

*2026-11-30:* `ver54-pulltest` is removed, on the owner's answer.
