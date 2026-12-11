* The region of operation of a BSIM4 transistor: @device[region]
*
* An output value of the operating point beside vth, vdsat, gm and the
* others, an integer:
*
*     0 off    1 triode    2 saturation    3 subthreshold
*
* The rule is in the voltages the model itself works with: of the sign of
* the device, so that it reads the same for both channel types, and with
* source and drain as the model takes them. A transistor whose vds is
* negative is evaluated from its other end: its gate voltage is then
* vgs - vds and its drain voltage is -vds. With vth and vdsat as the model
* computed them at that bias:
*
*     vgs >  vth and vds >= vdsat    2
*     vgs >  vth and vds <  vdsat    1
*     vgs <= vth and vgs >  0        3
*     vgs <= vth and vgs <= 0        0
*
* bsim4-region.cir has an n-channel and a p-channel transistor for each of
* the four BSIM4 variants (version 4.8, 4.5, 4.6 and 4.7 of the model card),
* each of them once more with drain and source exchanged, and two inside a
* subcircuit. All of them see the same bias, which vg and vd set.
*
* On a simulator without the value every reading below stays at the -1 it
* was seeded with, 'show' prints question marks in its place and a sweep
* saves a vector without a point, so each part after the first fails.
*
* The checks are counted and not fail-fast, so that a simulator in which
* one variant is wrong names the transistors of that variant and no others.
* doc/claude/specs/bsim4-region.md

set prompt = ""
set num_threads = 1
source bsim4-region.cir
let fail_count = 0

set fwd = ( mn48 mp48 mn45 mp45 mn46 mp46 mn47 mp47 m.x1.m1 m.x1.m2 )
set rev = ( mnr48 mpr48 mnr45 mpr45 mnr46 mpr46 mnr47 mpr47 )
set devs = ( $fwd $rev )

* --- before an analysis there is no bias to judge and no value: the read is
* --- an error, as of every result of a device, in every variant
foreach dev mn48 mn45 mn46 mn47
  let r = -1
  let r = @{$dev}[region]
  if abs(r + 1) > 0.1
    echo "ERROR: $dev before an analysis: region $&r, expected an error and no value"
    let const.fail_count = const.fail_count + 1
  end
end

* --- saturation -------------------------------------------------------------
alter vg 1.2
alter vd 1.8
op
foreach dev $devs
  let r = -1
  let r = @{$dev}[region]
  let rv = @{$dev}[vds] lt 0
  let over = @{$dev}[vgs] - rv * @{$dev}[vds] - @{$dev}[vth]
  let past = abs(@{$dev}[vds]) - @{$dev}[vdsat]
  if abs(r - 2) > 0.1 or over < 0.1 or past < 0.1
    echo "ERROR: $dev at vg 1.2 V, vd 1.8 V: region $&r with vgs - vth = $&over V and vds - vdsat = $&past V, expected 2 (saturation) at a bias 0.1 V or more inside it"
    let const.fail_count = const.fail_count + 1
  end
end

* the transistors with drain and source exchanged are the ones in reverse
* mode: the checks of this file would pass on them otherwise, too
foreach dev $rev
  let v = 1
  let v = @{$dev}[vds]
  if v > -1.7
    echo "ERROR: $dev at vd 1.8 V: its vds is $&v V, expected -1.8 V, drain and source being exchanged"
    let const.fail_count = const.fail_count + 1
  end
end

* --- 'show' lists it, among the values of the operating point and by name,
* --- as an integer; the first line it prints names the variant the model
* --- card selected, so this is also where a version that does not run the
* --- code its transistor is named after is found
foreach dev mn48 mn45 mn46 mn47
  set hdr = "BSIM4:"
  strstr pos "$dev" "45"
  if $pos >= 0
    set hdr = "BSIM4v5:"
  end
  strstr pos "$dev" "46"
  if $pos >= 0
    set hdr = "BSIM4v6:"
  end
  strstr pos "$dev" "47"
  if $pos >= 0
    set hdr = "BSIM4v7:"
  end
  foreach named 0 1
    if $named eq 0
      show $dev > b4region_show.txt
    else
      show $dev : region > b4region_show.txt
    end
    let nhdr = 0
    let nreg = 0
    set n1 = 1
    fopen f1 b4region_show.txt r
    while $n1 >= 0
      set ln = "none"
      fread ln $f1 n1
      if $n1 >= 0
        strstr pos "$ln" " $hdr "
        if $pos >= 0
          let nhdr = nhdr + 1
        end
        strstr pos "$ln" " region "
        if $pos >= 0
          strstr pos "$ln" " 2"
          strstr dot "$ln" "."
          if $pos >= 0 and $dot < 0
            let nreg = nreg + 1
          end
        end
      end
    end
    fclose $f1
    if abs(nhdr - 1) > 0.1
      echo "ERROR: show $dev (by name: $named): $&nhdr lines with $hdr, expected 1: the model card of $dev does not select that variant"
      let const.fail_count = const.fail_count + 1
    end
    if abs(nreg - 1) > 0.1
      echo "ERROR: show $dev (by name: $named) in saturation: $&nreg lines that give region as 2, expected 1"
      let const.fail_count = const.fail_count + 1
    end
  end
end

