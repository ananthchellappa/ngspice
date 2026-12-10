* The frequency of an ac analysis in a rawfile that the run itself writes
*
* 'ngspice -b -r <file>' and 'run <file>' write the points of an analysis
* into the rawfile as they are computed (src/frontend/outitf.c). The
* rawfile of an ac analysis is complex, and so is each of its values,
* the frequency too: its imaginary part is 0. The analysis hands over the
* frequency as a real number, and a writer that takes it for a complex one
* reads an imaginary part that nobody set: the file then holds lines like
*
*     0               1.000000000000000e+03,3.392666523121151e-315
*
* with whatever the memory held, a different number in every run.
*
* This directory runs 'ngspice -p' and cannot pass '-r'. 'run <file>' is
* the same writer: both end in dosim() (src/frontend/runcoms.c) with a
* file name. The file is read back with 'load', in both formats, and
* compared with the same analysis run into memory, which another routine
* writes.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
source rawfile-ac-reference.cir
let fail_count = 0

* --- the analysis in memory. The number of points and the largest
* --- imaginary part are seeded, so that an analysis that leaves no vectors
* --- fails here instead of passing.
let mem_n = -1
run
let const.mem_n = length(frequency)
let const.mem_f = real(frequency)
let const.mem_out = v(out)
let imax = -1
let imax = vecmax(abs(imag(v(out))))
if const.mem_n < 21 or imax < 0.4
  echo "ERROR: the ac analysis in memory has $&const.mem_n points and an output whose largest imaginary part is $&imax V, expected 21 points and 0.4 V or more: the circuit is not the one this file is written for"
  let const.fail_count = const.fail_count + 1
end

* --- the same analysis into a rawfile, in both formats. A file that is not
* --- loaded leaves the current plot the one it was before, which after the
* --- first file is no longer the plot of the analysis in memory.
foreach w 1 2
  set plotbefore = $curplot
  if $w eq 1
    set ft = ascii
    set filetype = ascii
    run rar_ascii.raw
    load rar_ascii.raw
  else
    set ft = binary
    set filetype = binary
    run rar_binary.raw
    load rar_binary.raw
  end
  set same = 0
  strcmp same "$curplot" "$plotbefore"
  if $same eq 0
    echo "ERROR: $ft rawfile: it was not loaded"
    let const.fail_count = const.fail_count + 1
  else
    let fr = -1
    let fi = -1
    let vo = -1
    let fr = real(frequency)
    let fi = imag(frequency)
    let vo = v(out)
    let nf = length(fr)
    if nf ne const.mem_n or length(vo) ne const.mem_n
      echo "ERROR: $ft rawfile: $&nf points, expected $&const.mem_n as in memory"
      let const.fail_count = const.fail_count + 1
    else

* the imaginary part of the frequency is 0 at every point
      let odd = fi ne 0
      let nodd = mean(odd) * nf
      if nodd > 0.5
        let first = vecmin(vector(nf) + nf * (1 - odd))
        let found = fi[first]
        echo "ERROR: $ft rawfile: the frequency has an imaginary part at $&nodd of the $&nf points; at point $&first it is $&found, expected 0"
        let const.fail_count = const.fail_count + 1
      end

* and the file holds the analysis: its frequencies and its output
      let off = vecmax(abs(fr - const.mem_f) / const.mem_f)
      if off > 1e-14
        echo "ERROR: $ft rawfile: a frequency differs from the one in memory by $&off of its value, allowed 1e-14"
        let const.fail_count = const.fail_count + 1
      end
      let off = vecmax(abs(vo - const.mem_out))
      if off > 1e-14
        echo "ERROR: $ft rawfile: v(out) differs from the one in memory by $&off V, allowed 1e-14 V"
        let const.fail_count = const.fail_count + 1
      end
    end
  end
end

shell rm -f rar_ascii.raw rar_binary.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the frequency in the rawfile of an ac analysis failed"
  quit 1
else
  echo "INFO: the frequency in the rawfile of an ac analysis has no imaginary part"
  quit 0
end
