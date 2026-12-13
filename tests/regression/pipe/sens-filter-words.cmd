* sens with more than six filter words has every parameter that was asked for
*
* Between the output and 'ac' or 'dc' a sensitivity analysis takes words
* that select the parameters it is to answer for, by the names of their
* vectors: sens v(4) r1 r2 dc. dot_sens() in src/spicelib/parser/inp2dot.c
* keeps the words in a list that ends with a null pointer. It made the
* list for seven pointers and counted its length up at every word, so the
* list never grew: with seven words the end of the list was written
* behind it, with eight the eighth word too. What that overwrites is up
* to the allocator. A memory checker shows the write at seven words; on
* the machine this test was written on, nine words lost one of the
* parameters that were asked for.
*
* sens-klu-resistors.cir:
*
*   sens v(4) r1 r2 r3 r4 r5 r6 v1 r1_m r2_m dc       nine parameters
*   sens v(4) dc                                      every parameter
*
* Each of the nine is in the plot of the first analysis, with the value
* it has in the second, and r3_m, which was not asked for, is not.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first, and the plots are kept by name. Each number
* that a check reads is seeded with a value that fails, and each check
* passes on a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let d = 1
let ref = 0

source sens-klu-resistors.cir

set before = "$curplot"
sens v(4) r1 r2 r3 r4 r5 r6 v1 r1_m r2_m dc
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: sens v(4) with nine filter words left no plot"
  quit 1
end
set plot_some = "$curplot"

set before = "$curplot"
sens v(4) dc
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: sens v(4) dc left no plot"
  quit 1
end
set plot_all = "$curplot"

foreach n r1 r2 r3 r4 r5 r6 v1 r1_m r2_m
  let const.ref = 0
  let const.ref = abs({$plot_all}.{$n}[0])
  if not (0 < const.ref)
    echo "ERROR: sens v(4) dc has 0 for $n"
    quit 1
  end
  let const.d = 1
  let const.d = abs({$plot_some}.{$n}[0] - {$plot_all}.{$n}[0]) / const.ref
  if not (const.d < 1e-9)
    setplot $plot_some
    display
    echo "ERROR: $n was asked for with nine filter words and is not in the plot with the value it has without a filter"
    quit 1
  end
end

* a parameter that was not asked for: the vector is not there, so the
* seed is still what is read
let const.d = -1
let const.d = abs({$plot_some}.r3_m[0])
if not (const.d < 0)
  echo "ERROR: r3_m was not asked for and is in the plot"
  quit 1
end

echo "INFO: sens with nine filter words has the nine parameters that were asked for, with their values, and no other"
quit 0
