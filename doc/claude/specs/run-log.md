# Spec: the run log, the lines that start with `Run: `

## Status

Implemented on `ver_55`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

Built and tested on Linux only. Section 7 names the parts for the other
platforms, which no compiler has seen.

Files:

| file | part |
| --- | --- |
| `src/frontend/runlog.c` | the log: every line, and the sources of what it names |
| `src/include/ngspice/fteext.h` | `ft_runlog`, `ft_norunlog` and the `runlog_` functions |
| `src/frontend/options.c` | the variables `runlog` and `norunlog` |
| `src/main.c` | the command line as it was given; the start of the log of a batch run |
| `src/frontend/inp.c` | the start of the log in the other modes, where a circuit is loaded |
| `src/spicelib/analysis/cktdojob.c` | the settings before an analysis and the line after it |
| `src/frontend/spiceif.c` | the end line of an analysis that failed, behind the message of the failure |
| `src/include/ngspice/trandefs.h`, `src/frontend/outitf.c`, `src/spicelib/analysis/dctran.c` | what the second plot of a transient with a list of times has, kept in the job for the line of section 3.3 |
| `src/frontend/runcoms.c`, `runcoms2.c`, `postcoms.c` | the rawfile that was written |
| `src/frontend/misccoms.c` | the end of the log in the shared library |
| `src/frontend/get_resident_set_size.c` | the peak resident size on Linux |
| `configure.ac`, `visualc/src/include/ngspice/config.h` | the checks for what a platform has |
| `tests/regression/runlog/`, `tests/bin/check_cli.sh` | the tests and their driver |

## 1. What it is

A few lines on the standard output that say where and with what a run was
made and what it took, so that a log file can be traced back to its run:

- at the start the version and the build, the executable, the host with its
  processors, its load and its memory, the start time, the process, the
  directory and the command line;
- for every analysis the settings it is run with, and when it has returned
  its counters and its times; for a transient that has kept the values of
  the devices at listed times, what it has kept;
- at the end the time and the peak memory of the run, and the rawfile with
  its size and the free space of its file system.

One transient with a rawfile is ten lines. Every line starts with `Run: `.

Not in it: counts of warnings and errors, a progress line, an inventory of
the circuit.

## 2. When it is printed

| mode | the log |
| --- | --- |
| batch (`ngspice -b`, and a run without `-i` whose standard input is no terminal) | printed, unless the variable `norunlog` is set |
| interactive, `-p`, `--pipe-server`, the shared library | printed only when the variable `runlog` is set |
| server mode (`-s`) | never: the standard output is the rawfile |

`norunlog` wins over `runlog` in every mode. A batch run reads the
variable where the start is printed: after the init files and before the
deck. So `set norunlog` in `spinit` or `.spiceinit` and `-D norunlog` on
the command line turn the log off, and a `set norunlog` in the deck comes
too late for the start and stops the lines after it.

With the log off a run prints byte for byte what it printed before the log
existed. That is tested for batch mode with `-D norunlog` against the
output of the build before, and was compared by hand for `-p` and
`--pipe-server` without `runlog`.

In a mode that is not batch mode the start is printed when the first
circuit is loaded, or the first analysis starts, with `runlog` set. The
start is printed once in the life of a process.

The log goes to the standard output: with `-o file` into that file.

## 3. The lines

```
line  =  "Run: " [ "+ " ] item { ", " item }
item  =  name " " value [ " (default " value ")" ]
```

- The items of a line have a fixed order, which the tables below give.
- An item that the platform has no source for is left out; it is never
  written as 0 or as a word like "unknown". A line that would have no item
  is not printed.
- No line has ` = ` in it, which is how the accounting of a batch run
  writes a figure, and every line starts with `Run: `, which no other line
  of the simulator does.
- A value can have blanks in it (a date, the three loads, the features).
  A value that can have a comma in it, a path or the command line, is the
  last item of its line.
- A line that starts with `Run: + ` continues the line before it.

### 3.1 The start: five lines at most

