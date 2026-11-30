# Upstream reports: texts ready to paste

**Nothing has been posted.** Two bug reports, each with a patch against
upstream's tip. Both defects came with commits of this autumn and are fixed
on `ver_54` (`a72e47bc2`, `87bbc6d92`).

Everything below was measured on 2026-11-30 on upstream `pre-master-48`
tip `8077acf20`, built in `/home/analog/dev/scratch/upstream-pm48`, and on
`/usr/bin/ngspice` 45.2. `8077acf20` is still the tip by `git ls-remote`
on that day.

**A third defect is not written up here, and it is the most serious of
the three.** The review of this batch found that plain upstream ends with
a segmentation fault on a deck that is valid and loads on 45.2: a
subcircuit with its parameters on the `.subckt` line whose first card is
a binned `.model` that is dropped, under hs. It came with `caa0bd377`
(comment cards are taken out before the expansion). You did not choose
the crash for a report, and when you chose it looked like an old fault on
decks that are in error. `../receipts/01-fixes.md`, "On upstream it is a
valid deck". Say so and I write it up; the fork's fix for it applies to
upstream's `subckt.c` and has not been built there.

Before posting:

- Run the decks yourself once, or decide that this file is enough: each
  text says "I".
- Decide whether to keep the AI sentence, the same choice as on the earlier
  submissions. **Both patch files also carry a `Co-Authored-By: Claude
  Fable 5.2` line** in their message, as the patch for bug 889 did; take
  it out of the files if you drop the sentence.
- Look at the bug list for a ticket on either subject. I did not search
  the tracker.
- Report 2 is narrow (see its second paragraph). It is worth a ticket
  because the patch is small and the fault is a load that stops; if you
  would rather send only report 1, nothing in report 1 depends on it.

What was not measured:

- **The parents of `3d4bf79ab` and `faf926c6f` were not built.** "Since"
  in both texts rests on `git log -S` (the code in question came with
  those commits) and on 45.2 loading the decks, not on a build of each
  side.
- **Neither patch went through `make check` alone.** The run was with
  both: 79 PASS and 1 FAIL plain, 81 PASS and the same FAIL patched, and
  the two runs differ only in the two tests the patches add. Each body
  says exactly that. Each patch was built alone or on top of the other
  and its own deck run.
- `make check` was run with `DISPLAY` unset. `alter-1.cmd` fails that way
  on plain upstream too.

An independent reviewer reran both decks on plain upstream and on 45.2
and found every stated output true; the patched results are from this
session's runs only. The reviewer's notes on the first draft are worked
in: the message of patch 1 now says what it does not cover, the counts in
the bodies are the measured ones, and report 2 mentions
`INPbinOuterMax()`.

Decks are in `decks/`, patches in `patches/`. Each patch applies alone on
`8077acf20` (`git apply --check`) and carries its own test.

---

## Report 1: bug ticket

Where: https://sourceforge.net/p/ngspice/bugs/

Title: `.lib section line with an end-of-line comment: its .include lines are skipped (since 3d4bf79ab)`

Attach: `decks/1-section-comment.cir`, `decks/1-lib.lib`, `decks/1-part.inc`, `patches/0001-inpcom.c-a-.lib-section-line-with-a-comment-keeps-it.patch`

Body:

```
Version: pre-master-48 8077acf20. ngspice-45.2 loads the deck below.

A library section whose opening line has a comment behind the name loses its .include lines.

1-lib.lib:
* a library whose section line has a comment behind the name
.lib tt $ typical
.include 1-part.inc
.endl tt

1-part.inc:
.param rval=2k

1-section-comment.cir:
a library section with a comment behind its name
v1 1 0 1
r1 1 2 1k
r2 2 0 {rval}
.lib '1-lib.lib' tt
.control
op
print v(2)
.endc
.end

8077acf20: "Undefined parameter [rval]", exit 1.
ngspice-45.2: v(2) = 6.666667e-01.
Without the comment both load. The same happens with ";" and "//" in place of "$".

The cause, from the code: since 3d4bf79ab inp_read() follows an .include line of a library only inside the section that was asked for, and it decides that with is_section_definition() on the line as it was read. That function takes ".lib <name>" with nothing behind the name, so with a comment the line opens no section and the .include is skipped. The comments are stripped at the end of inp_read(); find_section_definition() then does find the section, without the content of the file. I did not build the parent of 3d4bf79ab; "since" is from git log -S in_lib_section.

Patch attached, against 8077acf20. It tests the line without its end-of-line comment, with inp_stripcomments_line() on a copy. With it the deck gives v(2) = 6.666667e-01. It adds tests/regression/lib-processing/ex5a.cir, which fails without the change ("Undefined parameter [rc1]").

One case the patch leaves as it is: when the section opens on the very first line of the library file and has a comment behind its name, the section is not found at all ("section definition ... not found"). That is older, ngspice-45.2 does the same, because the comment strip at the end of inp_read() skips the first card.

make -k check with DISPLAY unset: 79 PASS and 1 FAIL (alter-1.cmd) on 8077acf20. I ran it once with this patch and the patch of my other report of today together: 81 PASS and the same FAIL, the two more being the tests the two patches add.

I checked this with help from an AI coding assistant (Claude); I have reviewed the results.

Ananth
```

