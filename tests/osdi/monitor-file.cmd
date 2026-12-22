* $fmonitor writes its text to its file at the first accepted point of an
* analysis and then only where a value of its list or its descriptor has
* changed
*
* monitor-points.cmd says what the rule is. $fmonitor has it as $monitor
* has (Verilog-AMS LRM 2023, 9.5.2), and its descriptor counts as a value
* of the list: a task whose descriptor now names another file writes its
* line there although no value has changed (src/osdi/osdi.h,
* osdi_monitor). The loader holds a call of $fmonitor as it holds a text
* of $fstrobe and at the accepted point writes it or drops it; a text for
* the descriptor of the standard output is a line of the display tasks.
*
* n1 of monitor-file.cir is mon_file of monitor.va, 1 mS behind a source.
* In every evaluation it opens monitor-file-1.tmp and monitor-file-2.tmp,
* f1 and f2, and writes, with q = floor(V(a) / 0.3 V), each $fmonitor
* behind a $fstrobe with the same descriptor and list:
*   FS, FM    $fstrobe and $fmonitor to f1: the time and q
*   XS, XM    $fstrobe and $fmonitor to f2 where the input is above 0.5 V
*             and to f1 where it is not: the time and the parameter k
*   S40, M40  $fstrobe and $fmonitor to the descriptor 1: q
*
* 0  tran 5n 100n 0 5n. The source rises from 0.05 V to 0.95 V between
*    10 ns and 30 ns, falls again between 40 ns and 60 ns and rises once
*    more between 70 ns and 90 ns, at most 0.225 V in a step: q is
*    0 1 2 3 2 1 0 1 2 3, and the input is below 0.5 V, above, below and
*    above. What is held:
*      - the first file has a line FS for each row and 10 lines FM, each
*        behind the FS of its row and only where q is not what the last
*        FM showed;
*      - XS has a line for each row, in the first file or in the second.
*        XM has 2 lines in each file: one where the task comes to the
*        file, at the first row and each time the input has passed 0.5 V,
*        each behind the XS of its row, and none while the task stays
*        with a file;
*      - on the standard output S40 has a line for each row and M40 10
*        lines, as FM has in its file.
* 1  dc vin 0.05 0.95 0.1, ten points, which makes the files anew: q is
*    0 0 0 1 1 1 2 2 2 3 and the input is above 0.5 V from the sixth point
*    on. The first file has 10 lines FS, 4 FM, 5 XS and 1 XM, the second
*    5 XS and 1 XM, and the standard output 10 lines S40 and 4 M40.
*
* The test reads the two files back from the directory that it runs in
* and removes them, and counts the lines S40 and M40 in what the run has
* printed so far, see display-accept-tran.cmd: run by hand, the standard
* output has to be a file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f monitor-file-1.tmp monitor-file-2.tmp
osdi monitor_compact.osdi
source monitor-file.cir

* defined before the first analysis, each with a value that fails
let rows = vector(2) - 1000
* for each analysis and file, at 2 * analysis + file: the lines FS, FM, XS
* and XM, and the lines FM and XM that do not stand where the rule has one
let nfs = vector(4) - 1000
let nfm = vector(4) - 1000
let nxs = vector(4) - 1000
let nxm = vector(4) - 1000
let bad = vector(4) + 1000
* for each analysis: the lines S40 and M40 on the standard output, and
* the lines M40 that do not stand where the rule has one
let nso = vector(2) - 1000
let nmo = vector(2) - 1000
let obad = vector(2) + 1000
* while a file or the standard output is read: a line FM or M40 has been
* seen, the value of the last one, whether one is due, the time of the
* last line XS and what lies between the last two, and which file it is
let have = 0
let last = 0
let pend = 0
let txs = 0
let xgap = 0
let fi = 0
let sec = -1
let nall = 0

foreach ana 0 1
  echo "MARK $ana"
  if $ana eq 0
    tran 5n 100n 0 5n
    let const.rows[0] = length(tran1.time)
  else
    dc vin 0.05 0.95 0.1
    let const.rows[1] = length(dc1.v(a))
  end
  let r = const.rows[$ana]
  if not (r > 9.5)
    echo "ERROR: analysis $ana has $&r rows, expected 10 or more"
    quit 1
  end

