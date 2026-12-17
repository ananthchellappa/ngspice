# Issue: An Instance Parameter on a `.model` Card Is Not Seen by the Set-Up of the Model

## Status

Cured in the compiler; nothing was changed in ngspice. Looked into on
2026-12-16 on branch `ver_55`, on the build of `48f5216ee`, with a
library that OpenVAF-Reloaded `e0a8ad69` compiled: every row of the
table below is right there. `tests/osdi/instparam-default.cmd` holds
rows 1 to 7 but for the last line of row 7, and three threads with the
six instances of its own deck; the two decks of row 8 and the second
`reset` of row 7 were run by hand (see under the table). The session
that works on the compiler says that from its commit `5962000d` on the
compiler works such a default out for each instance. A library that an
older compiler built still shows the difference. None was at hand, so
that was not measured again.

Recorded 2026-12-12. Seen on that day by the session that works on the
Verilog-A compiler and measured here the same day on the build of
`a7f92c7fa`, with a module compiled by OpenVAF-Reloaded `8ea6a5ae`.

One limit stays and is written down under "Limits": what a deck reads
back for such a parameter is the number of the model and not that of an
instance. The sensitivity analysis worked from that number and printed
a wrong sensitivity to such a parameter, without a message, 3e6 where
-1 is right on the deck of the test. That was no limit but a defect of
its own, found here: issue `0122`, resolved on 2026-12-17. The analysis
now asks the instance, which a library of OpenVAF-Reloaded from
`d6a432af` on answers, and leaves the parameter out, with a warning,
where the library hands out nothing.

## Summary

A Verilog-A module may have a model parameter whose default reads an
instance parameter:

```
(* type="instance" *) parameter real w = 1;
parameter real p = 2*w;
```

By the language the default of `p` is worked out with the `w` that the
instance has. ngspice takes an instance parameter on a `.model` card as
the value for every instance of that model. On 2026-12-12, with the
library of `8ea6a5ae`, the instances got it and the default of `p` did
not:

| deck | `w` in the module | `p` in the module |
| --- | --- | --- |
| `.model m pdep w=4`, `n1 a 0 m` | 4 | 2 |
| `.model d pdep`, `n2 a 0 d w=4` | 4 | 2 |
| `.model d pdep`, `n3 a 0 d` | 1 | 2 |

In the first two rows `p` is 2, twice the default of `w`, where the
instance works with `w` = 4; 8 is right in both. The compiler session
reports 8 for the first row from the other simulator it tests against
(not measured here).

On 2026-12-16, with the library of `e0a8ad69` and the same ngspice code
(see "Root Cause" for what changed in between), the module is
`tests/osdi/pdep.va`: `p` siemens from its terminal a and `w` siemens
from its terminal b to the reference node, with a source of 1 V at each
terminal of each instance. `w` and `p` in the module are read twice,
as the currents of the two sources and as the output variables `wv`
and `pv` of the instance; the two agree in every row. The last column
is what `@model[p]` and `showmod` have.

| row | deck | `w` in the module | `p` in the module | `@model[p]` |
| --- | --- | --- | --- | --- |
| 1 | `.model m pdep w=4`, `n1 a b m` | 4 | 8 | 2 |
| 2 | `.model m pdep`, `n1 a b m w=4` | 4 | 8 | 2 |
| 3 | `.model m pdep`, `n1 a b m` | 1 | 2 | 2 |
| 4 | `.model m pdep w=4`, `n1 a1 b1 m`, `n2 a2 b2 m w=3` | 4 and 3 | 8 and 6 | 2 |
| 5 | `.model m pdep w=4 p=5`, `n1 a b m` | 4 | 5 | 5 |
| 6 | the deck of row 4, an `op` behind each command: | | | |
| | `altermod m w = 5`: refused, see "Limits" | 4 and 3 | 8 and 6 | 2 |
| | `alter n1 w = 6` | 6 and 3 | 12 and 6 | 2 |
| | `alter @n2[w] = 7` | 6 and 7 | 12 and 14 | |
| | `altermod m p = 11` | 6 and 7 | 11 and 11 | 11 |
| 7 | `reset`, then `op` | 4 and 3 | 8 and 6 | 2 |
| | then `alter n1 w = 6`, `op` | 6 and 3 | 12 and 6 | |
| | then `reset`, `op` | 4 and 3 | 8 and 6 | |
| 8 | six instances of one model card with `w=4`, three threads (`set num_threads = 3`, `set osdi_threads_from = 1`), an `op` and a transient of 59 points, with KLU and with Sparse | 4 each | 8 each | |
| | the same with `w=3`, `w=5` and `w=0.5` on three of the six | 4, 3, 4, 5, 4, 0.5 | 8, 6, 8, 10, 8, 1 | |

