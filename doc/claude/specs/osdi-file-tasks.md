# Files that a Verilog-A module writes: `$fopen`, `$fclose` and the file tasks

Status: the simulator's half is built and is described here as it is,
2026-12-21. A Verilog-A module that an OSDI library holds can open
files, write to them with `$fdisplay`, `$fwrite`, `$fstrobe`,
`$fmonitor` and `$fdebug`, and close them. The compiler makes the text
of a task and hands every call to the simulator; what a call does to a
file is decided in the simulator, in `src/osdi/osdicallbacks.c`
("The files of a run").

| | |
| --- | --- |
| built | the three entries `osdi_fopen`, `osdi_fclose` and `osdi_fwrite` of a library are filled by name, as `osdi_log` is (section 1) |
| built | descriptors: multichannel descriptors, file descriptors, the standard streams (section A) |
| built | one table of names for a run; a second analysis card appends, a new run makes the files anew, a run that is resumed appends (section B) |
| built | `$fdisplay`, `$fwrite`, `$fstrobe` and `$fmonitor` write once for each accepted point, `$fdebug` in every iteration (section C) |
| built | `$fclose` takes effect where the point is accepted (section D) |
| built | two threads that evaluate instances do not write into each other's line or table (section E) |
| built | nothing is left behind by `reset`, `remcirc`, a second run, a run that fails, a run that is left stopped, `quit` (section F) |
| not built | a task that reads a file (`$fgets`, `$fscanf`, `$fread`, `$feof` and the like): a file can be opened for reading and nothing reads it |
| not built | `$fflush`: a file is whole where the run ends or stops (section B), not before |
| not built | anything about `%m` in a text: it prints what the compiler makes of it, the simulator does not look into a text |
| not run | the shared library (`libngspice`): its part is read in the code, see section F |

## 1. What a library asks of the simulator

A library in which one of these tasks can run has three global
pointers beside `osdi_log`, which are NULL in the file. The simulator
fills each by name when it loads the library (`INIT_CALLBACK` in
`load_object_file()`, `src/osdi/osdiregistry.c`); a library without
them is loaded as before.

```
uint32_t (*osdi_fopen)(void *handle, const char *name, const char *type);
void (*osdi_fclose)(void *handle, uint32_t descriptor);
void (*osdi_fwrite)(void *handle, uint32_t descriptor, char *msg, uint32_t lvl);
```

`name` is the name of the file as the module has it. `type` is NULL
for `$fopen(name)` and the type string for `$fopen(name, type)`. Both
are the module's and are good for the call only: the simulator copies
the name that it keeps. What `osdi_fopen` returns is the value of
`$fopen` in the module, and 0 says that the file was not opened. `msg`
is the text with its end of line (`$fwrite` has none of its own),
allocated with malloc() for the simulator, which frees it as it frees
the text of `osdi_log`. `lvl` is `LOG_LVL_DISPLAY` for `$fdisplay`,
`$fwrite`, `$fstrobe` and `$fmonitor`, and `LOG_LVL_DEBUG` for
`$fdebug`.

A module calls once for each execution of its statement, from its
evaluation and with the handle of that evaluation. It does not look
into a descriptor, remembers nothing and leaves out no call. So a
module whose `$fopen` stands in the analog block calls `osdi_fopen` in
every evaluation: in every iteration of every point, also of a
timepoint that the transient then rejects. A compact model, compiled
without hidden state, does so with a statement under `@(initial_step)`
as well, and one that opens, writes and closes there does all three as
often as its point takes evaluations. The rules below are made for
that: such a module gets one file with one line for each accepted
point.

On a simulator that does not fill the three entries `$fopen` is 0 and
no file is written.

## A. Descriptors

`$fopen(name)` gives a multichannel descriptor: one of the bits 1 to
30, so the values 2, 4, 8 up to 32'h4000_0000, in the order in which
the names come in the run. Bit 0 is the standard output and bit 31 is
clear. Several descriptors can be or-ed into one, and a text for that
goes to each of its files. The file is opened with "w". A run has 30
such names: a name keeps its bit when the module closes the file
(section B), so the 31st name of a run gets 0 also when files were
closed before.