---

## Report 2: bug ticket

Where: https://sourceforge.net/p/ngspice/bugs/

Title: `hs/spe binning: the pruner takes wnflag from the circuit loaded before (since faf926c6f)`

Attach: `decks/2-wnflag-previous-circuit.cir`, `patches/0002-subckt.c-bin-on-the-wnflag-of-the-session-not-of-the.patch`

Body:

```
Version: pre-master-48 8077acf20. ngspice-45.2 loads the deck below on x1:card.1.

Under hs and spe, doit() in subckt.c drops the .model cards of the bins that a size does not fit, and since faf926c6f it asks INPgetWnflag() which width to bin on. INPgetWnflag() uses cp_getvar(), and when there is no variable wnflag, cp_getvar() goes on to the options of the current circuit. While a deck is being expanded its own circuit does not exist yet, so that is the circuit loaded before it. INPgetModBin() runs later, when the new circuit is the current one, and does not see those options. The two then bin on different widths and the load stops with "could not find a valid modelname".

It needs a session with two decks, the first with .option wnflag=0, and the variable wnflag absent when the second is read: after "unset wnflag", or when the first deck was loaded with no compatibility mode and hs is set afterwards. So it is narrow; a program that keeps one ngspice running and loads deck after deck can get there.

2-wnflag-previous-circuit.cir (it sets ngbehavior itself, no .spiceinit needed):
wnflag is read from the circuit that was loaded before
.control
set ngbehavior=hsa
circbyline * first deck: .option wnflag=0
circbyline .option wnflag=0
circbyline v1 1 0 1
circbyline r1 1 0 1k
circbyline .end
op
unset wnflag
circbyline * second deck: no wnflag anywhere
circbyline .option scale=1u
circbyline .subckt dut d g s b l=1 w=1 nf=1
circbyline mn d g s b card l=\{l\} w=\{w\} nf=\{nf\}
circbyline .model card.2 nmos level=54 version=4.8 lmin=1.5e-7 lmax=1e-6 wmin=3e-6 wmax=1.01e-3
circbyline .model card.1 nmos level=54 version=4.8 lmin=1.5e-7 lmax=1e-6 wmin=4.2e-7 wmax=3e-6
circbyline .ends dut
circbyline vd d 0 0.9
circbyline vg g 0 0.9
circbyline x1 d g 0 0 dut l=0.5 w=15 nf=15
circbyline .end
op
showmod m.x1.mn : model
.endc
.end

8077acf20: "could not find a valid modelname" for m.x1.mn.
ngspice-45.2: x1:card.1 (one finger is 1 um).

I did not build the parent of faf926c6f; "since" is from git log -S INPgetWnflag on subckt.c.

Patch attached, against 8077acf20. doit() reads wnflag from the variables of the session only; under hs and spe an .option wnflag of the deck itself is such a variable by then (inp_set_wnflag()). With it the deck loads on x1:card.1. It adds tests/regression/model/binning-wnflag-session.cir with the two sequences above; both stop without the change.

INPbinOuterMax(), one line above in doit(), reads its variable the same way. I left it: I found no wrong result from it. With a binoutermax left over from the circuit before, a deck without the option that has a size on the top edge still stops with "could not find a valid modelname", which is what it should do.

make -k check with DISPLAY unset: 79 PASS and 1 FAIL (alter-1.cmd) on 8077acf20. I ran it once with this patch and the patch of my other report of today together: 81 PASS and the same FAIL, the two more being the tests the two patches add.

I checked this with help from an AI coding assistant (Claude); I have reviewed the results.

Ananth
```