Rows 1 to 7 were run with Sparse by hand; the test has them, but for
the last line of row 7, with KLU and with Sparse, and the two solvers
agree. One thread and three agree. An empty cell was not read.

What the test holds of the table is `w` and `p` in the module, with the
deck of its own, `tests/osdi/instparam-default.cir`: six instances over
four model cards, which are rows 1 to 5 in one circuit. On one thread
it has them through the commands of row 6 and of the first two lines of
row 7, with one `reset` for each solver. On three threads it has the
same six instances, `w` from the card on n1 and n4 and `w=3` beside the
card on n5, in an operating point and a transient: that is its row 8,
and not the six instances of one model card that the row names. The two
decks of row 8 and the second `reset` of row 7 were run by hand on
2026-12-16, with KLU and with Sparse, and are in no test. Of the last
column the test has the 5 of row 5 and the 11 of row 6; the 2 of the
other rows is the limit under "Limits", which no test holds.

## Impact

- With a library of a compiler before `5962000d` (as that compiler's
  session says; measured for `8ea6a5ae` alone): a model card or an
  instance line that sets a geometry gets model parameters that were
  derived from the default geometry, without a message. Such a library
  has to be compiled again.
- No model in the tree is known to depend on it.
- With a library of the newer compiler the module works with the right
  numbers. What a deck reads back with `@model[p]` is still the number
  of the model: see "Limits". The sensitivity analysis took that
  number for the one the instance works with and printed a wrong
  sensitivity to `p`: issue `0122`, resolved on 2026-12-17.

## Root Cause

In the compiled set-up code of the older library, as far as it can be
told without one. What is established here, on 2026-12-16, and what is
not:

Established by reading ngspice. `w` on a `.model` card never reaches the
model data of the module. It is written into each instance, at the time
the deck is parsed, as the `w` of an instance line is:

- `INPgetMod()` (`src/spicelib/parser/inpgmod.c`) finds no parameter `w`
  of the model, because the table of the model has the parameters from
  `num_instance_params` on alone (`osdi_create_spicedev()`,
  `src/osdi/osdiinit.c`). It finds `w` among the parameters of the
  instance and keeps the word and its value as text with the model,
  `GENmodel.defaults`.
- `INPdevParse()` (`src/spicelib/parser/inpdpar.c`) gives each instance
  of the model those words first and the words of its own line behind
  them, through `OSDIparam()` (`src/osdi/osdiparam.c`):
  `access(inst, NULL, id, ACCESS_FLAG_SET | ACCESS_FLAG_INSTANCE)`.
- `OSDImParam()` refuses a parameter below `num_instance_params`. The
  call `access(NULL, model, id, ACCESS_FLAG_SET)`, which this section
  named before, is made for parameters of the model alone: never for
  `w`.
- `OSDIsetup()` and `setup_again()` (`src/osdi/osdisetup.c`; the second
  runs for `OSDItemp()`, ahead of every analysis) call `setup_model`
  for a model and then `setup_instance` for each of its instances. The
  `w` of every instance is in the instance before the first of these
  calls. Both loops run on the thread that called; the threads of the
  loader evaluate instances, each with the one model of its card, and
  there is no copy of a model for a thread (`OSDIload()`,
  `src/osdi/osdiload.c`).
