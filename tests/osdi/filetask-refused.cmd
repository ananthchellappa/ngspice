* $fopen that gives 0: a file that cannot be opened, a name that is asked
* for as the other kind of descriptor, a type that is none, and a 31st
* multichannel file; with one warning for the name in the run, and a write
* to the descriptor 0 that goes nowhere
*
* What $fopen returns is the descriptor, and 0 says that the file was not
* opened. A module opens in every evaluation, so the loader names a file
* that it does not open once in a run, with the instance that asked first
* (doc/claude/specs/osdi-file-tasks.md). A name is one kind of file for
* the run: a multichannel file, opened without a type, or a file with a
* file descriptor, opened with one. Asked for as the other kind it gives
* 0, and the first kind stands. There are 30 multichannel files in a run,
* the bits 1 to 30 of a descriptor.
*
* filetask_compact.osdi is filetask.va. ft_bad opens, in every evaluation:
*   none  "filetask-no-such-dir/filetask.out", with the type "w"
*   k1    kname, without a type if first = 0 and with "w" if first = 1
*   k2    kname once more, the other way
*   ty    tname with the type "x"
* and writes BN to none, B0 to the descriptor 0, K1 to k1, K2 to k2 and BT
* to ty with $fstrobe, and BV with the four descriptors with $strobe.
* ft_many opens filetask-many-01.tmp to filetask-many-31.tmp without a
* type and writes MT to the thirtieth, ML to the last, and MN with $strobe:
* how many of the first thirty are not 0, the thirtieth and the last.
*
* What is held, for 'tran 1n 5n' of filetask-refused.cir, with n1 (first
* = 0) and n2 (first = 1) of ft_bad:
*   - every line BV of n1 says none=0 k1=2 k2=0 ty=0, and every one of n2
*     none=0 k1=-2147483645 k2=0 ty=0, which is 32'h8000_0003, the first
*     file descriptor behind those of the standard streams;
*   - filetask-refused-k1.tmp and filetask-refused-k2.tmp have the line K1
*     of each row and no other line: the first kind stands and is written
*     to, and what is written to a descriptor that is 0 is in no file;
*   - filetask-refused-ty.tmp is not there;
*   - filetask-refused.once: one warning for the name in the directory
*     that is not there, though two instances ask for it in every
*     evaluation, one for each of the two names that are asked for as the
*     other kind, and one for the type;
*   - filetask-refused.absent: no line of BN, B0, K2 or BT anywhere.
* And for 'tran 1n 5n' of filetask-many.cir:
*   - every line MN says n=30 d=1073741824 last=0: thirty descriptors, the
*     thirtieth bit 30, and none for the 31st file;
*   - filetask-many-30.tmp has the line MT of each row, filetask-many-01.tmp
*     is there and empty, and filetask-many-31.tmp is not there;
*   - filetask-refused.once: one warning for filetask-many-31.tmp.
*
* The lines of $strobe are counted in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
* a file that is not there is looked for below: no message for that
set silent_fileio
shell rm -f filetask-refused-k1.tmp filetask-refused-k2.tmp filetask-refused-ty.tmp
shell rm -f filetask-many-*.tmp
osdi filetask_compact.osdi

* defined before the first analysis, each with a value that fails
let rows = -1
let rowsm = -1
* the lines of a file and those that are not the one of the file or have
* another time than their row
let nd = -1
let wrong = 1000
* in what the run printed: the lines BV of n1 and of n2 and those with
* the descriptors that are held, the lines MN and those that are held
let nb = vector(2) - 1000
let nbv = vector(2) - 1000
let nm = -1
let nmn = -1
let nall = 0

* --- two instances of ft_bad ----------------------------------------------
source filetask-refused.cir
tran 1n 5n
let const.rows = length(tran1.time)
if not (const.rows > 10)
  echo "ERROR: the transient has $&const.rows rows, expected more than 10"
  quit 1
end

foreach name filetask-refused-k1.tmp filetask-refused-k2.tmp
  let const.nd = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  fopen fh $name r
  if $fh < 0
    echo "ERROR: $name cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      let k = const.nd
      let t = -1
      strslice tok "$line" 3 21
      let t = $tok
      let d = 1
      if k < const.rows - 0.5
        let d = abs(t - tran1.time[k]) - 1e-12 * abs(t)
      end
      strstr hit "$line" "K1 "
      if $hit ne 0
        let const.wrong = const.wrong + 1
      else
        if not (d < 1e-25)
          let const.wrong = const.wrong + 1
        end
      end
      let const.nd = const.nd + 1
    end
  end
  fclose $fh
  echo "INFO: $name has $&const.nd lines for $&const.rows rows"
  if not (abs(const.nd - const.rows) < 0.5)
    echo "ERROR: $name has $&const.nd lines for $&const.rows rows, expected the line K1 of each accepted timepoint and no other"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $name has $&const.wrong lines that are not K1 with the time of their row"
    quit 1
  end
end

fopen fh filetask-refused-ty.tmp r
if $fh >= 0
  fclose $fh
  echo "ERROR: filetask-refused-ty.tmp is there: a file was opened with the type x, which is no type"
  quit 1
end

