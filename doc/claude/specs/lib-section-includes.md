# Spec: `.lib <file> <section>` reads the files of the sections it takes

## Status

Implemented on `ver_54`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

It answers item 10 of the request of the xschem session
(`doc/claude/feedback/xschem_opserver/FINDINGS.md`), which was added after
the rest of that request had been answered.

Files:

| file | part |
| --- | --- |
| `src/frontend/inpcom.c` | `lib_reading`, `is_section_definition()`, the test in `inp_read()`, `read_section_include()`, `expand_section_includes()`, their calls in `read_a_lib()` and `expand_section_ref()` |
| `tests/regression/lib-processing/secinc-1.cir`, `secinc.lib`, `secinc/` | the test |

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

A second effect: a file that only a section nobody takes includes had to
exist.

## 2. Now

While a library file is read (`lib_reading`, set by `read_a_lib()` around
its `inp_read()`), an `.include` line inside a section definition is not
followed. It stays a card of the library, as it was written.

When a section is taken, `expand_section_includes()` goes over its cards,
from the `.lib <name>` card to the `.endl`, and reads the file of each
`.include` card (`read_section_include()`). The cards of the file are put
in behind the card, in the library's own copy, so a section that is taken
a second time is not read again. After that the `.lib` lines inside the
section are expanded as before, also those that the included files hold.

The card goes through `inp_read()` as a file of one line. So the file is
looked for, read, checked for its encoding, and its cards are marked,
exactly as for an `.include` line of a deck: the folder of the file that
holds the line first, `.incpslt` with its compatibility mode, the files
that the included file includes in turn.

What is as before:

- An `.include` line of a library file outside every section is followed
  when the file is read. Such a file may hold section definitions, and the
  `.include` lines inside those are left alone in the same way.
- A library file is read once for a deck, however many sections are taken.
- The cards that reach the deck are the same, in the same order. For the
  sky130 deck of the request the stored deck has the same 2018 cards with
  the same text.

What differs:

- A file of a section that nobody takes is not opened. It need not exist.
- The folders of such files are not added to `sourcepath`.
- The line number of a card of an included file, in a message, is its line
  in that file. It used to be a count over the whole library with every
  file of every section in it.
- The list of the files of a read (`saved-deck.md` section 3) holds the
  files that were read: 142 for the sky130 deck, where it held 217.

## 3. What is taken for a section definition

`.lib` followed by one word, on the line as it was read. A line with a
comment behind the name is not taken for one; the `.include` lines of that
section are then followed while the file is read, as before, which costs
time and nothing else.

In the compatibility modes `lt`, `ps` and `s3` there are no sections: a
`.lib` line there is an `.include` line, and nothing of this applies.

## 4. Limits

- Two things that were never read in a useful way are not read in a useful
  way now, and differently: a continuation line (`+`) directly behind an
  `.include` line of a section, and a file that holds an `.endl` for the
  section that includes it.
- `read_section_include()` writes the one line to a temporary file
  (`tmpfile()`), once per `.include` card of a section that is taken.
- The message of a model or a card of an included file names its line in
  the file that holds it; with an `.include` inside that file the count is
  the one of the innermost file, as for a deck.

## 5. Tests

`secinc-1.cir`: a library of three sections. The deck takes `outer`, which
takes `used` by a `.lib` line of its own and includes a file; the deck
takes `used` a second time itself; `used` includes a file that includes
another one from its own folder. The third section includes a file that
does not exist. The three resistor values come from the three files. On
`ver_53` the deck ends with `Could not find include file`.

With the sky130 library (`/home/analog/ngreq_opserver/repro`, not in the
tree): `f10_lib_reads_every_section.sh` gives 0.13 s and 28 MB for the
library as shipped (0.19 s while the test suite ran beside it), where it
gave 2.5 s and 331 MB, with the 132 values of the deck that names a
one-section copy, which takes 0.12 s.

With two other PDKs of this machine, one transistor each, the `ver_53`
binary against this one: gf180mcuD (`sm141064.ngspice typical`, whose
sections hold `.lib` lines and no `.include`) gives the same values in the
same time; ihp-sg13g2 (`cornerMOSlv.lib mos_tt`) gives the same messages
but for the line numbers in them, in 0.01 s where it took 0.08 s (its
models need an OSDI library that was not loaded, so there are no values to
compare).