- Between `a7f92c7fa`, the build of 2026-12-12, and `48f5216ee`, of the
  six files named above: `inpgmod.c`, `inpdpar.c` and `osdiinit.c` are
  the same. `osdiparam.c` changed in one thing: `OSDIparam()` and
  `OSDImParam()` note that a parameter was set (`par_set`, for
  `resume`); what they write, and where, is the same. `osdisetup.c` and
  `osdiload.c` changed much in between, but at `a7f92c7fa`
  `OSDIsetup()` and `setup_again()` already called `setup_model` for a
  model and then `setup_instance` for each of its instances, and the
  load already evaluated each instance with its own data and the data
  of its model (`descr->eval(&handle, inst, model, sim_info)`), as they
  do now. So the difference between the two tables is not in ngspice.

Established by running the library of `e0a8ad69` (a few lines of C that
call it as the loader does, and the disassembly of its
`setup_instance`; `tests/osdi/README` has the numbers). The module has
a `p` in its model and one more in each instance. `setup_model` makes the
`p` of the model twice the `w` of the model, which is 1 in ngspice
whatever a card says, so that `p` is 2. `setup_instance` copies the `p`
of the model into the instance where the model says that `p` was given,
and makes it twice the `w` of the instance otherwise. The evaluation
reads the `p` of the instance.

Not established: what the set-up code of `8ea6a5ae` did. Its numbers
fit a library that has `p` in the model alone, worked out by
`setup_model` from the `w` of the model: that is the 2 of all three
rows. No library of that compiler was at hand, and that the change is
in the compiler from `5962000d` on is the statement of its session.
`e0a8ad69` is the one compiler measured here.

A change of the loader would not have cured it. Had ngspice written the
`w` of the card into the model as well, a library with `p` in the model
alone would have had 8 in row 1 and still 2 in row 2, and 8 for both
instances of row 4. The value belongs to the instance, and the compiled
code has to work it out there.

## Acceptance Criteria

1. With an instance parameter on the model card, a model parameter
   whose default reads it has the value that follows from the card.
2. With the parameter on the instance line the value follows from that
   line, and with the parameter on no card from its default.
3. Of two instances of one model, the one that gives the parameter
   itself has the value that follows from its own line.
4. A value that a card or `altermod` gives for the model parameter is
   that value.
5. Behind `alter` of the instance parameter the value follows the new
   one, and behind `reset` the deck's.
6. The same on several threads, with KLU and with Sparse.

Criterion 2 was worded "a deck that gives the parameter on the
instance, or not at all, behaves as before". That came from the table
of 2026-12-12, in which `w` = 4 on the instance line gave `p` = 2, and
was wrong for that row: the number was the defect itself. By the
language it is 8, and with the library of `e0a8ad69` it is 8.
Criteria 3 to 6 are new.

## Resolution

No change in ngspice. `tests/osdi/instparam-default.cmd` holds the
table with the module `pdep` of `tests/osdi/pdep.va`, compiled by
OpenVAF-Reloaded `e0a8ad69` into `tests/osdi/pdep_compact.osdi`: six
instances with `w` on the model card, on the instance line, on both, on
neither, and with `p` given beside `w`; a second analysis; `alter` of
`w`; `altermod` of `p`; `reset`; three threads; KLU and Sparse. It
reads each instance by the currents of its two sources and by its
output variables.

The test passes on the unchanged build, since the difference was in the
library. That it can fail was shown on copies, each run through the
driver of the directory:

- with a library of `pdep.va` in which `p` has the plain default 2,
  built with the same compiler and not kept, the test fails at its
  first check with "n1 works with p = 2 and w = 4 ..., expected p = 8
  and w = 4": the numbers of 2026-12-12;
- with `w=4` taken off the model card of n1 it fails there with p = 2
  and w = 1;
