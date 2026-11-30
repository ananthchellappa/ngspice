# Batch ledger: the owner's answers of 2026-11-30 on ver_54

**Branch** `ver_54`, worktree `/home/analog/dev/ngspice-ver_54`, from
`dc39ce693`. **Trigger:** eleven open questions from the ledgers of
2026-11-29 were put to the owner on a page; the owner answered "Yes, push"
to the first and the other ten on the page, each with the recommended
option. This batch does what the answers ask.

## The answers

| # | question | answer | done as |
|---|---|---|---|
| 1 | push `ver_54` | yes | pushed 2026-11-30: `origin/ver_54` `e91ed4fe8` to `dc39ce693`, 27 commits. The commits of this batch are **not** pushed |
| 2 | the crash on a binned `.model` first in a subcircuit | fix it, with a test | item 01 |
| 3 | `.option wnflag` stays set for later decks | accept upstream's behaviour | no change. A client that wants the default back runs `unset wnflag` |
| 4 | `alter` of w or l and `wnflag` on the device line | leave it recorded | no change; receipt 02 of `../2026-11-29-ver54-upstream-pull/`, "Found, not fixed" 1 |
| 5 | reports for upstream | the comment behind a section name, and `wnflag` of the circuit loaded before | item 05 |
| 6 | optional upstream changes (triage section 4) | none for now | no change |
| 7 | a size on the outermost bin maximum | keep the fork's rule | no change |
| 8 | a section line with a comment on a library's first line | fix it, with a test | item 02 |
| 9 | upper-case `.OPTION` names under `casemode=preserve` | investigate, then propose | item 03; nothing changed in `src/` |
| 10 | pipe-server leftovers | the test directories in `CLAUDE.md` and `AGENTS.md` | item 04 |
| 11 | scratch worktrees | remove `ver54-pulltest`, keep `upstream-pm48` | item 06 |

## Items

| # | item | commits | outcome | receipt |
|---|---|---|---|---|
| 01 | pruner: the dropped card may be the first of the subcircuit | `351c6cd49` | fixed, with `model/binning-model-first.cir` and `pipeserver/serve-fatal-binmodel.srv`. On the fork it takes a subcircuit with no parameter: with `m=` on the instance line the deck loads now where it ended ngspice; without, the deck is in error and gets its message, and the pipe server lives. **On upstream's tip a valid deck reaches the fault** (the review) | `receipts/01-fixes.md` |
| 02 | a section on the first line of a library | `5bcdd9027` | fixed in `read_a_lib()`, with `lib-processing/secinc-3.cir`. A first, wider form changed how included files are read and was taken back | `receipts/01-fixes.md` |
| 03 | option names under `preserve` and `distinguish` | - | an option card in upper case can stop a deck (`SCALE`), be refused (`METHOD=GEAR`) or be silently without effect (`INTERP`, `WNFLAG`). Against rule 2 of the case-mode contract. Proposal: fold an option card and its continuation lines in every mode, in the reader | `receipts/02-option-names.md` |
| 04 | the guides | `9d1e57ef1` | `CLAUDE.md`, `AGENTS.md`: `tests/regression/pipeserver`, `opserver`, `tests/bin/check_server.sh` | - |
| 05 | two reports for upstream | - | texts, decks and two patches against `8077acf20`, each with a test; both patches built and run on plain upstream. Nothing posted | `upstream/SUBMIT.md` |
| 06 | scratch | - | `/home/analog/dev/scratch/ver54-pulltest` removed (`git worktree remove`): two trial commits that `519bc0e85` and `c88a3e391` replaced, and one stray file. `upstream-pm48` is at `8077acf20` again, plain, rebuilt | - |
| 07 | review, and the second pair of fixes | - | an independent reviewer read the first pair of fixes and the documents: three blocking findings, five minor, all taken. Both fixes were made again | `receipts/01-fixes.md` section 3 |
| 08 | close | this commit | gates at `5bcdd9027`, the last commit that touches `src/` or `tests/`: 512 PASS, 1 FAIL (the known one); `measure/` 0 values changed; shared library 45 of 45; `repro.sh` as expected | `receipts/03-close.md` |

## Driver's calls

- **Item 01 has two tests.** The decks that load are a `check.sh` test
  in `tests/regression/model`. The decks in error are tested in the pipe
  server: `check.sh` compares the standard output after a filter and does
  not look at the exit status, so for a deck that prints nothing either
  way a crash and an error exit are the same to it.
- **Item 02 touches the first card of a library and nothing else.** My
  first call was the opposite, to start the strip at the first card of
  every file read at depth above 0, on the argument that an included
  file's first line is stripped anyway, one step later. The review showed
  that the later strip runs under other rules and that code runs between
  the two. The first pair of commits (`f51b1f720`, `d7dbd02a3`) was taken
  back with `git reset` before anything was pushed, and both fixes were
  made again.
- **The crash on upstream is recorded and not written up.** The owner
  chose two reports when the crash looked like an old fault of decks in
  error. It is now known to hit a valid deck on upstream's tip. That is
  a new question for the owner, not a third report made unasked.
- **The upstream patches were made in the scratch worktree** on two
  commits that are on no branch; the worktree is back at upstream's tip.
  The patch files are the record.
- **No NEWS entry.** NEWS lists features for this release, and neither fix
  changes what a correct deck does.

## Waiting on the owner

1. **Push.** The commits of this batch are local.
2. **A third upstream report: the crash on a valid deck** under hs, since
   upstream's `caa0bd377`. Receipt 01, "On upstream it is a valid deck".
   The fork's fix applies to upstream's file; writing it up needs one
   build there to test it.
3. **Item 03: whether to write the proposal**, and its two open points
   (a value with no quotes; `listing` under `preserve`). Receipt 02.
4. **Item 05: posting.** `upstream/SUBMIT.md`, "Before posting".
5. A file included from a command file loses the text behind a `$` on
   every line but its first (receipt 01, "Found, not fixed"). Older than
   this batch.

## Scratch

`/home/analog/dev/scratch/upstream-pm48` stays, at `8077acf20`.
`/home/analog/dev/scratch/ver51-binfix` and `ver51-binfix-receipts` are
from an earlier batch and were not touched.
