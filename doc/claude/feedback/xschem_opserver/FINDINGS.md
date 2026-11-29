# Feature requests for the ngspice fork: one resident ngspice behind xschem's OP Analyzer

| # | Request | Today on ngspice_v53 (measured) | What we ask for | How xschem detects it |
|---|---------|---------------------------------|-----------------|-----------------------|
| 1 | A server mode on plain pipes | `ngspice -p` with no terminal and no DISPLAY dies at start with a segmentation fault (rc 139). Batch mode holds its output back until it exits. A reply carries no pass/fail status. | `-p` that runs on pipes alone, without prompt, echo or history file, and a command `endreply <token>` that prints `<token> status=ok errors=0` or `<token> status=fail errors=<n>`. | variable `server_version` |
| 2 | A `reset` that fails must not destroy the circuit | `alterparam pl=0.1`, `reset`: the circuit is gone, `alterparam` answers "No internal deck available", and only a fresh `source` (about 3 s) brings it back. | After a failed `reset`, `alterparam` and `reset` still work; better, the old circuit stays loaded. | variable `safereset_version` |
| 3 | Save and reload the pruned deck | The `.lib` line costs 2.6 to 3.6 s and 332 MB for one transistor. Six hand-picked includes give the same 65 values in 0.05 to 0.07 s and 24 MB. `listing logical` cannot be loaded back. | `savedeck <file>` and `loaddeck <file>`. | variable `savedeck_version` |
| 4 | All operating-point values of one device, full precision, one command | **Already possible on all three builds:** `set numdgt=16` and `print @dev[all]` give 89 values with 17 digits; `set csnumprec=17` does the same for `$&vector`. Only `show` rounds. | Nothing new. Please keep both working (a regression test). | no variable needed |
| 5 | `alter` of W or L on a binned device | The old model bin is kept: L 0.15 to 1.0 gives id -25.47 % and gds -41.89 %. stderr says "Error: no model available", but L is changed anyway and the next `op` succeeds. | Choose the right bin under `.option scale`, or refuse and leave the device unchanged. | variable `rebin_version` |

Four smaller items (6 to 9) are listed briefly after request 5.

## Context

xschem has an "OP Analyzer" window in its first prototype. After a simulation the
user picks one transistor, and the window solves that one device's operating point
again each time the user changes W, L, nf, mult, a bias voltage or a forced
current. To make a mouse-wheel step feel immediate, xschem keeps one ngspice
process running and sends it short command scripts. A hands-on trial showed that
this works: one resident ngspice answers a bias step in 0.2 to 0.75 ms and a
geometry step (`alterparam`, `reset`, `op`) in about 8 ms, where a fresh batch run
takes 2.6 to 2.9 s. The window is built on the work-arounds described below and
runs on today's binaries; the requests are the places where ngspice itself was in
the way.

Everything under "Today" was measured again for this hand-off on 2026-11-29 with
`/home/analog/opx_spike/bin/ngspice_v53`, a byte-identical copy (md5
`38e300064ec88c249a043480a0e9e4c2`) of the fork's `build-ver_53/src/ngspice`
(banner `ngspice-46+`, Creation Date `Thu Nov 19 07:29:19 UTC 2026`). The device
is one sky130 `nfet_01v8`, W = 1, L = 0.15, nf = 1, VGS = VDS = 0.9 V, VBS = 0,
27 °C, tt corner unless a section says otherwise.

`repro/repro.sh` runs every check and prints one line per check. The names in
brackets below (F1a, F2, ...) are the names of those lines;
`repro/expected_today.txt` is one run. Where a request needs new syntax,
`repro.sh` tries the syntax proposed here only if the binary sets the capability
variable proposed here. If you choose other names, say so in `RESPONSE.md` and
change the script.

The pointers into the source ("by reading") come from reading the fork's working
tree as it stood on 2026-11-29 (HEAD `82dcfe84e`). Nothing was built or run there,
and none of these readings was confirmed with a debugger.

---

## 1. A server mode on plain pipes