- with 8 expected for the instance that has `w=3` beside the 4 of its
  model card it fails with p = 6;
- without `osdi_threads_from` its last check fails: the process has no
  thread more behind the analyses than before them.

What it does not show is a library of an older compiler.

Run by hand on 2026-12-16 and held by no test:

- A transient that is stopped, `alter n1 w = 6`, `resume`: the first
  timepoint behind the resume has `p` = 12 and `w` = 6 for n1, and the
  other instance is as before.
- `.param ww = 4`, `.model pd pdep w={ww}`; `alterparam ww = 5`,
  `reset`: `w` = 5 and `p` = 10.
- The sensitivity of the current at a to `w` of an instance is -2 A
  per unit, and 0 where the card gives `p`: `p` follows a `w` that the
  analysis moves.
- A module of its own with a second model parameter whose default
  reads the first, `fixed = 2 * w` and `next = 3 * fixed`, compiled
  with `-s` and without: `next` is three times the `fixed` of each
  instance, 6 with `w` on no card, 18 with `w=3` on the instance line,
  6e9 with `w=1e9`, 24 with `w=4` on the model card, and 27 with
  `fixed=9` on the model card, with and without `w=3` on the instance.
  The session that works on the compiler reports the same numbers of
  `fixed` from its own runs on the build of `69da1e354`. `fixed=5` on
  an instance line is refused, "unknown parameter (fixed)", and the
  circuit is not parsed.

## Limits

Not changed, and no test holds them.

What a deck reads back. `p` is a parameter of the model for ngspice:
`@model[p]` and `showmod` have it, `@instance[p]`, `show` and
`alter instance p = ...` do not ("Error: no such parameter p."). What
they have is the `p` of the model, 2 in rows 1 to 4 where the instances
work with 8, 8, 2, and 8 and 6. One number for a model cannot be that of
two instances with different `w`. The library of `e0a8ad69` does not
hand out the `p` of an instance: `access()` returns the `p` of the model
for that parameter, and `NULL` with `ACCESS_FLAG_INSTANCE`. The loader
has nothing to read it with. (A library of `d6a432af` or later hands
it out for that call. The sensitivity analysis reads it, issue `0122`;
no command does, and what a deck reads back is as this paragraph says
with either library.) A module can show it as an output
variable, as `pdep` does with `pv`. In the other direction,
`@model[w]` is refused ("Error: no such parameter w."), and `@instance[w]`
has the `w` of each instance, also the one that came from the card.

The sensitivity analysis was no limit: it worked from the number that
is read back, the `p` of the model, and printed a wrong sensitivity to
`p` for every instance that works with another `p`, 3e6 where -1 is
right on the deck of the test, without a message. That was a defect,
found while this issue was looked into and not cured with it: issue
`0122` has the table, the cause and the cure of 2026-12-17. With a
library of `d6a432af` or later the analysis has the derivative at the
`p` of the instance; with the library of `e0a8ad69`, which the test of
this issue uses, it leaves `p` of such an instance out and says so.

`altermod` of the instance parameter. `altermod <model> w = 5` is
refused with "Error: no such parameter w." and changes nothing, for
this and for every other device: the command has the parameters of the
model alone, and the `w` of the card is with the instances by then. The
test holds the refusal. `alter` of each instance does it, or
`alterparam` and `reset` where the card has `w` from a `.param`.

Not run: the shared library (`ngSpice_Reset`); this tree has no build
of it.

## Also Met, Not Changed

`altermod m w = 5` on a model whose name begins with m, as the model of
the first table is called, prints two lines more: "Error: Can't access
width instance parameter." and "Error: alter of w refused, the device m
is unchanged." `com_alter_common()` (`src/frontend/device.c`) takes a
name that begins with m together with `w` or `l` for the size of a MOS
device that may need another model bin, for `altermod` as for `alter`.
The command is refused either way. The models of the test are not
called so.
