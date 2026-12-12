# Issue: A Verilog-A Model with a Cheap Evaluation Runs Slower with Threads Than Without

## Status

Fixed 2026-12-12 on branch `ver_55`, measured the same day in two
rounds, before the change on the build of `293407adc` and then on the
change itself. Old: the tasks came with the OpenMP support of the OSDI
loader (`3be143423`, 2022). The fix has a price for models with an
expensive evaluation, see "Where the rule takes the slower way". Every
timing here is rough: one machine with 20 processors that other jobs
were using, load average 4 to 11, three repeats, never more than 3
threads.

## Summary

With OpenMP, `OSDIload()` evaluated the instances of a module on the
threads of `num_threads` (2 unless set; 8 in the installed `spinit`) and
loaded the matrix behind that on one thread. For a module whose
evaluation is cheap this was slower than one thread at every number of
instances that was tried:

| instances of `crossdet` | 1 thread | 2 threads | 3 threads |
| --- | --- | --- | --- |
| 10 | 0.18-0.22 s | 0.64-0.75 s | 0.96-1.01 s |
| 150 | 0.195-0.200 s | 0.76-0.80 s | 1.14-1.43 s |
| 2400 | 1.14-1.25 s | 1.65-1.78 s | 3.3-3.7 s |

(`crossdet` of `tests/osdi/cross.va`, threshold detectors on a 1 MHz
sine, about 0.05 us per evaluation.) On a machine with more runnable
jobs than processors it was far worse once: 150 instances took 0.50 s
on one thread, 13.5 s on two and 33.6 s on three (load average 13.7
rising to 25.7 on 20 processors), and 0.65 s, 2.8 s and 4.3 s seconds
later.

## Impact

- A circuit of behavioural Verilog-A modules ran 2.2 to 4 times as long
  with 2 threads as with 1 and 2.9 to 6.4 times as long with 3, and a
  user had no way to know that `num_threads` was the cause.
- EKV 2.6, 0.7 us per evaluation, did not gain from threads either
  (1.0 to 1.4 times as long with 2 and 3 threads).
- Models with an expensive evaluation gained: PSP 103 (about 2 us) ran
  in 0.76 to 0.82 of the time with 2 threads from 10 instances on, a
  synthetic module of 5 us in about half.
- Results were never wrong: every saved value was the same on 1, 2 and
  3 threads.

## Root Cause

`OSDIload()` opened a parallel region in every call and made one OpenMP
task for every instance in it (`omp parallel`, `omp single`, `omp task`
in a walk of the instance lists). A task cost about 0.2 to 0.9 us, more
than a cheap evaluation and about as much as an evaluation of EKV. The
cost is per instance, so no number of instances made up for it.

With the tasks gone something is left that is per instance too. The
table "Blocks, no rule" below has the loader that divides an array of
the instances among the threads in blocks, for every module: the cheap
module is still 1.3 to 1.5 times slower with 2 threads than with 1 at 2
to 600 instances, 1.14 times at 1200, and the same within the spread of
the runs from 1500 on. What that rest is was not measured. The matrix is
loaded by one thread from what the others evaluated, and the threads
wait and are woken for every load; at 1500 and more instances the run on
one thread is itself slower (about 0.10 us of load time per instance and
iteration against 0.05 us at 150), which is where the threads catch up.

The descriptor of a module does not say what an evaluation costs: the
synthetic module has the smallest instance of the four (104 bytes, 4
Jacobian entries) and the most expensive evaluation. So a rule cannot
tell a cheap module from an expensive one, and one made of the number of
instances alone is right for one kind and wrong for the other.

## Acceptance Criteria

1. With `num_threads` at 2 or more, a module with a cheap evaluation is
   not slower than on one thread, at any number of instances, with
   nothing else set.
2. The same deck takes the same way in every run.
3. A user can give every module to the threads, and none.
4. The values of a run are the same bit for bit whichever way its
   instances were evaluated.
5. A model with an expensive evaluation that is given to the threads is
   not slower than it was with the tasks.

## Resolution

Four changes in `src/osdi`:

- `OSDIsetup()` makes an array of the instances of a module, those of
  all its models in the order of the lists, and `OSDIload()` divides it
  among the threads in blocks (`omp parallel for schedule(static)`). The
  first instance keeps the array; it is freed where the other storage of
  a setup is, in `OSDIunsetup()` and `OSDIdelete()`. Nothing is allocated
  in a load.