| line | items |
| --- | --- |
| 1 | `version` simulator and version, as `ngspice-55`; `built` the date of the build as the build wrote it; `features` those of `KLU OSDI XSPICE CIDER OpenMP` that are compiled in |
| 2 | `exe` the resolved path of the executable |
| 3 | `host` the name of the host; `cpus` the processors that are online; `load` the load averages of 1, 5 and 15 minutes; `memory` the memory of the machine in GB; `available` the memory a program can still have, in GB |
| 4 | `start` the local time the process started, `YYYY-MM-DD HH:MM:SS`; `pid` the process id; `cwd` the working directory |
| 5 | `cmd` the command line: the words of `argv` as they were given, with one blank between them |

No user name is written. The command line and the paths are written as
they are: a person who passes a log on passes these on.

### 3.2 An analysis: its settings

Printed when the analysis is about to run, when the options, the preset of
`.option accuracy` and the TRTOL of a circuit with a code model have been
put on the circuit. They are the values the analysis is run with.

`begin` the name of the analysis in small letters (`op`, `dc`, `ac`,
`tran`, `noise`, ...), then

| item | value |
| --- | --- |
| `temp`, `tnom` | degrees Celsius |
| `reltol`, `abstol`, `vntol`, `gmin` | exponent form, see section 5 |
| `solver` | `sparse` or `klu` |
| `threads` | the threads OpenMP is asked for; 1 in a build without OpenMP |

and for a transient also

| item | value |
| --- | --- |
| `accuracy` | `conservative`, `moderate` or `liberal` |
| `method` | `trap` or `gear` |
| `trtol` | a number |
| `chgtol`, `maxstep` | exponent form; `maxstep` is the largest time step |

A value that is not the built-in default is marked with it:
`reltol 1e-04 (default 1e-03)`. The defaults are those of a task as the
simulator makes it when no option is given, and 2 threads in a build with
OpenMP. The value is marked when it is written differently than the
default is, so a difference below the digits that are written is no
difference. `maxstep` is worked out for each transient and has no default.

The eight items of every analysis are one line. The five items of a
transient are a second line, `Run: + `. No other analysis has a second
line; a line is as long as its marks make it and is never cut:

```
Run: begin op, temp 27, tnom 27, reltol 1e-03, abstol 1e-12, vntol 1e-06, gmin 1e-12, solver klu (default sparse), threads 8 (default 2)
```

A transient with a schedule of the temperature
(`doc/claude/specs/tran-temperature.md`) has a third line, and no other
analysis has one. `temp` of the first line is the temperature the
analysis starts with; the third line has what the schedule does to it:
the number of its pairs, the lowest and the highest temperature of the
pairs in degrees Celsius, and `step` with the value of `param_step`, in
exponent form, when the temperature follows the line between the pairs:

```
Run: + schedule temp, pairs 3, lowest 27, highest 125, step 2e-05
```

A transient with a schedule that was stopped prints its lines again when
it is resumed, with the temperature it goes on with as `temp`.

PSS is no transient here and has the first eight items only.

The settings are printed when they are not those that were last printed
for an analysis of this kind in this circuit; a transient prints all of
its lines or none. So analyses in a loop print their settings once and
then only their end lines, and print them again when an option, the
temperature or, for a transient, the largest step or the schedule has
changed. A loop of
300 operating points has 301 lines of them: one of settings and 300 ends.
The settings of an analysis whose end line stands alone are those above
it, at the last `Run: begin` of its kind.

### 3.3 An analysis: its end

Printed when the analysis has returned: `end` and the name, then

| item | value |
| --- | --- |
| `accepted`, `rejected` | time points; a transient only |
| `iterations` | Newton iterations, those of the operating point of the analysis included |
| `elapsed`, `cpu` | seconds of wall clock, and of processor time of the process, all threads, user and system |

The counters of a circuit run on from one analysis to the next, so each is
the difference to its value at the start of the analysis.

An analysis that failed has its end line too, with what it counted until
it failed.

