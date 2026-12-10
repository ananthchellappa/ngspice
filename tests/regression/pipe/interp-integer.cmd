* A saved integer value in a transient with "option interp"
*
* With "option interp" a transient is written on the grid of its print
* step. The simulator computes its timepoints where it needs them, and
* what is written for a point of the grid is interpolated between the two
* computed timepoints around it. A saved device value that is an integer
* is not interpolated: there is nothing between two regions of operation.
* It is the value of the nearer of the two computed timepoints, and of the
* newer one at equal distance, so every value written is one the device
* reported. The point at equal distance has a file of its own,
* interp-integer-tie.cmd.
*
* The integer here is the region of operation of a BSIM4 transistor,
* @device[region]: 0 off, 1 triode, 2 saturation, 3 subthreshold
* (doc/claude/specs/bsim4-region.md). In interp-integer.cir m1 passes
* 0 3 2 3 0 and m2 passes 2 1. The transient is run three times: without
* the option, which gives the computed timepoints; with it into a plot
* ('run'); and with it into a rawfile ('run <file>', which is what
* 'ngspice -b -r <file>' does). The two last are written by two different
* routines of src/frontend/outitf.c. The rawfile is read back with 'load'.
* It is ASCII, which holds an integer exactly. In the binary format the
* routine writes the row before once more for every computed timepoint it
* leaves out; that is a defect of its own and not the subject here.
*
* On a simulator that reads the integer as a real number and interpolates
* that, the saved values are numbers like 4.94e-324, and the checks of the
* values fail in the plot and in the rawfile.
*
* The checks are counted and not fail-fast, so that a simulator in which
* one of the two routines is wrong names that one.

set prompt = ""
set num_threads = 1
set filetype = ascii
source interp-integer.cir
let fail_count = 0
save v(g) v(d2) @m1[region] @m2[region]

* --- the transient three times. The vectors r1 and r2 are seeded, so that
* --- a run that leaves no vector fails below instead of passing.
run
let r1 = -1
let r2 = -1
let r1 = @m1[region]
let r2 = @m2[region]
set refplot = $curplot

option interp
run
let r1 = -1
let r2 = -1
let r1 = @m1[region]
let r2 = @m2[region]
set gridplot = $curplot

run ii_grid.raw
load ii_grid.raw
let r1 = -1
let r2 = -1
let r1 = v(@m1[region])
let r2 = v(@m2[region])
set fileplot = $curplot
set same = 0
strcmp same "$fileplot" "$gridplot"
if $same eq 0
  echo "ERROR: the rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
end

* --- in each of the three: the regions a transistor passes, as a number
* --- that has a 9 in front and then one digit for each region, and the
* --- times at which the region changes
foreach p $refplot $gridplot $fileplot
  setplot $p
  let n = length(time)
  let seq1 = 9
  let seq2 = 9
  let nch1 = 0
  let nch2 = 0
  let tch1 = 0 * vector(8) - 1
  let tch2 = 0 * vector(8) - 1
  if length(r1) eq n and length(r2) eq n
    let seq1 = 10 * seq1 + r1[0]
    let seq2 = 10 * seq2 + r2[0]
    let k = 1
    while k < n
      if r1[k] ne r1[k - 1]
        let seq1 = 10 * seq1 + r1[k]
        if nch1 < 8
          let tch1[nch1] = time[k]
        end
        let nch1 = nch1 + 1
      end
      if r2[k] ne r2[k - 1]
        let seq2 = 10 * seq2 + r2[k]
        if nch2 < 8
          let tch2[nch2] = time[k]
        end
        let nch2 = nch2 + 1
      end
      let k = k + 1
    end
  end
end

* --- without the option: the circuit does what this file is written for
setplot $refplot
if seq1 ne 903230 or seq2 ne 921
  echo "ERROR: the transient without the option: m1 passes the regions $&seq1 and m2 the regions $&seq2 (behind the 9), expected 903230 and 921"
  let const.fail_count = const.fail_count + 1
end
let const.ref_time = time
let const.ref_r1 = r1
let const.ref_r2 = r2
let const.ref_tch1 = tch1
let const.ref_tch2 = tch2

* --- with the option, in the plot and in the rawfile
foreach w 1 2
  if $w eq 1
    setplot $gridplot
    set where = "plot"
  else
    setplot $fileplot
    set where = "rawfile"
  end

* the grid: 0 to 100 ns in steps of 1 ns
  if abs(n - 101) > 0.5
    echo "ERROR: $where, with the option: $&n points, expected 101"
    let const.fail_count = const.fail_count + 1
  end

  foreach dev 1 2
    let r = r$dev
    let seq = seq$dev
    let nch = nch$dev
    let tch = tch$dev
    let ref_tch = const.ref_tch$dev
    if $dev eq 1
      let want = 903230
    else
      let want = 921
    end

