# Spec: Case-Sensitive Net, Instance and Pin Names

## Status

Phases 0, 1 and 2 are implemented and `preserve` has shipped. Phase 3
(`distinguish`) is implemented and experimental. **Every row of "Silent-failure
sites that gate `distinguish`" is marked Done, and so are all four numbered
Phase 3 gates** — 1, 2 and 4 are rows of that table and gate 3, the frontend
vector table, is not. This paragraph said "gates 1, 2 and 4 open" long after
the acceptance bullets below said **Done** for the same sites, and is
corrected with
`doc/claude/decisions/0013-user-defined-function-identity.md`. The mode stays
experimental for a reason that is not a gate and cannot become one.

**Corrected 2026-08-14:** that reason used to be stated as "a deck that spells
one net two ways becomes a deck with two nets, silently, because both spellings
are *definitions* and decision 2 of
`doc/claude/decisions/0001-distinguish.md` deliberately does not warn on a
definition". The silence is gone: `doc/codex/issues/0068` reports a node name
the deck spells two ways, in all three modes, and
`doc/claude/decisions/0018-node-name-collision-report.md` amends decision 2.
What is left of the reason is narrower and still not a gate — a `.model`,
`.subckt`, `.global` or `.param` name spelled two ways is still two names in
silence, and under `fold` two spellings inside a subcircuit body are still
unreported. `doc/claude/decisions/0004-unlet-vector-identity.md` decision 6
holds the rest of the reasons. The design text below is kept as written except
where a line is marked **Done**. Companion documents:

- `doc/claude/code_analysis/case-insensitivity-origins.md` — where the current
  behavior comes from.
- `doc/claude/suggestions/case-sensitive-identifiers-plan.md` — the RED-first
  delivery plan.
- `doc/claude/decisions/0001-distinguish.md` — the `distinguish` decision
  record, which closes Open decisions 1 and 2 below.

## Problem

Ngspice destroys the case of netlist text in the file reader
(`src/frontend/inpcom.c:1838-1840`), before any token is classified. Every
identifier table below that point is case-*sensitive* (`strcmp` over a
non-folding hash), so the folding is the only thing making the simulator appear
case-insensitive.

Three consequences:

1. `R1`, `r1` and `R_Big` are indistinguishable. Two instances differing only in
   case is a hard duplicate error.
2. Names never round-trip. What a user typed cannot be recovered from a
   rawfile, a plot label, a `listing`, or an error message.
3. Tools that generate ngspice decks from case-sensitive sources — Verilog
   co-simulation via `d_cosim`, Verilog-A/OSDI, VHDL-derived flows, schematic
   exporters carrying designer-chosen net names — must flatten their namespace
   before handing it over, and cannot map results back.

## Goal

Let a deck opt into identifiers that keep their case, and — as a separate,
later, explicitly gated step — into identifiers that are *distinguished* by
case. Default behavior must remain byte-identical.

## Modes

A single tri-state mode, named `casemode`, with three values:

| Value | Identity | Spelling | Default |
| --- | --- | --- | --- |
| `fold` | `R1` == `r1` | lowercased | yes |
| `preserve` | `R1` == `r1` | as typed, first occurrence wins | no |
| `distinguish` | `R1` != `r1` | as typed | no |

`preserve` and `distinguish` are two independent axes deliberately expressed as
one ordered mode: `preserve` changes what ngspice *shows*, `distinguish` changes
what ngspice *simulates*. Shipping `preserve` first puts mixed-case text through
every downstream matcher in production while topology is still protected by
case-insensitive comparison. That is the only way to discover the long tail
without risking wrong numbers.

### Canonical spelling under `preserve`

First occurrence in file order wins. This falls out of the interning tables for
free: on a hit, `INPtermInsert` and `INPinsert`
(`src/spicelib/parser/inpsymt.c:41-46`, `:158-163`) free the caller's token and
substitute the stored one. A deck writing `R1 IN OUT 1k` and then `.print
v(Out)` reports `V(OUT)`. This must be documented; it is not an implementation
detail the user can ignore.

