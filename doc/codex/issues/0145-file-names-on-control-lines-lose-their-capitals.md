# Issue: The Name of a File on a Control Line Loses Its Capitals

## Status

Resolved on 2027-01-01 on branch `ver_55`, on top of commit `21bdfa55c`.
Test: `tests/regression/misc/file-name-case.cir`. Whole suite: 982 PASS and the
one known FAIL (`resource-keyword-case.cmd`), and `identity.lint`, which asked
for a marker on a new comparison and passes with it.

Reported by the xschem session for `meas`. The distribution's ngspice does
the same, so the fault is older than this fork.

## Summary

    meas tran pk MAX vb >> /abs/path/dirA/out.txt

in a `.control` section prints "No such file or directory" and the row is
lost, although `dirA` exists. `echo done >> /abs/path/dirA/out.txt` beside
it writes the file.

## Impact

Any file whose path has a capital letter, in the default case mode
(`fold`), on a line of a `.control` section, of a command file or behind
`*#`. Where no directory has a capital, the file is written under a lower
cased name without a message. Lines typed at the prompt or sent to
`ngspice -p` do not pass the reader and were never affected.

Measured to be affected: a redirection of `meas`, `rusage`, `display` and
`listing`, as of every command outside a short list; the file argument of
`fopen`, `mdump`, `mrdump`, `wrnodev`, `savedeck`, `hardcopy`, `run` and
`altermod ... file=`.

## Root Cause

`inp_readall()`'s line loop in `src/frontend/inpcom.c` lower cases each
line. It leaves alone the lines of some commands (`write`, `echo`,
`source`, ...) and what follows a `>` of `print`, `eprint`, `eprvcd` and
`asciiplot`. The redirection itself is made for every command, in
`cp_redirect()`.

## Resolution

- `keep_file_names()` goes over a control line after it was lower cased and
  puts back, from the copy the reader keeps, the word behind a redirection
  sign of any command, and the file argument of `run`, `edit`, `hardcopy`,
  `gnuplot`, `pyplot`, `savedeck`, `snsave`, `snload`, `wrs2p`, `wrnodev`,
  `mdump`, `mrdump`, `sndparam`, `aspice`, `rspice`, `use`, `fopen` and
  `altermod ... file`. In `if`, `while`, `let`, `define`, `stop` and the
  other words for which `>` compares, nothing is put back.
- A `pre_` in front of a command no longer hides it from the list of lines
  that are left alone; only `pre_osdi` was on it.
- `set Dir=x` makes the variable `dir`, so `meas ... > $Dir/out` worked as
  long as the whole line was lower cased. `vareval()` now looks a name that
  nothing answers to up in lower case, in `fold` only. `print ... > $Dir/out`
  and `echo $Dir`, which failed before, work by the same rule. A variable
  that `setcs` made is found under its own spelling.
- The first word of `pyplot` is a file or a vector. `com_pyplot()` takes it
  for a vector if its lower case spelling names one.
- The message of an output file that cannot be opened now names the file:
  `cp_redirect()` had freed the name before it printed it.

## Left as it was

- A redirection that cannot be opened does not change the exit status of a
  batch run. It is counted as an error of a command, which `endreply`
  reports.
- `set name = Value` lower cases the value; `setcs` keeps it.