* --- the two files of this analysis ---------------------------------------
  let const.fi = 0
  foreach name monitor-file-1.tmp monitor-file-2.tmp
    let at = 2 * $ana + const.fi
    let const.fi = const.fi + 1
    let const.nfs[at] = 0
    let const.nfm[at] = 0
    let const.nxs[at] = 0
    let const.nxm[at] = 0
    let const.bad[at] = 0
    let const.have = 0
    let const.pend = 0
    let const.txs = 0
    let const.xgap = 1
    let const.nall = 0
    set prevtag = "none"
    set prevtail = "none"
    set len = 0
    fopen fh $name r
    if $fh < 0
      echo "ERROR: analysis $ana: $name cannot be read: the module has not written its file"
      quit 1
    end
    while $len >= 0 and const.nall < 100000
      fread line $fh len
      let const.nall = const.nall + 1
      if $len >= 0
        strslice tag "$line" 0 2
        strslice tail "$line" 2 60
        strslice tok "$line" 5 21
        let t = $tok
        strstr pos "$line" " k="
        let p = $pos + 3
        strslice tok "$line" $&p 30
        let v = $tok
        set twin = 1
        strcmp twin "$tail" "$prevtail"
        set other = 1
        strcmp other "$tag" "FS"
        if $other eq 0
          if const.pend > 0.5
            let const.bad[at] = const.bad[at] + 1
          end
          let const.nfs[at] = const.nfs[at] + 1
          if const.have < 0.5 or abs(v - const.last) > 0
            let const.have = 1
            let const.last = v
            let const.pend = 1
          else
            let const.pend = 0
          end
        end
        set other = 1
        strcmp other "$tag" "FM"
        if $other eq 0
* the line that is due, behind the FS of its row and with its text
          let const.nfm[at] = const.nfm[at] + 1
          set front = 1
          strcmp front "$prevtag" "FS"
          if not (const.pend > 0.5 and $front eq 0 and $twin eq 0)
            let const.bad[at] = const.bad[at] + 1
          end
          let const.pend = 0
        end
        set other = 1
        strcmp other "$tag" "XS"
        if $other eq 0
          if const.nxs[at] > 0.5
            let const.xgap = t - const.txs
          end
          let const.txs = t
          let const.nxs[at] = const.nxs[at] + 1
        end
        set other = 1
        strcmp other "$tag" "XM"
        if $other eq 0
* behind the XS of its row and with its text, and in the transient only
* where the task was not with this file one step before
          let const.nxm[at] = const.nxm[at] + 1
          set front = 1
          strcmp front "$prevtag" "XS"
          if not ($front eq 0 and $twin eq 0)
            let const.bad[at] = const.bad[at] + 1
          end
          if $ana eq 0
            if not (const.xgap > 10n)
              let const.bad[at] = const.bad[at] + 1
            end
          end
        end
        set prevtag = "$tag"
        set prevtail = "$tail"
      end
    end
    fclose $fh
    if const.pend > 0.5
      let const.bad[at] = const.bad[at] + 1
    end
  end
  shell rm -f monitor-file-1.tmp monitor-file-2.tmp
end
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.nso = vector(2) * 0
let const.nmo = vector(2) * 0
let const.obad = vector(2) * 0
let const.have = 0
let const.pend = 0
let const.nall = 0
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "MARK "
  if $hit eq 0
    if const.pend > 0.5 and const.sec > -0.5 and const.sec < 1.5
      let const.obad[const.sec] = const.obad[const.sec] + 1
    end
    let const.pend = 0
    let const.have = 0
    strslice num "$line" 5 3
    let const.sec = $num
  end
  if const.sec > -0.5 and const.sec < 1.5
    strstr hit "$line" "OSDI n1: S40 k="
    if $hit eq 0
      strslice tok "$line" 15 30
      let v = $tok
      if const.pend > 0.5
        let const.obad[const.sec] = const.obad[const.sec] + 1
      end
      let const.nso[const.sec] = const.nso[const.sec] + 1
      if const.have < 0.5 or abs(v - const.last) > 0
        let const.have = 1
        let const.last = v
        let const.pend = 1
      else
        let const.pend = 0
      end
    end
    strstr hit "$line" "OSDI n1: M40 k="
    if $hit eq 0
      strslice tok "$line" 15 30
      let v = $tok
      let const.nmo[const.sec] = const.nmo[const.sec] + 1
      if not (const.pend > 0.5 and abs(v - const.last) < 1e-300)
        let const.obad[const.sec] = const.obad[const.sec] + 1
      end
      let const.pend = 0
    end
  end