## Switch mechanism

A control-language variable read once per deck read, not a `.option` and not a
new command-line flag.

`.option` is structurally impossible: `inp_getopts()` (`src/frontend/options.c`)
runs over an already-read, already-folded deck.

The read point is `src/frontend/inpcom.c:1057`, where `inp_readall()` already
calls `set_compat_mode()`; `inp_read()` — which contains the fold — is called
six lines later at `:1063`. `set_compat_mode()` itself resolves `ngbehavior`
through `cp_getvar` at `src/frontend/inpcompat.c:76`, and `inp_read()` calls
`cp_getvar` mid-loop at `:1173` and `:1939`. A cp variable is demonstrably
readable before the first character is folded.

Because the read is per-`inp_readall`, the mode re-establishes on every
`.include`, every `ngSpice_Circ()`, and survives `ngSpice_Reset()` with no
teardown code.

Three ways to set it, with no new argument parsing:

```sh
ngspice -D casemode=preserve deck.cir     # src/main.c already maps -D to cp_vset
```
```
set casemode = preserve                    # in .spiceinit, or spinit for a site default
```
```c
ngSpice_Command("set casemode=preserve");  /* before ngSpice_Circ / source */
```

Ordering rule, which must be documented: the mode is *read* when the netlist is
read, so the last writer before that point wins. `.spiceinit` is sourced after
the `-D` getopt loop, so a `set casemode` in `.spiceinit` overrides `-D`.

`casemode` stays orthogonal to `ngbehavior`. Folding a case policy into a vendor
dialect letter would make `set ngbehavior=hs` silently imply a case policy, and
`set_compat_mode()` matches dialect letters with `strstr`, which makes new
letters collision-prone.

**Known cost of that orthogonality**, stated because it removes most of the
obvious user base: vendor decks assume the fold. If `casemode` defaults to
`fold` whenever `ngbehavior` names a vendor dialect, the feature is unavailable
in exactly the flows `examples/SkywaterOpenSourcePDK/readme.txt:20` and
`examples/IHPOpenSourcePDK/IHP-PDK-howto.txt:14` instruct users to configure
(`set ngbehavior=hsa`). This spec accepts that: a PDK-consuming deck cannot use
case-sensitive names at the top level until the PDK is known to be safe. There is
no proposal here for mixed-mode decks, and `.include`-ing a fold-assuming library
from a `distinguish` top level is out of scope — see Open Decisions.

## Scope

### In scope

- Net (node) names, including hierarchical names built by subcircuit flattening
  (`src/frontend/subckt.c:1123-1125`) and model renaming (`:1761`).
- Instance names, including `GENname` interning (`src/spicelib/devices/cktcrte.c:58`)
  and `ckt->DEVnameHash`.
- Subcircuit formal and actual pin names, and `.subckt` names.
- `.model` names.
- The output path, so that a preserved name actually reaches the user. This is
  larger than it looks — see "The output path is part of the deliverable".
- Making language keywords explicitly case-insensitive wherever they are
  currently matched with `strcmp` against a lowercase literal.

### Out of scope

- **Numeric semantics.** Scale suffixes stay case-insensitive and `1M` stays
  milli, not mega (`src/spicelib/parser/inpeval.c:143-186`). No case mode may
  ever change how a number parses.
- **Device letters.** `R1` and `r1` dispatch to the same device type in every
  mode. Already non-destructive (`src/spicelib/parser/inppas2.c:92-94`).
- **Ground.** `gnd`, `GND` and `Gnd` remain aliases for node `0` in every mode.
  Ground is a reserved word, not an identifier. The rewrite at
  `src/frontend/inpcom.c:2400-2407` becomes a case-insensitive,
  delimiter-guarded scan.
