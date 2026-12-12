* A saved value of a device that is not a real number, in a plot and a rawfile
*
* 'save' takes the name of a value of a device, @r1[resistance]. Such a
* value is a real number, an integer, a flag, a complex number, a text or
* an array. The output writer (src/frontend/outitf.c) puts one value for
* each saved name into each row, of the plot in memory ('run') or of the
* rawfile that is written while the analysis runs ('run <file>',
* 'ngspice -b -r <file>'). A row holds real numbers, or complex numbers
* in an analysis such as ac:
*
*   a real number, an integer   as it is; in a complex row with the
*                               imaginary part 0
*   a flag                      1 or 0, as an integer is written
*   a complex number            as it is in a complex row; in a real row
*                               a 0 and one warning that names it
*   an array, a text            a 0 and one warning that names it
*   a name the circuit lacks    in a file a 0 and one warning
*
* The writer took a flag for a kind that it does not know and wrote
* nothing for it ("OUTpData: unsupported data type"): the row was one
* value short, 'load' refused the ASCII file, and in the binary file the
* value behind the flag stood in the flag's column. A complex number in a
* real row it wrote as two numbers: in the ASCII file a line that the
* header does not announce, and 8 bytes behind the row buffer of the
* binary file or behind the vector of the plot, which ended ngspice. Of an
* array it wrote the number of its elements, read as a real number, and it
* left the copy that the device makes of the array at every point. A
* complex number that the device does not set, as the ac sensitivity of a
* resistor is without a sensitivity analysis, was what the stack held.
*
* Here the operating point and the ac analysis of rawfile-device-kinds.cir
* are run into memory, into an ASCII and into a binary rawfile, with a
* real value, a flag that is 1, a flag that is 0, a complex value that the
* device does not set, an array, a name that the circuit lacks, and a
* second real value behind them all. Of each file the lines or the bytes
* of its rows are counted; then it is read back with 'load', and the six
* plots are compared with what each column has to hold and with the plot
* of the same analysis in memory.
*
* A run that ends ngspice fails this test by its exit status. The warnings
* go to the standard error, which the driver of this directory does not
* read: they are asserted in tests/regression/exitstatus
* (rawfile-op-complex.cir, rawfile-device-flag.cir,
* rawfile-device-instance.cir) and in tests/osdi (save-text-array.cmd).
*
* This directory runs 'ngspice -p' and cannot pass '-r'. 'run <file>' is
* the same writer: both end in dosim() (src/frontend/runcoms.c) with a
* file name.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- a file that an earlier run has left is not the file of this one
shell rm -f rdk_ascii.raw rdk_binary.raw

* --- seeded, so that an analysis that leaves no plot or no file fails
* --- below instead of passing: of the ASCII file the lines of the rows of
* --- each plot and those of them that hold a complex number, of the binary
* --- file the bytes of its rows, and what is read from a plot
let alines = -1
let acplx = -1
let olines = -1
let ocplx = -1
let body = -1
let nrow = -1
let nlen = 1
let exact = 1
let rel = 1
let dif = 1
let near = 1
let nz = -1
let zmax = 1

source rawfile-device-kinds.cir
save v(out) @r1[resistance] @d1[off] @d2[off] @r1[sens_cplx] @v1[pwl] @r9[resistance] @c1[capacitance]

* --- the two analyses in memory: the plots ac1 and op1. What the files
* --- hold is compared with these copies.
run
set same = 1
setplot op1
strcmp same "$curplot" "op1"
if $same eq 0
  let const.o_out = v(out)
  let const.o_res = @r1[resistance]
  let const.o_cap = @c1[capacitance]
end
set same = 1
setplot ac1
strcmp same "$curplot" "ac1"
if $same eq 0
  let const.a_f = real(frequency)
  let const.a_out = v(out)
  let const.a_res = @r1[resistance]
  let const.a_cap = @c1[capacitance]
end

