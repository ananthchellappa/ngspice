* A saved value of a device in a rawfile that an ac analysis writes
*
* 'ngspice -b -r <file>' and 'run <file>' write the points of an analysis
* into the rawfile as they are computed (src/frontend/outitf.c). The
* rawfile of an ac analysis is complex: every value of every row is a
* complex number, two numbers on a line of an ASCII file and 16 bytes of
* a binary one. A value of a device that is a real number or an integer,
* such as a resistance, a transconductance at the operating point or a
* flag, is complex there too, with the imaginary part 0, as it is in the
* plot of an ac analysis that is run into memory.
*
* The writer wrote such a value as one number. In an ASCII file its line
* held one number where the others hold two,
*
*         9.998421112623725e-01,-1.256438652596631e-02
*         2.000000000000000e+03
*
* and 'load' refused the file as a bad rawfile. In a binary file it took
* 8 bytes of a row that has 16 for each column: every value behind the
* first of them was read from the wrong place, the resistance with the
* next value as its imaginary part.
*
* Here the ac analysis of rawfile-ac-device.cir is run into memory and
* into an ASCII and a binary rawfile, with two real values of devices, a
* real value of the operating point, an integer and a value of a device
* that the circuit does not have, which is a column of zeros in the file.
* Of each file the lines or the bytes of its rows are counted, then it is
* read back with 'load' and compared with the plot, column by column.
* A value of a device that is complex itself is in
* rawfile-ac-device-cider.cmd.
*
* This directory runs 'ngspice -p' and cannot pass '-r'. 'run <file>' is
* the same writer: both end in dosim() (src/frontend/runcoms.c) with a
* file name. tests/regression/exitstatus/rawfile-ac-device.cir is a batch
* run with '-r'.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- a file that an earlier run has left is not the file of this one
shell rm -f rad_ascii.raw rad_binary.raw

* --- seeded, so that an analysis that leaves no plot or no file fails
* --- below instead of passing: the points and the checks of the plot, and
* --- of each file the points and the variables of its header, the lines
* --- behind "Values:", those of them that hold a complex number, and the
* --- bytes behind "Binary:"
let mem_n = -1
let imax = -1
let mlen = 0
let moff = 1
let announced = -1
let nvars = -1
let nlines = -1
let ncomplex = -1
let body = -1

source rawfile-ac-device.cir
save v(out) @r1[resistance] @m1[gm] @r1[noisy] @r9[resistance] @c1[capacitance]

* --- the analysis in memory
run
let const.mem_n = length(frequency)
let const.mem_f = real(frequency)
let const.mem_out = v(out)
let const.mem_res = @r1[resistance]
let const.mem_gm = @m1[gm]
let const.mem_noisy = @r1[noisy]
let const.mem_cap = @c1[capacitance]
let const.imax = vecmax(abs(imag(v(out))))
if const.mem_n ne 5 or const.imax < 0.4
  echo "ERROR: the ac analysis in memory has $&const.mem_n points and an output whose largest imaginary part is $&const.imax V, expected 5 points and 0.4 V or more: the circuit is not the one this file is written for"
  let const.fail_count = const.fail_count + 1
end

* --- the plot holds each value of a device at every frequency, as a
* --- complex number without an imaginary part: 2 kOhm, 0.5 mS, 1 and 1 nF
let const.mlen = length(const.mem_res) eq const.mem_n and length(const.mem_gm) eq const.mem_n and length(const.mem_noisy) eq const.mem_n and length(const.mem_cap) eq const.mem_n
let const.moff = vecmax(abs(const.mem_res - 2000)) + vecmax(abs(const.mem_gm - 5e-4)) + vecmax(abs(const.mem_noisy - 1)) + vecmax(abs(const.mem_cap - 1e-9))
if const.mlen eq 0 or const.moff > 1e-12
  echo "ERROR: the plot of the ac analysis in memory does not hold the four values of the devices at each of its $&const.mem_n points, or they are off 2 kOhm, 0.5 mS, 1 and 1 nF by $&const.moff in sum, allowed 1e-12, imaginary parts included"
  let const.fail_count = const.fail_count + 1
end

* --- the same analysis into a rawfile, in both formats. A file that is not
* --- loaded leaves the current plot the one it was before, which after the
* --- first file is no longer the plot of the analysis in memory.
foreach w 1 2
  let const.announced = -1
  let const.nvars = -1
  set plotbefore = $curplot
  if $w eq 1
    set ft = ascii
    set filetype = ascii
    run rad_ascii.raw
    set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Values:/q' rad_ascii.raw`"
    set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Values:/q' rad_ascii.raw`"
    set nln = "`awk 'f{n++} /^Values:/{f=1} END{print n+0}' rad_ascii.raw`"
    set ncx = "`awk -F, 'f{n += (NF == 2)} /^Values:/{f=1} END{print n+0}' rad_ascii.raw`"
    let const.announced = $npt
    let const.nvars = $nvr
    let const.nlines = $nln
    let const.ncomplex = $ncx