- **XSPICE code-model port names.** Binding is positional by index
  (`src/xspice/mif/mif_inp2.c:632`); port-name case has no effect and needs no
  work.
- **CIDER.** `--enable-cider` is off by default and CIDER reaches identifiers
  only through *filenames* — `numdset.c:164` builds `ic.<instname>`, mirrored in
  `numddump.c:70`, `nbjtdump.c`, `nbt2dump.c`, `nud2dump.c`, `nummdump.c`. Under
  `preserve`, instance `D1` looks for `ic.D1` where every existing setup has
  `ic.d1`. Declared broken-under-`preserve`, not fixed.
- **`tclspice`.** A third name-crossing API surface, unexamined.
- **The user manual.** Not in this repository; see Documentation.

## The output path is part of the deliverable

**Done, in commit `47c52c7dd`.** The reasoning below is kept as written; the
line numbers and the tense are corrected.

`preserve` does not deliver preservation by fixing the reader alone.
`vec_basename()` used to call `strtolower(buf)` at
`src/frontend/vectors.c:1138`; that line is now the comment recording its
removal. It sits on the output path of:

| Consumer | Site |
| --- | --- |
| `print` | `src/frontend/postcoms.c:212` |
| `write` | `src/frontend/postcoms.c:666` — *replaces* `v_name` before writing the rawfile |
| `write_sparam` | `src/frontend/postcoms.c:831` |
| `spec` | `src/frontend/spec.c:213` |
| `fft`, `psd` | `src/frontend/com_fft.c:165`, `:398` |

Without this in scope, `print v(OutB)` would still print `v(outb)` and `write
foo.raw` would still write `outb`, while batch `-r`
(`src/frontend/outitf.c:532`) and `listing`/`show` preserve. Case would land on
two surfaces and be discarded on five. With it in scope all seven agree, and
`tests/regression/case/name-roundtrip.cir` asserts on `print` as well as on
`show`.

Removing that `strtolower` was **not a no-op in `fold` mode**, and the spec must
say so. `CKTmkVolt(ckt, &tmp, here->BJTname, "collCX")`
(`src/spicelib/devices/bjt/bjtsetup.c:433`) generates node names containing
uppercase regardless of any deck fold, so before the change `ngspice -r` emitted
`q1#collCX` while interactive `write` emitted `q1#collcx`. Correcting
`vec_basename` changed existing `write`/`print`/`fft` output and churned
committed `.out` files. That is a deliberate, documented correction, and it is
the one place where "the default is provably byte-identical" does not hold.

## Compatibility contract

1. With `casemode` unset, every code path is byte-identical to today, with the
   single exception of the `vec_basename` correction above.
2. Language keywords are case-insensitive in **all** modes. `.TRAN`, `PULSE`,
   `PARAMS:`, `UIC`, `%VD`, `TRUE`/`FALSE`/`NULL`, `.model` type names, B-source
   function names. Many already are (`ciprefix` for card dispatch,
   `strcasecmp` at `src/spicelib/parser/inptyplk.c:37` and
   `src/frontend/inpcom.c:542`); the rest is the Phase 1 sweep.
   An option card is the one card the reader lower cases in every mode
   (`opt_card_line()`, `fold_option_line()` in `inpcom.c`): its names and
   keyword values are read by code all over the tree that was written for
   lower case. Quoted text, text in braces and the values of the short form
   `.opt` keep their spelling. The `option` command of the control language
   is not lower cased.
   `doc/claude/batches/2026-11-30-ver54-followups/receipts/04-option-fold.md`.
3. The frontend vector table must not silently alias. **Done**, Phase 3 gate 3.
   `src/frontend/vectors.c:60` sets `nghash_unique(..., FALSE)` and `:71`/`:184`
   fold key and query, so under `distinguish` two case-variant nets would
   collide and `print` would return whichever hashed first — a silent wrong
   answer. All three lines stay; the duplicate chain they produce is now
   filtered on the spelling the caller typed, which is a tautology under `fold`
   and `preserve` and exact under `distinguish`.
   `tests/regression/casedist/node-case-split.cir` is the assertion. See
   `doc/claude/decisions/0001-distinguish.md` Class C for why this site does not
   use the same predicate as the identity sites.
