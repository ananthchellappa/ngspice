# Receipt 02: the fifteen fixes of the triage

Decision 2 of the triage (`../../2026-11-29-upstream-triage/receipts/01-triage.md`
section 3). All fifteen are on `ver_54`, picked with `git cherry-pick -x`
in upstream's order (`git rev-list --topo-order --reverse`). None was
dropped. Ten applied clean and keep upstream's message; five were resolved
by hand and say so in their message, with the trailer.

"Before" is the build of `9a06e9712` (group 01), kept as a copy; "after"
is the build with the pick, or the final build where that is said.

| upstream | on `ver_54` | pick | what | before | after |
|---|---|---|---|---|---|
| `a885907a0` | `4d9a3d325` | clean | gcc 14.2 warnings in `file_source` | | builds |
| `d13d2debd` | `bdd8a154c` | clean | a clearer warning in `d_cosim` | | builds |
| `acd840c35` | `4edff4935` | **hand** | `wnflag` without a value is `wnflag=1` | `binning-wnflag.cir` cases 2, 3: `card.2` where `card.1` is wanted | `card.1` |
| `faf926c6f` | `f8ee90611` | **hand** | hsa, `wnflag=0`: the pruner of `subckt.c` takes the whole w | cases 6, 7, 8, 10: `could not find a valid modelname` | `card.2` |
| `25305f8b4` | `67a29871d` | clean | diode `D1 a k dmod 2`: the bare area | `diode-area.cir`: `could not find a valid modelname` at `d1 a 0 dmod 2` | `INFO: ok` |
| `54fb5cb57` | `7430ff7c3` | **hand** | `version="3.2"`; a version over 99 characters | upstream's `version-string-1.cir`: `*** stack smashing detected ***`, status 134 | PASS |
| `62f1fcebf` | `c29c9e48b` | clean | diode: a value after a value is a node | not run: it is for an OSDI diode of four nodes with numeric node names | `diode-area.cir` passes with it |
| `1ba80c486` | `f88b9d283` | **hand** | `osdi` or `codemodel` after a circuit is loaded | upstream's `codemodel-after-circuit.cir`: `Segmentation fault`. `decks/ihp-osdi-after-circuit.spice` (a second `.osdi` after the IHP circuit, then `op`): status 139 | PASS; the IHP deck gives `v(d) = 4.114594070290e-01`, the value without the second module |
| `5c7da138d` | `f4c4c6630` | clean | warning for two OSDI modules of one name | | the same deck: `Warning: OSDI module PSP103VA in ... has the name of a module loaded before; a model card '.model <name> PSP103VA' uses the one loaded first` |
| `e52b6bb9f` | `b9cb099ea` | clean | `devhelp`, `show` name the `.osdi` file | | `PSP103VA - A simulator independent device loaded with OSDI from .../psp103.osdi` |
| `8bf480386` | `132c34c96` | clean | the text of that warning | | as quoted above |
| `096e9e1a8` | `6e85277c1` | clean | `fourier`: order of the code, a warning | `fourier 1k v(1)` and `fourier 1k`: 38 lines of output | the same 38 lines; `Warning: fourier: no vector or expression given, ignored!` on the standard error |
| `a0af9e7be` | `dc91d26d8` | **hand** | `logicexp.c`: the lexer, the loop of `extract_delay` | `decks/pindly-open.cir` (a `pindly` whose delay expression has no `}`), `-D ngbehavior=psa`: does not end, killed after 20 s | ends, status 1: `ERROR unexpected end of tokens in extract_delay` and five lines that name the instance and the subcircuit |
| `03a0f7141` | `343281e77` | clean | `osdi.h` at v0.5; v0.3 and v0.4 load | | the IHP `psp103.osdi` loads; see "OSDI" |
| `53f5b1b1f` | `7cc6eba3b` | clean | noise: `MODEACNOISE` in the last small-signal load | | see "Noise" |

## The five resolved by hand

- **`acd840c35`**, `inpgmod.c`, `inpdefs.h`: the fork has `INPbinFits()` and
  `INPmodHasBins()` where upstream has `INPbinInRange()`. `INPgetWnflag()`
  goes behind them. `INPbinInRange()` is not taken.
