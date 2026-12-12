* A complex value of a device in a rawfile that an ac analysis writes
*
* rawfile-ac-device.cmd has the values of devices that are real numbers:
* in the rawfile of an ac analysis that is written while the analysis runs
* ('ngspice -b -r <file>', 'run <file>'; src/frontend/outitf.c) they are
* complex numbers with the imaginary part 0. A value that is complex
* itself keeps its imaginary part. Only the numerical devices of CIDER
* have such a value with a defined content, their admittances, so this
* file is a test of a build with CIDER only (--enable-cider).
*
* The ac analysis of rawfile-ac-device-cider.cir is run into memory and
* into an ASCII and a binary rawfile, with the resistance of rs, a real
* number, saved before the admittance y11 of the diode, and its
* conductance g11, a real number, behind it. The writer wrote a real
* value as one number: 'load' refused the ASCII file, and in the binary
* file the admittance stood 8 bytes before its place: its imaginary part
* was read as the real part and the conductance as the imaginary part.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- a file that an earlier run has left is not the file of this one
shell rm -f radc_ascii.raw radc_binary.raw

* --- seeded, so that an analysis that leaves no plot or no file fails
* --- below instead of passing: the points and the checks of the plot, and
* --- of each file the points and the variables of its header, the lines
* --- behind "Values:", those of them that hold a complex number, and the
* --- bytes behind "Binary:"
let mem_n = -1
let bmin = -1
let mlen = 0
let moff = 1
let announced = -1
let nvars = -1
let nlines = -1
let ncomplex = -1
let body = -1

source rawfile-ac-device-cider.cir
save v(a) @rs[resistance] @d1[y11] @d1[g11]

* --- the analysis in memory
run
let const.mem_n = length(frequency)
let const.mem_f = real(frequency)
let const.mem_a = v(a)
let const.mem_res = @rs[resistance]
let const.mem_y = @d1[y11]
let const.mem_g = @d1[g11]

* --- the admittance has an imaginary part at every frequency, 0.01 mS and
* --- more, and the two real values have none
let const.bmin = vecmin(imag(const.mem_y))
let const.mlen = length(const.mem_res) eq const.mem_n and length(const.mem_y) eq const.mem_n and length(const.mem_g) eq const.mem_n
let const.moff = vecmax(abs(const.mem_res - 10)) + vecmax(abs(imag(const.mem_g)))
if const.mem_n ne 3 or const.mlen eq 0 or const.bmin < 1e-5 or const.moff ne 0
  echo "ERROR: the ac analysis in memory has $&const.mem_n points, an admittance whose smallest imaginary part is $&const.bmin S, and two real values that are off 10 Ohm and off an imaginary part of 0 by $&const.moff in sum, expected 3 points, 1e-05 S or more and 0: the circuit is not the one this file is written for"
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
    run radc_ascii.raw
    set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Values:/q' radc_ascii.raw`"
    set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Values:/q' radc_ascii.raw`"
    set nln = "`awk 'f{n++} /^Values:/{f=1} END{print n+0}' radc_ascii.raw`"
    set ncx = "`awk -F, 'f{n += (NF == 2)} /^Values:/{f=1} END{print n+0}' radc_ascii.raw`"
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
    load radc_ascii.raw
  else
    set ft = binary
    set filetype = binary
    run radc_binary.raw
    set hdr = "`sed '/^Binary:/q' radc_binary.raw | wc -c`"
    set all = "`wc -c < radc_binary.raw`"
    set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Binary:/q' radc_binary.raw`"
    set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Binary:/q' radc_binary.raw`"
    let const.body = $all - $hdr
    let const.announced = $npt
    let const.nvars = $nvr

* a row holds 16 bytes for each column
    if const.body ne 16 * const.nvars * const.announced
      echo "ERROR: binary rawfile: $&const.body bytes behind 'Binary:', expected 16 for each of the $&const.nvars columns of each of the $&const.announced rows"
      let const.fail_count = const.fail_count + 1
    end
    load radc_binary.raw
  end
  if const.announced ne const.mem_n or const.nvars ne 5
    echo "ERROR: $ft rawfile: its header announces $&const.announced points of $&const.nvars variables, expected $&const.mem_n as in memory and 5"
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
    if nf ne const.mem_n or length(v(a)) ne const.mem_n
      echo "ERROR: $ft rawfile: $&nf points, expected $&const.mem_n as in memory"
      let const.fail_count = const.fail_count + 1
    else

* the frequencies and the voltage at the diode
      let off = 1
      let off = vecmax(abs(frequency - const.mem_f) / const.mem_f)
      if off > 1e-14
        echo "ERROR: $ft rawfile: a frequency differs from the one in memory by $&off of its value, allowed 1e-14, an imaginary part included"
        let const.fail_count = const.fail_count + 1
      end
      let off = 1
      let off = vecmax(abs(v(a) - const.mem_a))
      if off > 1e-12
        echo "ERROR: $ft rawfile: v(a) differs from the one in memory by $&off V, allowed 1e-12 V"
        let const.fail_count = const.fail_count + 1
      end

* the admittance: the complex number of the plot in memory, with its
* imaginary part. The length is that of the column of the file: a name
* that the file does not have is one value, read from the device.
      let nc = -1
      let off = 1
      let nc = length(v(@d1[y11]))
      let col = v(@d1[y11])
      let off = vecmax(abs(col - const.mem_y))
      if nc ne const.mem_n or off > 1e-12
        let fr = real(col[0])
        let fi = imag(col[0])
        let er = real(const.mem_y[0])
        let ei = imag(const.mem_y[0])
        echo "ERROR: $ft rawfile: @d1[y11] has $&nc values and differs from the plot in memory by $&off S, allowed 1e-12 S; its first value is ($&fr, $&fi), expected $&const.mem_n values, the first ($&er, $&ei)"
        let const.fail_count = const.fail_count + 1
      end

* the two real values beside it: no imaginary part
      let nc = -1
      let off = 1
      let nc = length(v(@rs[resistance]))
      let col = v(@rs[resistance])
      let off = vecmax(abs(col - const.mem_res))
      if nc ne const.mem_n or off ne 0
        let fr = real(col[0])
        let fi = imag(col[0])
        echo "ERROR: $ft rawfile: @rs[resistance] has $&nc values and differs from the plot in memory by $&off Ohm; its first value is ($&fr, $&fi), expected $&const.mem_n values of (10, 0)"
        let const.fail_count = const.fail_count + 1
      end

      let nc = -1
      let off = 1
      let nc = length(@d1[g11])
      let col = @d1[g11]
      let off = vecmax(abs(col - const.mem_g))
      if nc ne const.mem_n or off > 1e-12
        let fr = real(col[0])
        let fi = imag(col[0])
        let er = real(const.mem_g[0])
        echo "ERROR: $ft rawfile: @d1[g11] has $&nc values and differs from the plot in memory by $&off S, allowed 1e-12 S; its first value is ($&fr, $&fi), expected $&const.mem_n values of ($&er, 0)"
        let const.fail_count = const.fail_count + 1
      end
    end
  end
end

shell rm -f radc_ascii.raw radc_binary.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a complex value of a device in the rawfile of an ac analysis failed"
  quit 1
else
  echo "INFO: a complex value of a device keeps its imaginary part in the rawfile of an ac analysis, beside real values that have none"
  quit 0
end
