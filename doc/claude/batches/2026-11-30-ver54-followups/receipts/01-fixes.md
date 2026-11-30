# Receipt 01: two fixes, and the review that changed both

Questions 2 and 8 of the owner's answers. Build `build-ver_54/`, `ngheavy
make -j4`. The commits named here are the ones that stayed; a first pair
was made, reviewed and taken back before anything was pushed (section 3).

## 1. The first card of a subcircuit is a binned `.model` that is dropped (`351c6cd49`)

`subckt.c`, the pruner of binned cards in `doit()` (hs and spe): a card
was unlinked through the card before it, `line_free_x(prev->nextcard,
FALSE)`, and the first card of a subcircuit has none. The card is now
freed by itself and the deck begins behind it.

### What it takes to get there, on the fork

The pruner runs only for an instance line with `w` and `l`.

| the subcircuit | before the fix | after |
|---|---|---|
| parameters on the `.subckt` line (`l=1 w=1 nf=1`), the models first | loads: a `.param` card is put in front of the models | the same |
| a `.param` card anywhere in the body, the models first | loads: `inp_reorder_params_subckt()` moves it to the front | the same |
| no parameter at all, the models first, a MOS device; `l`, `w`, `nf` **and `m=`** on the instance line | **status 139** | **loads on the right card**, `@m.x1.mn[m] = 2` |
| the same without `m=` | **status 139** | `Mismatch: 0 formal but 3 actual params`, status 1 |
| no parameter, a resistor and no MOS device, or no device | `Mismatch`, status 1, no fault: a model that no device uses is not in the expanded deck (`listing e`) | the same |

So on the fork the fault needs a subcircuit with no parameter of its own.
With `m=` on the instance line such a deck is accepted (the subcircuit
takes `m` without having it, and `l`, `w`, `nf` beside it are dropped
without a word), and it loads now where it ended ngspice before, on
ngspice 45.2, `ver_53` and upstream as well. Without `m=` the deck is in
error and now gets its error message.

### On upstream it is a valid deck

Found by the review. Plain upstream `8077acf20`,
`../decks/model-first-params-line.cir` under `-D ngbehavior=hsa`: the
first row of the table, parameters on the `.subckt` line and the models
first.

| binary | result |
|---|---|
| ngspice 45.2 | `x1:card.1` |
| `ver_54` before and after the fix | `x1:card.1` |
| upstream `8077acf20` | **segmentation fault, status 139** |
| upstream `8077acf20` with `-D noremcomments` | `x1:card.1` |

Upstream's `caa0bd377` (2026-11-26) takes the comment cards out of the
deck before the expansion, and the card that stood in front of the models
is one of them. The fork did not take that commit (triage section 4, "by
need"; the owner's answer 6 is "none for now"), so the fork never had
this. If `caa0bd377` is ever pulled, this fix has to be there first, and
it is. The hunk of this fix applies to upstream's `subckt.c` (`git apply
--check`). When this receipt was written it was not reported upstream:
the owner had chosen two other reports before this was known. *Later the
same day* the owner asked for it: report 3 of `../upstream/SUBMIT.md`,
with the hunk built and run on upstream.

### RED and GREEN

- `tests/regression/model/binning-model-first.cir`: four decks that load,
  with `m=2` on the instance line: the first card dropped; two dropped in
  a row; a size on the top edge, where every card goes and the cards are
  read again; the first and third dropped. **RED** on the binary of
  `dc39ce693` (md5 `01af0f8e…`): segmentation fault at the first deck,
  status 139, FAIL in `check.sh` (57 expected lines missing). **GREEN**:
  the four cards wanted, `m = 2` each.
- `tests/regression/pipeserver/serve-fatal-binmodel.srv`: the error path.
  A divider, then a deck of that kind without `m=`, then the divider is
  asked again; then a second such deck with one model card, so that no
  card is left for the device. **RED**: `FAILED status: expected 0, got
  139`; the output ends after `A status=ok errors=0`. **GREEN**: both
  decks `status=fail errors=1`, the divider solved after each.

The reviewer ran five decks of these shapes under valgrind on the fix:
clean. I did not run valgrind.

## 2. A section that opens on the first line of a library (`5bcdd9027`)

`inpcom.c`: `inp_read()` takes the end-of-line comments off what it has
read from the second card on, because the first card is the title in the
file ngspice was given. A library is searched for its sections right
after it is read, before the strip of the file that refers to it gets to
its cards, so `.lib first $ comment` on its first line opened no section.
`read_a_lib()` now takes the comment off the first card of a library
(`strip_first_card_of_lib()`), after each of its two reads.

- **RED**, `check.sh` on the binary of `dc39ce693`:
  `ERROR, library file secinc-first.lib, section definition first not
  found`, status 1, FAIL.
- **GREEN**: `v(2) = 0.666667`, 11 of 11 in
  `tests/regression/lib-processing`.

Other binaries, `secinc-3.cir`: ngspice 45.2, plain upstream `8077acf20`
and `ver_53` all `section definition first not found`, status 1.

Only `$` is in the test; the reviewer's decks with `;` and `//` on the
first line of a library load as well (below).

