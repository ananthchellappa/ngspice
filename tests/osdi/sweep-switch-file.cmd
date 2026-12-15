* tests/osdi: a sweep of the temperature that switches a tie in front of a table read from a file
*
* sw_ftab and sw_fname of swfile.va have a wire from the terminal a to
* the inner net n up to 340 K and 1 kOhm above it, and behind n the
* current of a $table_model() whose samples are in a file. The compiled
* module reads the file itself, in the directory that the simulator runs
* in, so this test writes its two files there and removes them. A sweep
* of the temperature asks both modules ahead what they join at each of
* its temperatures, and every point has to have the samples of the file:
* the values below are those of an analysis at each temperature alone.
* No warning is printed and no file is refused, see
* sweep-switch-file.absent.
*
* sweep-switch-file.tbl has the samples (0, 0), (1, 2) and (2, 10), and
* Sweep-Switch-File-2.tbl, which the card of mo names with its capitals,
* (0, 0), (1, 4) and (2, 10). With 0.5 V across each instance that is 1 A
* and 2 A with the wire, and (0.5 - 0.5 / 2001) / 1000 and
* (0.5 - 0.5 / 4001) / 1000 with the 1 kOhm.
*
* swfile_cur.osdi is the library of this fork's compiler, see README.
*
* Every part runs with KLU and with Sparse. A part starts without a plot
* (destroy all), so that a sweep which did not run leaves no value behind
* and the check of its values fails.

set prompt = ""
set num_threads = 1
set norefvalue
osdi swfile_cur.osdi
let c = 1
let ran = 0

foreach solver klu sparse