* a row is a line with the frequency and one line for each other column,
* and each of them holds a complex number: two numbers and a comma
    if const.nlines ne const.nvars * const.announced or const.ncomplex ne const.nlines
      echo "ERROR: ascii rawfile: $&const.nlines lines behind 'Values:', $&const.ncomplex of them with a complex number, expected $&const.nvars for each of the $&const.announced rows and a complex number on each"
      let const.fail_count = const.fail_count + 1
    end
    load rad_ascii.raw
  else
    set ft = binary
    set filetype = binary
    run rad_binary.raw
    set hdr = "`sed '/^Binary:/q' rad_binary.raw | wc -c`"
    set all = "`wc -c < rad_binary.raw`"
    set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Binary:/q' rad_binary.raw`"
    set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Binary:/q' rad_binary.raw`"
    let const.body = $all - $hdr
    let const.announced = $npt
    let const.nvars = $nvr

* a row holds 16 bytes for each column
    if const.body ne 16 * const.nvars * const.announced
      echo "ERROR: binary rawfile: $&const.body bytes behind 'Binary:', expected 16 for each of the $&const.nvars columns of each of the $&const.announced rows"
      let const.fail_count = const.fail_count + 1
    end
    load rad_binary.raw
  end
  if const.announced ne const.mem_n or const.nvars ne 7
    echo "ERROR: $ft rawfile: its header announces $&const.announced points of $&const.nvars variables, expected $&const.mem_n as in memory and 7"
    let const.fail_count = const.fail_count + 1
  end

  set same = 0
  strcmp same "$curplot" "$plotbefore"
  if $same eq 0
    echo "ERROR: $ft rawfile: it was not loaded"
    let const.fail_count = const.fail_count + 1
  else
    let nf = -1
    let nf = length(frequency)
    if nf ne const.mem_n or length(v(out)) ne const.mem_n
      echo "ERROR: $ft rawfile: $&nf points, expected $&const.mem_n as in memory"
      let const.fail_count = const.fail_count + 1
    else

* the frequencies and the output of the analysis
      let off = 1
      let off = vecmax(abs(frequency - const.mem_f) / const.mem_f)
      if off > 1e-14
        echo "ERROR: $ft rawfile: a frequency differs from the one in memory by $&off of its value, allowed 1e-14, an imaginary part included"
        let const.fail_count = const.fail_count + 1
      end
      let off = 1
      let off = vecmax(abs(v(out) - const.mem_out))
      if off > 1e-14
        echo "ERROR: $ft rawfile: v(out) differs from the one in memory by $&off V, allowed 1e-14 V"
        let const.fail_count = const.fail_count + 1
      end

* the values of the devices: at every point what the plot in memory
* holds, and no imaginary part. The length is that of the column of the
* file: a name that the file does not have is one value, read from the
* device.
      let nc = -1
      let off = 1
      let nc = length(v(@r1[resistance]))
      let col = v(@r1[resistance])
      let off = vecmax(abs(col - const.mem_res))
      if nc ne const.mem_n or off ne 0
        let fr = real(col[0])
        let fi = imag(col[0])
        echo "ERROR: $ft rawfile: @r1[resistance] has $&nc values and differs from the plot in memory by $&off Ohm; its first value is ($&fr, $&fi), expected $&const.mem_n values of (2000, 0)"
        let const.fail_count = const.fail_count + 1
      end

      let nc = -1
      let off = 1
      let nc = length(@m1[gm])
      let col = @m1[gm]
      let off = vecmax(abs(col - const.mem_gm))
      if nc ne const.mem_n or off ne 0
        let fr = real(col[0])
        let fi = imag(col[0])
        echo "ERROR: $ft rawfile: @m1[gm] has $&nc values and differs from the plot in memory by $&off S; its first value is ($&fr, $&fi), expected $&const.mem_n values of (0.0005, 0)"
        let const.fail_count = const.fail_count + 1
      end

* an integer is a real number in a rawfile, here a complex one
      let nc = -1
      let off = 1
      let nc = length(v(@r1[noisy]))
      let col = v(@r1[noisy])
      let off = vecmax(abs(col - const.mem_noisy))
      if nc ne const.mem_n or off ne 0
        let fr = real(col[0])
        let fi = imag(col[0])
        echo "ERROR: $ft rawfile: @r1[noisy] has $&nc values and differs from the plot in memory by $&off; its first value is ($&fr, $&fi), expected $&const.mem_n values of (1, 0)"
        let const.fail_count = const.fail_count + 1
      end

      let nc = -1
      let off = 1
      let nc = length(@c1[capacitance])
      let col = @c1[capacitance]
      let off = vecmax(abs(col - const.mem_cap))
      if nc ne const.mem_n or off ne 0
        let fr = real(col[0])
        let fi = imag(col[0])
        echo "ERROR: $ft rawfile: @c1[capacitance] has $&nc values and differs from the plot in memory by $&off F; its first value is ($&fr, $&fi), expected $&const.mem_n values of (1e-09, 0)"
        let const.fail_count = const.fail_count + 1
      end

* the column of the unknown name: a 0 in every row
      let nz = -1
      let zmax = 1
      let nz = length(v(@r9[resistance]))
      let zmax = vecmax(abs(v(@r9[resistance])))
      if nz ne const.mem_n or zmax ne 0
        echo "ERROR: $ft rawfile: the column of the unknown name has $&nz values, the largest $&zmax, expected $&const.mem_n values that are 0 (-1 values: the file has no such column)"
        let const.fail_count = const.fail_count + 1
      end
    end
  end
end

shell rm -f rad_ascii.raw rad_binary.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the values of devices in the rawfile of an ac analysis failed"
  quit 1
else
  echo "INFO: a real or an integer value of a device is a complex number without an imaginary part in the rawfile of an ac analysis"
  quit 0
end