* --- the same into an ASCII rawfile, which holds the ac analysis and the
* --- operating point. A row is one line for each of its columns, without
* --- the reference in an operating point: 5 rows of 9 lines, each with a
* --- complex number, two numbers and a comma, and 1 row of 8 lines with
* --- one number each.
set filetype = ascii
run rdk_ascii.raw
set nal = "`awk -F, '/^Title:/{f = 0} /^Plotname: AC/{a = 1} /^Plotname: Op/{a = 0} f && a && NF{n++} /^Values:/{f = 1} END{print n+0}' rdk_ascii.raw`"
set nac = "`awk -F, '/^Title:/{f = 0} /^Plotname: AC/{a = 1} /^Plotname: Op/{a = 0} f && a{n += (NF == 2)} /^Values:/{f = 1} END{print n+0}' rdk_ascii.raw`"
set nol = "`awk -F, '/^Title:/{f = 0} /^Plotname: AC/{a = 1} /^Plotname: Op/{a = 0} f && a == 0 && NF{n++} /^Values:/{f = 1} END{print n+0}' rdk_ascii.raw`"
set noc = "`awk -F, '/^Title:/{f = 0} /^Plotname: AC/{a = 1} /^Plotname: Op/{a = 0} f && a == 0{n += (NF == 2)} /^Values:/{f = 1} END{print n+0}' rdk_ascii.raw`"
let const.alines = $nal
let const.acplx = $nac
let const.olines = $nol
let const.ocplx = $noc
if const.alines ne 45 or const.acplx ne 45 or const.olines ne 8 or const.ocplx ne 0
  echo "ERROR: ascii rawfile: the rows of the ac analysis are $&const.alines lines, $&const.acplx of them with a complex number, expected 45 and 45; those of the operating point are $&const.olines lines, $&const.ocplx of them with a complex number, expected 8 and 0"
  let const.fail_count = const.fail_count + 1
end
load rdk_ascii.raw
set same = 1
strcmp same "$curplot" "op2"
if $same ne 0
  echo "ERROR: ascii rawfile: it was not loaded as the plots ac2 and op2; the current plot is $curplot"
  let const.fail_count = const.fail_count + 1
end

* --- and into a binary rawfile. The ac analysis comes first: behind its
* --- header 5 rows of 9 columns of 16 bytes, 720 bytes, then the header of
* --- the operating point and 1 row of 8 columns of 8 bytes, 64 bytes.
set filetype = binary
run rdk_binary.raw
set all = "`wc -c < rdk_binary.raw`"
set h1 = "`sed '/^Binary:/q' rdk_binary.raw | wc -c`"
let const.skip = $h1 + 721
set h2 = "`tail -c +$&const.skip rdk_binary.raw | sed '/^Binary:/q' | wc -c`"
let const.body = $all - $h1 - $h2
if const.body ne 784
  echo "ERROR: binary rawfile: $&const.body bytes that are not in the header of the ac analysis ($h1 bytes) or in what stands 720 bytes behind it, up to the next 'Binary:' ($h2 bytes); expected 784, the 720 of the ac analysis and the 64 of the operating point"
  let const.fail_count = const.fail_count + 1
end
load rdk_binary.raw
set same = 1
strcmp same "$curplot" "op3"
if $same ne 0
  echo "ERROR: binary rawfile: it was not loaded as the plots ac3 and op3; the current plot is $curplot"
  let const.fail_count = const.fail_count + 1
end

* --- the operating point, in memory (op1), read from the ASCII file (op2)
* --- and from the binary file (op3): one row. Each value of a device has
* --- one value there. The flags are 1 and 0, the complex value and the
* --- array are 0; the resistance is 2 kOhm and the capacitance 1 nF; and
* --- the output and the two real values are those of the plot in memory.
* --- In a plot from a file the value of a device is named v(@r1[resistance]),
* --- a name that finds @r1[resistance] in the plot in memory.
foreach p op1 op2 op3
  set same = 1
  setplot $p
  strcmp same "$curplot" "$p"
  let const.nrow = -1
  let const.nlen = 1
  let const.exact = 1
  let const.rel = 1
  let const.dif = 1
  if $same eq 0
    let const.nrow = length(v(out))
    let const.nlen = abs(length(v(@r1[resistance])) - 1) + abs(length(v(@d1[off])) - 1) + abs(length(v(@d2[off])) - 1) + abs(length(v(@r1[sens_cplx])) - 1) + abs(length(v(@v1[pwl])) - 1) + abs(length(@c1[capacitance]) - 1)
    let const.exact = vecmax(abs(v(@d1[off]) - 1)) + vecmax(abs(v(@d2[off]))) + vecmax(abs(v(@r1[sens_cplx]))) + vecmax(abs(v(@v1[pwl])))
    let const.rel = vecmax(abs(v(@r1[resistance]) / 2000 - 1)) + vecmax(abs(@c1[capacitance] / 1e-9 - 1))
    let const.dif = vecmax(abs(v(out) - const.o_out)) + vecmax(abs(v(@r1[resistance]) - const.o_res)) + vecmax(abs(@c1[capacitance] - const.o_cap))
  end
  if const.nrow ne 1 or const.nlen ne 0 or const.exact ne 0 or const.rel > 1e-12 or const.dif ne 0
    echo "ERROR: operating point, plot $p: $&const.nrow rows, expected 1 (-1: no such plot); the six values of devices miss one value each by $&const.nlen in sum; the flags, the complex value and the array are off 1, 0, 0 and 0 by $&const.exact in sum; the resistance and the capacitance are off 2 kOhm and 1 nF by $&const.rel of their values, allowed 1e-12; the output and the two real values differ from the plot in memory by $&const.dif in sum. The columns:"
    print v(out) v(@r1[resistance]) v(@d1[off]) v(@d2[off]) v(@r1[sens_cplx]) v(@v1[pwl]) @c1[capacitance]
    let const.fail_count = const.fail_count + 1
  end