`$fopen(name, type)` gives a file descriptor, which has bit 31 set.
32'h8000_0000, 32'h8000_0001 and 32'h8000_0002 are the standard input,
output and error; they are always open and no `$fopen` returns them.
The files have 32'h8000_0003 and the numbers behind it, in the order in
which their names come in the run. As an integer of the module such a
descriptor is negative: 32'h8000_0003 prints as -2147483645.

A type is one of the Verilog-AMS LRM (2023, 9.5.1): `r`, `w` or `a`,
alone, with `b`, with `+`, or with both in either order (`rb+`,
`r+b`). The first open of the name in the run is fopen() of the C
library with that string. So "w" and "w+" make the file anew, "a"
appends to what is there, "r+" writes from the start of a file that
has to be there, and "r" opens a file that has to be there for reading
alone: it gets a descriptor, and a text for it is not written.

The bound: a run knows 128 names of files, of both kinds together, and
a name that got no descriptor is one of them. So the file descriptors
of a run are 32'h8000_0003 to 32'h8000_0082 at most. A name beyond the
128 gets 0, and the run is told so once.

`$fopen` gives 0, and the name is named in a warning (section 2):

- where fopen() fails, as for a name in a directory that is not there;
- for the 31st multichannel name of a run;
- for a type that is none of the above ("x", "wt", "bw", "W");
- for a name that the run has as the other kind of descriptor
  (section B);
- for a name beyond the 128 of the run.

A name whose file could not be opened, or for which no bit was left,
gives 0 for the rest of the run: the open is not tried again.

## B. The table of a run

The table is by name, for a run. A name is compared byte for byte, as
the module wrote it: `out.txt` and `./out.txt` are two names and would
be two streams on one file.

The same name gives the same descriptor to every instance and in every
iteration. An open of a name that is open returns its descriptor and
does nothing else, whatever type it is given. An open takes effect when
it is made, also in an iteration that is not accepted and in an
analysis that then fails: the file is there from then on, empty if no
point was accepted.

A name is one kind of file for the run. A name that the run has opened
without a type and that is then asked for with one, or the other way
round, gives 0, and the first kind stands and is written to.

A relative name is relative to the working directory of the process.

A run is one call of `CKTdoJob()` that starts anew
(`src/spicelib/analysis/cktdojob.c`, `reset` not 0): the `run` command
with all the analysis cards of the deck, a deck that is run in batch
mode, or one analysis command (`tran ...`, `op`, `dc ...`).
`OSDIrunBegin()` is called where the run begins, behind the set-up of
the circuit, and forgets every name. So

- the first open of a name in a run makes the file anew, if its type
  does;
- a second analysis card of the run finds the names known: an open
  gives the descriptor again, and the lines are appended to those of
  the first card;
- a new run, also the same analysis command a second time, makes the
  files anew.

Where the run ends or stops, `OSDIrunEnd()` is called: at the end of
`CKTdoJob()`, also with an error and also where the run is stopped
(`E_PAUSE`, as behind `stop after 12` or an interrupt), and at the one
return ahead of that end, where the set-up of the event-driven part
fails. There

- what the instances hold of an evaluation that no point accepted is
  dropped (sections C and D), the texts of display tasks included;
- each close that a point accepted is carried out;
- every file is written out and closed.

The names and their descriptors stay. A file is whole for whoever
reads it then, as a command of the control language behind the
analysis does.

A run that goes on (`resume`: `CKTdoJob()` with `reset` 0) has the
table that it stopped with, and the modules have the descriptors that
they had. A file is opened again where the module opens its name or
where the first text for its descriptor comes, and it is opened for
appending, whatever its type was; only a file of the type "r" or "rb"
is opened for reading again. So the files of a run that was stopped
and resumed are those of the run that was not stopped, also for a
module that keeps its descriptor in a variable and only writes.

A file that a module has closed with `$fclose` stays closed for texts
until a module opens the name again, also across a stop. That open
gives the descriptor that the name has in the run and appends,
whatever type it is given.