4. The shared library contract must be stated. `ngGet_Vec_Info`
   (`src/sharedspice.c:1194` → `findvec`) is case-insensitive; its event twin
   `ngGet_Evt_NodeInfo` (`src/sharedspice.c:1441` → `EVTshareddata`, whose
   `strcmp` is in `get_index()` at `src/xspice/evt/evtshared.c:253`) is exact.
   **The two halves of the public API already disagree.** Any mode change makes
   the analog half ambiguous and the event half stricter, so this needed a
   header contract note and not just an implementation change. **Done**: the
   note is `src/include/ngspice/sharedspice.h:65-84`.
5. Rawfiles are not self-describing. Three writers use three naming policies
   (batch `-r` verbatim, `write` lowercased, `wrdata`), and the reader binds
   `scale=` with `cieq` (`src/frontend/rawfile.c:618`). A consumer cannot tell
   whether `Out` and `out` are two nets or an artifact of which writer produced
   the file. The format has no case-policy field; this spec does not add one.

## Silent-failure sites that gate `distinguish`

These produce wrong numbers with no diagnostic, and each must be resolved before
`distinguish` can ship. They are listed here because they define the gate, not
because the fix is specified.

| Site | Failure |
| --- | --- |
| `src/spicelib/parser/inpptree.c:1249`, call at `:1256` | `mkvnode` uses `INPtermInsert`, which **creates on miss**, so a `V()` reference that misses by case manufactures a node no card defines. The manufactured node has **two shapes**, not one. *(a)* With a DC path to it — an `rshunt`, or any other card that reaches it — the deck runs to completion and prints a wrong number: `B1 out 0 V={V(in)*2}` against net `In` gives `v(out) = 0.000000e+00` where `preserve` gives `3.000000e+00`, with no diagnostic. *(b)* Without one it is genuinely isolated, because an expression reference contributes no conductance to the referenced node's own row; the matrix is singular and the run aborts with `Warning: singular matrix:  check node in`, naming a node **the deck never wrote**. Both shapes are the same defect and take the same fix. Note that create-on-miss cannot simply be refused: a B source is parsed before the cards below it, so `V(mid)` on the first card of a deck is a legal forward reference that only works because the node is created. **Done**, Phase 3 gate 1: the call is now `INPtermInsertRef`, which marks the created node unclaimed, and `INPtermCaseCheck()` reports the near-miss at the end of the parse. The node is still created and the numbers are unchanged — `doc/claude/decisions/0002-deferred-node-resolution-check.md` — so what closed the gate is that the failure became audible, not that it became correct. |
| `src/xspice/evt/evtcheck_nodes.c:720` | **Done**, Phase 3 gate 2, and the row was misfiled: this is a **`preserve`** failure, not a `distinguish` one. Auto-bridge insertion was `strcmp(event_node->name, analog_node->name)`, so under `preserve` — where two spellings are one identifier — digital `A` and analog `a` were not recognised as the same mixed-type node, no bridge was inserted, the analog net was driven by nothing and no diagnostic fired. Under `distinguish` the `strcmp` was already the correct answer. The comparator is now `ng_ideq()`; `tests/xspice/case/auto-bridge-node-case.cir` moved `v(a)` from `0.000000e+00` to `3.300000e+00`. `distinguish`'s near-miss warning, `doc/codex/issues/0030`, has since been added as `report_bridge_case_miss()` in the same file. |
| `src/xspice/evt/evttermi.c:304` | **Done**, Phase 3 gate 4, and misfiled in the same way. `EVTnode_insert()`'s find-or-create was `strcmp(node_name, node->name)`, so under `preserve` two spellings of one event node became two event nodes and silently split a net — the interning site, and the reason gate 4 had to land before gate 2. Now `ng_ideq()`; `tests/xspice/case/event-node-case.cir` moved `v(aout)` from `0.000000e+00` to `5.000000e+00`. The same diagnostic, `doc/codex/issues/0030`, has since been added as `EVTnode_case_check()` in the same file, narrowed there to an event node that nothing drives; see `doc/claude/decisions/0003-event-node-near-miss.md`. |
| `src/frontend/measure.c:236` | **Done.** `strtolower(an_name)` at `:237` is now gated on `inp_case_folding()` at `:236` and its consumers at `:351` and `:446` compare with `cieq`. A case-mixed `.MEAS TRAN` used to be silently skipped with no output line. |
| `src/frontend/subckt.c:659`, `:675`, `:692`, `:708` | **Done.** MOS bin selection now uses `cistrstr(curr_line, " wmin=")` and the `wmax`/`lmin`/`lmax` siblings. A card written `WMIN=` used to select the wrong bin, silently. |
| `src/frontend/outitf.c:391` | **Done**, commit `f38570c43`. The internal-node classifier is now `tolower_c(tmpname[1]) == 'd'`. A diode named `D1` used to lose its terminal current under `.save alli`; `doc/codex/issues/0016` class (a). |
| `src/spicelib/parser/inp2dot.c:366`, `:387`, `:489`, `:512` | **Done.** `.SENS`/`.TF` now match `v`/`i` with `cieq`, as `.NOISE` already did. |

