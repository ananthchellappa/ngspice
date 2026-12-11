* The values of a device before an analysis: @device[value]
*
* A device keeps its bias (vgs, vd, vbe) and what it computes from the bias
* (gm, id) in the state vectors and the solution of the circuit. An
* analysis makes them when it sets the circuit up: before the first
* analysis there are none, 'reset' takes them away again, and a circuit
* whose setup failed never got them. '@device[value]' asked the device all
* the same and the device read through a null pointer, which ended ngspice
* with a segmentation fault: 'print @m1[vgs]' straight after 'source'.
*
* The rule is the one 'show' has. Until an analysis has set the circuit up,
* a value of a device that can only be read is not there: reading it is an
* error that names the value, and ngspice goes on with the circuit loaded.
* A value that can be set (w, l, area, a resistance) and a value of a model
* card are there from the moment the circuit is loaded, and a read of all
* values of a device at once ('@device[all]') leaves the others out.
*
* This directory is where the suite sees an exit status, which is what
* tells an error from a crash: a simulator without the rule ends at the
* first read below with the status of the signal. Every reading is seeded
* with -1, which is neither a bias of this circuit nor 0, the value the gm
* of a transistor had before an analysis.

set prompt = ""
set num_threads = 1
source device-value-before-analysis.cir
let fail_count = 0

* results, one of each type of device, and gm, which read as 0. The last
* is the transfer current of a HICUM transistor: a result like the others,
* which the table of that device named as a value that can be set, so that
* the rule let it through and the read ended ngspice all the same.
set results = ( @m1[vgs] @m2[vgs] @d1[vd] @q1[vbe] @m1[gm] @q2[it] )
* the same bias values, each over what its voltage source sets: 1
set biased = ( @m1[vgs]/1.2 @m2[vgs]/1 @d1[vd]/0.6 @q1[vbe]/0.65 )
* values that can be set and values of the model cards, each over what the
* circuit gives it: 1
set given = ( @m1[w]/1u @m1[l]/0.18u @m2[w]/10u @d1[area]/2 @q1[area]/2 @r1[resistance]/1k @nb4[vth0]/0.5 @nm1[vto]/0.7 @dmod[is]/1e-14 @qmod[bf]/100 )

* --- 1. before any analysis a result is refused, with an error that names
* ---    it and the analysis it waits for
foreach q $results
  let x = -1
  let x = $q
  if abs(x + 1) > 1e-9
    echo "ERROR: $q before an analysis: read as $&x, expected an error and no value"
    let const.fail_count = const.fail_count + 1
  end
  print $q >& dvba_err.txt
  let nmsg = 0
  set n1 = 1
  fopen f1 dvba_err.txt r
  while $n1 >= 0
    set ln = "none"
    fread ln $f1 n1
    if $n1 >= 0
      strstr pos "$ln" "$q"
      strstr why "$ln" "analysis"
      if $pos >= 0 and $why >= 0
        let nmsg = nmsg + 1
      end
    end
  end
  fclose $f1
  if abs(nmsg - 1) > 0.1
    echo "ERROR: print $q before an analysis: $&nmsg lines that name $q and an analysis, expected 1"
    let const.fail_count = const.fail_count + 1
  end
end

* --- 2. what can be set and what a model card holds read as they did
foreach q $given
  let x = -1
  let x = $q
  if abs(x - 1) > 1e-6
    echo "ERROR: $q before an analysis: $&x, expected 1"
    let const.fail_count = const.fail_count + 1
  end
end

* --- 3. all values of a device at once: without the results before the
* ---    analysis, with them after it, and without an error either time.
* ---    'show -v' reads the same list, and '$&' reads a value the way
* ---    'print' does.
foreach analysed 0 1
  if $analysed eq 1
    op
  end
  show -v m1 > dvba_all.txt
  echo "$&@m1[vgs]" > dvba_all.txt
  print @m1[all] >& dvba_all.txt
  let nset = 0
  let nres = 0
  let nerr = 0
  set n1 = 1
  fopen f1 dvba_all.txt r
  while $n1 >= 0
    set ln = "none"
    fread ln $f1 n1
    if $n1 >= 0
      strstr pos "$ln" "@m1[w] = "
      if $pos >= 0
        let nset = nset + 1
      end
      strstr pos "$ln" "@m1[vgs] = "
      if $pos >= 0
        let nres = nres + 1
      end
      strstr pos "$ln" "rror"
      if $pos >= 0
        let nerr = nerr + 1
      end
    end
  end
  fclose $f1
  if abs(nset - 1) > 0.1 or abs(nres - $analysed) > 0.1 or nerr > 0.1
    echo "ERROR: print @m1[all] with $analysed analyses done: $&nset lines with w, $&nres with vgs and $&nerr with an error, expected 1, $analysed and 0"
    let const.fail_count = const.fail_count + 1
  end
