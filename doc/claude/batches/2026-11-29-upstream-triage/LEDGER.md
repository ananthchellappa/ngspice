# Batch ledger: triage of upstream pre-master-48 for ver_54 (2026-11-29)

**Upstream tip** `8077acf20` (committed 2026-11-28), in
`refs/upstream/pre-master-48`; `refs/upstream/master` is `a80f6e3e9`, the
release `ngspice-47`. **Fork** `ver_54` at `e91ed4fe8`. Range
`ac2798364..8077acf20`, 43 commits: what upstream did since the pull that
made `ver_52`. Read-only: nothing from upstream is on `ver_54`.
Trigger: the owner asked which upstream updates to consider for `ver_54`.

## Items

| # | item | outcome | receipt |
|---|------|---------|---------|
| 1 | classify 43 upstream commits | 1 that replaces a fork commit, 15 fixes worth pulling, 15 to decide by need, 7 the fork has or decided otherwise, 5 not for the fork | `receipts/01-triage.md` |
| 2 | upstream's `3d4bf79ab` against the fork's `e56d981b2` | the same change twice; upstream's keeps a case the fork's breaks, and is slower on gf180; built and measured | `receipts/01-triage.md` section 1 |
| 3 | plain upstream on the sky130 library of the opserver request | does not load it, with or without hsa | `receipts/01-triage.md` section 1.1 |

## Driver checks

- Each of the 43 alone with `git merge-tree`; 19 of the smaller ones as a
  chain of `git cherry-pick -x` in a scratch worktree: 10 apply, 9
  conflict.
- Built: plain upstream (`/home/analog/dev/scratch/upstream-pm48`), and
  `ver_54` with `e56d981b2` reverted and `3d4bf79ab` picked
  (`/home/analog/dev/scratch/ver54-pulltest`). Both worktrees are still
  there.
- Not built or run with any other commit applied. What section 3 says of
  each fix is from its message and, where marked R, its diff.

## Waiting on the owner

1. ~~Whether to replace `e56d981b2` with upstream's `3d4bf79ab`, or to keep
   it and repair it.~~ **Decided 2026-11-29: replace.** Done in
   `../2026-11-29-ver54-upstream-pull/`, receipt 01.
2. ~~Whether to pull the 15 fixes of section 3.~~ **Decided 2026-11-29:
   pull.** Done in the same batch, receipt 02; all fifteen landed.
3. ~~Whether any of section 4 is wanted: the XSPICE event fixes, `osdi_bind`,
   JUNCAP2, the KLU update.~~ **Decided 2026-11-30: none for now.**
4. ~~The fork accepts a size on the outermost bin max always; upstream only
   with `binoutermax`. Left as it is unless the owner wants upstream's
   default.~~ **Decided 2026-11-30: the fork's rule stays.**