- A module with fewer than 1500 instances in the circuit
  (`OSDI_THREADS_FROM` in `osdidefs.h`) gets no array, and `OSDIload()`
  evaluates it in a walk of the lists on the thread that called, with no
  OpenMP construct: a team of one thread costs about 0.2 us per load,
  which is the whole load of two cheap instances.
- The variable `osdi_threads_from` puts another number in the place of
  the 1500. 1 gives every module to the threads, 0 or less gives none;
  not set, or not a number, is 1500. `OSDIsetup()` reads it, in every
  setup of the circuit, where `CKTsetup()` reads `num_threads`: it holds
  for the analyses that start behind it.
- An array is that of the lists that `OSDIsetup()` was handed, and
  `OSDIload()` takes it only for those lists: its first two entries
  follow each other in the lists as they are and nothing follows its
  last one. Otherwise it walks the lists. The sensitivity analysis is
  why: it has one instance at a time set up and loaded, alone in lists
  that it has cut down to it, and joins the lists again, and with
  `osdi_threads_from = 1` that instance is left with an array of
  itself. A loop over the array of one instance would leave the other
  instances with old values. The load that shows the difference is the
  first one of an analysis behind a sensitivity analysis in the same
  run, and such a run reads and writes freed storage on every loader
  (issue 0096): it ends with a signal, or it goes on with a circuit
  that is not the deck's. In a run of the second kind the difference
  does show (two instances of one module, a `.sens` and a `.pss` card:
  without the check the `.pss` fails in its operating point, with it
  the `.pss` fails where it fails on the loader with tasks), but no
  test can rest on it. The check is two looks at the lists in a load
  of a module that has an array and nothing in any other load. It came
  after the timings below and was not timed.

The matrix is loaded as before, behind the evaluations, by one thread in
the order of the lists, and the flags of the evaluations are collected
there as before.

The 1500 is the smallest number of instances at which the cheap module
was no longer slower with 2 threads than with 1 by more than the spread
of the runs: at 1200 the two ranges do not meet (0.43-0.56 s against
0.38-0.42 s), at 1500 they do (0.57-0.80 s against 0.55-0.61 s, the
middle run 1.09 times), and at 1800 and 2400 the threads are ahead (0.95
and 0.94 times).

### Timings

Run time is "Total analysis time" of `rusage`, the range of three
repeats; one run at a time at the lowest priority. Decks: N detectors
`crossdet` on one sine, ten models; N common-source stages of EKV 2.6
(`examples/osdi/EKV2.6`) or of PSP 103.7, with a resistor and a
capacitor each; N instances of a synthetic conductance with 200 terms of
`exp`, `ln`, `tanh`, `sqrt` and `pow`, 100 of them distinct, behind
1 kOhm each. The length of
the transient differs from size to size, so the rows of one table do not
compare with each other, and a table does not compare with another one
to better than 20 %: they were taken at different times of the day.

Before, the loader with tasks (load average 4 to 11; PSP 103 was
measured later, beside the next table, at 8):

| model | instances | 1 thread | 2 threads | 3 threads |
| --- | --- | --- | --- | --- |
| crossdet | 2 | 0.090-0.111 | 0.192-0.232 | 0.253-0.282 |
| crossdet | 10 | 0.178-0.222 | 0.645-0.755 | 0.964-1.007 |
| crossdet | 50 | 0.237-0.258 | 0.867-0.997 | 1.215-1.587 |
| crossdet | 150 | 0.195-0.200 | 0.762-0.795 | 1.139-1.425 |
| crossdet | 600 | 0.232-0.249 | 0.582-0.588 | 1.019-1.113 |
| crossdet | 2400 | 1.143-1.252 | 1.647-1.780 | 3.319-3.738 |
| EKV 2.6 | 10 | 0.106-0.113 | 0.118-0.122 | 0.148-0.155 |
| EKV 2.6 | 50 | 0.146-0.158 | 0.164-0.172 | 0.192-0.200 |
| EKV 2.6 | 150 | 0.133-0.144 | 0.156-0.163 | 0.185-0.203 |
| EKV 2.6 | 600 | 0.148-0.170 | 0.161-0.171 | 0.186-0.190 |
| EKV 2.6 | 2400 | 0.883-1.224 | 0.855-1.092 | 1.078-1.410 |
| synthetic | 2 | 0.288-0.397 | 0.203-0.278 | 0.239-0.337 |
| synthetic | 10 | 0.307-0.379 | 0.183-0.201 | 0.139-0.159 |
| synthetic | 50 | 0.281-0.302 | 0.154-0.164 | 0.108-0.115 |
| synthetic | 150 | 0.277-0.323 | 0.147-0.177 | 0.111-0.121 |
| synthetic | 600 | 0.447-0.489 | 0.235-0.301 | 0.174-0.219 |
| synthetic | 2400 | 1.313-1.503 | 0.669-0.783 | 0.432-0.674 |
| PSP 103 | 2 | 0.141-0.154 | 0.135-0.151 | 0.155-0.172 |
| PSP 103 | 10 | 0.211-0.250 | 0.179-0.211 | 0.182-0.190 |
| PSP 103 | 50 | 0.335-0.581 | 0.262-0.278 | 0.241-0.246 |
| PSP 103 | 150 | 0.381-0.415 | 0.301-0.329 | 0.261-0.287 |
| PSP 103 | 600 | 0.483-0.549 | 0.391-0.392 | 0.340-0.359 |
| PSP 103 | 2400 | 2.533-2.858 | 2.278-2.319 | 2.044-2.235 |