A transient with a list of times, `infotimes=[...]`, whose run has begun
its second plot, `Infotimes Snapshot`
(`doc/claude/specs/tran-infotimes.md`, section 5.13), has one line more,
directly before its end line, and no other analysis has one:

```
Run: infotimes 3 of 3 times, vectors 10, devices 3, plot info1
Run: end tran, accepted 62, rejected 0, iterations 125, elapsed 0.000 s, cpu 0.000 s
```

| item | value |
| --- | --- |
| `infotimes` | `R of L times`: the times of the list that the run has reached when the analysis returns, of those that the list of the run has (the times inside the run, each once) |
| `vectors` | the vectors of the second plot, its scale among them |
| `devices` | the instances of which the plot has a value: all that have one, or those that `infodevices=[...]` names |
| `plot` | the name by which `setplot` takes the plot, as the variable `infotimes_plot` has it. Left out where the run has no such plot in memory when the analysis returns: a run that writes its plots into a file, and a run that has gone on behind a stop during which its plot was destroyed or changed and that has begun no other since |

The line is read from the job of the analysis when it returns, so it is
printed at every return: a transient that is stopped has it with the
times it has reached, `2 of 3 times`, and has it again when it has been
resumed and returns, `3 of 3 times`. A transient without the word, and
one that has reached no time of its list and so has no second plot, has
no such line, whatever an earlier run of the same card has made: the
fields of the job are set to nothing where a run begins, in front of
everything that can end it. The line of an analysis that failed or was
stopped is held back with its end line (section 4) and printed directly
before it.

### 3.4 The end of the run: two lines

| line | items |
| --- | --- |
| 1 | `end run`; `elapsed` seconds since the process started; `cpu` processor time since `main()` began; `peak` the largest resident size of the process, in MB |
| 2 | `rawfile` the size of the file in bytes; `free` the free space of its file system, in GB; `name` the file as it was named |

The second line is printed only when a rawfile was written: by `-r`, by
the `run` or `resume` command with a file, or by `write`. It names the file
that was written last, with the size and the free space of the moment it
was closed.

The lines are printed when the process ends through `exit()`, also after
an error. A process that is killed or aborts prints neither.

## 4. Where a line stands

The standard output of a batch run is a file or a pipe and is written in
blocks, while the standard error is written at once. A program that reads
both through one pipe, as a schematic editor does that shows them in one
window, would find a line of the log far from where it was printed. So
every line of the log is written whole and by itself: what the standard
output holds is flushed, the line is written, and it is flushed. As a
result the standard output of a batch run reaches the pipe at each line of
the log and no longer only at the end of the run.

Measured with both streams in one pipe (`( ngspice -b deck ) 2>&1 | cat`):

A transient that ends well:

1. the start, five lines
2. `Circuit:`, `Doing analysis at TEMP`, `Using SPARSE`
3. `Run: begin tran` and `Run: +`
4. `Initial Transient Solution` and its table, `No. of Data Rows`
5. `Run: end tran`
6. the table of the `.print` card, the accounting
7. `Run: end run`

A transient that fails with "Timestep too small":

1. to 3. as above
4. `Initial Transient Solution` and its table
5. `doAnalyses: TRAN:  Timestep too small; ...` (standard error)
6. `No. of Data Rows`
7. `Run: end tran`
8. `run simulation(s) aborted` (standard error)
9. the table of the `.print` card with the rows that were made, the
   accounting, `Run: end run`

The message of a failure is printed by the front end when the analysis has
returned. The end line of an analysis that failed is therefore held back
and printed behind that message; if the message never comes, it is printed
before the next line of the log.

The line `Run: infotimes` of a transient (section 3.3) stands directly
before `Run: end tran` in both orders: the two are written together, and
held back together.