## Fold sites outside the reader

Three destructive folds exist outside `inp_read()` and must be handled:

- `src/frontend/device.c:1421-1422` — `com_alter_common` does
  `strtolower(param); strtolower(dev);`, on the shared-library command path.
  The pair is now gated on `inp_case_folding()` at `:1420`. What that gate
  exposes one call level deeper is `doc/codex/issues/0026`.
- `src/frontend/measure.c:236` — as above.
- `src/frontend/inp_casefix()` (`src/frontend/inpcom.c:3653`) — three unrelated
  jobs in one function (quote handling at `:3697-3703`, non-printable-to-`_` at
  `:3704-3705`, folding at `:3706-3707`). Only the fold may be gated; gating the
  whole function would disable input sanitisation.

## OSDI

`src/osdi/osdiinit.c:74` stores a `strtolower`'d copy of each Verilog-A
parameter name as the `IFparm` keyword. Verilog-A is case-sensitive, so two
distinct parameters `Vth` and `VTH` silently collapse and the second shadows the
first in `find_model_parameter`'s linear scan
(`src/spicelib/parser/inpgmod.c:52`). This is a latent correctness bug
independent of any deck.

**Decision required, single answer, not three**: keep the fold and make the
matchers `strcasecmp` (safe, keeps the shadowing bug), or remove the fold (fixes
shadowing, silently changes behavior for every existing OSDI deck). This spec
recommends the former for `fold`/`preserve` and the latter only as part of
`distinguish`, but the decision is open. Note that `tests/` has **no OSDI
regression directory**, so neither resolution is testable in-tree, and parameter
case originates in a third-party compiled `.osdi` artifact the deck author does
not control.

## Platform and packaging obligations

- **MSVC.** `visualc/vngspice.vcxproj`, `visualc/vngspice-fftw.vcxproj` and
  `visualc/sharedspice.vcxproj` each list roughly 1480 explicit `<ClCompile>`
  entries. Any new `.c` file must be added to all three by hand; there is no CI
  in the tree to catch the omission. This argues for putting new helpers in an
  existing translation unit unless a new file is clearly warranted.
