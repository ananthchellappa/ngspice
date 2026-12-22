* the file tasks write one line for each point of an analysis: an operating
* point, each point of a DC sweep, the operating point of an ac analysis,
* and none for an operating point that is not found
*
* filetask-tran.cmd says what the rule is and what ft_dio of filetask.va
* writes: FS, FD, FW and FM into filetask-points.tmp where a point is
* accepted, each with the time and the voltage across the module, and FG
* into filetask-points-dbg.tmp in every evaluation. Every analysis command
* is a run of its own, whose first open of a name makes the file anew: the
* files are read behind each analysis and have the lines of that one alone.
* For that the parts a, b and c are three analysis commands in one circuit,
* and no part removes the files: each analysis behind the first finds those
* of the one before it and has to make them anew.
*
* What is held:
*   a. 'op' with 0.7 V: four lines, FS FD FW FM, with the time 0 and
*      0.7 V, and a line of $fdebug for each of its iterations, more than
*      one;
*   b. 'dc vin 0 1 0.25': four lines for each of the five points, with
*      0, 0.25, 0.5, 0.75 and 1 V in that order, and more lines of $fdebug
*      than points;
*   c. 'ac dec 1 1k 10k': the four lines of its operating point and no
*      more: the load that linearizes the point is no accepted point;
*   d. 'op' of filetask-fail.cir, which has no operating point once the
*      search by a transient is off: the file of the four tasks is there,
*      since the open takes effect when it is made, and it is empty; the
*      file of $fdebug has the lines of the iterations that looked for
*      the point.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-points.tmp filetask-points-dbg.tmp
osdi filetask_compact.osdi

* defined before the first analysis, each with a value that fails
let npts = -1
let expv = vector(5) + 1000
let nd = -1
let ndg = -1
let other = 1000
let order = 1000
let wrong = 1000
let nall = 0

foreach part a b c d
  destroy all
  set same = 1
  strcmp same "$part" "a"
  if $same eq 0
* the circuit of the parts a, b and c
    source filetask-points.cir
  end
  strcmp same "$part" "d"
  if $same eq 0
* the search by a transient off: it finds a point for this deck
    optran 1 1 1 0 0 0
    source filetask-fail.cir
  end
  let const.npts = -1
  let const.expv = vector(5) + 1000
  strcmp same "$part" "a"
  if $same eq 0
    op
    let const.npts = 1
    let const.expv[0] = 0.7
  end
  strcmp same "$part" "b"
  if $same eq 0
    dc vin 0 1 0.25
    let const.npts = 5
    let const.expv = vector(5) * 0.25
  end
  strcmp same "$part" "c"
  if $same eq 0
    ac dec 1 1k 10k
    let const.npts = 1
    let const.expv[0] = 0.7
  end
  strcmp same "$part" "d"
  if $same eq 0
    op
    let const.npts = 0
  end

* the file of the four tasks: its lines, those that are none of the four,
* those out of the order of the module, and those with another time or
* another voltage than their point
  let const.nd = 0
  let const.other = 0
  let const.order = 0
  let const.wrong = 0
  let const.nall = 0
  set len = 0
  fopen fh filetask-points.tmp r
  if $fh < 0
    echo "ERROR: $part: filetask-points.tmp cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 1000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      let kind = 4
      strstr hit "$line" "FS 1 "
      if $hit eq 0
        let kind = 0
      end
      strstr hit "$line" "FD 1 "
      if $hit eq 0
        let kind = 1
      end
      strstr hit "$line" "FW 1 "
      if $hit eq 0
        let kind = 2
      end
      strstr hit "$line" "FM 1 "
      if $hit eq 0
        let kind = 3
      end
      if kind > 3.5
        let const.other = const.other + 1
      end
      if not (abs(kind - const.nd % 4) < 0.5)
        let const.order = const.order + 1
      end
      let k = floor(const.nd / 4)
      let t = -1
      strslice tok "$line" 5 21
      let t = $tok
      let v = 1e30
      strslice tok "$line" 29 13
      let v = $tok
      let e = 1
      if k < const.npts - 0.5
        let e = abs(v - const.expv[k])
      end
      if not (abs(t) < 1e-30)
        let const.wrong = const.wrong + 1
      else
        if not (e < 1e-9)
          let const.wrong = const.wrong + 1
        end
      end
      let const.nd = const.nd + 1
    end
  end
  fclose $fh

* the file of $fdebug
  let const.ndg = 0
  let const.nall = 0
  set len = 0
  fopen fh filetask-points-dbg.tmp r
  if $fh < 0
    echo "ERROR: $part: filetask-points-dbg.tmp cannot be read: the module has not written the file of fdebug"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      strstr hit "$line" "FG 1 "
      if $hit eq 0
        let const.ndg = const.ndg + 1
      else
        let const.other = const.other + 1
      end
    end
  end
  fclose $fh

  echo "INFO: $part: $&const.nd lines of the four tasks for $&const.npts points, $&const.ndg lines of fdebug"
  if not (abs(const.nd - 4 * const.npts) < 0.5)
    echo "ERROR: $part: the four tasks have written $&const.nd lines for $&const.npts points, expected four for each point"
    quit 1
  end
  if not (const.other < 0.5)
    echo "ERROR: $part: the two files have $&const.other lines that are not of their tasks"
    quit 1
  end
  if not (const.order < 0.5)
    echo "ERROR: $part: $&const.order lines of the four tasks are not in the order of the module, FS FD FW FM for each point"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $part: $&const.wrong lines of the four tasks have another time than 0 or another voltage than their point"
    quit 1
  end
  if not (const.ndg > const.npts + 0.5)
    echo "ERROR: $part: fdebug has written $&const.ndg lines for $&const.npts points, expected one in every iteration, which are more"
    quit 1
  end
end

shell rm -f filetask-points.tmp filetask-points-dbg.tmp
echo "INFO: the file tasks write once for each point of an operating point, a sweep and an ac analysis, and not for a point that is not found"
quit 0
