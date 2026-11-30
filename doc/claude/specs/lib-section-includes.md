# Spec: `.lib <file> <section>` reads the files of the section it takes

## Status

On `ver_54`, as upstream built it. This file describes what is in the tree.
It is written from the code; where it and the code could disagree the code
decides and the difference is a defect of this file.

The reader is upstream's commit `3d4bf79ab` (on `ver_54`: `c88a3e391`), with
two fixes of the fork on top (`a72e47bc2` and `5bcdd9027`, section 4). It replaces the reader
that `ver_54` had for a few hours as `e56d981b2`, which did the same thing
another way and is reverted (`519bc0e85`); section 6 says what differs.

It answers item 10 of the request of the xschem session
(`doc/claude/feedback/xschem_opserver/FINDINGS.md`).

Files:

| file | part |
| --- | --- |
| `src/frontend/inpcom.c` | `struct library` with its `section`, `find_lib()`, `is_section_definition()`, `read_a_lib()`, the parameter `lib_section` of `inp_read()` and its test of each line |
| `tests/regression/lib-processing/ex4a.cir`, `ex4*.lib`, `ex4*.inc` | upstream's test |
| `tests/regression/lib-processing/secinc-1.cir`, `secinc-2.cir`, `secinc-3.cir`, `secinc.lib`, `secinc-cmt.lib`, `secinc-first.lib`, `secinc/` | the fork's tests |

## 1. Before

`.lib <file> <section>` is expanded in two steps. `read_a_lib()` reads the
whole library file once, with `inp_read()`, and keeps the cards.
`expand_section_ref()` then finds the section, `.lib <name>` to `.endl`, and
copies its cards into the deck.

`inp_read()` follows every `.include` line while it reads. So the first step
read the files of every section of the library file, and the second step
threw nearly all of them away.

The library file of a PDK has one section per corner, and every section
includes the same model files. `sky130.lib.spice` has 49 sections with 635
`.include` lines; the section `tt` has 13. One sky130 transistor through
`.lib sky130.lib.spice tt` took 2.5 s and 331 MB, of which the section
itself needs 0.1 s and 27 MB. Every run that names a corner paid this.

## 2. Now

`read_a_lib()` reads the library file for one section: it hands the name of
the section to `inp_read()` (`lib_section`). `inp_read()` follows an
`.include` line of the library file only between the `.lib <name>` line of
that section and its `.endl`. Every other `.include` line of the library
file stays a card, as it was written, and nobody reads it: the cards of the
other sections and the cards outside the sections never reach a deck.

A file that the section includes is read whole, with every `.include` line
in it, as before.

The library that was read is kept under its file and its section
(`find_lib()`). A second `.lib` line for the same file and the same section
takes the cards that are there. A `.lib` line for another section of the
same file reads the file again.

**A section that is not in the library file itself.** A file that the
library includes may define the section. When the first read does not find
the section, the file is read once more with every `.include` line
followed, as before this change. If the section is there then, a warning
says so (`section ... is defined in a file that library ... includes`); if
it is not, the error is `section definition ... not found`, as before.

What is as before:

- The cards that reach the deck are the same, in the same order. For the
  sky130 deck of the request the stored deck has the same 2018 cards with
  the same text, and the same `w`, `l`, `nf` and compatibility mode on each.
- The `.lib` lines inside a section are expanded after the section is
  found, also those that an included file holds.
- The compatibility modes `lt`, `ps` and `s3` have no sections: a `.lib`
  line there is an `.include` line, and nothing of this applies.

What differs from `ver_53`:

- A file of a section that nobody takes is not opened. It need not exist.
- A file that an `.include` line outside every section names is not opened
  either, unless the section is not in the library file itself. It need
  not exist. On `ver_53` it had to.
- The folders of such files are not added to `sourcepath`.
- A library file is read once for each section that is taken from it, not
  once. One file with many sections that are all taken costs time: section
  5.
- The list of the files of a read (`saved-deck.md` section 3) holds the
  files that were read: 142 for the sky130 deck, where it held 217.
- The line number of a card in a message counts the cards of the library
  file as it was read for that section. For the first section of a file it
  is the number `ver_53` gave.
- The table of libraries (`N_LIBRARIES`, 1000) holds one entry for each
  file and section, where it held one for each file.

## 3. What is taken for a section definition

`.lib` followed by one word (`is_section_definition()`); quotes around the
word are allowed. `find_section_definition()` uses the same test on the
cards that were read, so the two agree.

## 4. The fix of the fork: a comment behind the name

`inp_read()` tests each line as it was read, with its end-of-line comment
still on it. The comments are stripped at the end of the read
(`inp_stripcomments_deck()`). So with upstream's reader as it stands