- **Filenames.** In `preserve`/`distinguish`, every place a user identifier
  becomes a filename behaves differently on NTFS than on ext4: CIDER's
  `ic.<instname>`, the XSPICE auto-bridge include
  (`src/xspice/evt/evtcheck_nodes.c:538`), `.include` paths. Rule: fold any
  identifier at the point it is captured for filename construction — for the
  auto-bridge, fold `family` once at `evtcheck_nodes.c:367` rather than gating
  the five downstream `snprintf` sites.

  **Done for the auto-bridge**, `doc/codex/issues/0029` defect (b), with two
  deviations from the line named above, both forced by measurement.

  The first is *where*: the choice is made at the **convergence** point, after
  `evtcheck_nodes.c:530`, not at the `examine_device()` capture. `family` has
  three sources — a model card's `family` parameter, a scoped `.param` and a
  global `.param` — and only the first passes through `examine_device()`, so a
  fold at `:367` would have left the two `.param` sources unfolded.

  The second is *what*: **an unconditional fold is wrong**, and this is the
  correction to the rule as stated above. It breaks the deck that named its
  bridge file or its `auto_bridge_*` variable the way the deck spells the
  family, which is the only naming that worked under `preserve` before. It is
  not even a `fold`-mode no-op, because a quoted value on a `.model` card
  survives the reader's fold whenever `is_xspice_model()` matches the card —
  a substring test over the whole line, which fires on a trailing comment
  (`doc/codex/issues/0005`). What is implemented instead is a superset: the
  deck's own spelling is used if it names a bridge file or an `auto_bridge_*`
  variable that exists, and the folded spelling otherwise. Nothing that
  resolved before stops resolving, and the family bridge that only `fold`
  could reach is now reachable in every mode. The chosen string is owned by
  the `struct bridge` and released by `free_bridges()`.

  The general form, for the sites still open below: **fold as a fallback, not
  as a rewrite.** Folding at capture is only safe where nothing downstream can
  already be spelled the way the deck wrote it; a filesystem and `cp_getvar()`
  both can.

  The same rule reaches one site that is a *lookup* rather than a filename and
  is listed here because it is the same "fold what ngspice constructs" move:
  the auto-bridge's scoped parameter probe is built from the MIF instance
  name, which keeps the deck's spelling, while numparam stores a scoped
  parameter under a path whose device letter has been forced lower case at
  `src/frontend/numparam/spicenum.c:721`. `fold_path_device_letter()` folds
  that character before the probe. Device letters are keywords, so this is
  compatibility contract point 2 and not an identity loosening.

  Exactly one character, because that is what `spicenum.c:721` folds: it is
  `*inst_name = 'x'` on the first character of the name it builds, so a nested
  instance is stored as `x1.XIn.vcc` with the inner component untouched. A
  draft that folded the leading letter of *every* dot-separated component
  built `x1.xIn.vcc`, missed, and broke a nested-subcircuit lookup that had
  always worked under `distinguish`. `tests/xspice/casedist/`
  `auto-bridge-vcc-nested-subckt-case.cir` is the guard.

  Still open: CIDER's `ic.<instname>` and `.include` paths, neither of which
  this work touched.

## Documentation

- `man/man1/ngspice.1` documents options at lines 30-88 and **does not document
  `-D`/`--define` at all**. Since `-D` is the sole command-line entry point for
  this feature, adding it is a prerequisite, not a nicety.
- `NEWS` carries the per-release user-visible feature list (`NEWS:1-22`). For a
  feature whose only interface is a variable, the `NEWS` bullet is the discovery
  mechanism.
- `src/spinit.in` should ship a commented `*set casemode = preserve` line as the
  site-default surface.
- The user manual is **not in this repository** — `doc/` contains only agent
  artifacts, and there are no `.tex`/`.texi` sources. The manual chapter has to
  be filed separately upstream, which means the feature ships undocumented in
  the manual for at least one release cycle. That is a stated limitation, not a
  schedulable task.

## Open decisions