There is one table for the process, and it knows the circuit of its
run. The front end gives up the stopped run of a circuit where an
analysis of another circuit begins (`sim_lose_others()` in
`src/frontend/runcoms.c`), so no two runs are stopped at a time and a
table for each circuit would hold nothing more. A run that goes on in
another circuit than the one of the table begins with an empty table.

## C. Writes

A text of `$fdisplay`, `$fwrite`, `$fstrobe` or `$fmonitor` waits for
its point as the text of a display task does (section "When a display
task prints" in `src/osdi/osdicallbacks.c`,
doc/codex/issues/0136-display-tasks-print-in-every-iteration.md). The
instance holds it with its descriptor in the list that holds the texts
of `$strobe`; the next evaluation of the instance drops the list; and
where the point of the last evaluation is accepted the entries of the
list are gone through in the order in which the module made them:
display texts are printed and file texts written. The places are those
of the display tasks: an accepted timepoint, a point of a DC sweep, an
operating point where its search ends, and in a circuit with XSPICE
event-driven instances the end of the search by analog and
event-driven passes. So a file has one line of such a task

- for each accepted timepoint of a transient, time 0 included, and
  none for a timepoint that is rejected; a transient that fails has
  the lines of the timepoints that it accepted;
- for each point of a DC sweep;
- for the operating point of an `op` and for that of an ac analysis,
  whose load that linearizes the point is no accepted point (the other
  analyses that linearize an operating point go through the same
  places; they were not run with a file);
- none for an operating point that is not found, and none for the
  timepoints of the transient that looks for an operating point
  (optran): an operating point that such a transient finds has its one
  line.

The lines of two instances are written instance after instance, in the
order in which the display tasks of two instances print.

A text of `$fdebug` is written when it comes: one line for every
evaluation.

Where a text goes:

| descriptor | |
| --- | --- |
| a multichannel descriptor | to the file of each of its bits 1 to 30 that is open, as the module made it; with bit 0 also to the standard output, as below |
| 1 (bit 0 alone), 32'h8000_0001 | what `osdi_log()` does with the text: `OSDI <instance>: <text>` on the standard output where the point is accepted, `OSDI(debug) <instance>: <text>` at once for `$fdebug` |
| 32'h8000_0002 | the same line on the standard error |
| a file descriptor of the run | to its file, as the module made it |
| 32'h8000_0000, 0, a descriptor that no name of the run has, a file that is closed | nowhere, and nothing is said |

The text is freed in every case.

## D. Closes

`$fclose` belongs to the iteration, as a text does. The instance holds
it in the same list, and it takes effect where the point is accepted.
A close of an iteration that is not accepted does not happen.

Where the point is accepted the file is marked, and it is closed ahead
of the first evaluation behind that point (the top of the next
`OSDIload()`) or where the run ends. Until then it takes the texts of
the instances that are accepted behind this one. So two instances that
each open, write and close the same name in every evaluation both have
their line in the file at every accepted point; the next evaluation of
the first of them opens the name again, which gives the same
descriptor and appends.

Inside one instance the order of the module holds:

- what it writes behind its own close in the same evaluation is not
  written, unless it has opened the name again in between;
- what it writes ahead of an open that found the file closed by a
  module is not written either: the file was closed where the module
  wrote. A module that closes its file at 2 ns and opens it again at
  4 ns, with its write ahead of both, has the line of the point at 2 ns
  and not that of the point at 4 ns.

For that the list of an instance has an entry for each `$fopen` of the
evaluation as well.

An event that occurs at an accepted timepoint has its instance
evaluated once more at that timepoint, and a named event that its
statement triggers once more again (`occur()` in
`src/osdi/osdievent.c`). The first of these evaluations takes the
place of the iteration's: its list is the one that is accepted, with a
close that the statement of the event made. A further one, for a named
event, comes behind that accept, so behind the close, and the close is
not carried out yet. The order of the module holds there as well: a
file whose close is accepted and not carried out knows the instance
that closed it, and takes no text of that instance, of `$fstrobe` or of
`$fdebug`, until the instance opens the name again. The texts of the
other instances it takes as before. An open in such an evaluation
closes the file and opens it again, for appending: what the evaluation
wrote ahead of that open is not written, and what it and the points
behind it write is.

