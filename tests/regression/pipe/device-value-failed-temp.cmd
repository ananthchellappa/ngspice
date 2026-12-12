* The values of a device after an analysis whose temperature step failed
*
* An analysis sets the circuit up and then runs the temperature step of
* every device, which computes what depends on the temperature and checks
* the model cards. A card that is out of its range, here a BSIM4 card with
* a negative oxide thickness, ends the analysis there. The circuit stayed
* set up all the same, state vectors and solution allocated and never
* written, so that the rule of device-value-before-analysis.cmd let a
* result of a device be read: '@m1[vgs]' was 0 where the circuit has 1 V,
* and '@m1[cgbo]' and 'show m1' asked a transistor that the temperature
* step had not come to and ended ngspice with a segmentation fault.
*
* An analysis that fails in its temperature step leaves the circuit as it
* was before the analysis: not set up. A value of a device that can only
* be read is an error that names it, 'show' lists the device without such
* values, and ngspice goes on. The next analysis sets the circuit up
* again, as it always did.
*
* 'snload' sets a circuit up and runs the temperature step itself, without
* an analysis. Behind a step that failed there the same holds, part 6.
*
* This directory is where the suite sees an exit status, which is what
* tells an error from a crash. A simulator without the change reads the
* three vgs and the cgbo of m3 as 0, each of which is counted below, and
* ends at '@m1[cgbo]' with the status of the signal. Every reading is
* seeded with -1, which is neither a bias of this circuit nor 0. A
* simulator that undoes the setup behind an analysis that failed and not
* behind a snload that failed passes parts 1 to 5, reads the vgs of m1
* and the cgbo of m3 as 0 in part 6 and ends there at '@m1[cgbo]' in the
* same way.

set prompt = ""
set num_threads = 1
source device-value-failed-temp.cir
let fail_count = 0
* the drain current of m1 on this circuit, card repaired, and on a circuit
* that never failed: seeded with two values that differ
let id_again = -1
let id_ref = -2

* --- 1. the operating point fails and leaves no plot
set p0 = "$curplot"
op
set same = 99
strcmp same "$curplot" "$p0"
if $same <> 0
  echo "ERROR: the operating point left the plot $curplot: it was to fail in its temperature step"
  let const.fail_count = const.fail_count + 1
end

* --- 2. a result is refused, with an error that names it and the analysis
* ---    it waits for: the bias of each transistor, then the overlap
* ---    capacitance, of m3, where the temperature step stopped, and of the
* ---    two it had not come to
set results = ( @m1[vgs] @m2[vgs] @m3[vgs] @m3[cgbo] @m1[cgbo] @m2[cgbo] )
foreach q $results
  let x = -1
  let x = $q
  if abs(x + 1) > 1e-9
    echo "ERROR: $q after a temperature step that failed: read as $&x, expected an error and no value"
    let const.fail_count = const.fail_count + 1
  end
  print $q >& dvft_err.txt
  let nmsg = 0
  set n1 = 1
  fopen f1 dvft_err.txt r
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
    echo "ERROR: print $q after a temperature step that failed: $&nmsg lines that name $q and an analysis, expected 1"
    let const.fail_count = const.fail_count + 1
  end
end

* --- 3. 'show' lists the transistor, without its results
show m1 > dvft_show.txt
let nlist = 0
let nres = 0
set n1 = 1
fopen f1 dvft_show.txt r
while $n1 >= 0
  set ln = "none"
  fread ln $f1 n1
  if $n1 >= 0
    strstr pos "$ln" "device"
    if $pos >= 0
      let nlist = nlist + 1
    end
    strstr pos "$ln" "cgbo"
    if $pos >= 0
      let nres = nres + 1
    end
  end
end
fclose $f1
if abs(nlist - 1) > 0.1 or nres > 0.1
  echo "ERROR: show m1 after a temperature step that failed: $&nlist lines with the device and $&nres with cgbo, expected 1 and 0"
  let const.fail_count = const.fail_count + 1