- **`faf926c6f`**, `subckt.c`: the fork's pruner has two passes (the half
  open rule; then, when no card stays, the rule with the max included, for
  a size on the top edge of the table) and `keep_binners_card()` after the
  second. Upstream's change is one pass. On the fork:
  - the width of the pick (`wnflag ? w/nf : w`) goes into both passes;
  - with `wnflag` on a MOS line of the subcircuit upstream keeps the cards
    of both widths, and so does the fork. The two widths are followed
    apart (`bin_kept2`, `max_included2`): a width with no card under the
    half open rule gets the second pass by itself. Without that, case 10
    of the test stops: the whole w is on the top edge, a finger fits a
    card under the half open rule, so there was no second pass and the
    card of the whole w was dropped. Shown by taking the second-width
    restart out for one build: `could not find a valid modelname` at case
    10, the other ten cases as wanted;
  - `keep_binners_card()` is left out when `wnflag` is on the MOS line: it
    keeps one card for each model name and knows one width.
  A deck with no `wnflag` on a MOS line takes the same path as before the
  pick, with the width as the only change.
- **`54fb5cb57`**: only the list of tests in
  `tests/regression/model/Makefile.am`.
- **`1ba80c486`**: `src/CMakeLists.txt` is not in the fork;
  `tests/xspice/analog/Makefile.am` (the fork's list);
  `tests/xspice/analog/spinit.in` sets `analog_codemodel` already.
  `CKTinit()` on the fork sizes the same four arrays by `DEVmaxnum` as
  upstream's, so `CKTgrowDeviceLists()` covers them.
- **`a0af9e7be`**, `logicexp.c`: one hunk, where the fork has `eqc()` for
  the keyword `enable`. The pick adds no comparison.

## Tests added by the fork

Upstream's `25305f8b4`, `62f1fcebf`, `acd840c35` and `faf926c6f` came
without a test.

- `tests/regression/model/binning-wnflag.cir` (`4b2be9655`): eleven decks,
  the bin that `showmod` names. On the build before the two picks: cases
  2, 3 wrong, cases 6, 7, 8, 10 stop. After: 11 of 11 as wanted, checked
  by a script over the output before it became the reference. Plain
  upstream `8077acf20` gives cases 1 to 9 as wanted too; cases 10 and 11
  (the top edge of the table) were not run there.
- `tests/regression/model/diode-area.cir` (`8f7f94605`): a bare area as a
  number, as an expression inside a subcircuit, behind a model name that
  starts with a digit, and behind a thermal node, each against `area=2`.
  The tolerance is 1e-6 V: two diodes in parallel and one diode of area 2
  are two circuits and agree to the tolerance of the solver, not to 1e-9.

No test went into `make check` for `a0af9e7be`: its failure is a deck that
does not end, and `check.sh` has no time limit. The deck is in `decks/`.

## Lint

`make check` after the last pick (`7cc6eba3b`): 506 PASS, 2 FAIL:
`resource-keyword-case.cmd` and `identity.lint`, which reports
`src/spicelib/devices/dev.c:597 strcasecmp(DEVices[j]->DEVpublic.name,
dev->DEVpublic.name)` of `5c7da138d`. Two names of device types, which
`INPtypelook()` finds with `strcasecmp()` in every case mode. Marked
`case-lint: keyword` on the line (`291b72566`); 264 comparisons, the
baseline matches, the baseline file is untouched.

## PSpice digital libraries

`a0af9e7be` changes the lexer for every `logicexp` and `pindly`. The 14
decks of `examples/digital/digital_devices`, `-D ngbehavior=psa`, before
and after: the standard output without its `Reference value` progress
line, the standard error and the status are identical for all 14; all end
with status 0.

## OSDI

The IHP deck of the xschem session
(`/home/analog/opx_spike/run/ihp/ihp1.spice`: one `sg13_lv_nmos` through
`cornerMOSlv.lib mos_tt`, `psp103.osdi` loaded with `pre_osdi`) on the
final build: the standard output is identical to that session's run on the
binary of `e56d981b2` (`v54.out`), 25 lines, 12 digits.

No `.osdi` file of version 0.5 is on this machine: that v0.5 files load is
**not verified**. `osdi.h` also corrects `LOG_LVL_MASK` from 8 to 7. With
8 every message of a Verilog-A model was printed as `OSDI(debug)` on the
standard output; with 7 a `$warning` or `$error` of a model goes to the
standard error with its own label. Not seen in a run: the PSP model prints
nothing here.

## Noise

`53f5b1b1f` sets one more bit of `CKTmode` for one `CKTload()`. The readers
of that bit are `osdiload.c` (`analysis("noise")`), the ac loads of the
sources and CIDER's admittance, which tests the mode for equality in the
ac sweep; `CKTload()` reaches none of the last two. So a built-in device
cannot see it.

- `measure/` `ac_noise` (sky130 BSIM4, `noise`): 0 values changed.
- `decks/ihp-noise.spice` (the IHP transistor with a load, `noise v(d) VG
  dec 2 1k 1meg`): the output is identical before and after;
  `onoise_total = 2.431655120063e-04`. The PSP model does not ask
  `analysis("noise")`.
- A model that asks was **not run**: none is on this machine. For such a
  model the noise results change, which is the purpose of the commit.

## Review, and the fix round

An independent reviewer read the five commits with fork-written code in
them (`a72e47bc2` and the hand resolutions `4edff4935`, `f8ee90611`,
`f88b9d283`, `dc91d26d8`), with the code and not the conclusions of this
receipt. It found two defects, both in `f8ee90611`, and nothing in the
other four. Both were reproduced here before they were fixed.

**1. The pruner took `wnflag` from the circuit loaded before the deck.**
`doit()` asked `INPgetWnflag()`, which asks `cp_getvar()`, which goes on to
the options of the current circuit; while a deck is expanded that is the
circuit of the deck before it. `INPgetModBin()` runs when the new circuit
is the current one. `decks/seq.cir` (hsa: a deck with `.option wnflag=0`,
`unset wnflag`, a deck with binned cards in a subcircuit and no `wnflag`):

| binary | the second deck |
|---|---|
| `ver_53` | `card.1` |
| plain upstream `8077acf20` (the reviewer's run) | `could not find a valid modelname` |
| `ver_54` at `291b72566` | `could not find a valid modelname` |
| `ver_54` at `87bbc6d92` | `card.1` |

So the pick had brought a regression against `ver_53`, upstream's own.
The same when the first deck is loaded under no compatibility mode and
hsa is set after it.

**2. `su_has_wnflag()` was byte exact.** Under `casemode=preserve` and
`distinguish` a card keeps its spelling; `Mn ... wnflag=0`, `mn ...
WNFLAG=0` and `.option wnflag=0` with `MN ... wnflag=1` stopped with
`could not find a valid modelname`. No regression (they stop on `ver_53`
in every case mode), but the fix of the pick did not reach the fork's two
other case modes.

**Fix, `87bbc6d92`, fork-written.** `doit()` reads the variables of the
session only (`su_deck_wnflag()`; under hs and spe an `.option wnflag` of
the deck is such a variable by then). `su_has_wnflag()` folds
(`elem_letter()`, `cistrstr()`).

**RED:** `tests/regression/model/binning-wnflag-session.cir` on
`291b72566`: both of its sequences stop; on `ver_53` both give `card.1`.
`tests/regression/case/binning-wnflag-case.cir` (`-D casemode=preserve`)
on `291b72566`: three of four cases stop, the all-lower-case one gives
`card.2`. **GREEN** on `87bbc6d92`: 2 of 2 and 4 of 4 as wanted (also 4 of
4 under `casemode=distinguish`, by hand), `binning-wnflag.cir` still 11 of
11, `tests/regression/model` 13 of 13, `tests/regression/case` 125 of 125,
the lint unchanged.

The first draft of the second sequence passed on the unfixed binary: it
had an `unset wnflag` where no variable of that name was set, and
`cp_remvar()` then takes the option out of the current circuit. The test
says so and has none there.

What the reviewer reports of its own runs, not repeated here:

- the card picked with the models inside the subcircuit (pruned) against
  the same cards at the top level (not pruned), over 6,100 random decks
  under hsa (shuffled tables, gaps, sizes on inner and top edges, nf 1 to
  20, every combination of the option and of `wnflag` on the MOS lines):
  no mismatch. The two-pass logic ends in at most two passes;
- `f88b9d283`: two circuits, three `codemodel` loads, `reset`, `ac`,
  `noise`, `tran`, `remcirc` under valgrind: clean. The four arrays are
  all that a circuit owns by device type on this fork;
- `a72e47bc2`: `.lib 'file.lib' section`, `.lib "a b.lib" tt` and a
  reference with a comment behind it are still judged as references;
- `dc91d26d8`: `logicexp.c` differs from upstream's only by the fork's
  `eqc()` and `cistrstr()`.

## Not verified

- `62f1fcebf`: an OSDI diode with four nodes and numeric node names.
- `03a0f7141`: a v0.5 `.osdi` file.
- `53f5b1b1f`: a Verilog-A model with `analysis("noise")`.
- `a885907a0`, `d13d2debd`: built, not run.
- The Visual Studio projects: no pick touches a file list, none was built.

## Found, not fixed

1. **`alter` of w or l does not see `wnflag` on the device's own line.**
   `if_set_binned_model()` (`device.c`) hands w, l and nf to
   `INPgetModBin()`, and not the instance's `wnflag`. `decks/alter-wnflag.cir`,
   no compatibility mode: `m1 ... w=15 nf=15 wnflag=1` is parsed onto
   `card.1` (a finger of 1 um); after `alter m1 w=30` it is on `card.2`,
   where a finger of 2 um belongs to `card.1`. The same on the build
   before the picks; it is in the `alter` of `ver_54` (`5d02ce9ee`) and not
   from this batch. A fix needs to know whether `wnflag` was given on the
   line, which `BSIM4ask()` does not tell (it returns 0 for "not given"
   and for "given as 0"). No PDK on this machine has `wnflag` on a MOS
   line.
2. **`.option wnflag` under hs stays set for the decks after it. This is
   new with `faf926c6f`.** It reads the option before the subcircuits are
   expanded and sets the variable `wnflag`, which nobody unsets
   (`inp_set_wnflag()`; upstream's comment: "Like scale, the variable
   then stays set for the following circuits"). Two decks in one session
   under hsa, the first with `.option wnflag=0`, the second with no
   `wnflag`, each removed before the next (`remcirc`):

   | deck | the second deck, before the pick | after |
   |---|---|---|
   | `decks/wnflag-stays-top.cir`, the device at the top level | `card.1` | `card.2` |
   | `decks/wnflag-stays.cir`, the device in a subcircuit | (the first deck stops before the pick) | `card.2`; plain upstream the same |

   A session of its own gives `card.1` for the second deck. So a program
   that keeps one ngspice running, the pipe server for one, carries
   `wnflag` from a deck that sets it to every deck after it. `.option
   scale` does the same and did before this batch (`ver_53`: after a deck
   with `.option scale=1u` and `remcirc`, `$scale` is 1e-06). No PDK on
   this machine sets `.option wnflag` in a library; a few example decks
   of the PDK folder set `.option wnflag=1`, which is the default under
   hs.
   `binning-wnflag.cir` unsets the variable for each case. Left as
   upstream has it, for the owner to decide: scoping the option to its
   deck would be a change of the fork to upstream's commit, and `scale`
   would want the same. Since `87bbc6d92` the unset is enough: before it
   the deck after an unset could fail to load (the review, above).
3. **Upstream's reader of library sections reads a large library file once
   for each section**: receipt 01, and `lib-section-includes.md` section 5.
4. **A subcircuit whose first card is a binned `.model` that is dropped
   ends ngspice with a segmentation fault** (hs, spe). `subckt.c`,
   `line_free_x(prev->nextcard, FALSE)` with `prev` NULL.
   `decks/model-first-in-subckt.cir`: status 139 on `ver_53`, on plain
   upstream and on `ver_54` alike. Found by the reviewer; not from this
   batch and not fixed in it. The PDKs here start their subcircuits with
   `.param` lines.
5. **A section line with a comment on the first line of a library file is
   not found** (`section definition ... not found`), on `ver_53`, upstream
   and `ver_54`: the strip of comments at the end of a read leaves the
   first card alone. The reviewer's observation; `a72e47bc2` does not
   cover it and does not change it.
6. **Under `casemode=preserve` an `.OPTION WNFLAG=0` in upper case is not
   an option `wnflag`** for the pruner or for `INPgetModBin()`, on `ver_53`
   too (the reviewer's run): the two agree, so the deck loads, with the
   default.