Closing the descriptor 0, a descriptor that no name of the run has,
bit 0 or a standard stream does nothing. A close of a multichannel
descriptor with several bits closes each of its files. The variable of
the module is left alone: it has the descriptor behind the close as
before it.

## E. Threads

`OSDIload()` has the instances of a module evaluated by a team of
threads (OpenMP), and the three functions are called from there. The
table is read and written, a file opened, and a text of `$fdebug`
written to its files, inside one critical section (`osdi_files`). What
an instance holds is its own, as with `osdi_log()`. The lists are gone
through by the thread that accepts the point, instance after instance,
when no team is at work.

So with two threads the file of the tasks that wait for the point is
the file of one thread, byte for byte. The lines of `$fdebug` of two
instances come in the order in which the threads write them, each line
whole.

## F. Memory and state

A text is freed where it is written, where the next evaluation drops
it, where the run ends, and with its instance. The simulator's own:
the name of each file of the run, the table, and the stream of each
file that is open.

- The streams are closed where the run ends or stops.
- The names and the table are freed where the next run begins; where
  the circuit of the run is deleted (`remcirc`, `reset`, `quit`:
  `OSDIdelete()` of the instance that asked for the first name of the
  table); and where the device table is taken down
  (`osdi_forget_object_files()`).

Nothing of a run is in the next but what section B says of a run that
goes on.

The shared library is read, not run: `ngSpice_Reset()` (`totalreset()`
in `src/sharedspice.c`) removes every circuit and then calls
`spice_destroy_devices()`, which calls `osdi_forget_object_files()`;
both empty the table, so the state does not outlive a reset.

## 2. The warnings

Each is one line on the standard error, and a name is named once in a
run for each reason, with the instance that asked first, however many
instances and evaluations ask:

```
Warning: <instance>: $fopen cannot open the file "<name>": <what the C library says>
Warning: <instance>: $fopen gives 0 for the file "<name>": the run has its 30 multichannel files, one for each of the bits 1 to 30 of a descriptor.
Warning: <instance>: $fopen gives 0 for the file "<name>": "<type>" is no type of a file, which is r, w or a, with b and + or without.
Warning: <instance>: $fopen with a type gives 0 for the file "<name>", which the run has opened without one: a name is a multichannel file or a file with a file descriptor, not both.
Warning: <instance>: $fopen without a type gives 0 for the file "<name>", which the run has opened with one: a name is a multichannel file or a file with a file descriptor, not both.
Warning: <instance>: $fopen gives 0 for the file "<name>": the modules have asked for 128 names of files in this run, and no more are kept. No file behind this one is named.
```

The last is printed once in a run, for the first name beyond the 128.
Two more are for a file that cannot be opened again behind a stop or a
close: `$fopen cannot open the file "<name>" again: ...`, and for a
text `the file "<name>" cannot be opened again for what is written to
it: ...`.

## 3. Limits

- No task reads a file, and there is no `$fflush`. A file is written
  out where the run ends or stops; while an analysis is on, what the C
  library has not written out is not in the file.
- 30 multichannel names and 128 names in all for a run, closed names
  and names that got no descriptor included (section A).
- A name that could not be opened is not tried again in the run.
- Names are compared as they are written (section B).
- One table for the process (section B): a run that goes on in another
  circuit than the one of the table begins with an empty table. A
  descriptor that a module kept is unknown there, and a text for it
  goes nowhere. Read in the code, not run: the one way there that was
  found is a circuit whose run `snload` has loaded.
- The order in which names get their descriptors is the order of the
  calls, which is the order in which the instances are evaluated; with
  several threads two names that two instances open first in the same
  load can come either way. The value of a descriptor is not for a
  deck to rely on.
- A text of `$fdebug` for a file that a module has closed goes
  nowhere, as every text for a closed file; a module that opens,
  writes with `$fdebug` and closes in every evaluation has its lines,
  since each of its evaluations opens the file first. A text of
  `$fdebug` behind a `$fclose` of the same evaluation is written
  (measured by hand on 2026-12-21, no test holds it): the text is
  written when it comes, and the close of that evaluation waits for
  its point.