end

* --- 4. the card repaired, the next analysis of the same circuit runs,
* ---    and the results are there
altermod nch toxe = 2n
op
let x = -1
let x = @m1[vgs]
if abs(x - 1) > 1e-6
  echo "ERROR: @m1[vgs] after the card was repaired and an operating point: $&x, expected 1"
  let const.fail_count = const.fail_count + 1
end
let x = -1
let x = @m1[cgbo]
if x < 0
  echo "ERROR: @m1[cgbo] after the card was repaired and an operating point: $&x, expected a capacitance"
  let const.fail_count = const.fail_count + 1
end
let const.id_again = @m1[id]

* --- 5. it is the operating point of a circuit that never failed
echo "* the circuit of device-value-failed-temp.cir with a card that is in order" > dvft_ok.cir
echo "vd d 0 1" >> dvft_ok.cir
echo "vg g 0 1" >> dvft_ok.cir
echo "m1 d g 0 0 nch w=1u l=100n" >> dvft_ok.cir
echo "m2 d g 0 0 nch w=2u l=100n" >> dvft_ok.cir
echo "m3 d g 0 0 nch w=3u l=100n" >> dvft_ok.cir
echo ".model nch nmos level=14 toxe=2n" >> dvft_ok.cir
echo ".end" >> dvft_ok.cir
source dvft_ok.cir
op
let const.id_ref = @m1[id]
if const.id_ref < 1e-9
  echo "ERROR: @m1[id] of the circuit that never failed: $&const.id_ref, expected the current of a transistor that is on"
  let const.fail_count = const.fail_count + 1
end
let d = 1
let d = abs(const.id_again / const.id_ref - 1)
if d > 1e-9
  echo "ERROR: @m1[id] after the card was repaired: $&const.id_again, and $&const.id_ref on a circuit that never failed"
  let const.fail_count = const.fail_count + 1
end

* --- 6. snload: it takes a deck when no circuit is loaded, so the two
* ---    circuits are removed first. The card has a name of its own: BSIM4
* ---    does not check a card again whose name it checked last. m1 is 4u
* ---    wide in this deck only, and a width can be read without a setup:
* ---    it shows that the deck was taken. The file of the snapshot does
* ---    not exist, and snload does not come as far as opening it
remcirc
remcirc
echo "* the circuit of device-value-failed-temp.cir for snload" > dvft_bad.cir
echo "vd d 0 1" >> dvft_bad.cir
echo "vg g 0 1" >> dvft_bad.cir
echo "m1 d g 0 0 nsl w=4u l=100n" >> dvft_bad.cir
echo "m2 d g 0 0 nsl w=2u l=100n" >> dvft_bad.cir
echo "m3 d g 0 0 nsl w=3u l=100n" >> dvft_bad.cir
echo ".model nsl nmos level=14 toxe=-1n" >> dvft_bad.cir
echo ".end" >> dvft_bad.cir
snload dvft_bad.cir dvft_none.snap
let x = -1
let x = @m1[w]
if abs(x - 4e-6) > 1e-12
  echo "ERROR: @m1[w] behind snload: $&x, expected the 4e-06 of the deck it was given"
  let const.fail_count = const.fail_count + 1
end
set results = ( @m1[vgs] @m3[cgbo] @m1[cgbo] @m2[cgbo] )
foreach q $results
  let x = -1
  let x = $q
  if abs(x + 1) > 1e-9
    echo "ERROR: $q after a snload whose temperature step failed: read as $&x, expected an error and no value"
    let const.fail_count = const.fail_count + 1
  end
end

* bsim4.out is what BSIM4 writes into the working directory when the
* check of a card has something to say
shell rm -f dvft_err.txt dvft_show.txt dvft_ok.cir dvft_bad.cir bsim4.out

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the values of a device after a temperature step that failed"
  quit 1
else
  echo "INFO: a result of a device read after a temperature step that failed is an error, and ngspice goes on"
  quit 0
end