**What we need and why.** xschem must start ngspice as a child process with only
pipes attached, from a session that may have neither a terminal nor a display (a
test run, a detached session), send it commands for hours, and know for every
request where the answer ends and whether it worked.

**Today.**

*Pipe mode cannot start without a terminal (F1a).* Standard input and output on
pipes, no controlling terminal (`setsid` removes it), no DISPLAY:

```
printf 'echo HELLO-PIPE\nquit\n' | env -u DISPLAY setsid -w ngspice -p ; echo "rc=$?"
```
```
ERROR: (external)  no graphics interface;
 please check if X-server is running,
 or ngspice is compiled properly (see INSTALL)
rc=139          (segmentation fault, 0 bytes on stdout; the same on ngspice_v50 and ngspice_v52)
```

By reading: `test_background()` (frontend/signal_handler.c) sets `cp_background`
when `/dev/tty` cannot be opened, and `app_rl_readlines()` (main.c) then calls
`app_event_func()`, which calls `X11_Input()` although X11 was never set up.

*With a pseudo-terminal the same command works, but it is a terminal session
(F1b).* `repro/f1_pty_probe.py` gives the process a pseudo-terminal as controlling
terminal and nothing else. It then answers, but the command comes back behind a
prompt (`ngspice 1 -> echo HELLO-PIPE`) and a readline history file is written
into HOME. It does end cleanly when its input is closed.

*Batch mode holds its output back (F1c).* Our work-around is a batch-mode process
whose `.control` section is `while 1` / `source cmd.fifo` / `end`
(`repro/f1_server_boot.spice`); each request is a script written to that named
pipe. Started as `ngspice -b f1_server_boot.spice` with stdout on a pipe, and sent
`echo HELLO-FROM-SERVER`: 0 bytes are on the pipe 2 s after the request has run,
and all 166 bytes arrive only when the process quits. With `stdbuf -oL` in front
the reply is there at once (F1d). On this machine `stdbuf` (uutils coreutils
0.10.0) also leaves an empty `.tmpXXXXXX` folder in TMPDIR at every call.

*A reply carries no status (F1e).* The host has to end each request with its own
`echo <marker>`. After the request `alter vnothere = 1` / `echo F1E-MARK`, stdout
carries only `F1E-MARK`; the failure is one line on stderr,
`Error: no such device or model name vnothere`, which is on a second pipe with no
order relative to stdout. Only analyses leave a status (`sim_status`).

*The `-s` flag is not a server (F1f).* `ngspice -s < f1_divider.spice` reads one
deck from standard input, runs it once, writes 619 bytes of raw data to stdout
and exits with rc 0. It takes no commands.

**What we would like instead.**

1. `ngspice -p` works with standard input and output on pipes whether or not the
   process has a controlling terminal or a DISPLAY. When standard input is not a
   terminal it reads plain lines: no readline, so no prompt, no echo of the
   command, no history file, and no X11 polling. It ends when its input is closed
   or on `quit`. If changing `-p` is unwelcome, the same behaviour under a new
   flag (for example `--serve`) suits us equally.
2. Every line of an answer is on the pipe as soon as it is printed (pipe mode
   already asks for line buffering in `main`).
3. A new command `endreply <token>` prints exactly one line on stdout and flushes:

   ```
   <token> status=ok errors=0
   <token> status=fail errors=2
   ```

   `errors` counts the commands since the previous `endreply` that did not do
   their work: an unknown command, an `alter`, `alterparam`, `reset` or `source`
   that reported an error, and an analysis that did not complete (what
   `sim_status` records today). The count restarts at each `endreply`.

With that, xschem opens `|ngspice -p` and writes commands to it; the named pipe,
the boot deck, the guard process that stops an orphaned ngspice, and `stdbuf` all
go away.

