* a text and an array of a Verilog-A instance among the saved values
*
* 'save' takes the name of a value of a device, and the output writer
* (src/frontend/outitf.c) puts one value for each saved name into each
* row of the plot or of the rawfile that is written while the analysis
* runs ('run <file>', 'ngspice -b -r <file>'). A row holds numbers. A
* value that is a text, as a string parameter of a Verilog-A module is,
* or an array, as an array parameter is, is none: the writer warns once,
* names the value, and writes a 0 in every row.
*
* For the text the writer wrote nothing, at every point with the message
* that it does not know the kind of the data: every row was one value
* short, and 'load' refused the file. Of the array it wrote the number of
* its elements, read as a real number, 9.9e-324 for 2; and it asked the
* device for the array at every point, which makes a copy of it each
* time, and freed none of them.
*
* strparam_hs.osdi and vecparam_hs.osdi are strparam.va and vecparam.va
* compiled with hidden state (openvaf-r -s). The transient of
* save-text-array.cir is run into an ASCII rawfile with the text tag of
* ns, the array k of nsa, the integer ii of nsa and a resistance. The
* lines of the rows are counted, the file is read back with 'load', and
* the columns are compared with what they have to hold. The outputs tg
* and ska show that the modules still have the text and the array.
* save-text-array.once holds the two warnings, each of which has to be
* printed once for the some sixty rows, and save-text-array.absent the
* messages of the writer and of 'load' that must not be there.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far a slow transient is has no end, and what the
* module prints next would not be at the start of a line
set norefvalue
osdi strparam_hs.osdi
osdi vecparam_hs.osdi
source save-text-array.cir
save v(tg) @ns[tag] v(ska) @nsa[k] @nsa[ii] @r1[resistance]

* a file that an earlier run has left is not the file of this one
shell rm -f save-text-array.raw

* defined with values that fail: they keep them if the file is not written
* or a column cannot be read
let announced = -1
let nvars = -1
let nlines = -1
let nreal = -1
let nrow = -1
let nc = -1
let zmax = 1
let off = 1

* --- the transient into an ASCII rawfile ------------------------------------------
set filetype = ascii
run save-text-array.raw
set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Values:/q' save-text-array.raw`"
set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Values:/q' save-text-array.raw`"
set nln = "`awk 'f{n++} /^Values:/{f=1} END{print n+0}' save-text-array.raw`"
set nre = "`awk -F, 'f{n += (NF == 1)} /^Values:/{f=1} END{print n+0}' save-text-array.raw`"
let announced = $npt
let nvars = $nvr
let nlines = $nln
let nreal = $nre

* a row is a line with the time and one line for each of the six saved
* names, and each of them holds one number
if nvars ne 7 or announced < 10 or nlines ne nvars * announced or nreal ne nlines
  echo "ERROR: the rawfile announces $&announced rows of $&nvars variables and has $&nlines lines behind 'Values:', $&nreal of them with one number; expected 10 rows or more, 7 variables, a line for each variable of each row and one number on each"
  quit 1
end

* --- read back ------------------------------------------------------------------
set plotbefore = $curplot
load save-text-array.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: the rawfile was not loaded"
  quit 1
end
let const.nrow = length(time)
if const.nrow ne const.announced
  echo "ERROR: the plot read from the rawfile has $&const.nrow rows, its header announces $&const.announced"
  quit 1
end

* the text: a 0 in every row
let const.nc = length(v(@ns[tag]))
let const.zmax = vecmax(abs(v(@ns[tag])))
if const.nc ne const.nrow or const.zmax ne 0
  echo "ERROR: the column of the text @ns[tag] has $&const.nc values, the largest $&const.zmax; expected $&const.nrow values that are 0"
  quit 1
end

* the array: a 0 in every row
let const.nc = -1
let const.zmax = 1
let const.nc = length(v(@nsa[k]))
let const.zmax = vecmax(abs(v(@nsa[k])))
if const.nc ne const.nrow or const.zmax ne 0
  echo "ERROR: the column of the array @nsa[k] has $&const.nc values, the largest $&const.zmax; expected $&const.nrow values that are 0"
  quit 1
end

* the integer and the resistance beside them, each in its own column
let const.nc = -1
let const.nc = length(i(@nsa[ii])) + length(v(@r1[resistance]))
let const.off = vecmax(abs(i(@nsa[ii]) - 2)) + vecmax(abs(v(@r1[resistance]) - 1000))
if const.nc ne 2 * const.nrow or const.off ne 0
  echo "ERROR: the columns of @nsa[ii] and @r1[resistance] have $&const.nc values together and are off 2 and 1 kOhm by $&const.off in sum; expected $&const.nrow values each and 0"
  quit 1
end

* the modules have the text and the array: tg is 1 V, ska is 40.5 V
let const.off = 1
let const.off = vecmax(abs(v(tg) - 1)) + vecmax(abs(v(ska) - 40.5))
if const.off > 1e-9
  echo "ERROR: v(tg) and v(ska) differ from 1 V and 40.5 V by $&const.off V in sum: the module does not have its text or its array"
  quit 1
end

shell rm -f save-text-array.raw
echo "INFO: a text and an array of a Verilog-A instance are a column of zeros in the $&const.nrow rows of a rawfile"
quit 0