Blocks, no rule: every module divided among the threads, which is the
loader of this change with `osdi_threads_from = 1` (load average 7.9 to
9.1). In brackets the middle run against the middle run on 1 thread. The
row of 2 detectors has a longer transient than the one above.

| model | instances | 1 thread | 2 threads | 3 threads |
| --- | --- | --- | --- | --- |
| crossdet | 2 | 0.151-0.175 | 0.247-0.264 (1.51) | 0.283-0.302 (1.69) |
| crossdet | 10 | 0.154-0.158 | 0.225-0.239 (1.49) | 0.231-0.241 (1.49) |
| crossdet | 50 | 0.172-0.189 | 0.230-0.274 (1.44) | 0.221-0.487 (1.31) |
| crossdet | 150 | 0.149-0.155 | 0.194-0.227 (1.40) | 0.196-0.208 (1.31) |
| crossdet | 600 | 0.209-0.224 | 0.258-0.356 (1.29) | 0.244-0.277 (1.21) |
| crossdet | 900 | 0.242-0.273 | 0.278-0.346 (1.17) | 0.278-0.329 (1.13) |
| crossdet | 1200 | 0.382-0.422 | 0.430-0.557 (1.14) | 0.438-0.463 (1.09) |
| crossdet | 1500 | 0.546-0.605 | 0.568-0.804 (1.09) | 0.579-0.737 (1.04) |
| crossdet | 1800 | 0.620-0.798 | 0.592-0.695 (0.95) | 0.569-0.634 (0.89) |
| crossdet | 2400 | 1.052-1.378 | 0.877-1.094 (0.94) | 0.910-1.071 (0.90) |
| EKV 2.6 | 10 | 0.104-0.115 | 0.095-0.109 (0.91) | 0.082-0.089 (0.76) |
| EKV 2.6 | 50 | 0.152-0.178 | 0.129-0.146 (0.84) | 0.108-0.124 (0.71) |
| EKV 2.6 | 150 | 0.166-0.176 | 0.131-0.135 (0.77) | 0.115-0.120 (0.68) |
| EKV 2.6 | 600 | 0.206-0.210 | 0.170-0.175 (0.82) | 0.142-0.152 (0.71) |
| EKV 2.6 | 2400 | 1.049-1.274 | 0.950-1.126 (0.81) | 0.920-0.987 (0.77) |
| synthetic | 2 | 0.417-0.431 | 0.257-0.262 (0.61) | 0.248-0.301 (0.69) |
| synthetic | 10 | 0.375-0.501 | 0.219-0.225 (0.53) | 0.175-0.189 (0.44) |
| synthetic | 50 | 0.377-0.413 | 0.195-0.219 (0.53) | 0.149-0.452 (0.40) |
| synthetic | 150 | 0.371-0.423 | 0.194-0.207 (0.51) | 0.142-0.153 (0.36) |
| synthetic | 600 | 0.626-0.631 | 0.332-0.448 (0.53) | 0.229-0.255 (0.38) |
| synthetic | 2400 | 1.447-1.562 | 0.768-0.834 (0.53) | 0.551-0.647 (0.40) |
| PSP 103 | 2 | 0.134-0.140 | 0.110-0.381 (0.85) | 0.111-0.127 (0.90) |
| PSP 103 | 10 | 0.210-0.245 | 0.160-0.177 (0.72) | 0.138-0.158 (0.58) |
| PSP 103 | 50 | 0.330-0.339 | 0.232-0.240 (0.70) | 0.187-0.200 (0.59) |
| PSP 103 | 150 | 0.360-0.417 | 0.257-0.477 (0.68) | 0.203-0.232 (0.60) |
| PSP 103 | 600 | 0.487-0.632 | 0.341-0.348 (0.68) | 0.283-0.289 (0.57) |
| PSP 103 | 2400 | 2.471-3.076 | 2.042-2.179 (0.72) | 1.677-1.851 (0.61) |

