* What a setup allocated for an instance is freed when its circuit is removed
*
* OSDIsetup allocates the state of an instance that is not part of the
* instance itself: the waveform of each transition() with the changes that
* wait, the state of each event, the history of each absdelay(). OSDIunsetup
* frees it before the next setup. A circuit that is removed ('remcirc') or
* parsed again ('reset') is destroyed without an unsetup, so an instance
* frees its state when it is deleted (OSDIdelete in src/osdi/osdisetup.c).
* A loader without that loses the state of every circuit, which a program
* that keeps one ngspice and runs circuit after circuit pays for.
*
* A block that is lost shows in nothing that is printed, so this test
* measures. 'rusage space' reports the resident size of the process to a
* kilobyte ("Current ngspice program size", the fourth line of its report,
* which is written to a file and read back). Each part takes that size after
* a few cycles of "load, run, remove", runs many more cycles and takes it
* again. The limits are in megabytes, and each is far from both sides:
*
*   part 0  absdelay.cir, 200 times "source, tran, remcirc". The history of
*           one absdelay() over 3200 timepoints is 27 kB: 5.2 MB are lost
*           without the free and less than 0.1 MB with it. Limit 1 MB.
*   part 1  the same circuit, loaded once, 200 times "tran, reset". The
*           same numbers and the same limit.
*   part 2  teardown-queue.cir, 60 times "source, tran, remcirc". 2000
*           changes wait in the queue of one transition() at the end, which
*           is 64 kB: 3.8 MB without the free, less than 0.1 MB with it.
*           Limit 1 MB.
*   part 3  teardown-events.cir, 40 times "source, op, remcirc". Three
*           events in each of 1000 instances are 216 kB of state, 8.6 MB
*           in 40 cycles. This part also holds what ngspice itself
*           allocates for 1000 instance lines and about 4000 unknowns:
*           the two words in front of the name of the model, which
*           INP2N() reads (2.5 MB when they are not freed), and the
*           vector CKTrhsAccepted, which NIreinit() allocates and
*           CKTdestroy() frees (1.2 MB when it does not). With all three
*           freed the size grows by less than 0.1 MB. Limit 0.5 MB.
*   part 4  absdelay.cir, loaded once, 200 times "tran" with no 'reset'
*           between. Every run but the first begins with an unsetup, which
*           is the other place the state is freed in (OSDIunsetup): 5.2 MB
*           are lost without that free, of which 3.6 MB show in the size
*           after the parts above, and less than 0.1 MB with it. Limit 1 MB.
*
* The sizes are those of a build with the default allocator on Linux. A run
* under valgrind or an address sanitizer keeps freed blocks and has other
* sizes; this test is not for those, README says how valgrind is asked.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set noinit
osdi absdelay_compact.osdi
osdi quant_hs.osdi
osdi evact_hs.osdi

let part = 0
let warm = 0
let count = 0
let limit = 0
let cycle = 0
let rss = 0
let rss0 = 0
let grown = 0

while part < 5
  if part eq 0
    let warm = 20
    let count = 200
    let limit = 1
  end
  if part eq 1
    let warm = 20
    let count = 200
    let limit = 1
    source absdelay.cir
  end
  if part eq 2
    let warm = 10
    let count = 60
    let limit = 1
  end
  if part eq 3
    let warm = 10
    let count = 40
    let limit = 0.5
  end
  if part eq 4
    let warm = 20
    let count = 200
    let limit = 1
    source absdelay.cir
  end

  let cycle = 0
  while cycle < warm + count
    if part eq 0
      source absdelay.cir
      tran 5p 16n
      remcirc
    end
    if part eq 1
      tran 5p 16n
      reset
    end
    if part eq 2
      source teardown-queue.cir
      tran 1n 10u 0 1n
      remcirc
    end
    if part eq 3
      source teardown-events.cir
      op
      remcirc
    end
    if part eq 4
      tran 5p 16n
    end
    destroy all
    setplot const

    if cycle eq warm - 1 or cycle eq warm + count - 1
      rusage space > teardown-memory.tmp
      fopen fh teardown-memory.tmp r
      fread line $fh len
      fread line $fh len
      fread line $fh len
      fread line $fh len
      fclose $fh
      strstr found "$line" "Current ngspice program size"
      if $found < 0
        echo "ERROR: part $&part: 'rusage space' did not report the resident size, its fourth line is [$line]"
        quit 1
      end
      strslice size "$line" 31 8
      let rss = $size
      if cycle eq warm - 1
        let rss0 = rss
      end
    end
    let cycle = cycle + 1
  end

  if part eq 1 or part eq 4
    remcirc
  end

  let grown = rss - rss0
  echo "INFO: part $&part: the resident size grew by $&grown MB in $&count cycles, from $&rss0 MB"
  if rss0 < 1 or rss < 1
    echo "ERROR: part $&part: the resident size was not read: $&rss0 MB, then $&rss MB"
    quit 1
  end
  if grown > limit
    echo "ERROR: part $&part: the resident size grew by $&grown MB in $&count cycles of load, run and remove; the limit is $&limit MB. What a setup allocated for an instance is not freed with the circuit (parts 0 to 3) or before the next setup (part 4), or ngspice itself loses a block for each instance line or each unknown of a circuit (part 3)."
    quit 1
  end
  let part = part + 1
end

echo "INFO: the state a setup allocates for an instance is freed when the circuit is removed"
quit 0