* A. The files are written, and the sweep goes up across 340 K: the wire
* at 27 degrees and the 1 kOhm at 77 and at 127. The wire is a branch of
* the circuit: that of nf has the current of the instance at 27 degrees
* and none above.

  shell rm -f sweep-switch-file.tbl Sweep-Switch-File-2.tbl
  echo "0 0" > sweep-switch-file.tbl
  echo "1 2" >> sweep-switch-file.tbl
  echo "2 10" >> sweep-switch-file.tbl
  echo "0 0" > Sweep-Switch-File-2.tbl
  echo "1 4" >> Sweep-Switch-File-2.tbl
  echo "2 10" >> Sweep-Switch-File-2.tbl
  destroy all
  source sweep-switch-file.cir
  option $solver
  destroy all
  dc temp 27 127 50
  let const.ran = 0
  let const.ran = length(i(vf))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: A, the three instances, $solver: dc temp 27 127 50 has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, sw_ftab, $solver: dc temp 27 127 50: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[1] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vf)[2] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: A, sw_ftab, $solver: dc temp 27 127 50: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, sw_fname, $solver: dc temp 27 127 50: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[1] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vn)[2] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: A, sw_fname, $solver: dc temp 27 127 50: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[0] - (2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, sw_fname with the file of its card, $solver: dc temp 27 127 50: expected 2 A with the wire, 0.5 V on the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[1] - ((0.5 - 0.5 / 4001) / 1000)) + abs(i(vo)[2] - ((0.5 - 0.5 / 4001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: A, sw_fname with the file of its card, $solver: dc temp 27 127 50: expected (0.5 - 0.5 / 4001) / 1000 A with the 1 kOhm in front of the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(nf#tie:a:n)[0] - (1)) + abs(i(nf#tie:a:n)[1]) + abs(i(nf#tie:a:n)[2])
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, the wire of sw_ftab, $solver: dc temp 27 127 50: expected 1 A in the wire up to 340 K and none above (off by $&const.c)"
    quit 1
  end

* B. Down, behind the sweep upwards.

  destroy all
  dc temp 127 27 -50
  let const.ran = 0
  let const.ran = length(i(vf))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: B, the three instances, $solver: dc temp 127 27 -50, behind the sweep upwards has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[2] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, sw_ftab, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[0] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vf)[1] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: B, sw_ftab, $solver: dc temp 127 27 -50, behind the sweep upwards: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[2] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, sw_fname, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[0] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vn)[1] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: B, sw_fname, $solver: dc temp 127 27 -50, behind the sweep upwards: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[2] - (2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, sw_fname with the file of its card, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 2 A with the wire, 0.5 V on the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[0] - ((0.5 - 0.5 / 4001) / 1000)) + abs(i(vo)[1] - ((0.5 - 0.5 / 4001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: B, sw_fname with the file of its card, $solver: dc temp 127 27 -50, behind the sweep upwards: expected (0.5 - 0.5 / 4001) / 1000 A with the 1 kOhm in front of the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(nf#tie:a:n)[2] - (1)) + abs(i(nf#tie:a:n)[0]) + abs(i(nf#tie:a:n)[1])
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, the wire of sw_ftab, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 1 A in the wire up to 340 K and none above (off by $&const.c)"
    quit 1
  end

* C. A sweep that stays below 340 K: the modules are asked ahead as in
* A, and no pair of nodes switches.

  destroy all
  dc temp 0 50 25
  let const.ran = 0
  let const.ran = length(i(vf))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: C, the three instances, $solver: dc temp 0 50 25, all of it below 340 K has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[0] - (1)) + abs(i(vf)[1] - (1)) + abs(i(vf)[2] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, sw_ftab, $solver: dc temp 0 50 25, all of it below 340 K: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[0] - (1)) + abs(i(vn)[1] - (1)) + abs(i(vn)[2] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, sw_fname, $solver: dc temp 0 50 25, all of it below 340 K: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[0] - (2)) + abs(i(vo)[1] - (2)) + abs(i(vo)[2] - (2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, sw_fname with the file of its card, $solver: dc temp 0 50 25, all of it below 340 K: expected 2 A with the wire, 0.5 V on the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end

* D. An analysis at 127 and one at 27 degrees, behind the sweeps.

  option temp=127
  destroy all
  op
  let const.ran = 0
  let const.ran = length(i(vf))
  if not (abs(const.ran - 1) < 0.5)
    print all
    echo "ERROR: D, the three instances, $solver: op at 127 degrees, behind the sweeps has $&const.ran points, expected 1"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[0] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: D, sw_ftab, $solver: op at 127 degrees, behind the sweeps: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[0] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: D, sw_fname, $solver: op at 127 degrees, behind the sweeps: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[0] - ((0.5 - 0.5 / 4001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: D, sw_fname with the file of its card, $solver: op at 127 degrees, behind the sweeps: expected (0.5 - 0.5 / 4001) / 1000 A with the 1 kOhm in front of the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end

  option temp=27
  destroy all
  op
  let const.ran = 0
  let const.ran = length(i(vf))
  if not (abs(const.ran - 1) < 0.5)
    print all
    echo "ERROR: D, the three instances, $solver: op at 27 degrees, behind the sweeps has $&const.ran points, expected 1"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, sw_ftab, $solver: op at 27 degrees, behind the sweeps: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, sw_fname, $solver: op at 27 degrees, behind the sweeps: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[0] - (2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, sw_fname with the file of its card, $solver: op at 27 degrees, behind the sweeps: expected 2 A with the wire, 0.5 V on the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end

* E. The first file gets the sample (1, 6) in place of (1, 2), and the
* sweep that follows has it: 3 A with the wire. The instance that reads
* the other file has what it had.

  echo "0 0" > sweep-switch-file.tbl
  echo "1 6" >> sweep-switch-file.tbl
  echo "2 10" >> sweep-switch-file.tbl
  destroy all
  dc temp 27 127 50
  let const.ran = 0
  let const.ran = length(i(vf))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: E, the three instances, $solver: dc temp 27 127 50, behind a change of the file has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[0] - (3))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, sw_ftab, $solver: dc temp 27 127 50, behind a change of the file: expected 3 A with the wire, 0.5 V on the table of sweep-switch-file.tbl with (1, 6) (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[1] - ((0.5 - 0.5 / 6001) / 1000)) + abs(i(vf)[2] - ((0.5 - 0.5 / 6001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: E, sw_ftab, $solver: dc temp 27 127 50, behind a change of the file: expected (0.5 - 0.5 / 6001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl with (1, 6) (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[0] - (3))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, sw_fname, $solver: dc temp 27 127 50, behind a change of the file: expected 3 A with the wire, 0.5 V on the table of sweep-switch-file.tbl with (1, 6) (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[1] - ((0.5 - 0.5 / 6001) / 1000)) + abs(i(vn)[2] - ((0.5 - 0.5 / 6001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: E, sw_fname, $solver: dc temp 27 127 50, behind a change of the file: expected (0.5 - 0.5 / 6001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl with (1, 6) (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[0] - (2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, sw_fname with the file of its card, $solver: dc temp 27 127 50, behind a change of the file: expected 2 A with the wire, 0.5 V on the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[1] - ((0.5 - 0.5 / 4001) / 1000)) + abs(i(vo)[2] - ((0.5 - 0.5 / 4001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: E, sw_fname with the file of its card, $solver: dc temp 27 127 50, behind a change of the file: expected (0.5 - 0.5 / 4001) / 1000 A with the 1 kOhm in front of the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end

* F. The file as it was, and the sweep as in A.

  echo "0 0" > sweep-switch-file.tbl
  echo "1 2" >> sweep-switch-file.tbl
  echo "2 10" >> sweep-switch-file.tbl
  destroy all
  dc temp 27 127 50
  let const.ran = 0
  let const.ran = length(i(vf))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: F, the three instances, $solver: dc temp 27 127 50, with the file as it was has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: F, sw_ftab, $solver: dc temp 27 127 50, with the file as it was: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vf)[1] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vf)[2] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: F, sw_ftab, $solver: dc temp 27 127 50, with the file as it was: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: F, sw_fname, $solver: dc temp 27 127 50, with the file as it was: expected 1 A with the wire, 0.5 V on the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vn)[1] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vn)[2] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: F, sw_fname, $solver: dc temp 27 127 50, with the file as it was: expected (0.5 - 0.5 / 2001) / 1000 A with the 1 kOhm in front of the table of sweep-switch-file.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[0] - (2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: F, sw_fname with the file of its card, $solver: dc temp 27 127 50, with the file as it was: expected 2 A with the wire, 0.5 V on the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vo)[1] - ((0.5 - 0.5 / 4001) / 1000)) + abs(i(vo)[2] - ((0.5 - 0.5 / 4001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: F, sw_fname with the file of its card, $solver: dc temp 27 127 50, with the file as it was: expected (0.5 - 0.5 / 4001) / 1000 A with the 1 kOhm in front of the table of Sweep-Switch-File-2.tbl (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(nf#tie:a:n)[0] - (1)) + abs(i(nf#tie:a:n)[1]) + abs(i(nf#tie:a:n)[2])
  if not (const.c < 1e-9)
    print all
    echo "ERROR: F, the wire of sw_ftab, $solver: dc temp 27 127 50, with the file as it was: expected 1 A in the wire up to 340 K and none above (off by $&const.c)"
    quit 1
  end

  remcirc

end

shell rm -f sweep-switch-file.tbl Sweep-Switch-File-2.tbl

quit 0
