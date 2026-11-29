# Spec: `savedeck` and `loaddeck`

## Status

Implemented on `ver_54`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

Files:

| file | part |
| --- | --- |
| `src/frontend/inp.c` | `com_savedeck()`, `com_loaddeck()`, `struct deck_origin`, its way through `inp_spsource()`, `inp_dodeck()`, `inp_reset()` |
| `src/frontend/inpcom.c`, `inpcom.h` | `struct deck_file`, the list of the files of a read (`note_read_file()`), `inp_set_modes()` |
| `src/frontend/inpc_stb.c` | `inp_stb_is_marker()`, `inp_stb_set_marker()` |
| `src/frontend/runcoms2.c` | `com_remcirc()` frees the origin |
| `src/include/ngspice/ftedefs.h` | `ci_mcorigin` |
| `src/frontend/cpitf.c` | `savedeck_version` |
| `tests/regression/opserver/savedeck-loaddeck.cir`, `tests/regression/pipeserver/serve-savedeck.srv` | the tests |

## 1. What is saved

Every circuit has a stored deck (`ci_mcdeck`): the text that `reset` builds
it from and that `alterparam` changes. It is the deck after
`inp_readall()`: every `.include` and `.lib` merged, the subcircuits and
models that nothing uses dropped, `.func` expanded, the instance lines of
subcircuits brought into the form numparam reads; and before numparam: the
parameters and brace expressions are not evaluated, and every model bin of a
subcircuit that is used is still there. The `.control` section is not in
it.

Reading a PDK to get this text is what takes the time: one sky130
`nfet_01v8` through the `.lib` line, 2.5 s and 331 MB. Building a circuit
from the text takes 0.01 s and 20 MB.

## 2. The commands

```
savedeck <file>
loaddeck <file>
```

`savedeck` writes the stored deck of the current circuit. `loaddeck` makes
such a file the current circuit by the path that `reset` takes
(`inp_spsource()` with no file): no search for a file, no pruning pass.
After it `alterparam`, `reset`, `set temp` and the analyses are as after the
`source` of the deck that was saved. Like `source`, it adds a circuit; the
circuit that was the current one stays loaded.

Neither prints a line of its own when it does its work. (A deck with
terminal probes of `stb` announces them at every build, also at this one.)
A failure is one line on the standard error and counts for `endreply`.

`savedeck` refuses, and writes nothing,

- when no circuit is loaded that was parsed;
- when the circuit has no stored deck that was read (a circuit that was
  reset by the old path, see `pipe-server.md` 3.1);
- when `alterparam` has changed the stored deck and `reset` has not built
  it since: a saved deck always is the text of a circuit that was built;
- when a file of the deck could not be named when it was read (a deck from
  the standard input);
- when a file of the deck has changed since it was read.

It writes beside the file and moves the result over it, so a reader never
sees half a deck.

`loaddeck` refuses, and loads nothing, in the cases of section 3, when the
file is not a saved deck or is not complete, and when no circuit can be
built from it. The circuit that was the current one is then still that
(the guard of the load).

## 3. A saved deck is never taken out of date

The reader keeps, for each read of a deck, the list of the files it opened:
the deck, every `.include`, every `.lib` file (`note_read_file()`), each with
its absolute path, its size and the time of its last change. The list goes
with the stored deck from circuit to circuit (`ci_mcorigin`).

`savedeck` writes into the file

- the build of the ngspice: the version, the date of the build, and on
  Linux the size and the time of the file of the program itself. The date
  is set when a build is configured, so a build that was only made again
  keeps it; the file of the program is another one after every link and
  after every copy;
- the variable `ngbehavior` and the case mode at the read;
- each file of the list, with a sum of its contents (FNV-1a, 64 bit).

`loaddeck` refuses the file when

- the build is another one;
- `ngbehavior` or the case mode of this session is another one;
- a file of the list is not there or has another size;
- a file of the list has another time and another sum. A file that was only
  written again with the same text is accepted.

So a model file that was edited, a PDK that was updated, an ngspice that
was built again or copied to another place: each makes the saved deck one
that is not loaded, and the caller reads the deck again and saves it again.

Not checked: `spinit` and `.spiceinit`, and the variables they set other
than `ngbehavior` and `casemode`. A program that changes them between the
save and the load has to keep its saved decks apart.

Nothing in the file depends on the working directory: the paths are
absolute, and `loaddeck` sets `inputdir` and the path for the files of code
models to the directory of the deck that was saved.

## 4. The format

Text, one line per card. Format 1:

```
* ngspice saved deck 1
* written by the command savedeck and read by the command loaddeck; it is not a netlist
*@ build <version> <date of the build> [<size> <time> of the program]
*@ behavior <ngbehavior, or ->
*@ casemode <fold|preserve|distinguish>
*@ probe <probe_is_given> <probe_alli_given>
*@ inputdir <directory of the deck>
*@ file <size> <seconds> <nanoseconds> <sum, 16 hex digits> <path>
*@ source <n> <name of a source of cards, for messages>
*@ cards <count>
<source> <line of the source> <compmod> <w> <l> <nf> <text of the card>
*@ end
```

A card carries what a card of the stored deck carries beside its text: the
source and the line for messages, the compatibility mode of the file it came
from, and the `w`, `l` and `nf` of a subcircuit instance, which the pruning
of model bins reads. `<source>` is an index into the `source` lines, `-1`
for none, `-2` for a marker card of `stb`. One blank separates the numbers
from the text, which is the rest of the line.

The file is for `loaddeck`. `source` does not read it.

`savedeck_version` is 1. It goes up when a saved deck of an older ngspice
is no longer read (the build check already refuses those) or when what
`loaddeck` checks changes.

## 5. Limits

- The commands that a `.control` section of the deck ran before the parse
  (`pre_osdi`, `pre_codemodel`) are not in the stored deck. A session that
  loads a saved deck has to have loaded those models itself.
- A deck that was read from the standard input or sent with `circbyline`
  has no file of its own in the list; its `.include` and `.lib` files are.
- The names of the sources of the cards are kept for as long as the process
  lives.

## 6. Tests

`savedeck-loaddeck.cir`: the loaded deck gives the solution of the deck as
read, to the last digit; `alterparam` and `reset` reach another bin on the
loaded deck; a stored deck that was changed and not built is not saved; a
file that is not a saved deck, a missing file and another format are
refused and the current circuit stays; a file of the deck that has changed
is refused, the same file written again is accepted.

`serve-savedeck.srv`: neither command prints a line.

With the sky130 library (`/home/analog/ngreq_opserver/repro`, not in the
tree): the saved deck of one `nfet_01v8` gives the 65 values of the `.lib`
deck at L = 0.15 and at L = 0.2 after a reset.