A line that was held back can stand behind a progress line. A run that
takes more than a quarter of a second of processor time prints
` Reference value :  8.30000e-10` again and again, each with a carriage
return and no line end behind it (not with `-o`, with the variable
`norefvalue` or in the background). An analysis that is stopped prints
nothing else on the standard output before the lines that were held
back, so the first of them, `Run: infotimes` or without it `Run: end
tran`, stands on the same line behind that carriage return (measured
2026-12-18 with `ngspice -p`, `set runlog` and `stop when`). A program
finds it behind the last carriage return of its line; with `set
norefvalue` there is no progress line, and the line stands at the start
of its line. Not changed: the progress line is older than the log and
is not the log's.

The start block stands before the first line a deck causes, because it is
printed before the deck is read. Lines that the init files print stand
before it.

### 4.1 A reader that ends before the run does

`ngspice -b -r out.raw deck | head -3` is a run whose reader goes while it
runs. A write into a pipe that nobody reads raises SIGPIPE, which ends the
process. Without the log the first write of a batch run is the flush in
front of its first analysis. The reader has nothing to end on before that,
so the analysis is made and the rawfile written, and the run is ended at a
later write, mostly its last.

The log gives the reader its lines at once, five of them before the deck
is read. So that the run is still made, a batch run

- ignores SIGPIPE while it writes a line of the log, and
- when that write fails because there is no reader, makes `/dev/null` its
  standard output. What it prints from there on is lost, as it was going
  to be. The run goes on, writes its files and returns its own status.

Measured with `| head -3` and `-r`, on a transient of 62 points and on one
of 2017:

| run | status | rawfile |
| --- | --- | --- |
| 62 points, `-D norunlog` | 0 | whole |
| 62 points, the log | 0 | whole |
| 2017 points, `-D norunlog` | 141 | whole |
| 2017 points, the log | 0 | whole |

Without the log the status is 0 or 141 (128 + SIGPIPE), by whether the
reader is still there when the run writes again. With the log it is the
status of the run.

What is left as it was:

- The standard error. A run with both streams in one pipe
  (`ngspice -b deck 2>&1 | head -3`) is ended by the first message it
  writes there when the reader has gone: a failing transient returns 141
  with the log and without it.
- Every other mode. There a line of the log is written like any other
  line: `ngspice -p -D runlog` into a pipe that nobody reads returns 141.
- A platform without SIGPIPE, and the shared library.
- A run that cannot open `/dev/null`: it is ended at its next write.

## 5. Numbers and units

| what | how |
| --- | --- |
| a tolerance, a step | six digits at most, zeros at the end taken off, a two-digit exponent: `1e-03`, `2.5e-04`, `1e-14` |
| a temperature, `trtol` | as `%g` writes it: `27`, `-40`, `26.85`, `7` |
| seconds | three decimals and the unit: `0.412 s` |
| `memory`, `available`, `free` | GB of 1024^3 bytes, one decimal: `23.5 GB` |
| `peak` | MB of 1024^2 bytes, one decimal: `13.8 MB` |
| `rawfile` | bytes, whole: `2256 bytes` |
| `load` | two decimals each |

A short analysis has `elapsed 0.000 s`: the time was measured and is
below half a millisecond.

## 6. The accounting of a batch run, and `rusage`

The block that a batch run prints for its dot cards (`Total analysis time
(seconds) = ...` to `Library pages = ...`) and the output of the `rusage`
command have the lines and the conditions they had (`acct`, `noacct`). The
log repeats none of them in their form and takes none away.

One figure changes its meaning, on Linux: `Maximum ngspice program size`
was the whole virtual size of the program at the moment of the question
(the first number of `/proc/self/statm`), which is no maximum and is not
memory in use. It is now the largest resident size the process has had
(`VmHWM` of `/proc/self/status`), as it is on Windows and on macOS, and it
is the `peak` of the log. A process that made a vector of 128 MB and gave
it back showed 25 MB before and shows 259 MB now (the vector is copied
while it is made), with a current size of 15 MB.

`available` of the log is `MemAvailable` of `/proc/meminfo`, which counts
what the kernel would give up of its caches. `DRAM currently available` of
the accounting is `MemFree` and stays as it is, so the two differ.

## 7. Platforms