**How xschem would detect it.** A variable `server_version` (1 for the behaviour
above), set where `probe_version` is set today (`ft_cpinit`, frontend/cpitf.c).
xschem runs `ngspice -b repro/capabilities.spice` once per binary and reads the
lines that start with `CAP`; the trial measured 0.011 to 0.013 s for a process
start with no deck. On a binary without the variable xschem keeps today's
work-around: `stdbuf -oL ngspice -b`, the named pipe, its own `echo` marker, and
stderr read for errors.

---

## 2. A `reset` that fails must not destroy the loaded circuit

**What we need and why.** A geometry change is `alterparam`, `reset`, `op`. One
wheel step too far puts L outside every model bin, and the user's next step back
must simply work.

**Today (F2).** `repro/f2_reset_bad_bin.spice` loads `repro/f2_device.spice` (the
device with L, W, nf and mult as deck parameters `pl`, `pw`, `pnf`, `pmult`) and
then runs:

```
op                    -> id = 3.200417e-05
alterparam pl=0.1
reset                 -> could not find a valid modelname
alterparam pl=0.15    -> Error: No internal deck available
                             Command 'alterparam' ignored
reset                 -> could not find a valid modelname      (it re-reads the L = 0.1 line)
op                    -> Error: circuit not parsed.
print @m.xm1.msky130_fd_pr__nfet_01v8[id]
                      -> Error: no such device or model name m.xm1.msky130_fd_pr__nfet_01v8
source f2_device.spice
op                    -> id = 3.200417e-05                     (the whole library was read again)
```

Command: `ngspice -b f2_reset_bad_bin.spice`, run in a folder that holds both
decks. The process stays alive, but nothing short of a fresh `source` brings the
circuit back. xschem's window starts a new ngspice in this case.

One more thing seen while building the window, not in `repro.sh`: after the failed
`reset`, `print v(d)` still answers with the value of the operating point before
it, because the old plot is still there. The window now sends `destroy all` before
every `op` so that a failed solve cannot be read as a solved one.

By reading: `com_rset` (frontend/runcoms2.c) calls `com_remcirc`, which frees the
circuit and keeps its stored deck in `recent_deck`, and then `inp_source_recent`.
When the new parse fails, the new circuit has no `ci_mcdeck`, and that is what
`com_alterparam` (frontend/inp.c) tests before it prints "No internal deck
available". The text still exists: the second `reset` above read it again.

**What we would like instead.**

- At least: after a `reset` that failed, `alterparam pl=0.15` followed by `reset`
  rebuilds the circuit from the stored deck, with no file read.
- Better: `reset` builds the new circuit first and, if that fails, leaves the
  previous circuit loaded and solvable, prints one error line, and counts as a
  failed command for `endreply`.

**How xschem would detect it.** A variable `safereset_version`. Without it xschem
starts ngspice again after every failed `reset`.

---

## 3. A way to save and reload the pruned deck

**What we need and why.** The first use of a device type in a corner pays for the
whole PDK: almost all of the load time and memory goes into models this one
transistor never uses. ngspice already prunes the deck in memory, which is why
`reset` is fast; we would like to keep that pruned deck on disk between sessions.

**Today.**

*The cost (F3a).* `repro/f3_full_library.spice` uses the `.lib` line;
`repro/f3_pruned_includes.spice` replaces it with five `.param` lines and six
`.include` lines found by reading this PDK by hand. Both solve the operating
point, print 65 values, change L to 0.2 with `alterparam` and `reset`, and print
the 65 values again. Command: `/usr/bin/time -f '%e %M' ngspice -b <deck>`.

| deck | whole run | largest resident size |
|------|-----------|-----------------------|
| `.lib` line | 2.58 to 3.60 s | 332 MB |
| six pruned includes | 0.05 to 0.07 s | 24 MB |

All 65 values are identical between the two decks, at L = 0.15 and at L = 0.2. The
spread of the first row follows the other load on the machine; `repro.sh` prints
one run. The trial measured the load alone: 2.91 s and 330 MB against 0.054 s and
24 MB, and 6.3 to 8.9 ms for `alterparam` plus `reset` on the stored deck.