The loader with tasks, run beside those in turn, at 2 and 3 threads: EKV
at 10 instances 0.125-0.131 and 0.169-0.394, at 150 0.188-0.193 and
0.214-0.216, at 2400 1.111-1.274 and 1.191-1.570; the synthetic module
at 2 instances 0.272-0.311 and 0.353-0.552, at 10 0.223-0.242 and
0.189-0.210, at 150 0.207-0.215 and 0.151-0.161, at 2400 0.863-1.031 and
0.600-0.806; PSP 103 as in the first table. The blocks are faster than
the tasks, or the same within the spread, in each of these.

After, with nothing set (load average 5.1 to 7.4). Below 1500 instances
the three columns are one way, the walk on one thread:

| model | instances | 1 thread | 2 threads | 3 threads |
| --- | --- | --- | --- | --- |
| crossdet | 2 | 0.124-0.129 | 0.122-0.125 | 0.122-0.138 |
| crossdet | 10 | 0.132-0.141 | 0.137-0.146 | 0.133-0.142 |
| crossdet | 50 | 0.179-0.183 | 0.171-0.184 | 0.169-0.190 |
| crossdet | 150 | 0.158-0.174 | 0.169-0.239 | 0.167-0.185 |
| crossdet | 600 | 0.213-0.247 | 0.229-0.239 | 0.226-0.242 |
| crossdet | 900 | 0.306-0.394 | 0.290-0.396 | 0.294-0.400 |
| crossdet | 1200 | 0.410-0.479 | 0.460-0.500 | 0.460-0.543 |
| crossdet | 2400 | 1.426-1.597 | 1.081-1.582 | 1.311-1.454 |
| EKV 2.6 | 10 | 0.117-0.136 | 0.115-0.129 | 0.115-0.126 |
| EKV 2.6 | 50 | 0.169-0.171 | 0.168-0.169 | 0.169-0.180 |
| EKV 2.6 | 150 | 0.171-0.192 | 0.173-0.196 | 0.176-0.207 |
| EKV 2.6 | 600 | 0.234-0.282 | 0.215-0.291 | 0.207-0.285 |
| EKV 2.6 | 2400 | 1.351-1.483 | 1.141-1.190 | 1.025-1.136 |
| synthetic | 2 | 0.424-0.462 | 0.416-0.493 | 0.456-0.486 |
| synthetic | 10 | 0.405-0.444 | 0.401-0.431 | 0.400-0.443 |
| synthetic | 50 | 0.400-0.431 | 0.401-0.451 | 0.401-0.447 |
| synthetic | 150 | 0.447-0.457 | 0.456-0.471 | 0.455-0.467 |
| synthetic | 600 | 0.753-0.788 | 0.758-0.777 | 0.766-0.781 |
| PSP 103 | 2 | 0.137-0.144 | 0.130-0.149 | 0.132-0.143 |
| PSP 103 | 10 | 0.245-0.277 | 0.257-0.293 | 0.271-0.285 |
| PSP 103 | 50 | 0.418-0.452 | 0.420-0.445 | 0.421-0.460 |
| PSP 103 | 150 | 0.455-0.489 | 0.456-0.559 | 0.442-0.458 |
| PSP 103 | 600 | 0.461-0.569 | 0.444-0.569 | 0.453-0.587 |

The synthetic module and PSP 103 at 2400 instances and the detectors at
1500 and 1800 were not run again: from 1500 on the loader is the one of
the table before. With the variable, in the same minutes: PSP 103 at 150
instances and `osdi_threads_from = 1` took 0.248-0.254 s with 2 threads
and 0.198-0.203 s with 3; 2400 detectors and `osdi_threads_from = 0`
took 1.455-1.726 s and 1.495-1.733 s.