end

* --- the ac analysis, in memory (ac1) and read from the two files (ac2,
* --- ac3): 5 rows of complex numbers. Each value of a device has 5 values
* --- there, the same as in the operating point with the imaginary part 0:
* --- so has the complex value, which the resistor does not set. The two
* --- real values are those of the plot in memory, and so are the frequency
* --- and the output as far as the 16 digits of an ASCII file hold them.
foreach p ac1 ac2 ac3
  set same = 1
  setplot $p
  strcmp same "$curplot" "$p"
  let const.nrow = -1
  let const.nlen = 1
  let const.exact = 1
  let const.rel = 1
  let const.dif = 1
  let const.near = 1
  if $same eq 0
    let const.nrow = length(frequency)
    let const.nlen = abs(length(v(@r1[resistance])) - 5) + abs(length(v(@d1[off])) - 5) + abs(length(v(@d2[off])) - 5) + abs(length(v(@r1[sens_cplx])) - 5) + abs(length(v(@v1[pwl])) - 5) + abs(length(@c1[capacitance]) - 5)
    let const.exact = vecmax(abs(v(@d1[off]) - 1)) + vecmax(abs(v(@d2[off]))) + vecmax(abs(v(@r1[sens_cplx]))) + vecmax(abs(v(@v1[pwl])))
    let const.rel = vecmax(abs(v(@r1[resistance]) / 2000 - 1)) + vecmax(abs(@c1[capacitance] / 1e-9 - 1))
    let const.dif = vecmax(abs(v(@r1[resistance]) - const.a_res)) + vecmax(abs(@c1[capacitance] - const.a_cap))
    let const.near = vecmax(abs(frequency - const.a_f) / const.a_f) + vecmax(abs(v(out) - const.a_out))
  end
  if const.nrow ne 5 or const.nlen ne 0 or const.exact ne 0 or const.rel > 1e-12 or const.dif ne 0 or const.near > 1e-14
    echo "ERROR: ac analysis, plot $p: $&const.nrow rows, expected 5 (-1: no such plot); the six values of devices miss five values each by $&const.nlen in sum; the flags, the complex value and the array are off (1, 0), 0, 0 and 0 by $&const.exact in sum; the resistance and the capacitance are off 2 kOhm and 1 nF by $&const.rel of their values, allowed 1e-12, imaginary parts included; the two real values differ from the plot in memory by $&const.dif in sum; the frequency differs from it by a part of its value and the output by a voltage that are $&const.near in sum, allowed 1e-14. The columns:"
    print frequency v(out) v(@r1[resistance]) v(@d1[off]) v(@d2[off]) v(@r1[sens_cplx]) v(@v1[pwl]) @c1[capacitance]
    let const.fail_count = const.fail_count + 1
  end
end

* --- the name that the circuit lacks: in each file a column of zeros that
* --- is as long as the others. (The plot in memory has a vector without a
* --- value for it.)
foreach p ac2 op2 ac3 op3
  set same = 1
  setplot $p
  strcmp same "$curplot" "$p"
  let const.nrow = -2
  let const.nz = -1
  let const.zmax = 1
  if $same eq 0
    let const.nrow = length(v(out))
    let const.nz = length(v(@r9[resistance]))
    let const.zmax = vecmax(abs(v(@r9[resistance])))
  end
  if const.nz ne const.nrow or const.zmax ne 0
    echo "ERROR: plot $p, read from a file: the column of the name that the circuit lacks has $&const.nz values, the largest $&const.zmax, expected $&const.nrow values that are 0 (-1 values: the file has no such column, -2: no such plot)"
    let const.fail_count = const.fail_count + 1
  end
end

shell rm -f rdk_ascii.raw rdk_binary.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the saved values of devices that are not real numbers failed"
  quit 1
else
  echo "INFO: a flag, a complex value, an array and an unknown name have their column in every row of a plot and of a rawfile, in an operating point and in an ac analysis"
  quit 0
end
