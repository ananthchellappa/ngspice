# Issue: A Verilog-A Model with a Cheap Evaluation Runs Slower with Threads Than Without

## Status

Fixed 2026-12-12 on branch `ver_55`, in two changes of that day:
`87d174d93` put blocks in the place of the tasks and gave a module to
the threads by the number of its instances, and the change behind it
gives a module to the threads by what an evaluation costs, which the
loader measures. Measured the same day, before the first change on the
build of `293407adc` and then on each of the two. Old: the tasks came
with the OpenMP support of the OSDI loader (`3be143423`, 2022). The rule
still takes the slower way in some cases, see "Where the rule takes the
slower way". Every timing here is rough: one machine with 20 processors
that other jobs were using, load average 4 to 14, three repeats, never
more than 3 threads.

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
tell a cheap module from an expensive one by what a module declares, and
one made of the number of instances alone is right for one kind and
wrong for the other. The loader has to measure the cost.

## Acceptance Criteria

1. With `num_threads` at 2 or more, a module with a cheap evaluation is
   not slower than on one thread, at any number of instances, with
   nothing else set.
2. The same deck takes the same way in every run. Given up. The way now
   follows from a time that the loader measures in the run itself, and a
   module whose cost is near the threshold can go one way in one run
   and the other way in the next. What stood behind the criterion is
   held by the fourth one: the values of a run do not depend on the
   way, so only the time of the run can differ. It was given up because
   the rule that met it, a number of instances, kept every model with
   an expensive evaluation and fewer than 1500 instances on one thread
   unless the user knew a variable to set.
3. A user can give every module to the threads, and none.
4. The values of a run are the same bit for bit whichever way its
   instances were evaluated.
5. A model with an expensive evaluation that is given to the threads is
   not slower than it was with the tasks.

## Resolution

In `src/osdi`:

- `OSDIsetup()` makes an array of the instances of a module, those of
  all its models in the order of the lists, and `OSDIload()` divides it
  among the threads in blocks (`omp parallel for schedule(static)`). The
  first instance keeps the array; it is freed where the other storage of
  a setup is, in `OSDIunsetup()` and `OSDIdelete()`. The loader
  allocates nothing in a load. The OpenMP runtime does: it makes and
  frees its team in every parallel region, about 1576 bytes per load as
  valgrind saw it with one thread.
- Whether the array is divided is decided by what an evaluation costs.
  With nothing set, `OSDIsetup()` makes the array for every module with
  two instances or more in the circuit (one instance gains nothing from
  a team). In the first 8 loads behind the setup (`OSDI_TIMED_LOADS` in
  `osdidefs.h`) `OSDIload()` evaluates the module in a walk of the lists
  on the thread that called, with no OpenMP construct, reads the clock
  before and after (`omp_get_wtime()`), and keeps the smallest time per
  instance of those loads. From the ninth load on the module is divided
  among the threads if that time is 0.25 us or more
  (`OSDI_THREADS_COST`), and stays in the walk on the calling thread if
  it is less. The decision holds until the next setup, and no clock is
  read after it. What was measured is kept in the instance that keeps
  the array and starts over where the array is made: there is no static
  and no global variable, since two circuits can be loaded and the
  shared library is reset and initialised again.
- With `num_threads` at 1 and nothing set no array is made: there is no
  team to give a module to, nothing is timed, and the module is
  evaluated in the walk. A first form of this change did not ask for
  the number of threads: it timed such a module and ran it through a
  parallel region with a team of one, which cost 0.2 to 0.7 us per
  load. `costly` with 6 terms took 1.17 times as long as the walk at 2
  instances, 1.15 at 4 (ranges apart) and 1.07 at 10 (ranges meet);
  EKV 2.6 1.21 at 2 instances (ranges meet), 1.06 at 4, 0.98 at 10. The
  variable at a number still gives a module to a team of one.
- The clock is `omp_get_wtime()`. The setup asks for its tick
  (`omp_get_wtick()`): where that is longer than the threshold nothing
  can be measured, nothing is timed, and a module with two instances or
  more is divided among the threads from its first load on, as with
  the variable at 2. The runtime of GCC for MinGW counts in
  milliseconds; no such build was made here.
