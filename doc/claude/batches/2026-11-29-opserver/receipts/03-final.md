# Receipt 03: final state

Tree: `ver_54` at `a1e976e60`, the last commit that changes code.

## make check

`env -u DISPLAY make -k check` in `build-ver_54`,
`claude-check-final4.log`: **500 PASS, 1 FAIL**,
`resource-keyword-case.cmd`, which fails at the baseline as well (there
under a virtual X server, since nothing in its directory ran without one).

| directory | baseline PASS | now PASS |
| --- | --- | --- |
| tests/regression/pipe, `DISPLAY` unset | 0 | 32 |
| tests/regression/pipeserver (new) | - | 8 |
| tests/regression/opserver (new) | - | 9 |
| every other directory | unchanged | unchanged |

The same run at `bdf5a4a22`, one commit earlier, `claude-check-final.log`:
500 PASS, 1 FAIL; and there `xvfb-run -a make -C tests/regression/pipe -k
check`: 32 PASS, 1 FAIL, as at the baseline.

`tests/lint`: `identity lint: 264 comparisons, baseline matches`, both
specs pass; `tests/lint/identity.baseline` has no change in this batch.

## The request's own script

`/home/analog/ngreq_opserver/repro/repro.sh` on the final binary;
`repro/expected_ver54.txt` in the copy of the request is that run. The
script was changed where a name or an option differs (the response lists
the changes); the `ver_53` binary still gives every verdict of
`expected_today.txt`.

| verdict | lines |
| --- | --- |
| FIXED | F1a, F1b, F1g, F1e, F2, F3a, F5a, F5b, F5c, F6, F6b, F7, F9 |
| REPRODUCED, as intended | F1c (batch mode holds its output back), F1d (the old work-around still works), F1f (`-s` is one-shot), F3b (`listing`), F4a (`show` rounds), F8 (no goal seek) |
| NOT REPRODUCED, as in the request | F4b, F4c |

F3a on this machine: the `.lib` deck 2.5 to 2.7 s and 330 MB; the saved
deck 0.01 to 0.02 s and 20 to 21 MB, with the 65 values identical at
L = 0.15 and at L = 0.2 after a reset.

## By hand (not in make check)

All in `ngspice --pipe-server` with no controlling terminal and no
`DISPLAY` unless batch mode is named, and all on the final code.

1. **The interrupt of an operating point.** The 20 mA deck of the request
   without its `.option opvmax`, loaded with `source`; `op`, `print v(d)`
   and `endreply OP1` sent together; `SIGINT` 2 s later. The line `OP1
   status=fail errors=2` (the `op`, and the `print` that has nothing to
   print) arrived within 10 ms of the signal. Then `alter id = 1e-5`, `op`,
   `print`, `endreply`: answered in 1 ms with `v(d) = 9.000008e-01`,
   `status=ok`. Exit status 0 at the end of the input.
2. **An interrupt between two commands.** Five `SIGINT` to an idle server,
   then two commands: both answered, nothing on the standard error, exit
   status 0.
3. **A numparam error in a reset.** `alterparam pr=nosuchparam+1`, `reset`:
   `status=fail errors=1`; `op` of the circuit that stayed gives the value
   from before; `alterparam pr=1k`, `reset`, `op` give the new one; `listing
   param` shows `pr = 1000`.
4. **Terminal probes of stb through a saved deck.** A deck with `stb r1:1`
   in an `if 0` block: after `savedeck`, `remcirc`, `loaddeck` the probe is
   inserted again (`v(r1#stb1)` is there), and again after a `reset` of the
   loaded deck. (In batch mode.)
5. **Another binary.** A copy of the binary refuses the saved deck of the
   original: `it was written by another build of ngspice`. The original
   loads it.
6. **`plot` in the server.** `Can't open viewport for graphics.` on the
   standard error, the server serves on; `hardcopy` writes its file.

## Shared library

`build-ver_54-shared`, `../configure --prefix=$PWD/stage --with-ngshared
--enable-pss --enable-cider`, and a small C client of `libngspice`. Three
rounds; each round: `ngSpice_Init`, a deck with four model bins inside a
subcircuit by `ngSpice_Circ`, `op`; `alterparam` to a length that no bin
covers and `reset` (it fails, `endreply` says `fail errors=1`, the message
of `reset` is there); `op` of the circuit that stayed, one circuit in
`setcirc`; `alterparam` to another bin, `reset`, `op`; `savedeck`,
`remcirc`, `loaddeck`, `op`; `alterparam`, `reset` on the loaded deck; a
`loaddeck` of a file that is not there (counted); `ngSpice_Reset`. Checked
each time: the bin that `showmod` names and the line of `endreply`.
**45 of 45 checks pass.**
