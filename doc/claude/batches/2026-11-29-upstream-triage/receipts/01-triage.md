# Receipt: upstream triage of 43 commits for `ver_54`

Upstream tip `8077acf20` (`pre-master-48`, committed 2026-11-28), fetched
with `git fetch https://git.code.sf.net/p/ngspice/ngspice
pre-master-48:refs/upstream/pre-master-48 master:refs/upstream/master`.
Fork `ver_54` at `e91ed4fe8`. Merge base `72620328a`.

Range: `ac2798364..8077acf20`, 43 commits. `ac2798364` is the tip that the
last pull worked from (`2026-11-02-ver52-upstream-pull`); everything before
it was classified in `2026-11-01-upstream-triage`, and those verdicts are
not reopened here. `refs/upstream/master` is `a80f6e3e9`, the tag
`ngspice-47` (2026-08-11); it is an ancestor of the range's start.

Read-only for `ver_54`: nothing from upstream is on the branch. Two
scratch worktrees were used, `/home/analog/dev/scratch/upstream-pm48`
(plain upstream, built) and `/home/analog/dev/scratch/ver54-pulltest`
(`ver_54` with commits picked onto it, built for section 1).

## How to read this

- **Alone**: `git merge-tree --write-tree --merge-base=<c>^ ver_54 <c>` on
  that commit by itself. "tree" conflicts are files the fork does not
  have (CMake).
- **Chain**: `git cherry-pick -x` in the scratch worktree, one after
  another in the order of section 3, each conflict aborted.
- **read**: R = the whole diff was read. M = message and stat only.
- Nothing was built or run with a commit applied, but for section 1.

## 1. `3d4bf79ab` against `e56d981b2`: the same change, twice

Upstream has a commit by Ethan Sifferman (written 2026-10-13, on
`pre-master-48` between commits of 2026-11-04 and 2026-11-06) that does
what `ver_54` got today as `e56d981b2` (item 10 of the opserver batch): a
library file is read without the `.include` files of the sections that
nobody takes. Upstream was not looked at before `e56d981b2` was written.

The two differ in how:

| | upstream `3d4bf79ab` | fork `e56d981b2` |
|---|---|---|
| the library file | read once for each section that is taken from it | read once |
| `.include` inside the section that is taken | followed while the file is read | left alone, read when the section is taken |
| `.include` inside another section | not followed | left alone, never read |
| `.include` outside every section | not followed, unless the section is not in the file itself | followed |
| a section defined in a file that another section includes | found: the file is read again with every include, with a warning | **not found: the load stops** |
| a missing file outside every section | no error | error, as before today |

The row in bold is a case that worked before `e56d981b2` and that
upstream kept working on purpose: its test `ex4a.cir` has it. So
`e56d981b2` has a regression there. `ex4a.cir` also has missing files
outside the sections, which the fork's version still opens.

Measured (see section 1.1 for the binaries):

| one transistor through | `ver_53` | `ver_54` with the fork's `e56d981b2` | `ver_54` with upstream's `3d4bf79ab` instead |
|---|---|---|---|
| sky130 `sky130.lib.spice tt` (49 sections of `.include` lines) | 2.5 s, 331 MB | 0.13 s, 28 MB | 0.13 s, 28 MB |
| gf180mcuD `sm141064.ngspice typical` (a section of some 30 `.lib` lines into one file of 755 kB and 117 sections) | 0.02 s, 24 MB | 0.02 s, 24 MB | 0.12 s, 36 MB |
| ihp-sg13g2 `cornerMOSlv.lib mos_tt` | 0.07 s, 24 MB | 0.01 to 0.02 s, 16 MB | 0.01 s, 16 MB |

Three runs each; the values are the same in every column (sky130 132
values, gf180 `i(vds)`; the IHP models are not loaded here, the xschem
session solved the same deck with the OSDI library on the fork's version
and got the values of `ver_53`).

On gf180 upstream's version is slower than what it replaced: it reads the
755 kB file again for each of the sections that `typical` takes from it.

