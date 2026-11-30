# Receipt 01: the reader of library sections, upstream's instead of the fork's

Decision 1 of the triage (`../../2026-11-29-upstream-triage/receipts/01-triage.md`
section 1): replace the fork's `e56d981b2` with upstream's `3d4bf79ab`.

## Commits

| on `ver_54` | what |
|---|---|
| `519bc0e85` | revert of `e56d981b2`. `git diff e56d981b2^ 519bc0e85 -- src tests NEWS` is empty: the code, the tests and NEWS are as before `e56d981b2`. The spec went with it |
| `c88a3e391` | `git cherry-pick -x 3d4bf79ab`, clean, upstream's message and author |
| `6903f529a` | the fork's test `secinc-1.cir` back, unchanged |
| `a72e47bc2` | fork-written fix: a section with a comment behind its name; test `secinc-2.cir` |
| `9a06e9712` | lint marker for the new `cieq()` in `find_lib()` |

`e56d981b2` was pushed, so it is reverted and not removed from the history.

## The regression of `e56d981b2`, and upstream's test

`decks/inner.cir` (with `ex4-outer.lib`, `ex4-inner.lib` of
`tests/regression/lib-processing`): the deck takes the section `INNER`,
which is defined in a file that the section `OUTER` includes.

| binary | result |
|---|---|
| `ver_53` | `v(inner) = 8.000000e+00` |
| `ver_54` at `e56d981b2` | `ERROR: fatal error in ngspice, exit(1)` |
| `ver_54` at `c88a3e391` | the warning `section INNER is defined in a file that library ex4-outer.lib includes`, then `v(inner) = 8.000000e+00` |

Upstream's `ex4a.cir` on the binary of `e56d981b2`: FAIL, `Error: Could not
find include file missing-before-sections.inc`. That is the other case
upstream's reader has and the fork's had not: an `.include` of a missing
file outside every section. On `ver_53` that is an error too, so it was no
regression of `e56d981b2`; the `INNER` case was.

On `c88a3e391`: `tests/regression/lib-processing` 8 of 8, and 9 of 9 with
`secinc-1.cir` (`6903f529a`).

## A defect of upstream's reader: a comment behind the section name

Found while looking for what else the line-by-line test could miss.

`decks/cmt.cir`, `cmt.lib`: `.lib tt $ typical`, an `.include` line, `.endl`.
`decks/forms_ss.cir`, `forms_sf.cir`, `forms.lib`: the same with `;` and `//`.

| binary | `$` | `;` | `//` |
|---|---|---|---|
| ngspice 45.2 (`/usr/bin/ngspice`) | `v(inner) = 3.000000e+00` | same | same |
| `ver_53` | `v(inner) = 3.000000e+00` | same | same |
| `ver_54` at `e56d981b2` | `v(inner) = 3.000000e+00` | same | same |
| plain upstream `8077acf20` | `Undefined parameter [inner_resistance]`, status 1 | same | same |
| `ver_54` at `c88a3e391` | `Undefined parameter [inner_resistance]`, status 1 | same | same |
| `ver_54` at `a72e47bc2` | `v(inner) = 3.000000e+00` | same | same |

Cause: `inp_read()` tests the line with its comment, so it is no section
while the file is read and its `.include` line is not followed; the
comment is stripped at the end of the read, the section is found and
reaches the deck with an `.include` card that nobody expands.
`lib-section-includes.md` section 4.

Leading blanks before `.lib`, `.include` and `.endl` (the IHP library has
them) are no problem: `ver_53`, `e56d981b2` and `c88a3e391` all read the
sections `tt` and `ff` of `forms.lib` (the deck `forms_ss.cir` with the
name of the section changed).

**RED:** `secinc-2.cir` on `c88a3e391`: FAIL, `Undefined parameter [rc1]`,
`[rc2]`, `[rc3]`. Its reference output was written before the fix, from
`secinc-1.out` with the title changed (the two decks print the same
values). On `ver_53` and on `e56d981b2` the deck ends with `Could not find
include file secinc/no-such-file.inc`: its fourth section, which nobody
takes, has a comment too. **GREEN** on `a72e47bc2`: 10 of 10 in the
directory.

Not reported upstream.

## Lint

`make check` on `a72e47bc2`: **502 PASS, 2 FAIL**: `resource-keyword-case.cmd`
(the known one) and `identity.lint`, which reports
`src/frontend/inpcom.c:523 cieq(libraries[i].section, section)` of the
pick. A section name is no identity of the case modes:
`is_section_definition()` compares it with `strcasecmp()` in every mode.
Marked `case-lint: neither` on the line (`9a06e9712`); the lint then reports
264 comparisons, the baseline matches, and the baseline file is untouched.

## Measured

One transistor, three runs each, the build of `a72e47bc2`:

| library line | `ver_53` | `e56d981b2` | now |
|---|---|---|---|
| sky130 `sky130.lib.spice tt`, the request's `f10_lib_reads_every_section.sh` | 2.5 s, 331 MB | 0.13 s, 28 MB | 0.17 s, 28 MB (one run; `repro.sh` at the close: 0.11 s); 132 values identical to the one-section copy |
| gf180mcuD `sm141064.ngspice typical` | 0.02 s, 24 MB | 0.02 s, 24 MB | 0.12, 0.13, 0.13 s, 36 MB; standard output identical to `ver_53` |
| ihp-sg13g2 `cornerMOSlv.lib mos_tt`, models not loaded | 0.07 s, 24 MB | 0.01 to 0.02 s, 16 MB | 0.01 to 0.02 s, 16 MB; standard output identical to `ver_53` |

gf180 is slower than on `ver_53`, as the triage said: the 755 kB file is
read once for each section taken from it.

`savedeck` of the sky130 circuit of the request, the binary of `e56d981b2`
against the binary of `a72e47bc2`: 2018 cards each; 0 texts differ; 0 of
the `w`, `l`, `nf` and compatibility mode differ; the line number of the
source differs on 2000 cards (a count over the library, where it was the
line in the included file); 142 files in the list of both, the same 142.

`measure/run.sh` (`../../2026-11-02-ver52-upstream-pull/measure`) against
the baseline of this batch: exit 0, `mc_r` and `mc_sky130`
`identical_to_ref = yes`, **0 values changed**. One message changed:
`bjt.txt`, `Warning: Model issue on line 39` is `on line 1646` again, the
number `ver_52` printed.