Each datum is behind its own check, and is left out where there is none.

| datum | Linux | macOS | Windows |
| --- | --- | --- | --- |
| `exe` | `readlink("/proc/self/exe")` | `_NSGetExecutablePath()`, `realpath()` | `GetModuleFileNameA()` |
| `host` | `gethostname()` | the same | `GetComputerNameA()` |
| `cpus` | `sysconf(_SC_NPROCESSORS_ONLN)` | the same | `GetSystemInfo()` |
| `load` | `getloadavg()` | the same | none |
| `memory` | `getMemorySize()` | the same | the same |
| `available` | `MemAvailable` | `getAvailableMemorySize()` | the same |
| `elapsed` | `seconds()` | the same | the same |
| `cpu` | `getrusage(RUSAGE_SELF)` | the same | `GetProcessTimes()` |
| `peak` | `VmHWM` | `getrusage()`, `ru_maxrss` | `PeakWorkingSetSize` |
| `free` | `statvfs()` | the same | `GetDiskFreeSpaceExA()` |

`configure` looks for `getloadavg`, `gethostname`, `statvfs`, `readlink`
and `<sys/statvfs.h>`, and defines `HAVE_GETRUSAGE_CPUTIME` when there is a
`getrusage()`. That is a macro of its own: `HAVE_GETRUSAGE` says that
`getrusage()` is the clock of the simulator, is not looked for in a build
with OpenMP, and would add a line `page faults` to `rusage all` and to the
accounting if it were.

Compiled and run: Linux, gcc, with OpenMP, KLU, OSDI, XSPICE and CIDER.

Written and never compiled:

- every `_WIN32` branch of `runlog.c` (MinGW and Visual C), and the
  entries in `visualc/src/include/ngspice/config.h` and in the three
  project files of `visualc/`;
- the macOS branch for `exe`;
- the branches of a build without OpenMP, without `getrusage()`, without
  `statvfs()`, `getloadavg()`, `gethostname()` or `readlink()`;
- the fallback of the peak size for a `/proc` without `VmHWM` (Cygwin):
  the old reading, which is no peak;
- a build without SIGPIPE, `<unistd.h>` or `<fcntl.h>`: section 4.1 does
  not apply and a line of the log is written like any other;
- the shared library: it has no `main()`, so no `cmd` item and a `cpu`
  that counts from the start of the process; it does not end the process,
  so its `quit` command prints the end of the log.

## 8. An example

A real run of this deck; the host, the paths, the process id and the
figures of the machine are invented.

```
* an RC stage
v1 in 0 pulse(0 1 0 1n 1n 10n 20n)
r1 in out 1k
c1 out 0 1p
.tran 0.1n 5n
.print tran v(out)
.control
set num_threads=1
.endc
.end
```

`ngspice -b -r lpf.raw lpf.cir` prints 49 lines, ten of them the log:

```
Run: version ngspice-55, built Sun Dec 13 11:01:22 UTC 2026, features KLU OSDI XSPICE CIDER OpenMP
Run: exe /opt/ngspice/bin/ngspice
Run: host bench7, cpus 8, load 0.42 0.31 0.25, memory 31.2 GB, available 27.9 GB
Run: start 2026-12-13 04:22:38, pid 21508, cwd /work/filter
Run: cmd ngspice -b -r lpf.raw lpf.cir

Note: No compatibility mode selected!


Circuit: * an rc stage

binary raw file "lpf.raw"
Doing analysis at TEMP = 27.000000 and TNOM = 27.000000

Using SPARSE 1.3 as Direct Linear Solver
Run: begin tran, temp 27, tnom 27, reltol 1e-03, abstol 1e-12, vntol 1e-06, gmin 1e-12, solver sparse, threads 1 (default 2)
Run: + accuracy moderate, method trap, trtol 7, chgtol 1e-14, maxstep 1e-10
No. of Data Columns : 4

Initial Transient Solution
--------------------------
 ...
No. of Data Rows : 62
Run: end tran, accepted 62, rejected 0, iterations 125, elapsed 0.000 s, cpu 0.000 s
.print line ignored since rawfile was produced.

Total analysis time (seconds) = 0.000177164
 ...
Library pages =    1.840 MB.

Run: end run, elapsed 0.002 s, cpu 0.002 s, peak 13.7 MB
Run: rawfile 2256 bytes, free 412.6 GB, name lpf.raw
```