- `%m` and every other part of a format are the compiler's.

## 4. Where the code is

| | |
| --- | --- |
| `src/osdi/osdicallbacks.c`, "The files of a run" | the table, `osdi_fopen()`, `osdi_fclose()`, `osdi_fwrite()`, the accept of the entries of a list, `OSDIrunBegin()`, `OSDIrunEnd()` |
| `src/osdi/osdicallbacks.c`, "When a display task prints" | the list of an instance (`display_hold()`), which `osdi_display_accept()` goes through |
| `src/osdi/osdidefs.h` | `OsdiHeld`, the entry of that list; the three types beside `osdi_log_ptr` |
| `src/osdi/osdiregistry.c` | the three entries are filled; the table goes with the device table |
| `src/osdi/osdiload.c` | the accepted closes are carried out at the top of `OSDIload()` |
| `src/osdi/osdisetup.c` | `OSDIdelete()`: the table goes with the circuit of its run |
| `src/spicelib/analysis/cktdojob.c`, `src/include/ngspice/osdiitf.h` | the calls of `OSDIrunBegin()` and `OSDIrunEnd()`, under `#ifdef OSDI` |

## 5. Tests

`tests/osdi`, with the libraries `filetask_compact.osdi` (of
`filetask.va`, modules that open in every evaluation) and
`filekeep_hs.osdi` (of `filekeep.va`, two modules with hidden state
that open under `@(initial_step)` and keep the descriptor, one of them
with a named event behind its close);
`tests/osdi/README` says how they are built. A test writes its files
into the directory that the simulator runs in and reads them back with
`fopen` and `fread` of the control language.

| | |
| --- | --- |
| `filetask-tran.cmd` | a transient with rejected timepoints: one line of each of the four tasks for each row, with the time and the voltage of the row; a line of `$fdebug` for every iteration |
| `filetask-points.cmd` | `op`, a DC sweep, ac, three analysis commands in one circuit: one line of each task for each point, and each command makes the file anew; an operating point that is not found: the file is there and empty |
| `filetask-two.cmd` | two instances on one file: both at every point, in the order of the circuit; the same file with two threads |
| `filetask-cycle.cmd` | open, write and close in every evaluation, one and two instances: one line for each accepted point and instance |
| `filetask-runs.cmd` | two analysis cards and `run`: the second appends; the same analysis twice, and behind `reset`: the file is made anew |
| `filetask-resume.cmd` | `stop after 12` and `resume`: the files whole at the stop, and at the end those of the run that was not stopped; `quit` with a run stopped |
| `filetask-mcd.cmd` | multichannel descriptors, two or-ed, one with bit 0; a file that was there before the run is made anew; the file descriptors of the standard streams |
| `filetask-refused.cmd` | `$fopen` that gives 0, each with its one warning, which is held with its reason; the descriptor 0; the 31st multichannel file |
| `filetask-close.cmd` | a write behind `$fclose`, with and without a second open; a file that is closed at one point and opened at a later one |
| `filetask-event.cmd` | a close in the statement of a timer that triggers a named event: what the evaluation for that event writes, with `$fstrobe` and with `$fdebug`, goes nowhere, and with an open in the statement of the named event the points behind it are written |

Not held by a test, and measured by hand on 2026-12-21: which of the
two standard streams a line is on (the driver of the directory has
both in one file); the 128 names of a run (131 instances with a name
each: 128 files and one warning in each of two runs); batch mode (the
deck of `filetask-runs.cmd` with `ngspice -b`: the files of its `run`);
the types of section A ("r" with and without the file, "a", "r+",
"w+", "wb+", "w+b", "ab+", "rb", and "bw", "wt" and "W", which are
none); a transient that fails behind accepted timepoints (a current
source that goes to 1e308 at 1 ns: "Timestep too small", 34 rows in
the plot and their 136 lines in the file). The blocks that a run
leaves were looked for under valgrind, see `tests/osdi/README`,
section "A message that is not freed".