*The stored deck cannot be written out in a form that loads (F3b).*
`repro/f3_listing.spice` runs `listing logical > f3_listing_logical.txt`: 2022
lines, with the one subcircuit and its 48 model cards. With the line numbers
removed and run as a deck it fails:

```
Error: unknown subckt: xm1 d g 0 b sky130_fd_pr__nfet_01v8 {pmult} {pl} {pw} {pnf} {int((pnf+1)/2)*pw/pnf*0.29} ...
    in line no. 2008 from file f3_reload.spice
```

The listing shows the X line with its parameters as a positional list
(`{pmult} {pl} {pw} ...`) where the deck has `L={pl} W={pw} ...`. We did not look
further into why the reader rejects it.

**What we would like instead.** Two commands:

- `savedeck <file>` writes the stored deck of the current circuit, that is, the
  text `reset` expands again: every `.include` and `.lib` already merged, unused
  subcircuits and models already dropped, parameters and brace expressions not
  yet evaluated.
- `loaddeck <file>` makes such a file the current circuit by the path `reset`
  takes, with no search for includes and no pruning pass. Afterwards `alterparam`,
  `reset` and `op` behave as they do on the original.

Both print nothing when they succeed. The acceptance test is in the folder:
`repro/f3_accept_savedeck.spice`, then `repro/f3_accept_loaddeck.spice`, must give
the same 65 values at L = 0.15 and at L = 0.2 as the `.lib` deck (these two decks
cannot run on today's binaries). It would also help if the saved file began with
comment lines naming every file that was read, with size and modification time,
so that xschem can tell when the copy is stale. Any equivalent is as good, for
example a form of `listing` that `source` accepts.

**How xschem would detect it.** A variable `savedeck_version`. Without it the
first use of each device type and corner costs about 3 s once per session, and
xschem shows a "loading the models" notice.

---

## 4. All operating-point values of one device in one command, at full precision

**What we need and why.** The window shows some sixty values of the device after
every step and will feed some of them to a solver, so it needs all of them in one
cheap request with every digit.

**Today: this is already possible, and we withdraw most of this request.** The
trial read values with `show` (rounded) or with `print` and one name per value,
and it found `$&vector` substitution limited to 6 digits. Measuring again for this
hand-off showed two things that the trial had missed. Deck:
`repro/f4_read_values.spice`, command `ngspice -b f4_read_values.spice`.

*`show` is rounded and cuts names (F4a), as the trial said:*

```
     device m.xm1.msky130_fd_pr__          (the name is cut to 20 characters)
         id           3.20042e-05          (6 digits; print gives 3.200417e-05 by default)
```

*One command already prints everything at full precision (F4b, not reproduced as a
gap).* After `set numdgt=16`:

```
print @m.xm1.msky130_fd_pr__nfet_01v8[all]
@m.xm1.msky130_fd_pr__nfet_01v8[l] = 1.4999999999999999e-07
@m.xm1.msky130_fd_pr__nfet_01v8[w] = 9.9999999999999995e-07
...                                        (89 lines, nothing on stderr)
@m.xm1.msky130_fd_pr__nfet_01v8[id] = 3.2004169236760802e-05
```

The 65 values that the same deck prints by name are identical, line for line. It
works the same on ngspice_v50 and ngspice_v52. Measured by hand, outside
`repro.sh`: 200 repeats of this `print` into `/dev/null` took 0.09 to 0.10 ms each.

*`$&vector` has a precision setting (F4c, not reproduced as an obstacle).*
`let lnew = 0.123456789012345678` and `echo $&lnew` print `0.123457`; after
`set csnumprec=17` they print `0.12345678901234571` (by reading: `cp_varwl`,
frontend/variable.c). `numdgt` does not change this, which is what misled the trial.

**What we would like instead.** No new command. We ask only that both keep
working: a regression test in the fork for `print @dev[all]` on a transistor
inside a subcircuit, and for `csnumprec`, would settle it. This was checked for the
`nfet_01v8` only; we have not looked at what `[all]` prints for other device types.

**How xschem would detect it.** No variable is needed. xschem can count the lines
that the first `print @dev[all]` returns and fall back to naming each value, which
is what the first prototype does.

---

## 5. `alter` of W or L on a binned device

**What we need and why.** `alter` on the transistor is the obvious fast way to
change W or L, and on a PDK device it returns wrong numbers with nothing in the
result to show it. xschem uses `alterparam` and `reset`, which are exact, so this
request removes a trap rather than unblocking the window.

**Today.** `repro/f5_alter_tt.spice` holds four copies of the device on the same
three sources. Two are parsed at the starting size and then changed with `alter`;
two are parsed at the target size. (The library sets `.option scale=1u`, so
`alter` takes micrometres.) Command: `ngspice -b f5_alter_tt.spice`.

*L across bins (F5a):* `alter @m.xlalt.msky130_fd_pr__nfet_01v8[l] = 1`

| | id | gds | model bin |
|---|---|---|---|
| parsed at L = 0.15, altered to 1.0 | 8.159823e-06 | 4.815809e-07 | `nshort_model.32` (the old one) |
| parsed at L = 1.0 | 1.094908e-05 | 8.288060e-07 | `nshort_model.28` |
| difference | -25.47 % | -41.89 % | |

stderr carries `Error: no model available for w=  1.0000000e-06 l=  1.0000000e+00.`
The width in that message is in metres and the length in micrometres. After the
message L is changed all the same (`[l]` reads 1.000000e-06), `alter` gives no
other sign of failure, and the next `op` succeeds. The only other trace is a BSIM4
parameter warning for the old bin (`Warning: Nfactor = -4.36325 is negative.`).

By reading: `com_alter_common` (frontend/device.c) calls `if_set_binned_model`,
which takes the unchanged dimension from the device, already scaled, and the new
one as typed. `INPgetModBin` then finds no bin, `if_setparam_model`
(frontend/spiceif.c) prints the error and returns, and `com_alter_common` goes on
to `if_setparam`.

*W inside one bin (F5b):* W 1 to 2, with `ad`, `as`, `pd`, `ps`, `nrd`, `nrs`
altered to the values of a W = 2 device as well. Both devices use bin 32, and still
id is -0.49 % and gds -0.27 % off. The PDK's model cards take `rsh = {swx_nrds}`
from a subcircuit parameter `swx_nrds = {89.1*nf/w+443.5}`; that expression was
evaluated when the deck was loaded and `alter` does not evaluate it again. stderr:
`Error: no model available for w=  2.0000000e+00 l=  1.5000000e-07.`

*L inside one bin in the slow corner (F5c):* `repro/f5_alter_ss.spice`, L 0.15 to
0.17, both devices in bin 32: id -2.20 %, gds -1.43 %. The corner shifts the
threshold by an expression of L; the altered device still has `delvto` =
3.533594e-02 where the parsed one has 3.299475e-02.

**What we would like instead.**

1. Under `.option scale`, give the bin search both dimensions in the same unit, so
   that `alter` of `w` or `l` finds the right bin.
2. When no bin fits, refuse: leave the device as it was, print the error, and
   count as a failed command for `endreply`. Today the error is printed and the
   change is made anyway.
3. `alter` cannot follow expressions (cases F5b and F5c). When the altered device
   came out of a subcircuit, print one warning line that says so and names
   `alterparam` with `reset` as the exact way.

**How xschem would detect it.** A variable `rebin_version` (1 when points 1 and 2
hold). xschem's own use of it is small, because the window stays with
`alterparam` and `reset` on every binary.

---

## Lower priority

**6. A forced current the device cannot carry: reported as a success (F6), or an
`op` that does not end (F6b).**

`repro/f6_forced_current.spice` forces a drain current and lets an ideal amplifier
drive the gate until the drain sits at 0.1 V. At 10 uA it solves normally (v(g) =
0.853 V). At 1 mA, which this device cannot carry at that drain voltage, `op` ends
with `Note: Source stepping completed`, `sim_status` is 0, and the solution is
`v(d) = 9.999838e+08`, `v(g) = 9.999838e+14`, id = 1.577694e-08. stderr does carry
two "gmin stepping failed" warnings, but nothing says that the result is unusable.

`repro/f6b_forced_current_no_end.spice` is the same arrangement with 20 mA at a
drain voltage of 0.9 V. Here `op` does not end: stderr reads `Warning: source
stepping failed`, then `Note: Transient op started`, and the process was still
running when `repro.sh` stopped it after 20 s. Inside the window's resident
process the same request was still unanswered after 20 s. A wheel turned too far
is enough to ask for such a current, so xschem now limits both of its sources (the
forced current backs off when the drain is tens of volts away, and the amplifier
cannot move the gate further than a few tens of volts), gives every request a
deadline, and starts a new ngspice when one is missed.

We would like `op` to report a failure in the first case, for example through an
option such as `opvmax=<volts>` (off by default) that rejects a solution with a
node voltage beyond it and sets `sim_status`, and to give up within a bound in the
second. A variable `opvmax_version` would announce the first.

**7. `circbyline` turns file names to lower case (F7).** A circuit sent line by
line with `circbyline .include MixedCase/f7_divider.inc`
(`repro/f7_circbyline_mixed.spice`) fails with `Error: Could not find include file
mixedcase/f7_divider.inc`, and in batch mode that ends the process (rc 1). The same
deck with an all-lower-case folder loads. `source` of a file keeps the case of
`.include` and `.lib` paths. On ngspice_v53 the same deck loads when started with
`-D casemode=preserve`. We would like `circbyline` to keep the case of file names
in every mode. xschem needs no variable for this: it writes the deck to a file
and uses `source`.

**8. A native goal seek for one unknown (F8).** This is a convenience only.
`repro/f8_goal_seek.spice` finds the L at which vdsat = 0.15 V at 10 uA with a
secant loop written in the control language, each step being `alterparam`,
`reset`, `op`: L = 0.373728 after 4 iterations and 6 solves, in 0.044 to 0.058 s
(the trial measured 44 and 54 ms). If it is cheap, a command such as
`goalseek pl 0.15 20 @m.xm1.msky130_fd_pr__nfet_01v8[vdsat] = 0.15` that prints one
line (`goal pl=0.373728 value=0.15 iterations=4 solves=6 status=ok`) would save
xschem from shipping the loop; a variable `goalseek_version` would announce it.

**9. `option temp` inside a sourced command script changes nothing (F9).**
`repro/f9_temp_in_script.spice` solves the device at 27 °C in its own `.control`
section, then sources two command scripts (first line `*ng_script`).
`repro/f9_option.ngs` runs `option temp = 85` and `op`: ngspice prints `Doing
analysis at TEMP = 27.000000` and id stays 3.200417e-05. `repro/f9_set.ngs` runs
`set temp = 85` and `op`: `TEMP = 85.000000` and id = 3.549326e-05, which is what a
deck with `.temp 85` gives. Typed straight into the deck's `.control` section,
`option temp = 85` does change the temperature (checked by hand, not in
`repro.sh`). Since every request to the resident process is a sourced script, the
window uses `set temp`, and sends it again after each `reset`, which puts the
temperature back to the deck's. We would like `option temp` to act the same in
both places, or to say that it did nothing. No variable is needed.

---

## Where these measurements differ from the trial's report

- **Request 4.** The trial did not know `print @dev[all]` or `csnumprec`. Both
  exist on all three builds, so the request shrinks to "please keep them".
- **Request 5.** The report says `alter` "says nothing". It does print `Error: no
  model available ...` on stderr (the trial's own stderr logs hold the same line).
  What is missing is a refusal: the change is applied and `op` succeeds.
- **Item 6.** The report says "no error text". stderr does carry the gmin-stepping
  warnings; there is no failure.
- **Request 3.** The report gives 2.91 s for the load alone. Whole runs of the
  `.lib` deck took 2.58 to 3.60 s today, depending on other work on the machine.
- **Request 1.** The report gives 154 bytes held back in batch mode; the boot deck
  here has a longer title and holds back 166.
- **Value count.** The report speaks of 64 printed values; the list it compares
  has 65 names, and the decks here print 65.
- **Item 7.** That `-D casemode=preserve` avoids the lower-casing on ngspice_v53
  is new here.
- **Temperature.** The report changed the temperature with `option temp` in a
  process started with `-p` under a pseudo-terminal, where it worked. Item 9 is
  what the batch-mode process with sourced scripts does.

The other figures that both the trial and this hand-off measured (the
operating-point values, the `alter` errors, the forced-current solution and the
goal-seek result) agreed to the digits printed.

## Method notes

- `repro.sh` was also run against the two older copies (`ngspice_v50`, Creation
  Date Oct 26 2026, and `ngspice_v52`, Nov 3 2026) before checks F6b and F9 were
  added. Every check then gave the same verdict as on ngspice_v53. On ngspice_v50
  the W case of request 5 reads -23.70 % instead of -0.49 %: W = 1 lies on the edge
  between bins 40 and 32, that build parses the W = 1 device into bin 40, so the
  W = 2 device there is in another bin. F6b and F9 were run on ngspice_v53 only.
- Each ngspice ran under `timeout 120` (F6b under 20 s), one at a time, with
  DISPLAY unset, HOME pointing at a scratch folder (no `.spiceinit`), in a scratch
  working directory.
- Two figures above come from runs by hand and are not printed by `repro.sh`: the
  0.09 to 0.10 ms for `print @dev[all]`, and the range of the load times.
- Not measured: `ngspice -p` with DISPLAY set, which is the case inside a normal
  xschem session.
- The trial's own report and logs are in `/home/analog/opx_spike/groundwork` and
  `/home/analog/opx_spike/logs`; nothing in this folder depends on them.

## 10. `.lib <file> <section>` reads the include lines of every section (added 2026-11-29, after RESPONSE.md)

Found when the user asked where the 322 MB of a first load come from. It is
the largest cost in this whole write-up, and every simulation run pays it, not
only the OP Analyzer.

**Reproduce:** `repro/f10_lib_reads_every_section.sh` (one binary in `NGSPICE`).
It loads one sky130 nfet through `sky130.lib.spice` as shipped, and through a
copy of that file that holds only the `tt` section.

| ngspice | as shipped | `tt` section only | values |
|---|---|---|---|
| ver_53 | 2.53 s, 331 MB peak | 0.11 s, 27 MB | identical (132) |
| ver_54 | 2.52 s, 331 MB peak | 0.11 s, 28 MB | identical (132) |
| 45.2 (`/usr/bin/ngspice`) | 11.35 s, 186 MB peak | 0.08 s, 25 MB | identical (132) |

**What happens:** `sky130.lib.spice` has 49 sections with 635 `.include` lines
in all; `tt` has 13. `read_a_lib()` reads the library file with `inp_read()`,
and `inp_read()` follows every `.include` line while it reads, before
`expand_section_references()` has picked a section. So the include lines of the
48 sections nobody asked for are read too, the same model files about 49 times,
and that text is held until the section is copied out. The files that are
opened are 3.4 MB in all (217 files); of the 2.5 s, 2.4 s is CPU time.

**Asked for:** when a library file is read for `.lib <file> <section>`, follow
the `.include` lines (and the nested `.lib` lines) only of the sections that are
used. Things I can see that it has to keep: a library file is read once and
several sections may be taken from it, by the deck or by a `.lib` line inside a
section; lines of the file that are outside every `.lib ... .endl`; and the
list of files a saved deck checks, which would shrink to the files of the
section.

**What it buys:** every run that names a sky130 corner starts about 2.4 s
sooner and needs 300 MB less. The first open of the OP Analyzer on a device
type goes from 2.7 s to about 0.1 s; the saved deck then takes that to 0.02 s.

**If it cannot be done in ngspice:** xschem can write the one-section copy
itself for its own fixture. That helps the window only.