The fork's test `secinc-1.cir` passes on upstream's version. Upstream's
`ex4a.cir` fails on the fork's version (`Could not find include file
missing-before-sections.inc`).

**Verdict:** take upstream's and drop the fork's. It handles two cases the
fork's does not, it is what the maintainers will carry, and a second
implementation in `inp_read()` conflicts with every later upstream change
there. Keep `secinc-1.cir` beside `ex4a.cir`. The cost is the gf180 row
of the table: 0.1 s and 12 MB more for a library whose sections take many
sections of one large file. The other way is to keep the fork's and add
the two cases to it (read every include when the section is not in the
file itself; leave the includes outside the sections alone); that keeps
the single read and keeps a second implementation.

Either way the regression of `e56d981b2` should not stay.

### 1.1 Plain upstream does not load this sky130 library

`/home/analog/dev/scratch/upstream-pm48`, upstream `8077acf20` with the
fork's configure flags, on the request's deck `f3_full_library.spice`
(`.lib .../sky130.lib.spice tt`, one `nfet_01v8`): status 1, no values,
`Error in netlist line no. 1894 ...: ; sign expected.` and three more,
with and without `ngbehavior=hsa`. `ver_53` and `ver_54` load it. The
triage of 2026-11-01 expected this of `940bb50fa` from reading it; it was
not bisected now. So the time of upstream's version on sky130 was taken on
`ver_54` with `e56d981b2` reverted and `3d4bf79ab` picked, which applies
without a conflict (scratch worktree, commits `9c7ec331f`, `fae10e5bd`).

## 2. What the fork has already, or decided otherwise

| commit | what | fork |
|---|---|---|
| `cdc46aad4` Ananth | subckt.c: bin in double, same test as `INPgetModBin()` (bug #889) | the fork's own patch, as upstream took it. Fork: `f59023203`, `2578c64bf` |
| `5156616b8` | a size on the outermost lmax, wmax: accepted only with `binoutermax` | the fork accepts it always (`f59023203`). **A difference of defaults**: a deck that needs it loads on the fork and stops on upstream unless it sets `.option binoutermax`. The fork ignores that option silently |
| `97f8de1a7` | seeding: `rndseed`, `setseed`, process id for `random` | the fork has its own seed rules (`ver_52` group 08; triage of 2026-11-01, receipt 02). NO |
| `8e03f9570`, `f14a632a5`, `bae9feada` | two dev.c commits, then their revert | reapplied by upstream as `5c7da138d`, `e52b6bb9f`; see section 3 |
| `752421aa8` | `FREE(ckt->CKTrhsAccepted)` in `CKTdestroy()` | `NIdestroy()` frees it on the fork and on upstream (`79e456765`). One more line; harmless, low value |

## 3. Fixes worth pulling

In the order they were tried as a chain.

| commit | read | what | alone | chain | note |
|---|---|---|---|---|---|
| `25305f8b4` | R | diode `D1 a k dmod 2`: the unlabeled area was taken for the model, `dmod` for a thermal node; "could not find a valid modelname", or the model translated as a node inside a subcircuit. Regression since 2021 | clean | applied | |
| `62f1fcebf` | R | follow-up: a value after a value is a node (OSDI diode with numeric nodes) | conflict | applied | needs `25305f8b4` |
| `54fb5cb57` | M | `INPfindVer()`: `version="3.2"` not recognised; a version over 99 characters overflows the stack | conflict | conflict | only `tests/regression/model/Makefile.am`. The fork has the `sscanf("%s")` |
| `1ba80c486` | M | `osdi x.osdi` or `codemodel x.cm` after a circuit is loaded, then `op`: reads past `CKThead`, segmentation fault | conflict | conflict | `src/CMakeLists.txt` (not in the fork), a test Makefile and `spinit.in`. The fork has no `CKTgrowDeviceLists()`. A client of the pipe server can send `osdi` at any time |
| `53f5b1b1f` | R | noise: `MODEACNOISE` for the last small-signal load, so `analysis("noise")` is true in a Verilog-A model there | clean | applied | changes noise results of OSDI models that ask |
| `a0af9e7be` | M | `logicexp.c`: the lexer missed tokens, `extract_delay` could loop for ever (PSpice digital libraries) | conflict | conflict | `logicexp.c`, which the fork changed for keyword case |
| `acd840c35` | M | `wnflag` without a value is `wnflag=1` | conflict | conflict | `inpgmod.c`, `inpdefs.h`: beside the fork's binning code and `INPmodHasBins()` |
| `faf926c6f` | M | hsa with `wnflag=0`: the expander binned on w/nf all the same and no card was left | conflict | conflict | `subckt.c`. Touches what `alter` of w relies on (`alter-rebin.md`) |
| `03a0f7141` | R (part) | OSDI: `osdi.h` at v0.5; a v0.5 file of an earlier OpenVAF-reloaded build is accepted | clean | applied | the fork loads v0.4 and v0.5 already |
| `5c7da138d`, `e52b6bb9f`, `8bf480386` | M | dev.c: a warning for two OSDI modules of one name; `show` names the `.osdi` file | clean, conflict, conflict | applied, all three | |
| `a885907a0`, `d13d2debd` | M | gcc 14.2 warnings in `file_source`; a clearer warning in `d_cosim` | clean | applied | |
| `096e9e1a8` | M | `fourier`: order of the code, a warning when no vector is given | clean | applied | low value |

Ten of these applied in the chain; five need a conflict resolved by hand,
none in more than three files.

## 4. To decide by need

| commits | what | size | note |
|---|---|---|---|
| `2aaa84551`, `cc9be5b3f`, `e3ec74f2b`, `b54c90cd8` | XSPICE event data: stale data after `destroy all` when a plot name is used again; event values lost on a second run; three memory leaks; a leak in `ngGet_Evt_NodeInfo`. `cc9be5b3f` removes `ngnutmeg` from the build (294 lines of `main.c`) and `2aaa84551` keeps node history over several runs only with `keepxs` | 4 commits, 5 files each | one chain; conflicts in `outitf.c`, `vectors.c`, `main.c`, `runcoms2.c`, `evtsetup.c`, all of which the fork changed. Worth it for mixed-signal work |
| `79010b9a6`, `47eb8ad02` | `osdi_bind`: a `.model ... nmos level=<n>` card uses a Verilog-A module, with M, Q and D instances | 58 files, 2419 lines | a feature. Conflicts in `inpcom.c`, `inp2q.c`, `inpdomod.c` |
| `769e8277c`, `8077acf20` | JUNCAP2 200.6: `juncap=2` in BSIM4, diode level 6 | 56 and 18 files | a feature; default results unchanged by its message |
| `82b679dd7`, `1e0cb695f`, `3de3dfab9`, `628168477`, `8a3c2d492` | KLU: bundled SuiteSparse 3.7.0 to 7.14.1, or an installed one | 79 files, 5642 lines | infrastructure. Touches `configure.ac` and the Visual Studio projects |
| `7aa471649` | defaults `itl4` 10 to 100, `itl2` 50 to 100 | 2 lines | no effect alone: the fork still has the floor of 100 in `niiter.c`. Goes with `d7e64e28d` of the earlier range, which lets a user set a limit below 100 |
| `caa0bd377` | comment cards are taken out of the deck before the expansion, unless `noremcomments` | 22 lines | conflict in `inp.c`. Its `rem_comments()` frees the line and the card and not the `line_case` the fork added to a card |

## 5. Not for the fork

`3adcd96a0`, `c426c8092`, `3618aa83b`, `084ba5ccf` (CMake; the fork has no
CMake lists), `fd3ae42a4` (a Cygwin build script).

## 6. Counts

Section 1: 1. Section 2: 7. Section 3: 15. Section 4: 15. Section 5: 5.
Total 43. (`8a3c2d492` of section 4 is CMake only, like section 5.)