## 9. Tests

`tests/regression/runlog/`, 23 tests, one of them only in a build with
XSPICE. The lines carry the host, the date and times, so no reference file
can hold them. `tests/bin/check_cli.sh` runs one command line that a
`<name>.cli` file gives, in any mode, with a deck or with a file on the
standard input, and asserts with regular expressions on the lines of the
standard output, of the standard error, of the two in one pipe or of a file
the run wrote: a line matches, exactly one does, none does, so many do, or
these match in this order. With `reader gone` the standard output of the
run is a pipe whose reader has ended. The header of the driver has the statements.

| test | what it holds |
| --- | --- |
| `batch-raw` | every line of a batch run with `-r`, in order and once; the start in five lines at most; no ` = `; the size of the rawfile is the size of the file; the accounting is there |
| `batch-linux` | the five lines of the start with every item (Linux only) |
| `batch-log` | with `-o` the lines are in the log file and none is on the standard output |
| `batch-control` | a deck that runs from `.control`: two analyses, their settings and ends, no note of a preset for `accuracy=moderate`, one second line, that of the transient; the iterations of the second analysis are its own and not the sum |
| `batch-loop` | analyses in a loop: the settings of each kind once, an end line for each analysis, and the settings again when RELTOL or the largest step has changed |
| `batch-conservative` | the values of `accuracy=conservative`, the marks, the item `threads` at the end of the first line and the five items of the transient on the second |
| `batch-codemodel` | `trtol 1 (default 7)` of a circuit with a code model |
| `batch-fails`, `batch-merged` | the order of section 4, read from one pipe; the failing run returns 1 and has its `end tran` line once |
| `batch-norunlog` | `-D norunlog`: byte for byte the output of the build before the log |
| `pipe-default`, `server-default` | `-p` and `--pipe-server` without `runlog`: no line |
| `pipe-runlog`, `server-runlog` | `set runlog` and `-D runlog`: the log |
| `spiceserver-runlog` | `-s` with `-D runlog`: the rawfile on the standard output and no line of the log in it |
| `batch-reader-gone` | section 4.1: into a pipe that nobody reads the run returns 0 and its rawfile has every point |
| `peak-linux` | a peak that is a peak (Linux only), section 6 |
| `batch-tran-temp` | the third line of a transient with a schedule of the temperature: with the step for a line between the pairs, without it for steps, and none for the transient without a schedule that follows them |
| `batch-tran-infotimes` | the line of a transient with a list of times, directly before its end line, with its four items; with `infodevices` fewer vectors and devices; none for a transient without the word and for one whose only time is outside the run; `2 of 3 times` for a run that is stopped and `3 of 3 times` when it has been resumed |
| `batch-raw-infotimes` | with `-r` the line has no item `plot`, and stands between `No. of Data Rows` and the end line |
| `batch-norunlog-infotimes` | `-D norunlog`: no line of the log, and nothing that names the word on either stream |
| `batch-again-infotimes` | a card with a list of times that is run four times: the line for the two runs that made a plot, none for the run that is refused before its first row and none for the run that is stopped before its first time |
| `batch-gone-infotimes` | the second plot destroyed while the run is stopped: the line of the run that goes on has no item `plot`, until the run begins another plot |

`tests/bin/check.sh` takes the lines out with `^Run: ` in its filter, so
no reference file of the suite holds one. `check_status.sh` compares the
standard error, which has no line of the log. The model QA starts batch
runs; its parser reads the version from the first line that has
`ngspice-<n>` in it, which is now the `Run: version` line and names the
same version, and reads only table rows of three or four fields after
that.
