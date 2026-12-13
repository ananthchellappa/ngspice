* A sensitivity analysis does not repeat the note on a source without a value
*
* VSRCtemp() and ISRCtemp() say of a source that has no dc value and no
* function of time: "<name>: has no value, DC 0 assumed", each time they
* run, which is once in an analysis. The sensitivity analysis runs
* DEVtemperature three times for every parameter of a device, at every
* frequency (sens_sens() in src/spicelib/analysis/cktsens.c). As long as
* it left the dc value of a source given behind the first parameter, the
* note stopped there. It leaves the source as it was, and the note would
* come about twenty times for each such source and frequency, in front
* of the result: the two routines keep quiet in the temperature passes
* that the analysis makes of its own, those for each parameter and the
* one for each frequency (CKTsensTemp of the circuit, which sens_temp()
* and sens_sens() set around these calls).
*
* sens-note.cir, three sources without a dc value:
*
*   op                            the note names each source: 3 lines or more
*   sens v(out)                   not more than one line for each source
*   sens v(out) ac dec 1 1k 100k  not more than one for each source and
*                                 frequency
*
* The messages of each go into a file of its own, snt_*.txt, and are
* read back; a line counts if it has "has no value, DC 0 assumed". The
* operating point is there to hold that the note is still made, and
* that this is how it reads.
*
* It fails on a ngspice whose sources speak in a sensitivity analysis:
* sens v(out) has the note 36 times and the ac analysis 168 times. And
* on one whose sources keep quiet for the parameters and speak in the
* pass for each frequency: the ac analysis has the note 12 times.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first, and the ac analysis has its three rows. The
* counts are seeded with values that fail, and each check passes on a
* comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let n = -1
let nop = -1
let ndc = 1000
let nac = 1000
let rows = 0

source sens-note.cir

set before = "$curplot"
op >& snt_op.txt
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point left no plot"
  quit 1
end

set before = "$curplot"
sens v(out) >& snt_dc.txt
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: sens v(out) left no plot"
  quit 1
end

set before = "$curplot"
sens v(out) ac dec 1 1k 100k >& snt_ac.txt
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: sens v(out) ac dec 1 1k 100k left no plot"
  quit 1
end
let const.rows = 0
let const.rows = length(frequency)
if not (abs(const.rows - 3) < 0.5)
  echo "ERROR: sens v(out) ac dec 1 1k 100k has $&const.rows rows, expected 3"
  quit 1
end

* --- the lines of each file that have the note
foreach f snt_op.txt snt_dc.txt snt_ac.txt
  let const.n = 0
  set n1 = 1
  fopen f1 $f r
  while $n1 >= 0
    set ln = "none"
    fread ln $f1 n1
    if $n1 >= 0
      strstr pos "$ln" "has no value, DC 0 assumed"
      if $pos >= 0
        let const.n = const.n + 1
      end
    end
  end
  fclose $f1
  set isop = 1
  strcmp isop "$f" "snt_op.txt"
  if $isop eq 0
    let const.nop = const.n
  end
  set isdc = 1
  strcmp isdc "$f" "snt_dc.txt"
  if $isdc eq 0
    let const.ndc = const.n
  end
  set isac = 1
  strcmp isac "$f" "snt_ac.txt"
  if $isac eq 0
    let const.nac = const.n
  end
end

if not (2.5 < const.nop)
  echo "ERROR: the operating point has the note on a source without a value $&const.nop times, expected once or more for each of the three sources"
  quit 1
end
if not (const.ndc < 3.5)
  echo "ERROR: sens v(out) has the note on a source without a value $&const.ndc times, expected not more than once for each of the three sources"
  quit 1
end
if not (const.nac < 9.5)
  echo "ERROR: sens v(out) ac dec 1 1k 100k has the note on a source without a value $&const.nac times, expected not more than once for each of the three sources and frequencies"
  quit 1
end

echo "INFO: a sensitivity analysis, dc and ac, does not repeat the note on a source without a value"
quit 0