- The smallest of the timed loads is taken because a load that was
  interrupted, or ran on cold caches, took longer and never shorter. A
  module with an expensive evaluation is then not taken for a cheap
  one, and a cheap one is taken for an expensive one only if every
  timed load was disturbed.
- The variable `osdi_threads_from`, set to a number, takes the place of
  the measuring: a module with that many instances or more is divided
  among the threads from its first load on, nothing is timed, and no
  other module is divided. 1 gives every module to the threads, 0 or
  less gives none; not set, or not a number, is the measuring.
  `OSDIsetup()` reads it, in every setup of the circuit, where
  `CKTsetup()` reads `num_threads`: it holds for the analyses that
  start behind it.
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
  of a module that has an array and nothing in any other load. With
  nothing set, the one instance of the sensitivity analysis has no
  array and is evaluated on the calling thread.

The matrix is loaded as before, behind the evaluations, by one thread in
the order of the lists, and the flags of the evaluations are collected
there as before.

The first of the two changes, `87d174d93`, had a number of instances in
the place of the measuring: a module with fewer than 1500 instances
(`OSDI_THREADS_FROM`) got no array and stayed on the calling thread, and
the variable put another number in the place of the 1500. The 1500 was
where the cheap module stopped losing with the blocks (table "Blocks,
no rule"). It met the first criterion and failed models with an
expensive evaluation: with nothing set, PSP 103 at 10 to 600 instances
took 1.3 to 1.4 times as long as it had with the tasks and 1.4 to 1.75
times as long as with the blocks, the synthetic module 1.8 to 2.7 and
1.9 to 2.8 times. That is why the count went and the second criterion
with it.

### The two numbers

What the loader measures, the smallest time per evaluation of its first
8 loads, on this machine:

| module | instances | us per evaluation |
| --- | --- | --- |
| `crossdet` of `tests/osdi/cross.va` | 2 to 1500 | 0.02 to 0.04 |
| `costly` of `tests/osdi/costly.va`, 1 term | 10, 150 | 0.066 |
| 2 terms | 10, 150 | 0.12 to 0.13 |
| 3 terms | 150 | 0.17 |
| 4 terms | 10, 150 | 0.22 to 0.26 |
| 5 terms | 10 | 0.25 |
| 6 terms | 10, 150 | 0.30 |
| 7 terms | 10 | 0.38 |
| 8 terms | 10, 150 | 0.39 to 0.40 |
| 400 terms | 5 | 19 to 26 |
| EKV 2.6 | 10, 150 | 0.57 to 0.60 |
| PSP 103 | 10, 150 | 1.4 to 1.5 |
| synthetic, 200 terms | 10, 150 | 5.5 to 6.0 |

With few instances a module is measured higher: EKV 2.6 at 0.80 us with
2 instances and 0.70 us with 4, `costly` with 6 terms at 0.44 and 0.37
us. Under valgrind `crossdet` is measured at 1.6 to 2.2 us. The figures
of the Summary and the Impact (0.05, 0.7, 2 and 5 us) are higher than
these because they are another quantity: the load time of a run per
instance and iteration, which has the loading of the matrix and of the
other devices of the deck in it.

0.25 us. `costly` is a conductance whose evaluation runs a loop, as
many rounds as a parameter says, with an instance as small as that of
the synthetic module. It was run on one thread in a walk of the lists
and divided among two threads from the first load on (the loader of
`87d174d93` with nothing set and with `osdi_threads_from = 1`), three
repeats in turn, load average 10.3 to 12.2. The middle run on two
threads against the middle run on one:

| us per evaluation | 10 instances | 50 | 150 | 600 |
| --- | --- | --- | --- | --- |
| 0.066 | 1.55 | 1.08 | 0.91 | 0.85 |
| 0.12 to 0.13 | 1.37 | 0.92 | 0.84 | 0.77 |
| 0.22 to 0.26 | 1.06 | 0.74 | 0.69 | 0.73 |
| 0.39 to 0.40 | 0.87 | 0.67 | 0.63 | 0.65 |

Those runs took 0.03 to 0.18 s, three of the 96 took 0.25 to 0.31 s.
10 instances ask for the most, and were run three times as long (60017
iterations, 0.17 to 0.35 s):

| us per evaluation | one thread | two threads | middle against middle |
| --- | --- | --- | --- |
| 0.17 | 0.171-0.218 | 0.213-0.227 | 1.20 |
| 0.22 to 0.26 | 0.213-0.238 | 0.221-0.231 | 1.00 |
| 0.25 | 0.247-0.276 | 0.234-0.251 | 1.00 |
| 0.30 | 0.256-0.305 | 0.250-0.279 | 1.01 |
| 0.38 | 0.299-0.327 | 0.268-0.294 | 0.88 |
| 0.39 to 0.40 | 0.317-0.347 | 0.263-0.314 | 0.85 |

0.22 to 0.26 us is the smallest cost at which two threads were no
slower than one beyond the spread of the runs, and 0.25 us is that
rounded. `crossdet` lies 6 to 12 times below it and EKV 2.6 2.3 times
above. The tables also say what the number does not catch: `costly` at
0.066 us gains from two threads at 150 instances and more, where
`crossdet` at 0.03 us loses up to 1200, and with 10 instances `costly`
does not gain below 0.38 us. What decides is the time of a whole load
and what the instances carry between the processors, and the time of
one evaluation stands for both.

8 loads. The first loads behind a setup run on code and data that the
processor has not seen. Two instances of `crossdet`, in four runs, took
0.11 to 0.15 us per evaluation in the first load and 0.06 to 0.10 us in
the second. In three of those runs the fifth load, the first one of the
transient, took 0.08 to 0.26 us, and 48 of the 57 loads from the sixth
to the 24th took 0.026 to 0.035 us. In 27 runs of 24 loads on one
thread (the modules of the table above at 2 to 1500 instances, the two
detectors four times) the smallest time of the first 2 loads was up to
3.8 times that of the first 24, that of the first 4 up to 1.4 times,
and that of the first 8 within 5 % of it in 23 runs and 8 %, 16 %, 16 %
and 33 % above it in four. 8 is twice 4, so that some of the loads may
be disturbed. A larger number keeps a module with an expensive
evaluation on one thread for longer.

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

Blocks, no rule: every module divided among the threads from its first
load on, which is the loader with `osdi_threads_from = 1` (load average
7.9 to 9.1). In brackets the middle run against the middle run on 1 thread. The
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

After, with nothing set (load average 10.4 to 13.7). The first 8 loads
of a module are timed on one thread; `crossdet` then stays there, and
the other three models are divided among the threads. The column for 1
thread was measured before the loader asked for the number of threads:
the three models were timed in it and then run through a parallel
region with a team of one. With the loader as it is, one thread is the
walk, which was measured beside that team of one for two models (see
the Resolution): the same within the spread at 10 instances, less at 2
and 4. The tables were not measured again. In brackets the middle run
against the middle run on 1 thread:

| model | instances | 1 thread | 2 threads | 3 threads |
| --- | --- | --- | --- | --- |
| crossdet | 2 | 0.140-0.175 | 0.144-0.157 (1.01) | 0.139-0.144 (0.96) |
| crossdet | 10 | 0.176-0.247 | 0.167-0.185 (0.93) | 0.164-0.181 (0.88) |
| crossdet | 50 | 0.210-0.389 | 0.217-0.228 (1.04) | 0.207-0.230 (0.96) |
| crossdet | 150 | 0.195-0.212 | 0.186-0.213 (1.01) | 0.202-0.254 (1.03) |
| crossdet | 600 | 0.247-0.277 | 0.255-0.262 (1.04) | 0.270-0.279 (1.09) |
| crossdet | 900 | 0.338-0.358 | 0.319-0.365 (0.97) | 0.351-0.354 (0.99) |
| crossdet | 1200 | 0.468-0.497 | 0.477-0.526 (1.07) | 0.495-0.542 (1.13) |
| crossdet | 1500 | 0.646-0.792 | 0.693-0.754 (1.01) | 0.685-0.734 (1.04) |
| crossdet | 1800 | 0.765-0.944 | 0.762-0.987 (0.95) | 0.745-0.971 (0.90) |
| crossdet | 2400 | 1.312-1.569 | 1.404-1.797 (1.06) | 1.273-1.879 (1.13) |
| EKV 2.6 | 10 | 0.140-0.162 | 0.121-0.317 (0.92) | 0.109-0.163 (0.85) |
| EKV 2.6 | 50 | 0.229-0.281 | 0.172-0.205 (0.78) | 0.147-0.172 (0.66) |
| EKV 2.6 | 150 | 0.221-0.243 | 0.178-0.180 (0.78) | 0.144-0.148 (0.63) |
| EKV 2.6 | 600 | 0.254-0.285 | 0.198-0.219 (0.76) | 0.176-0.184 (0.64) |
| EKV 2.6 | 2400 | 1.499-1.728 | 1.322-1.609 (0.88) | 1.152-1.306 (0.74) |
| synthetic | 2 | 0.429-0.499 | 0.319-0.380 (0.71) | 0.329-0.428 (0.80) |
| synthetic | 10 | 0.431-0.474 | 0.228-0.251 (0.53) | 0.189-0.216 (0.44) |
| synthetic | 50 | 0.411-0.446 | 0.226-0.330 (0.54) | 0.161-0.189 (0.41) |
| synthetic | 150 | 0.463-0.642 | 0.246-0.262 (0.48) | 0.170-0.187 (0.35) |
| synthetic | 600 | 0.717-0.844 | 0.380-0.489 (0.54) | 0.298-0.341 (0.42) |
| synthetic | 2400 | 1.730-1.916 | 1.038-1.182 (0.62) | 0.746-1.016 (0.44) |
| PSP 103 | 2 | 0.161-0.172 | 0.138-0.158 (0.88) | 0.141-0.155 (0.90) |
| PSP 103 | 10 | 0.287-0.291 | 0.203-0.207 (0.71) | 0.196-0.484 (0.71) |
| PSP 103 | 50 | 0.395-0.490 | 0.257-0.338 (0.72) | 0.216-0.244 (0.49) |
| PSP 103 | 150 | 0.439-0.665 | 0.298-0.324 (0.66) | 0.257-0.266 (0.56) |
| PSP 103 | 600 | 0.543-0.600 | 0.360-0.418 (0.68) | 0.318-0.377 (0.57) |
| PSP 103 | 2400 | 2.927-3.484 | 2.256-2.809 (0.68) | 1.945-2.464 (0.67) |

Beside those, in turn, at 2 and 3 threads: the loader with tasks, and
this loader with `osdi_threads_from = 1`, the blocks from the first load
on. In brackets the middle run with nothing set against the middle run
of that column: below 1 the loader with nothing set is the faster one.

| model | instances | tasks, 2 threads | tasks, 3 threads | variable at 1, 2 threads | variable at 1, 3 threads |
| --- | --- | --- | --- | --- | --- |
| EKV 2.6 | 10 | 0.139-0.172 (0.79) | 0.167-0.368 (0.69) | 0.125-0.152 (1.00) | 0.116-0.152 (0.99) |
| EKV 2.6 | 50 | 0.228-0.332 (0.72) | 0.253-0.267 (0.60) | 0.171-0.198 (0.96) | 0.144-0.162 (1.02) |
| EKV 2.6 | 150 | 0.229-0.245 (0.74) | 0.251-0.439 (0.54) | 0.168-0.175 (1.03) | 0.144-0.153 (0.95) |
| EKV 2.6 | 600 | 0.246-0.269 (0.83) | 0.271-0.318 (0.63) | 0.195-0.209 (1.02) | 0.171-0.193 (0.97) |
| EKV 2.6 | 2400 | 1.482-1.707 (0.81) | 1.546-1.696 (0.70) | 1.273-1.675 (0.97) | 1.132-1.188 (0.99) |
| synthetic | 2 | 0.342-0.370 (0.88) | 0.364-0.419 (0.87) | 0.291-0.346 (1.02) | 0.320-0.549 (1.08) |
| synthetic | 10 | 0.249-0.264 (0.91) | 0.230-0.238 (0.83) | 0.227-0.263 (0.89) | 0.201-0.235 (0.95) |
| synthetic | 50 | 0.242-0.246 (0.96) | 0.171-0.178 (0.99) | 0.228-0.267 (0.97) | 0.165-0.180 (1.04) |
| synthetic | 150 | 0.254-0.427 (0.98) | 0.175-0.185 (1.01) | 0.247-0.261 (1.00) | 0.179-0.182 (1.02) |
| synthetic | 600 | 0.384-0.487 (1.01) | 0.312-0.341 (0.99) | 0.390-0.458 (0.95) | 0.313-0.320 (1.06) |
| synthetic | 2400 | 1.014-1.079 (1.10) | 0.702-0.789 (1.10) | 1.005-1.163 (1.10) | 0.676-0.767 (1.10) |
| PSP 103 | 2 | 0.163-0.181 (0.83) | 0.192-0.206 (0.78) | 0.139-0.144 (1.05) | 0.145-0.151 (1.02) |
| PSP 103 | 10 | 0.229-0.245 (0.88) | 0.215-0.236 (0.90) | 0.206-0.235 (0.94) | 0.192-0.212 (0.99) |
| PSP 103 | 50 | 0.298-0.379 (1.00) | 0.271-0.361 (0.79) | 0.261-0.316 (1.15) | 0.216-0.273 (1.02) |
| PSP 103 | 150 | 0.343-0.422 (0.85) | 0.325-0.392 (0.79) | 0.305-0.316 (0.97) | 0.257-0.276 (1.00) |
| PSP 103 | 600 | 0.405-0.444 (0.91) | 0.398-0.446 (0.82) | 0.366-0.409 (1.00) | 0.332-0.340 (0.98) |
| PSP 103 | 2400 | 2.424-2.519 (0.90) | 2.458-2.987 (0.90) | 2.367-2.467 (0.92) | 1.826-2.109 (1.10) |

What the tables hold:

- The cheap module is no slower with 2 and 3 threads than with 1. Its
  three columns are one way, the walk on the calling thread, and differ
  by the spread of the machine: 0.88 to 1.13, and the ranges of the
  three repeats meet in every row. In the table "Blocks, no rule" it
  was 1.5 to 1.7 at 2 and at 10 instances.
- EKV 2.6 and PSP 103 are given to the threads with nothing set and
  are no slower than they were with the tasks: EKV takes 0.54 to 0.83
  of that time, PSP 103 0.78 to 1.00. On the count of `87d174d93` they
  stayed on one thread below 1500 instances.
- Against the blocks from the first load on, the loader with nothing
  set is the same within the spread: 0.89 to 1.08 in 30 of the 34
  cells. The other four are the synthetic module at 2400 instances
  (next point), PSP 103 at 50 instances and 2 threads (1.15) and at
  2400 instances and 3 threads (1.10); the ranges meet in each. EKV at
  150 instances and 2 threads has 1.03 with ranges that are 0.003 s
  apart (0.178-0.180 against 0.168-0.175); run again it was 0.180-0.192
  against 0.190-0.202.
- The synthetic module at 2400 instances takes 1.10 times as long as
  with the tasks and as with the blocks from the first load on, at 2
  and at 3 threads. The ranges meet, and the number is what the eight
  timed loads cost: that run has 119 loads, and eight of them on one
  thread take as long as 14 on two threads or 20 on three, which is
  1.05 and 1.10 of the run by the count of loads alone.

Every run of these tables wrote a rawfile, all vectors up to 600
instances and twelve or four of them above. The files of one deck are
the same bytes behind the lines `Date:` and `Command:` of their header
(the second names the build) for 1, 2 and 3 threads, for the loaders,
and with the variable: 27 decks of the loader with blocks and no rule,
and 32 decks of the loader as it is now, with nothing set, with the
variable at 1 and at 0, and the loader with tasks beside it; none with
a difference.

### Where the rule takes the slower way

Measured, load average 10.3 to 11.8, three repeats in turn; "the walk"
is `osdi_threads_from = 0` with `num_threads = 1`:

- A module just above the threshold with fewer than 10 instances, at 2
  and at 3 threads. A team costs more than it gives there. `costly`
  with 6 terms (0.30 us; the loader reads 0.44 us at 2 instances and
  0.37 us at 4) takes 1.36 and 1.50 times as long as the walk at 2
  instances and 1.10 and 1.24 times at 4, ranges apart; at 10 instances
  0.92 and 0.85. EKV 2.6 takes 1.14 and 1.23 times as long at 2
  instances (the ranges meet for 2 threads), 0.95 and 1.03 at 4, 0.83
  and 0.79 at 10. PSP 103 at 2 instances was not run beside the walk;
  in the table it takes 0.88 and 0.90 of its time on a team of one.
- An analysis with few loads. The first 8 loads behind a setup are on
  one thread whatever the module costs, and every analysis begins with
  a setup: the synthetic module at 2400 instances, 119 loads, 1.10
  times (table above). An analysis with 8 loads or fewer, an operating
  point for one, is never divided, and a run made of many of them is
  on one thread throughout.
- A module below the threshold that would gain. The threshold was put
  where 10 instances stop losing, and more instances gain earlier:
  `costly` at 0.066 us and at 0.12 us per evaluation stays on one
  thread and takes 1.1 to 1.3 times as long as it took on two threads
  at 50 to 600 instances (0.92 to 0.77 in the first table of "The two
  numbers"; 1.08 at 0.066 us and 50 instances is the one cell where it
  would lose). Those were runs of 0.03 to 0.18 s. `set
  osdi_threads_from = 1` is what such a user has to write.
- A module with a cheap evaluation and 1800 instances or more. It stays
  on one thread now, and with the blocks it took 0.94 to 0.95 of the
  one-thread time with 2 threads and 0.89 to 0.90 with 3 (table
  "Blocks, no rule"). Not run again on this loader beside the blocks.
- A module near the threshold goes one way in one run and the other in
  the next: `costly` with 4 terms was measured at 0.22 to 0.26 us. The
  values of the run are the same; its time differs by what the tables
  above show for that cost, nothing at 10 instances and about 0.7
  against 1 from 50 instances on.
- A run in which each of the eight timed loads of a cheap module takes
  0.25 us per evaluation or longer, six to twelve times what `crossdet`
  takes here. The module is then taken for an expensive one and pays
  what the table "Blocks, no rule" shows, 1.3 to 1.7 times at 2 to 600
  instances. Under valgrind `crossdet` is measured at 1.6 to 2.2 us and
  is given to the threads.
- Perhaps two instances of a cheap module, at any number of threads. A
  module with two instances or more has an array now, and every load
  looks whether the array is that of the lists and whether the module
  is still being timed. 2 detectors, this loader against the one of
  `87d174d93` in turn with 2 threads, three runs each: 0.043 to 0.044 s
  against 0.040 to 0.048 s of load time in 138016 loads, by the middle
  runs 0.02 us per load, and 0.176-0.184 s against 0.161-0.183 s of run
  time. The ranges meet in both. No difference at 10 and at 150
  instances.

Not measured:

- More than 3 threads. The installed `spinit` sets 8. The threshold was
  taken with 2 threads; a larger team costs more to wake, and where it
  breaks even is not known.
- A machine with more runnable jobs than processors. The loader with
  tasks was 27 and 67 times slower there once (Summary). A module that
  is given to the threads still wakes a team in every load, and what
  that costs on such a machine is not known. The measuring keeps the
  cheap modules out of it, if one of their eight timed loads runs
  undisturbed: the detectors were measured at 0.026 to 0.035 us with
  their process on one processor that a busy loop was using as well.
- Another machine. The threshold is a time, and the same module takes
  another time on another processor; nothing in the loader scales it. A
  machine about eight times slower than this one takes `crossdet` for
  an expensive module, and one 2.3 times faster takes EKV 2.6 for a
  cheap one. Whether the cost of a team moves with the machine in the
  same way is not known.
- A clock whose reading is slow. `omp_get_wtime()` is read 16 times per
  module and setup, and the time that a reading takes is in what is
  measured, divided by the number of instances. With a library in front
  of the runtime that made a reading take 1 us, 3 detectors were taken
  for an expensive module; with 0.3 us they were not. No such clock is
  known, and none was seen here.
- A module with a large instance between 0.03 and 0.57 us per
  evaluation. Below the threshold the cost was varied with `costly`
  only, whose instance is small; `crossdet` has 424 bytes and 0.03 us,
  and loses on the threads up to 1200 instances.
- Analyses other than the transient, and a run made of many short ones.
- A real compact model above 2400 instances, a cheap module above 2400
  instances, and any circuit in which the matrix, and not the load,
  takes most of the time.
- The shared library. `make check` does not enter `tests/shared` in
  the build that was used. The deck of its cycle scripts has two
  detectors of one module, which the loader now times in every cycle,
  through `remcirc`, `reset` and a reset of the library; none of those
  scripts was run on this loader.

### Tests

In `tests/osdi`, with `cross_hs.osdi` and `costly_compact.osdi`;
`README` there has the details.

- `threads-cheap.cmd`, `threads-costly.cmd`: which way a load goes with
  nothing set, by the number of threads of the process in
  `/proc/self/status`. 3 and 1500 detectors stay on the thread that
  called; 5 instances of `costly` with 400 terms are given to the
  threads. On the loader of `87d174d93` both fail: the first with 2
  threads behind 1500 detectors, the second with 1 thread behind the 5
  instances. The first also fails with the decision turned round and
  with a threshold of 0, the second with the decision turned round and
  with a threshold of 1 s. The second runs its transient three times on
  the one circuit, with `num_threads` at 1, 2 and 3, and fails in the
  third on a loader that does not start the count of its timed loads
  over at a setup: that one times and decides nothing there. The first
  has a third run, a transient with the variable at 1 on a team of one
  and then one with the variable unset and two threads, and fails in it
  on a loader that keeps the decision of the analysis before.
- `threads-all.cmd`, `threads-none.cmd`: the variable at 1 with one
  detector, at 0 and at 6 with the 5 instances of `costly`, and at 1501
  and at 1500 with the 1500 detectors: a number takes the place of the
  measuring in both directions. Both fail on a loader that does not
  read the variable.
- `threads-results.cmd`: the rawfile of a transient of the three decks
  is the same bytes behind its date with `num_threads` at 1 and at 2
  and with the variable at 1 and at 0. It fails on a loader whose
  threads leave one instance out, also where only a module that was
  timed first is divided.
- The four tests of the way count nothing and pass, with a line that
  begins with `NOTE`, in a build without OpenMP, which they tell from
  `version -f`, and where `/proc/self/status` has no line `Threads:`.
  The driver `tests/bin/check_osdi.sh` takes the variables `OMP_*`,
  `GOMP_*` and `KMP_*` out of the environment of a run: with
  `OMP_THREAD_LIMIT=1` a team gets no second thread.
- The first two rest on a time that the loader measures, and so on the
  machine. `threads-cheap.cmd` passed 30 times in a row at a load
  average of 9.3 to 9.8, and 10 times of 10 with its process on one
  processor beside a busy loop. It fails under valgrind, and on a
  machine on which an evaluation of `crossdet` takes 0.25 us or more in
  each of eight loads.
- No test holds that one thread starts no team and reads no clock, or
  what a coarse clock does: a team of one adds no thread to count, and
  a test cannot change the clock of the runtime. Both were seen with a
  library in front of the runtime that counts the parallel regions and
  the readings of the clock in `OSDIload()` and can report another
  tick, on the transient of `threads-costly.cir` (139 loads): 2 threads
  131 regions and 16 readings; 1 thread none of either (131 and 16 in
  the first form); 2 threads and a tick of 1 ms 139 regions and no
  reading (131 and 16 in the first form).
- Under valgrind: `threads-costly.cmd`, which times eight loads and
  then starts the team in its second and its third analysis, has no
  invalid read or write and nothing definitely lost, and a block of 336
  bytes "possibly lost" for each of the two threads it starts, as every
  run with a team has. Two operating points
  of `threads-few.cir`,
  all of whose loads are timed, have no error and nothing lost. A run
  that times a module and then leaves it on one thread was had only on
  a build with the threshold raised to 1 s, since valgrind makes the
  detectors expensive: no error, nothing lost.
- No test holds that an array is taken only for the lists it was made
  of: see the Resolution. It was looked at with a `GOMP_parallel` that
  prints the length of every loop, on a deck with two `.sens` cards,
  and without one on a deck with a `.sens` and a `.pss` card;
  `tests/osdi/README` has what was seen.

Timing is not asserted anywhere.