The one-thread columns of this table are up to 25 % above those of the
table before for the three expensive models. That is the machine and
not the loader: the three loaders run in turn on one thread a minute
later gave, for PSP 103 at 150 instances, 0.360-0.423 s (tasks),
0.352-0.472 s (blocks, a team of one) and 0.346-0.616 s (this change);
for the synthetic module 0.459-0.481, 0.428-0.534 and 0.439-0.570 s; for
150 detectors 0.247-0.266, 0.205-0.213 and 0.198-0.205 s.

Every run of these tables wrote a rawfile, all vectors up to 600
instances and twelve or four of them above. The files of one deck are
the same bytes behind their date for 1, 2 and 3 threads, for the three
loaders, and with the variable: 27 decks of the loader with blocks, 23
of this change, none with a difference.

### Where the rule takes the slower way

With processors free, from the tables:

- A model with an expensive evaluation and fewer than 1500 instances,
  at `num_threads` of 2 or more. It is evaluated on one thread and would
  be faster on the threads. Against the blocks, with 2 and with 3
  threads: EKV 2.6 takes 1.1 to 1.3 and 1.3 to 1.5 times as long (10 to
  600 instances); PSP 103 1.1 to 1.2 times at 2 instances and 1.4 to
  1.5 and 1.7 to 1.75 times at 10 to 600; the synthetic module 1.6 and
  1.5 times at 2 instances and 1.9 to 2.0 and 2.3 to 2.8 times at 10 to
  600. Against what such a deck had before this change, the tasks: PSP
  103 takes 1.3 and 1.3 to 1.4 times as long at 10 to 600 instances, the
  synthetic module 1.8 to 1.9 and 2.1 to 2.7 times; EKV is no slower
  than before with 2 threads and 1.2 to 1.4 times faster with 3, because
  the tasks cost it more than the threads gave.
  `set osdi_threads_from = 1` is what such a user has to write, and it
  is faster than the tasks were.
- A module with a cheap evaluation and 1500 instances or more is given
  to the threads. With processors free that is a tie or a small gain
  (1.09 times at 1500, inside the spread; 0.88 to 0.95 times at 1800 and
  2400).

Not measured:

- A machine with more runnable jobs than processors. The loader with
  tasks was 27 and 67 times slower there once (Summary). The blocks
  still wake a team for every load of a module with 1500 instances or
  more, and of every module with `osdi_threads_from = 1`; what that
  costs on such a machine is not known. The rule keeps every smaller
  module out of it.
- More than 3 threads. The installed `spinit` sets 8.
- Models between 0.1 and 0.7 us per evaluation, and where a model of
  0.7 us breaks even below 10 instances.
- Another machine. The 1500 is where one thread ran out of its advantage
  on this one, and that depends on the processor and on the size of an
  instance (424 bytes for `crossdet`).
- A real compact model above 2400 instances, and any circuit in which
  the matrix, and not the load, takes most of the time.

### Tests

In `tests/osdi`, with `cross_hs.osdi`; `README` there has the details.

- `threads-below.cmd`, `threads-from.cmd`, `threads-all.cmd`,
  `threads-none.cmd`: which way a load goes, by the number of threads of
  the process in `/proc/self/status`, for 1499 and 1500 instances with
  nothing set and for the variable at 0, 1, 1499, 1500 and 1501. On the
  loader with tasks the first and the last fail, with 2 threads where 1
  is expected. The other two fail on a loader that divides no module, and
  `threads-from.cmd` also on one that takes "fewer than" for "at most".
- `threads-results.cmd`: the rawfile of a transient of 1499 and of 1500
  instances is the same bytes behind its date with `num_threads` at 1
  and at 2 and with the variable at 1 and at 0. It fails on a loader
  whose threads leave one instance out.
- The four tests of the way count nothing and pass, with a line that
  begins with `NOTE`, in a build without OpenMP, which they tell from
  `version -f`, and where `/proc/self/status` has no line `Threads:`.
  The driver `tests/bin/check_osdi.sh` takes the variables `OMP_*`,
  `GOMP_*` and `KMP_*` out of the environment of a run: with
  `OMP_THREAD_LIMIT=1` a team gets no second thread, and the four
  failed on this loader.
- No test holds that an array is taken only for the lists it was made
  of: see the last point of the Resolution. It was looked at with a
  `GOMP_parallel` that prints the length of every loop, on a deck with
  two `.sens` cards, and without one on a deck with a `.sens` and a
  `.pss` card; `tests/osdi/README` has what was seen.

Timing is not asserted anywhere.