* --- triode -----------------------------------------------------------------
alter vg 1.8
alter vd 0.1
op
foreach dev $devs
  let r = -1
  let r = @{$dev}[region]
  let rv = @{$dev}[vds] lt 0
  let over = @{$dev}[vgs] - rv * @{$dev}[vds] - @{$dev}[vth]
  let past = abs(@{$dev}[vds]) - @{$dev}[vdsat]
  if abs(r - 1) > 0.1 or over < 0.1 or past > -0.1
    echo "ERROR: $dev at vg 1.8 V, vd 0.1 V: region $&r with vgs - vth = $&over V and vds - vdsat = $&past V, expected 1 (triode) at a bias 0.1 V or more inside it"
    let const.fail_count = const.fail_count + 1
  end
end

* --- subthreshold -----------------------------------------------------------
alter vg 0.15
alter vd 1
op
foreach dev $devs
  let r = -1
  let r = @{$dev}[region]
  let rv = @{$dev}[vds] lt 0
  let vgse = @{$dev}[vgs] - rv * @{$dev}[vds]
  let over = vgse - @{$dev}[vth]
  if abs(r - 3) > 0.1 or over > -0.1 or vgse < 0.1
    echo "ERROR: $dev at vg 0.15 V, vd 1 V: region $&r with vgs = $&vgse V and vgs - vth = $&over V, expected 3 (subthreshold) at a bias 0.1 V or more inside it"
    let const.fail_count = const.fail_count + 1
  end
end

* --- off --------------------------------------------------------------------
alter vg -0.5
alter vd 1
op
foreach dev $devs
  let r = -1
  let r = @{$dev}[region]
  let rv = @{$dev}[vds] lt 0
  let vgse = @{$dev}[vgs] - rv * @{$dev}[vds]
  let over = vgse - @{$dev}[vth]
  if abs(r) > 0.1 or over > -0.1 or vgse > -0.1
    echo "ERROR: $dev at vg -0.5 V, vd 1 V: region $&r with vgs = $&vgse V and vgs - vth = $&over V, expected 0 (off) at a bias 0.1 V or more inside it"
    let const.fail_count = const.fail_count + 1
  end
end

* --- a sweep of both voltages, saved: at every point that is 20 mV or more
* --- from a boundary the saved region is what the rule gives for vth, vdsat,
* --- vgs and vds as they were saved at the same point. The gate voltages
* --- are chosen to miss 0 V, and the sweep has to reach all four regions.
* --- The values below are seeded for a sweep that leaves no vectors.
let nbad = 1
let np = 0
let nclear = 0
let n0 = 0
let n1 = 0
let n2 = 0
let n3 = 0
foreach dev $devs
  save @{$dev}[region] @{$dev}[vth] @{$dev}[vdsat] @{$dev}[vgs] @{$dev}[vds]
end
dc vd 0 1.8 0.1 vg -0.55 1.75 0.1
foreach dev $devs
  let got = -1
  let got = @{$dev}[region]
  let vgs = @{$dev}[vgs]
  let vds = @{$dev}[vds]
  let vth = @{$dev}[vth]
  let vdsat = @{$dev}[vdsat]
  let rv = vds lt 0
  let vgse = vgs - rv * vds
  let vdse = abs(vds)
  let on = vgse gt vth
  let want = on * (1 + (vdse ge vdsat)) + (1 - on) * 3 * (vgse gt 0)
  let clear = (abs(vgse - vth) gt 0.02) * (on * (abs(vdse - vdsat) gt 0.02) + (1 - on) * (abs(vgse) gt 0.02))
  let np = length(want)
  let nclear = mean(clear) * np
  let nbad = mean(clear * (abs(got - want) gt 0.5)) * np
  let n0 = mean(clear * (want eq 0)) * np
  let n1 = mean(clear * (want eq 1)) * np
  let n2 = mean(clear * (want eq 2)) * np
  let n3 = mean(clear * (want eq 3)) * np
  if nbad > 0.5
    echo "ERROR: $dev in the sweep: at $&nbad of the $&nclear points away from a boundary the saved region is not what the saved vth, vdsat, vgs and vds of that point give"
    let const.fail_count = const.fail_count + 1
  end
  if abs(np - 456) > 0.5 or nclear < 400 or n0 < 40 or n1 < 40 or n2 < 40 or n3 < 40
    echo "ERROR: $dev in the sweep: $&np points, $&nclear of them away from a boundary: $&n0 off, $&n1 triode, $&n2 saturation, $&n3 subthreshold; expected 456 points, 400 or more away from a boundary and 40 or more in each region"
    let const.fail_count = const.fail_count + 1
  end
end
foreach dev $rev
  let lo = 1
  let hi = 1
  let lo = vecmin(@{$dev}[vds])
  let hi = vecmax(@{$dev}[vds])
  if lo > -1.7 or hi > 1e-9
    echo "ERROR: $dev in the sweep: its vds runs from $&lo V to $&hi V, expected -1.8 V to 0 V, drain and source being exchanged"
    let const.fail_count = const.fail_count + 1
  end
end

shell rm -f b4region_show.txt

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the region of BSIM4 transistors failed"
  quit 1
else
  echo "INFO: BSIM4 transistors report their region of operation"
  quit 0
end