Decisions 1 and 2 are **closed** by
`doc/claude/decisions/0001-distinguish.md`, which also answers the three
questions this section never asked: whether `distinguish` is a `casemode` value
or a flag, what the diagnostic is for a case near-miss, and which
`inp_case_folding()` call sites were asking about identity rather than about the
fold. It is not repeated here.

1. **OSDI**: fold-and-`strcasecmp` versus remove-the-fold. Untestable in-tree
   either way. **Closed**: keep the fold in all three modes,
   `doc/claude/decisions/0001-distinguish.md` decision 4, which extends
   `doc/claude/checklists/phase2-prerequisites.md` section 4 to `distinguish`.
2. **Mixed-mode decks**: a `distinguish` top level `.include`-ing a
   fold-assuming PDK. The failure is silent — an unresolved node is not an
   error, the parser mints a new floating node. **Closed as far as a rule
   goes**, `doc/claude/decisions/0001-distinguish.md` decisions 2 and 5: the
   miss is diagnosable wherever a *resolution* fails while a case-variant
   exists, and that is what Phase 3 gate 1 has to implement. Until it does, a
   `distinguish` deck and everything it includes must be case-consistent.
3. **`vec_basename` churn**: accept the `#collCX` output change as a correction,
   or preserve bug-compatibility in `fold` mode with a mode check.
4. **Vendor-dialect gating**: default to `fold` when `ngbehavior` names a vendor
   dialect (safe, excludes the PDK population) or allow the combination and
   document the risk.
5. **Deck-local opt-in**: not possible as specified. The mode must be known
   before the first line is folded, and the first line is read inside
   `inp_read()`'s loop. A title-line pre-scan would work for real files but not
   for `ngspice -p` on stdin nor the shared-library `circarray` path.

## Acceptance criteria

`preserve` is complete when:

- A deck under `casemode=preserve` reports node and instance names with the
  spelling first used in the deck, on `print`, `write`, `show`, `listing`,
  `display`, batch `-r` rawfiles and `fft`/`psd`/`spec` derived vectors.
- Identity is unchanged: every existing test produces identical results under
  `fold` and under `preserve` when the deck is all-lowercase.
- A mechanically uppercased copy of every deck in `tests/` produces numerically
  identical results to the original under `preserve`. **Not yet claimable, and
  the tool's verdict is narrower than the bullet.**
  `doc/claude/scripts/case_differential_sweep.py`'s `NUM-DIFF` compares the
  rawfile payload, which is what the *analysis* wrote — so a number a deck
  fails to `print` is invisible to it, and `NUM-DIFF` has been 0 throughout
  while decks were losing printed values. `doc/codex/issues/0020` gap 2 was
  the largest remaining source of those, ten decks' worth, and is closed by
  `doc/claude/decisions/0013-user-defined-function-identity.md`. What is left
  under `DIFF` has not been classified deck by deck and this bullet does not
  claim it has; the known-by-design entries are `harness-alive.cir` and
  `write-roundtrip.cir`, which exist to show a spelling change, and the report
  decks whose sub-deck names the uppercaser rewrites while leaving their
  `source` lines alone (`doc/claude/decisions/0012` records that shape).
- Uppercase keywords (`.TRAN`, `UIC`, `PULSE`, `PARAMS:`, `%VD`) work in all
  three modes.
- `make check` is green with `casemode` unset.

`distinguish` is complete when, in addition:

- Two nets, two instances, and two subcircuit formal pins differing only by case
  are distinct, independently addressable from the control language, and
  independently present in the rawfile. **Partly done**: nets and instances are,
  asserted by `tests/regression/casedist/node-case-split.cir` and
  `instance-case-split.cir`; `.model` names and `.param` names are too, asserted
  by `model-case-split.cir` and `param-case-split.cir`. Subcircuit formal pins
  are too since `doc/codex/issues/0049`, asserted by
  `subckt-formal-pin-case.cir`, which is the first deck in that directory to
  touch a pin — and measuring it found the bullet was not a testing gap but a
  **`preserve`** defect, `gettrans()` matching the pin list byte-exactly, so a
  body that spelled a pin in the other case got a silently disconnected
  subcircuit in a mode that has shipped. The `distinguish` half is a
  diagnostic rather than a number, `no subcircuit pin named`, because two
  spellings are correctly two nets there;
  `doc/claude/decisions/0012-subcircuit-formal-pin-identity.md`. **The rawfile
  is still untested**: no deck asserts that two case-variant vectors are
  separately present in a `-r` rawfile under `distinguish`, and that is the
  whole of what remains on this bullet.
- Every site in "Silent-failure sites that gate `distinguish`" either diagnoses
  or behaves correctly. **Done**: gates 2 and 4 closed the last two,
  `src/xspice/evt/evtcheck_nodes.c:720` and `src/xspice/evt/evttermi.c:304`,
  both with `ng_ideq()`, and the four event-node *lookups* around them with
  `Evt_Node_Name_Eq()`. The harness is `tests/xspice/case/` under
  `-D casemode=preserve` and the new `tests/xspice/casedist/` under
  `-D casemode=distinguish`; both carry their own `spinit` because
  `tests/bin/spinit` loads no code models. `set_case_mode()` still calls the
  mode experimental, but no longer names any of these sites, and no longer
  names an open defect at all: `doc/codex/issues/0029`, `0027` and `0032` have
  each closed in turn, none of the three a gate, and with `0032` the clause ran
  out of defects to name. It named the mode's own limitation instead — a deck
  that spells one net two ways becomes a deck with two nets, silently, because
  both spellings are definitions — and **that subject closed after all**, with
  `doc/codex/issues/0068`: the node case is reported in every mode now, and the
  clause names what is still silent, which is a `.model`, `.subckt`, `.global`
  or `.param` name written two ways.
  `doc/claude/decisions/0018-node-name-collision-report.md` is the record.
  `doc/claude/decisions/0005-scale-vector-identity.md` decision 5 records why
  `doc/codex/issues/0034` was rejected as the next subject and why the clause
  was not simply emptied; `doc/claude/decisions/0004-unlet-vector-identity.md`
  decision 6 records the reasons the word does not rest on the clause alone.
- The frontend vector table no longer aliases case-variant names. **Done**,
  Phase 3 gate 3.
- A B source `V()` reference that misses by case is diagnosed rather than
  silently manufacturing a node. **Done**, Phase 3 gate 1,
  `doc/claude/decisions/0002-deferred-node-resolution-check.md`. The node is
  still created, because create-on-miss is what makes forward references work;
  what changed is that a node no card defines, whose name differs only in case
  from one that is defined, is reported on `cp_err` at the end of the parse,
  asserted by `tests/regression/casedist/bsource-node-case.cir` for the number
  and by `bsource-node-case-report.cir` beside it for the text and for the
  three silences (`doc/codex/issues/0036`). A reference that misses with **no**
  case variant present — a plain typo — was still silent in every mode when
  this bullet was written, as were the `.NOISE`/`.SENS`/`.TF`/`.PSS` node
  references, which have the same create-on-miss shape.
  **`doc/codex/issues/0028` closed both gaps on 2026-08-11**, at `17e429993`
  and `7b18264c4`, and is recorded in
  `doc/claude/decisions/0008-undefined-node-diagnostic.md`.
  `INPtermCaseCheck()` is now one scan with two reports: the near-miss half
  keeps its `distinguish` guard, and the plain-typo half —
  `no node named '%s'; it is referenced but no card defines it` — is **mode
  independent**, which makes it the one row of this feature that is not about
  case. All nine other create-on-miss reference sites take
  `INPtermInsertRef()`, so a `.SENS v(...)` on a manufactured node no longer
  clears the bit and suppresses the report; `sens-node-case-report.cir` is the
  guard and was RED before that change.