* every value is one a device can report
    let odd = (r ne 0) * (r ne 1) * (r ne 2) * (r ne 3)
    let nodd = mean(odd) * length(odd)
    if nodd > 0.5
      let first = vecmin(vector(length(odd)) + length(odd) * (1 - odd))
      let found = r[first]
      echo "ERROR: $where, m$dev with the option: $&nodd of the $&n saved values are not 0, 1, 2 or 3; the first of them, at point $&first, is $&found"
      let const.fail_count = const.fail_count + 1
    end

* the regions are passed in the order of the transient without the option
    if seq ne want
      echo "ERROR: $where, m$dev with the option: the regions passed are $&seq (behind the 9), expected $&want"
      let const.fail_count = const.fail_count + 1
    end

* each change is within one print step of where the computed timepoints
* show it. The unused places of both vectors hold -1.
    let off = vecmax(abs(tch - ref_tch))
    if off > 1.000001e-9
      echo "ERROR: $where, m$dev with the option: a change of the region is $&off s from the computed timepoint that shows it, allowed 1e-9 s, one print step"
      let const.fail_count = const.fail_count + 1
    end
  end
end

* --- the rule, in the plot: at every point of the grid the value of the
* --- nearer of the two computed timepoints around it. A point of the grid
* --- that lies in a step in which the region changes shows which of the
* --- two was taken, and the circuit has to have such a point on either
* --- side: nearer to the older and nearer to the newer timepoint.
setplot $gridplot
let nref = length(const.ref_time)
let rix = vector(nref)
let nwrong = 0
let nolder = 0
let nnewer = 0
if abs(n - 101) < 0.5 and length(r1) eq n and length(r2) eq n
  let k = 1
  while k < n - 1
    let tg = time[k]
    let jn = vecmin(rix + nref * (const.ref_time le tg))
    let jo = jn - 1
    let older = (tg - const.ref_time[jo]) lt (const.ref_time[jn] - tg)
    let w1 = older * const.ref_r1[jo] + (1 - older) * const.ref_r1[jn]
    let w2 = older * const.ref_r2[jo] + (1 - older) * const.ref_r2[jn]
    if r1[k] ne w1 or r2[k] ne w2
      let nwrong = nwrong + 1
    end
    if const.ref_r1[jo] ne const.ref_r1[jn] or const.ref_r2[jo] ne const.ref_r2[jn]
      let nolder = nolder + older
      let nnewer = nnewer + 1 - older
    end
    let k = k + 1
  end
  let last = n - 1
  let lastref = nref - 1
  if r1[0] ne const.ref_r1[0] or r2[0] ne const.ref_r2[0]
    let nwrong = nwrong + 1
  end
  if r1[last] ne const.ref_r1[lastref] or r2[last] ne const.ref_r2[lastref]
    let nwrong = nwrong + 1
  end
else
  let nwrong = -1
end
if nwrong ne 0
  echo "ERROR: plot, with the option: at $&nwrong points of the grid a saved region is not the one of the nearer computed timepoint (-1: the vectors are not as long as the grid)"
  let const.fail_count = const.fail_count + 1
end
if nolder < 0.5 or nnewer < 0.5
  echo "ERROR: the region changes in $&nolder steps that hold a point of the grid nearer to the older timepoint and in $&nnewer that hold one nearer to the newer timepoint, expected 1 or more of each: the circuit does not show the rule"
  let const.fail_count = const.fail_count + 1
end
let const.grid_time = time
let const.grid_r1 = r1
let const.grid_r2 = r2

* --- the rawfile holds what the plot holds
setplot $fileplot
let ndiff = -1
if abs(n - 101) < 0.5 and length(r1) eq n and length(r2) eq n and length(const.grid_r1) eq n
  let differs = (r1 ne const.grid_r1) + (r2 ne const.grid_r2) + (abs(time - const.grid_time) gt 1e-20)
  let ndiff = mean(differs gt 0) * n
end
if abs(ndiff) > 0.5
  echo "ERROR: rawfile, with the option: at $&ndiff points the time or a saved region is not the one of the plot (-1: the vectors are not as long as the grid)"
  let const.fail_count = const.fail_count + 1
end

shell rm -f ii_grid.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a saved integer value with the option interp failed"
  quit 1
else
  echo "INFO: a saved integer value is not interpolated on the grid of the option interp"
  quit 0
end