## 3. The first pair of commits, and what the review found

A first pair (`f51b1f720`, `d7dbd02a3`) was committed with the full gates
green (511 PASS, 1 FAIL) and then given to an independent reviewer with
this receipt. Three findings were blocking; all three are right, and I
reran each.

1. **Upstream crashes on a valid deck.** Section 1 above. My receipt said
   upstream "has the fault as well" and that every deck that reaches it
   is in error; the second half was true of the fork only.
2. **"I found no deck that loads after the fix and crashed before it" was
   false.** The `m=` deck of the table. The message of `f51b1f720` said
   such a deck is in error, and its only test was the error path.
3. **The first fix of item 2 changed how included files are read.** It
   started the strip at the first card for every file read at depth above
   0, on my claim that an included file's first line "is stripped twice
   and the second time finds nothing". Not so. The strip at depth 1 runs
   with other settings than the later one, and other code runs between
   the two:
   - `../decks/include-first-line/c3.sp`, a `*ng_script` file that
     includes a file whose first line is `echo first $foo done`: `first
     bar done` before, `first` after. A regression.
   - an included file under `ngbehavior=ps` whose first line is a
     `.model ... iswitch(...) ; comment`: a different switch model and
     `v(2)` after. (The new value was the one the card gives on any later
     line, so arguably a correction; it was not asked for and not
     tested.)
   - two more, one of them a change for the better.

What was done:

- Both commits were taken back (`git reset` to `dc39ce693`; nothing was
  pushed) and made again.
- Item 1: the message says what the deck with `m=` does, and
  `binning-model-first.cir` tests the decks that load.
- Item 2: the change is now in `read_a_lib()` and touches the first card
  of a library only. The reviewer's 66 decks (includes with `$`, `;`,
  `//`, `.control`, command files, depth 2, PSPICE and LTspice modes;
  libraries with a first-line section) were run on the binary of
  `dc39ce693` and on the new build, each with no mode, `ps`, `ltps` and
  `hsa`: 264 runs, 18 differ, and all 18 are a library whose first line
  opens a section (16) or `secinc-3.cir` (2), which stopped before and
  load now. No include deck differs in any mode.

The second pair was not reviewed again.

## Found, not fixed

- **A file included from a command file loses the text behind a `$`** on
  every line but the first: `echo second $foo done` in `c3.inc` prints
  `second`. The strip of an included file runs without the rule of a
  command file. The same on the binary of `dc39ce693`; not from this
  batch.
- `if (!su_deck)` behind the pruner cannot be reached: the cards of a
  subcircuit always end in the commented `.ends` card (the reviewer's
  reading; not checked by me).
