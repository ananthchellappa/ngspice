* the results of a run do not depend on how its instances were evaluated
*
* OSDIload() evaluates every instance into its own storage and loads the
* matrix behind that, on one thread and in the order of the instance
* lists. Whether the evaluations ran on the thread that called or were
* divided among several, and which thread took which instance, must not
* show in a single bit of what is computed. threads-cheap.cmd says which
* way a load goes.
*
* Three decks. threads-few.cir and threads-1500.cir, 3 and 1500
* threshold detectors on a sine, of which those of one model have their
* event and the ramp of their transition() in the 12 ns that are run:
* a module with a cheap evaluation, which stays on one thread unless the
* variable says otherwise. And threads-costly.cir, five conductances with
* an expensive evaluation: with nothing set the loader evaluates them on
* one thread in the first loads of a run, which it times, and divides
* them among the threads in the others, so that one run has both ways in
* it: its transient is the one of threads-costly.cmd, which holds that
* the team is started in it. Each deck is run four times:
*   run 1  num_threads = 1
*   run 2  num_threads = 2, osdi_threads_from not set
*   run 3  num_threads = 2, osdi_threads_from = 1: every module is divided
*   run 4  num_threads = 2, osdi_threads_from = 0: no module is divided
* Every run is written to a binary rawfile with all its vectors, the
* unknowns of the circuit, 12000 of them in the second deck. The file of
* runs 2 to 4 has to be the file of run 1 byte for byte behind its first
* two lines, the title and the date: 'cksum' gives the checksum and the
* length of what follows them. That a run was made and is the one in the
* file is asserted first: it has a plot of its own, and the header of the
* file announces the number of its points.
*
* A loader in which the threads leave an instance out, or evaluate one
* twice with something of another, fails here in run 3 of every deck and
* in run 2 of the third one.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set noinit
set filetype = binary
osdi cross_hs.osdi
osdi costly_compact.osdi

* defined before the first analysis, each with a value that fails
let deck = 1
let run = 1
let points = 0
let announced = -1

while deck <= 3
  if deck eq 1
    source threads-few.cir
  end
  if deck eq 2
    source threads-1500.cir
  end
  if deck eq 3
    source threads-costly.cir
  end

  let run = 1
  while run <= 4
    if run eq 1
      set num_threads = 1
      unset osdi_threads_from
    end
    if run eq 2
      set num_threads = 2
    end
    if run eq 3
      set osdi_threads_from = 1
    end
    if run eq 4
      set osdi_threads_from = 0
    end

* a file that an earlier run has left is not the file of this one
    shell rm -f threads-results.raw
    set plotbefore = $curplot
    if deck eq 3
      tran 1n 60n
    else
      tran 1n 12n
    end
    set same = 0
    strcmp same "$curplot" "$plotbefore"
    if $same eq 0
      echo "ERROR: deck $&deck, run $&run: the transient made no plot"
      quit 1
    end
    let points = 0
    let points = length(time)
    write threads-results.raw
    set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Binary:/q' threads-results.raw`"
    let announced = -1
    let announced = $npt
    if points < 5 or announced ne points
      echo "ERROR: deck $&deck, run $&run: the transient has $&points points and the rawfile announces $&announced; expected 5 points or more and the same number in the file"
      quit 1
    end

    set sum = "`tail -n +3 threads-results.raw | cksum | tr ' ' :`"
    set nosum = 0
    strcmp nosum "$sum" ""
    if $nosum eq 0
      echo "ERROR: deck $&deck, run $&run: 'tail', 'cksum' and 'tr' gave no checksum of the rawfile"
      quit 1
    end
    if run eq 1
      set first = "$sum"
    end
    set differ = 1
    strcmp differ "$sum" "$first"
    if $differ ne 0
      echo "ERROR: deck $&deck, run $&run: checksum and length of the rawfile behind its date are $sum, those of run 1 are $first; expected the same bytes"
      quit 1
    end

    let run = run + 1
  end

  unset osdi_threads_from
  destroy all
  remcirc
  let deck = deck + 1
end

shell rm -f threads-results.raw
echo "INFO: 3 and 1500 cheap instances and 5 expensive ones give the same rawfile on one thread, on two, and with osdi_threads_from at 1 and at 0"
quit 0