* --- ft_many -----------------------------------------------------------------
destroy all
source filetask-many.cir
tran 1n 5n
let const.rowsm = length(time)
if not (const.rowsm > 10)
  echo "ERROR: the transient of filetask-many.cir has $&const.rowsm rows, expected more than 10"
  quit 1
end

let const.nd = 0
let const.wrong = 0
let const.nall = 0
set len = 0
fopen fh filetask-many-30.tmp r
if $fh < 0
  echo "ERROR: filetask-many-30.tmp cannot be read: the module has not written its thirtieth file"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  if $len >= 0
    let k = const.nd
    let t = -1
    strslice tok "$line" 3 21
    let t = $tok
    let d = 1
    if k < const.rowsm - 0.5
      let d = abs(t - time[k]) - 1e-12 * abs(t)
    end
    strstr hit "$line" "MT "
    if $hit ne 0
      let const.wrong = const.wrong + 1
    else
      if not (d < 1e-25)
        let const.wrong = const.wrong + 1
      end
    end
    let const.nd = const.nd + 1
  end
end
fclose $fh
if not (abs(const.nd - const.rowsm) < 0.5)
  echo "ERROR: filetask-many-30.tmp has $&const.nd lines for $&const.rowsm rows, expected the line MT of each accepted timepoint and no other"
  quit 1
end
if not (const.wrong < 0.5)
  echo "ERROR: filetask-many-30.tmp has $&const.wrong lines that are not MT with the time of their row"
  quit 1
end

let const.nd = 0
let const.nall = 0
set len = 0
fopen fh filetask-many-01.tmp r
if $fh < 0
  echo "ERROR: filetask-many-01.tmp cannot be read: the module has not opened its first file"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  if $len >= 0
    let const.nd = const.nd + 1
  end
end
fclose $fh
if not (const.nd < 0.5)
  echo "ERROR: filetask-many-01.tmp has $&const.nd lines, expected none: nothing is written to it"
  quit 1
end

fopen fh filetask-many-31.tmp r
if $fh >= 0
  fclose $fh
  echo "ERROR: filetask-many-31.tmp is there: a 31st multichannel file was opened"
  quit 1
end

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the modules in the standard output of this run"
let const.nb = vector(2) * 0
let const.nbv = vector(2) * 0
let const.nm = 0
let const.nmn = 0
let const.nall = 0
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the modules are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "OSDI n1: BV "
  if $hit eq 0
    let const.nb[0] = const.nb[0] + 1
    strstr hit "$line" "none=0 k1=2 k2=0 ty=0"
    if $hit eq 34 and $len eq 55
      let const.nbv[0] = const.nbv[0] + 1
    end
  end
  strstr hit "$line" "OSDI n2: BV "
  if $hit eq 0
    let const.nb[1] = const.nb[1] + 1
    strstr hit "$line" "none=0 k1=-2147483645 k2=0 ty=0"
    if $hit eq 34 and $len eq 65
      let const.nbv[1] = const.nbv[1] + 1
    end
  end
  strstr hit "$line" "OSDI n1: MN "
  if $hit eq 0
    let const.nm = const.nm + 1
    strstr hit "$line" "n=30 d=1073741824 last=0"
    if $hit eq 34 and $len eq 58
      let const.nmn = const.nmn + 1
    end
  end
end
fclose $fh

let b1 = const.nb[0]
let b2 = const.nb[1]
let v1 = const.nbv[0]
let v2 = const.nbv[1]
echo "INFO: $&const.rows rows: $&b1 lines BV of n1, $&v1 with none=0 k1=2 k2=0 ty=0; $&b2 of n2, $&v2 with none=0 k1=-2147483645 k2=0 ty=0. $&const.rowsm rows: $&const.nm lines MN, $&const.nmn with n=30 d=1073741824 last=0"
if not (abs(b1 - const.rows) < 0.5)
  echo "ERROR: n1 has printed $&b1 lines BV for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(v1 - const.rows) < 0.5)
  echo "ERROR: $&v1 of $&const.rows lines BV of n1 say none=0 k1=2 k2=0 ty=0, expected all: no descriptor for a file that cannot be opened, the first multichannel bit for its file, none for the same name with a type and none for a type that is none"
  quit 1
end
if not (abs(b2 - const.rows) < 0.5)
  echo "ERROR: n2 has printed $&b2 lines BV for $&const.rows rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(v2 - const.rows) < 0.5)
  echo "ERROR: $&v2 of $&const.rows lines BV of n2 say none=0 k1=-2147483645 k2=0 ty=0, expected all: the first file descriptor behind the standard streams for its file, and none for the same name without a type"
  quit 1
end
if not (abs(const.nm - const.rowsm) < 0.5)
  echo "ERROR: ft_many has printed $&const.nm lines MN for $&const.rowsm rows, expected one for each accepted timepoint"
  quit 1
end
if not (abs(const.nmn - const.rowsm) < 0.5)
  echo "ERROR: $&const.nmn of $&const.rowsm lines MN say n=30 d=1073741824 last=0, expected all: thirty multichannel files, the thirtieth with bit 30, and no 31st"
  quit 1
end

shell rm -f filetask-refused-k1.tmp filetask-refused-k2.tmp filetask-refused-ty.tmp
shell rm -f filetask-many-*.tmp
echo "INFO: an open that gives 0 is named once in a run, and the first kind of a name stands"
quit 0