end

* --- 4. after the operating point the same reads give the bias
foreach q $biased
  let x = -1
  let x = $q
  if abs(x - 1) > 1e-3
    echo "ERROR: $q after an operating point: $&x, expected 1"
    let const.fail_count = const.fail_count + 1
  end
end
let x = -1
let x = @m1[gm]
if x < 1e-5
  echo "ERROR: @m1[gm] after an operating point: $&x, expected the transconductance of a transistor that is on"
  let const.fail_count = const.fail_count + 1
end
let x = -1
let x = @q2[it]
if x < 1e-9
  echo "ERROR: @q2[it] after an operating point: $&x, expected the transfer current of a transistor that is on"
  let const.fail_count = const.fail_count + 1
end

* --- 5. 'reset' takes the results away, and the next analysis brings them
* ---    back
reset
foreach q $results
  let x = -1
  let x = $q
  if abs(x + 1) > 1e-9
    echo "ERROR: $q after reset: read as $&x, expected an error and no value"
    let const.fail_count = const.fail_count + 1
  end
end
foreach q $given
  let x = -1
  let x = $q
  if abs(x - 1) > 1e-6
    echo "ERROR: $q after reset: $&x, expected 1"
    let const.fail_count = const.fail_count + 1
  end
end
op
foreach q $biased
  let x = -1
  let x = $q
  if abs(x - 1) > 1e-3
    echo "ERROR: $q after reset and an operating point: $&x, expected 1"
    let const.fail_count = const.fail_count + 1
  end
end

* --- 6. a second circuit has had no analysis, whatever the first one has.
* ---    Its analysis fails in the setup, f1 naming a source that is not
* ---    there, and leaves no plot: still no results. The first circuit
* ---    keeps its own.
echo "* the setup of an analysis fails: f1 is controlled by a source that is not there" > dvba_nosetup.cir
echo "vdd dd 0 1.8" >> dvba_nosetup.cir
echo "vg1 g1 0 1.2" >> dvba_nosetup.cir
echo "r1 dd d1 1k" >> dvba_nosetup.cir
echo "m1 d1 g1 0 0 nb4 l=0.18u w=1u" >> dvba_nosetup.cir
echo "f1 dd 0 vnone 2" >> dvba_nosetup.cir
echo ".model nb4 nmos level=54 version=4.8 vth0=0.5" >> dvba_nosetup.cir
echo ".end" >> dvba_nosetup.cir
source dvba_nosetup.cir
let x = -1
let x = @m1[vgs]
if abs(x + 1) > 1e-9
  echo "ERROR: @m1[vgs] of a second circuit before its analysis: read as $&x, expected an error and no value"
  let const.fail_count = const.fail_count + 1
end
set p0 = "$curplot"
op
set same = 99
strcmp same "$curplot" "$p0"
if $same <> 0
  echo "ERROR: the operating point of dvba_nosetup.cir left the plot $curplot: it was to fail in its setup"
  let const.fail_count = const.fail_count + 1
end
let x = -1
let x = @m1[vgs]
if abs(x + 1) > 1e-9
  echo "ERROR: @m1[vgs] after an analysis that failed in its setup: read as $&x, expected an error and no value"
  let const.fail_count = const.fail_count + 1
end
setcirc 2
let x = -1
let x = @m1[vgs]
if abs(x - 1.2) > 1e-3
  echo "ERROR: @m1[vgs] of the first circuit, back from the second: $&x, expected 1.2"
  let const.fail_count = const.fail_count + 1
end

* --- 7. both circuits removed and the first loaded again: a new circuit
remcirc
remcirc
source device-value-before-analysis.cir
foreach q $results
  let x = -1
  let x = $q
  if abs(x + 1) > 1e-9
    echo "ERROR: $q after remcirc and source: read as $&x, expected an error and no value"
    let const.fail_count = const.fail_count + 1
  end
end
op
foreach q $biased
  let x = -1
  let x = $q
  if abs(x - 1) > 1e-3
    echo "ERROR: $q after remcirc, source and an operating point: $&x, expected 1"
    let const.fail_count = const.fail_count + 1
  end
end

shell rm -f dvba_err.txt dvba_all.txt dvba_nosetup.cir

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the values of a device before an analysis failed"
  quit 1
else
  echo "INFO: a result of a device read before an analysis is an error, and ngspice goes on"
  quit 0
end
