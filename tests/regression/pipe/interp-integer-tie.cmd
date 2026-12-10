* A saved integer value in a transient with "option interp", at a point of
* the print grid that is equally far from two computed timepoints
*
* With "option interp" a saved device value that is an integer has, at a
* point of the print grid, the value of the nearer of the two computed
* timepoints around it (interp-integer.cmd). This file is about a point
* that is equally far from both: it has the value of the newer one.
*
* The integer is the region of operation of a BSIM4 transistor,
* @device[region] (doc/claude/specs/bsim4-region.md). The times of
* interp-integer-tie.cir are binary fractions of a second, so that the
* distance between two of them is an exact number, and its gate voltage is
* laid out so that the points 5 s and 15 s of the grid lie in the middle
* between two computed timepoints: at the first the region rises from 0 to
* 3 and at the second it falls from 3 to 0. With one direction only, a
* rule that takes the larger or the smaller of the two values would pass.
*
* The transient is run three times, as in interp-integer.cmd: without the
* option, which gives the computed timepoints; with it into a plot
* ('run'); and with it into an ASCII rawfile ('run <file>'), which is read
* back with 'load'. The points of the grid that are equally far from two
* computed timepoints are looked for in the first run and are not written
* down here: if the simulator one day chooses its timepoints differently,
* the check of their number says so.
*
* On a simulator that takes the older value at equal distance the saved
* region at 5 s is 0 and at 15 s it is 3, and the checks of both fail in
* the plot and in the rawfile.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
set filetype = ascii
source interp-integer-tie.cir
let fail_count = 0
save v(g) @m1[region]

* --- the transient three times. The vector r1 is seeded, so that a run
* --- that leaves no vector fails below instead of passing.
run
let r1 = -1
let r1 = @m1[region]
let const.ref_time = time
let const.ref_r1 = r1

option interp
run
let r1 = -1
let r1 = @m1[region]
set gridplot = $curplot

run iit_grid.raw
load iit_grid.raw
let r1 = -1
let r1 = v(@m1[region])
set fileplot = $curplot
set same = 0
strcmp same "$fileplot" "$gridplot"
if $same eq 0
  echo "ERROR: the rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
end

* --- with the option, in the plot and in the rawfile: at every point of
* --- the grid that is equally far from the two computed timepoints around
* --- it, and between which the region changes, the region of the newer
* --- timepoint. The circuit has to have such a point with the region
* --- rising and one with it falling.
foreach w 1 2
  if $w eq 1
    setplot $gridplot
    set where = "plot"
  else
    setplot $fileplot
    set where = "rawfile"
  end
  let n = length(time)
  let nr = length(r1)
  let nref = length(const.ref_time)
  let rix = vector(nref)
  let nrise = 0
  let nfall = 0

* the grid: 0 to 20 s in steps of 0.625 s
  if abs(n - 33) < 0.5 and nr eq n and length(const.ref_r1) eq nref
    let k = 1
    while k < n - 1
      let tg = time[k]
      let jn = vecmin(rix + nref * (const.ref_time le tg))
      let jo = jn - 1
      let told = const.ref_time[jo]
      let tnew = const.ref_time[jn]
      let rold = const.ref_r1[jo]
      let rnew = const.ref_r1[jn]
      let dold = tg - told
      let dnew = tnew - tg
      if dold eq dnew and rold ne rnew
        if rnew > rold
          let nrise = nrise + 1
        else
          let nfall = nfall + 1
        end
        let found = r1[k]
        if found ne rnew
          echo "ERROR: $where, with the option: the point $&tg s of the grid is equally far from the computed timepoints $&told s, where the region is $&rold, and $&tnew s, where it is $&rnew; the saved region there is $&found, expected $&rnew, the one of the newer timepoint"
          let const.fail_count = const.fail_count + 1
        end
      end
      let k = k + 1
    end
  else
    echo "ERROR: $where, with the option: $&n points and $&nr saved regions, expected 33 of each"
    let const.fail_count = const.fail_count + 1
  end
  if nrise < 0.5 or nfall < 0.5
    echo "ERROR: $where: the region changes between two computed timepoints that are equally far from a point of the grid $&nrise times upwards and $&nfall times downwards, expected 1 or more of each: the circuit does not show the rule"
    let const.fail_count = const.fail_count + 1
  end
end

shell rm -f iit_grid.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a saved integer value at equal distance with the option interp failed"
  quit 1
else
  echo "INFO: at equal distance a saved integer value has the value of the newer timepoint on the grid of the option interp"
  quit 0
end