end
fclose $fh

* --- what the circuit gives -------------------------------------------------
let s = 0
foreach name tran sweep
  let r = const.rows[s]
  let f1s = const.nfs[2 * s]
  let f1m = const.nfm[2 * s]
  let x1s = const.nxs[2 * s]
  let x1m = const.nxm[2 * s]
  let b1 = const.bad[2 * s]
  let f2s = const.nfs[2 * s + 1]
  let f2m = const.nfm[2 * s + 1]
  let x2s = const.nxs[2 * s + 1]
  let x2m = const.nxm[2 * s + 1]
  let b2 = const.bad[2 * s + 1]
  let so = const.nso[s]
  let mo = const.nmo[s]
  let bo = const.obad[s]
  echo "INFO: $name: $&r rows; the first file has $&f1s FS, $&f1m FM, $&x1s XS, $&x1m XM and $&b1 lines out of place, the second $&f2s FS, $&f2m FM, $&x2s XS, $&x2m XM and $&b2; the standard output $&so S40, $&mo M40 and $&bo out of place"
* the lines of $fmonitor of q, 10 in the transient and 4 in the sweep, and
* the lines of the task whose file changes, 2 and 2, and 1 and 1
  let wfm = 10 - 6 * s
  let wxm = 2 - s
  if not (abs(f1s - r) < 0.5)
    echo "ERROR: $name: the first file has $&f1s lines FS for $&r rows, expected one for each"
    quit 1
  end
  if not (abs(f1m - wfm) < 0.5)
    echo "ERROR: $name: the first file has $&f1m lines FM for $&r rows, expected $&wfm, one where q has changed"
    quit 1
  end
  if not (b1 < 0.5)
    echo "ERROR: $name: $&b1 lines FM or XM of the first file do not stand behind the line of fstrobe of their row with its text, or stand where nothing has changed, or are missing where q has changed"
    quit 1
  end
  if not (f2s < 0.5 and f2m < 0.5)
    echo "ERROR: $name: the second file has $&f2s lines FS and $&f2m FM, expected none"
    quit 1
  end
  if not (x1s > 1.5 and x2s > 1.5 and abs(x1s + x2s - r) < 0.5)
    echo "ERROR: $name: the files have $&x1s and $&x2s lines XS for $&r rows, expected two or more in each and one for each row in all"
    quit 1
  end
  if not (abs(x1m - wxm) < 0.5)
    echo "ERROR: $name: the first file has $&x1m lines XM, expected $&wxm, one each time the task comes to the file"
    quit 1
  end
  if not (abs(x2m - wxm) < 0.5)
    echo "ERROR: $name: the second file has $&x2m lines XM, expected $&wxm, one each time the task comes to the file"
    quit 1
  end
  if not (b2 < 0.5)
    echo "ERROR: $name: $&b2 lines XM of the second file do not stand behind the line of fstrobe of their row with its text, or stand where the task was with the file one step before"
    quit 1
  end
  if not (abs(so - r) < 0.5)
    echo "ERROR: $name: S40 has $&so lines on the standard output for $&r rows, expected one for each"
    quit 1
  end
  if not (abs(mo - wfm) < 0.5)
    echo "ERROR: $name: M40 has $&mo lines on the standard output for $&r rows, expected $&wfm, one where q has changed"
    quit 1
  end
  if not (bo < 0.5)
    echo "ERROR: $name: $&bo lines M40 stand where q has not changed since the last one, or are missing where it has"
    quit 1
  end
  let s = s + 1
end
if not (abs(const.nxs[2] - 5) < 0.5)
  echo "ERROR: sweep: the first file has another number of lines XS than 5, one for each point up to 0.45 V"
  quit 1
end

echo "INFO: fmonitor has written a line where q had changed and where its descriptor named another file, and none elsewhere"
quit 0