```
.lib tt $ typical
.include models.inc
.endl
```

is not a section while the file is read, and `models.inc` is not read; it
is a section when it is looked for, it is found, and it reaches the deck
with an `.include` card that nobody expands. The deck ends with `Undefined
parameter` for what the file defines. The same with `;` and `//`. Such a
library loads on ngspice 45.2 and on `ver_53`.

`a72e47bc2` strips the comment from a copy of the line before the test
(`inp_stripcomments_line()`, with the rule of a `.control` section when the
read is inside one, as `inp_stripcomments_deck()` does).

This is a defect of upstream's commit and is at upstream's tip `8077acf20`.
A report with a patch is written and not posted:
`doc/claude/batches/2026-11-30-ver54-followups/upstream/SUBMIT.md`.

### The first line of a library

`inp_stripcomments_deck()` starts at the second card of what `inp_read()`
has read, because the first card is the title in the file ngspice was
given. A library is searched for its sections right after it is read,
before the strip of the file that refers to it gets to its cards, so
`.lib <name> $ comment` on the first line of a library was never a
section: `section definition <name> not found`, on ngspice 45.2, `ver_53`
and upstream's tip alike. `5bcdd9027` takes the comment off the first card
of a library in `read_a_lib()` (`strip_first_card_of_lib()`), after each
of its two reads.

The first line of an included file is left as it was: it is stripped
later, by the file that includes it, under that file's rule. A draft that
started the strip at the first card of every file read at depth above 0
changed what a command file reads from the first line of a file it
includes, and was dropped
(`doc/claude/batches/2026-11-30-ver54-followups/receipts/01-fixes.md`,
section 3).

## 5. Cost

One transistor, three runs each, `ver_53` against `ver_54`:

| library line | `ver_53` | `ver_54` |
| --- | --- | --- |
| sky130 `sky130.lib.spice tt` (49 sections of `.include` lines) | 2.5 s, 331 MB | 0.13 to 0.17 s, 28 MB |
| gf180mcuD `sm141064.ngspice typical` (a section of some 30 `.lib` lines into one file of 755 kB with 117 sections and no `.include`) | 0.02 s, 24 MB | 0.12 to 0.13 s, 36 MB |
| ihp-sg13g2 `cornerMOSlv.lib mos_tt` | 0.07 s, 24 MB | 0.01 to 0.02 s, 16 MB |

The values are identical in each row (sky130: 132 values; gf180: the
standard output; IHP: the standard output with the PSP model loaded from
its OSDI file).

gf180 is slower than it was: its 755 kB file is read once for each of the
sections that `typical` takes from it. A library that was read with no
`.include` line left out is good for every section; keeping it under the
file alone in that case would give the 0.02 s back. Not done: it is a
second change to upstream's reader, for 0.1 s at a load.

## 6. Against the reader of `e56d981b2`

`e56d981b2` left the `.include` lines of every section alone while the file
was read, and read the files of a section when the section was taken. It
read the library file once.

| | this reader | `e56d981b2` |
| --- | --- | --- |
| a section defined in a file that another section includes | found, with a warning | not found, the load stopped. It loads on `ver_53` |
| an `.include` outside every section | not followed | followed |
| a missing file outside every section | no error | error, as on `ver_53` |
| a section line with a comment behind the name | a section (with the fix of section 4) | not a section; its files were read with the library, a missing file of such a section was an error |
| the library file | read once for each section taken | read once |
| the line number of a card of an included file | a count over the library | its line in its own file |

## 7. Tests

`ex4a.cir` (upstream): a library with `.include` lines of missing files
before, between and inside the sections that are not taken; a section that
takes another section of the same file; a section that is defined in a
file which a section of another library includes. It fails on
`e56d981b2`.

`secinc-1.cir` (the fork's, unchanged from `e56d981b2`): a library of three
sections. The deck takes `outer`, which takes `used` by a `.lib` line of
its own and includes a file; the deck takes `used` a second time itself;
`used` includes a file that includes another one from its own folder. The
third section includes a file that does not exist. On `ver_53` the deck
ends with `Could not find include file`.

`secinc-2.cir` (the fork's): three sections whose `.lib <name>` line has a
comment behind the name, one for each of `$`, `;` and `//`, and a fourth
that nobody takes and whose file does not exist. On upstream's reader as
picked it ends with `Undefined parameter [rc1]`; on `ver_53` and on
`e56d981b2` it ends with `Could not find include file`.

`secinc-3.cir` (the fork's): a library whose first line opens a section
and has a comment behind the name. Before `5bcdd9027` it ends with
`section definition first not found`.
