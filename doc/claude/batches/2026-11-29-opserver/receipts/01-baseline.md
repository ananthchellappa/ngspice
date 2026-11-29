# Receipt 01: baseline before the work

Tree: `ver_54` at `82dcfe84e` (equal to `ver_53`), worktree
`/home/analog/dev/ngspice-ver_54`.

```
./autogen.sh                                            rc 0
../configure --prefix=$PWD/stage --with-readline=yes \
             --enable-pss --enable-cider                rc 0
make -j16                                               rc 0
make install                                            rc 0
env -u DISPLAY make -k check                            rc 2
xvfb-run -a make -C tests/regression/pipe -k check      rc 2
```

`build-ver_54/claude-check-00-baseline.log`: **451 `PASS:` lines, 33
`FAIL:` lines.** All 33 are in `tests/regression/pipe`: with `DISPLAY` unset
`ngspice -p` ends in a segmentation fault, which is the first finding of the
request (F1a). `claude-check-00-baseline-pipe-xvfb.log`: 32 PASS, 1 FAIL
(`resource-keyword-case.cmd`). 451 + 32 = 483 PASS and 1 FAIL, the state the
last commit of `ver_53` names.

## The request's own script

`NGSPICE=build-ver_54/src/ngspice /home/analog/ngreq_opserver/repro/repro.sh`
on this build gave every verdict of the request's `expected_today.txt`,
which is a run on a copy of the `ver_53` binary: 18 REPRODUCED, 2 NOT
REPRODUCED (F4b and F4c, the request itself withdraws them), no FIXED.
