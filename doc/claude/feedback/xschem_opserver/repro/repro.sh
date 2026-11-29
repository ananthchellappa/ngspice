#!/bin/sh
# Reproduce every finding of ../FINDINGS.md against one ngspice binary.
#
#     NGSPICE=/path/to/ngspice ./repro.sh
#     (default binary: /home/analog/opx_spike/bin/ngspice_v53)
#
# One line per check:   F<n> <name>: <VERDICT> (<what was seen>)
#
#   REPRODUCED      today's behaviour, as FINDINGS.md describes it
#   FIXED           the behaviour FINDINGS.md asks for
#   NOT REPRODUCED  today's behaviour is not what the request assumed
#   NORESULT        the check could not be made; the line says why
#   TIMEOUT         ngspice ran into the time limit
#
# How it runs ngspice: one process at a time, each under `timeout`
# (REPRO_TIMEOUT, default 120 s), with DISPLAY unset, inside a scratch folder
# (REPRO_WORK; default: a new folder under ${TMPDIR:-/tmp}, removed at the
# end) and with HOME pointing at a scratch folder (REPRO_HOME, default
# $REPRO_WORK/home), so that no .spiceinit is read.  The decks are copied
# into the scratch folder and run there, because BSIM4 writes a file named
# bsim4v5.out into the working directory.
#
# Exit status: 0 every check gave a verdict; 1 a check ended NORESULT or
# TIMEOUT; 2 the script could not start.
#
# The figures in brackets (seconds, megabytes) change from run to run.
# expected_today.txt holds one run on ngspice_v53.

set -u
HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
NG=${NGSPICE:-/home/analog/opx_spike/bin/ngspice_v53}
TMO=${REPRO_TIMEOUT:-120}
SKYLIB=/home/analog/dev/xschem-claude/sky130A/models/libs.tech/combined/sky130.lib.spice
DEV=m.xm1.msky130_fd_pr__nfet_01v8
GREP=/usr/bin/grep; [ -x "$GREP" ] || GREP=grep

[ -x "$NG" ] || { echo "repro.sh: no ngspice at $NG (set NGSPICE)"; exit 2; }
case $NG in /*) ;; *) echo "repro.sh: NGSPICE must be an absolute path"; exit 2 ;; esac
command -v timeout >/dev/null 2>&1 || { echo "repro.sh: the timeout command is needed"; exit 2; }

if [ -n "${REPRO_WORK:-}" ]; then
    WORK=$REPRO_WORK; OWNWORK=0; mkdir -p "$WORK" || exit 2
else
    WORK=$(mktemp -d "${TMPDIR:-/tmp}/ngreq_repro.XXXXXX") || exit 2; OWNWORK=1
fi
RHOME=${REPRO_HOME:-$WORK/home}
mkdir -p "$RHOME" || exit 2
# Some builds of stdbuf (uutils coreutils 0.10.0 here) leave an empty folder named
# .tmpXXXXXX in TMPDIR at every call; keep that inside the scratch folder.
TMPDIR=$WORK; export TMPDIR
cp "$HERE"/*.spice "$HERE"/*.ngs "$HERE"/f1_pty_probe.py "$WORK"/ || exit 2
cp -r "$HERE"/MixedCase "$HERE"/lowercase "$WORK"/ || exit 2

BAD=0
say() { printf '%s\n' "$*" | cut -c1-250; }
bad() { BAD=1; say "$@"; }

# ng <tag> <ngspice arguments>: one run in the scratch folder.
# Output in <tag>.out and <tag>.err, exit status in RC.
ng() {
    tag=$1; shift
    ( cd "$WORK" && env -u DISPLAY HOME="$RHOME" timeout "$TMO" "$NG" "$@" \
        > "$tag.out" 2> "$tag.err" < /dev/null )
    RC=$?
}

# ngtimed: the same, with the wall time in SECS and the largest resident size in MB (1000 kB)
ngtimed() {
    tag=$1; shift
    if [ -x /usr/bin/time ]; then
        ( cd "$WORK" && /usr/bin/time -f '%e %M' -o "$tag.time" \
            env -u DISPLAY HOME="$RHOME" timeout "$TMO" "$NG" "$@" \
            > "$tag.out" 2> "$tag.err" < /dev/null )
        RC=$?
        SECS=$(tail -n 1 "$WORK/$tag.time" | cut -d' ' -f1)
        MB=$(tail -n 1 "$WORK/$tag.time" | awk '{printf "%.0f", $2/1000}')
    else
        t0=$(date +%s.%N); ng "$tag" "$@"; t1=$(date +%s.%N)
        SECS=$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.2f", b-a}'); MB="?"
    fi
}

# block <file> <first line> <last line>: the lines between two marker lines
block() { awk -v a="$2" -v b="$3" '$0==b{f=0} f{print} $0==a{f=1}' "$WORK/$1"; }
# value <parameter>: the number on a "@device[parameter] = number" line of stdin
value() { sed -n "s/^@[^[]*\[$1\] = //p" | head -n 1; }
# percent <a> <b>: (a-b)/|b| in percent, signed, two decimals
percent() { awk -v a="$1" -v b="$2" 'BEGIN{ if (b+0==0) {print "?"; exit}
    m=(b<0)?-b:b; printf "%+.2f", 100*(a-b)/m }'; }
# same <a> <b>: true when two printed numbers agree to 7 digits
same() { awk -v a="$1" -v b="$2" 'BEGIN{ if (a=="" || b=="") exit 1
    d=a-b; if (d<0) d=-d; m=(b<0)?-b:b; exit !(d <= 2e-6*m) }'; }
first_err() { "$GREP" -m1 -i "$1" "$WORK/$2" 2>/dev/null | tr -s ' ' | sed 's/^ //' | cut -c1-90; }

say "repro.sh: ngspice $NG"
ng version --version
say "repro.sh: $(cat "$WORK/version.out" "$WORK/version.err" | "$GREP" -i 'ngspice-\|Creation Date' | sed 's/^\*\* *//' | tr '\n' ' ' | sed 's/  */ /g')"
HAVELIB=1; [ -r "$SKYLIB" ] || HAVELIB=0
[ $HAVELIB = 1 ] || say "repro.sh: sky130 library not found at $SKYLIB: checks that need it print NORESULT"

# ---------------------------------------------------------------- capabilities
ng caps -b capabilities.spice
CAPS=$("$GREP" '^CAP ' "$WORK/caps.out" 2>/dev/null | sed 's/^CAP //' | tr '\n' ' ' | sed 's/ $//')
if [ -n "$CAPS" ]; then say "CAPS: $CAPS"; else bad "CAPS: NORESULT (rc $RC, no CAP line from capabilities.spice)"; fi
cap() { printf '%s\n' "$CAPS" | tr ' ' '\n' | sed -n "s/^$1=//p" | head -n 1; }
has() { c=$(cap "$1"); [ -n "$c" ] && [ "$c" != absent ]; }

# ---------------------------------------------------------------- F1 server mode
# F1a: pipe mode, standard input and output on pipes, no controlling terminal
# (setsid takes it away), no DISPLAY.
SETSID=$(command -v setsid 2>/dev/null) && SETSID="$SETSID -w"
( cd "$WORK" && printf 'echo HELLO-PIPE\nquit\n' |
    env -u DISPLAY HOME="$RHOME" $SETSID timeout "$TMO" "$NG" -p > f1a.out 2> f1a.err ) 2>/dev/null
RC=$?
if [ $RC -eq 0 ] && "$GREP" -qx 'HELLO-PIPE' "$WORK/f1a.out"; then
    say "F1a pipe-mode-without-terminal: FIXED (answers, rc 0)"
elif [ $RC -eq 139 ]; then
    say "F1a pipe-mode-without-terminal: REPRODUCED (segmentation fault at start, rc 139, $(wc -c < "$WORK/f1a.out") bytes on stdout; stderr: $(head -n 1 "$WORK/f1a.err" | cut -c1-60))"
elif [ $RC -eq 124 ]; then bad "F1a pipe-mode-without-terminal: TIMEOUT (after $TMO s)"
else bad "F1a pipe-mode-without-terminal: NORESULT (rc $RC)"
fi

# F1b: the control: the same command with a pseudo-terminal as controlling terminal.
# The ngspice session answered request 1 with a new flag, --pipe-server, and left -p
# as it is but for the crash of F1a (RESPONSE.md).  A binary that sets server_version
# is asked with that flag, here and in F1g.
if command -v python3 >/dev/null 2>&1; then
    if has server_version; then
        P=$( cd "$WORK" && env -u DISPLAY HOME="$RHOME" timeout "$TMO" python3 f1_pty_probe.py "$NG" "$TMO" --pipe-server 2>/dev/null )
        F1BWHAT="ngspice --pipe-server"
    else
        P=$( cd "$WORK" && env -u DISPLAY HOME="$RHOME" timeout "$TMO" python3 f1_pty_probe.py "$NG" "$TMO" 2>/dev/null )
        F1BWHAT="ngspice -p"
    fi
    case $P in
    "answers=1 echo=1 history=1"*)
        say "F1b pipe-mode-with-pseudo-terminal: REPRODUCED (it answers, echoes the command behind a prompt and writes a history file in HOME; $P)" ;;
    "answers=1 echo=0 history=0"*)
        say "F1b pipe-mode-with-pseudo-terminal: FIXED ($F1BWHAT answers with no prompt, no echo and no history file; $P)" ;;
    answers=1*)
        say "F1b pipe-mode-with-pseudo-terminal: FIXED (it answers with no prompt echo or no history file; $P)" ;;
    *)  bad "F1b pipe-mode-with-pseudo-terminal: NORESULT ($P)" ;;
    esac
else
    bad "F1b pipe-mode-with-pseudo-terminal: NORESULT (python3 not found)"
fi

# F1g: the server flag on pipes alone: no controlling terminal, no DISPLAY, the
# input ends without a quit.  Only for a binary that sets server_version.
if has server_version; then
    ( cd "$WORK" && printf 'echo HELLO-SERVER\nalter vnothere = 1\nendreply F1G-END\n' |
        env -u DISPLAY HOME="$RHOME" $SETSID timeout "$TMO" "$NG" --pipe-server > f1g.out 2> f1g.err ) 2>/dev/null
    RC=$?
    g1=$(sed -n 1p "$WORK/f1g.out"); g2=$(sed -n 2p "$WORK/f1g.out"); gn=$(wc -l < "$WORK/f1g.out")
    if [ $RC -eq 0 ] && [ "$gn" -eq 3 ] && [ "$g1" = "HELLO-SERVER" ] && [ "$g2" = "F1G-END status=fail errors=1" ]; then
        say "F1g pipe-server-on-plain-pipes: FIXED (three lines on stdout and nothing else: the echo, '$g2' and the goodbye; rc 0 at the end of the input)"
    elif [ $RC -eq 124 ]; then bad "F1g pipe-server-on-plain-pipes: TIMEOUT (after $TMO s)"
    else bad "F1g pipe-server-on-plain-pipes: NORESULT (rc $RC, stdout: $(tr '\n' '|' < "$WORK/f1g.out" | cut -c1-120))"
    fi
fi

# The work-around: a batch-mode process whose .control section sources a named pipe.
# f1_server <tag> [wrapper words]: start it; f1_send <text>: one request; f1_stop: quit.
f1_server() {
    tag=$1; shift
    rm -f "$WORK/cmd.fifo" "$WORK/out.fifo" "$WORK/f1.done"
    mkfifo "$WORK/cmd.fifo" "$WORK/out.fifo" 2>/dev/null || return 1
    ( cd "$WORK" && exec cat out.fifo > "$tag.out" ) &
    CATPID=$!
    ( cd "$WORK" && exec env -u DISPLAY HOME="$RHOME" timeout "$TMO" "$@" "$NG" -b f1_server_boot.spice \
        > out.fifo 2> "$tag.err" < /dev/null ) &
    NGPID=$!
}
f1_send() {     # fails after 20 s when no ngspice opens the pipe for reading
    printf '*ng_script\n%s\n' "$1" > "$WORK/f1_request.txt"
    ( cd "$WORK" && timeout 20 sh -c 'cat f1_request.txt > cmd.fifo' ) 2>/dev/null
}
f1_wait_file() { i=0; while [ ! -e "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done; [ -e "$1" ]; }
f1_wait_line() { i=0; while ! "$GREP" -q -- "$2" "$1" 2>/dev/null && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done
                 "$GREP" -q -- "$2" "$1" 2>/dev/null; }
f1_stop() {
    f1_send quit || kill "$NGPID" 2>/dev/null       # only the process started above
    wait "$NGPID" 2>/dev/null
    wait "$CATPID" 2>/dev/null
    rm -f "$WORK/cmd.fifo" "$WORK/out.fifo"
}

# F1c: batch mode as it is: is the reply on the pipe before the process ends?
if f1_server f1c; then
    if f1_send 'echo HELLO-FROM-SERVER
echo done > f1.done' && f1_wait_file "$WORK/f1.done"; then
        sleep 2                                    # the request has run; give the reply time
        before=$(wc -c < "$WORK/f1c.out")
        f1_stop
        after=$(wc -c < "$WORK/f1c.out")
        if [ "$before" -eq 0 ] && "$GREP" -qx 'HELLO-FROM-SERVER' "$WORK/f1c.out"; then
            say "F1c batch-mode-output-held-back: REPRODUCED (0 bytes on the pipe 2 s after the request had run; all $after bytes arrived when the process quit)"
        elif [ "$before" -gt 0 ]; then
            say "F1c batch-mode-output-held-back: FIXED ($before bytes on the pipe while the process was still running)"
        else
            bad "F1c batch-mode-output-held-back: NORESULT (the reply never arrived, $after bytes in all)"
        fi
    else
        f1_stop; bad "F1c batch-mode-output-held-back: NORESULT (the server did not take the request)"
    fi
else
    bad "F1c batch-mode-output-held-back: NORESULT (cannot make a named pipe in $WORK)"
fi

# F1d: the control: the same with `stdbuf -oL` in front.  F1e uses the same process.
if ! command -v stdbuf >/dev/null 2>&1; then
    bad "F1d work-around-stdbuf-and-named-pipe: NORESULT (stdbuf not found)"
    bad "F1e no-status-in-the-reply: NORESULT (needs the F1d server)"
elif ! f1_server f1d stdbuf -oL; then
    bad "F1d work-around-stdbuf-and-named-pipe: NORESULT (cannot make a named pipe in $WORK)"
    bad "F1e no-status-in-the-reply: NORESULT (needs the F1d server)"
else
    if f1_send 'echo HELLO-FROM-SERVER
echo done > f1.done' && f1_wait_file "$WORK/f1.done" && f1_wait_line "$WORK/f1d.out" '^HELLO-FROM-SERVER$'; then
        litter=$(ls -d "$WORK"/.tmp?????? 2>/dev/null | wc -l)
        say "F1d work-around-stdbuf-and-named-pipe: REPRODUCED (the reply is on the pipe while the process runs: $(wc -c < "$WORK/f1d.out") bytes; stdbuf left $litter empty folder(s) in TMPDIR)"
        # F1e: a command that fails, then the marker the host has to add itself
        n0=$(wc -l < "$WORK/f1d.out"); e0=$(wc -l < "$WORK/f1d.err")
        if f1_send 'alter vnothere = 1
echo F1E-MARK' && f1_wait_line "$WORK/f1d.out" '^F1E-MARK$'; then
            extra=$(tail -n +$((n0+1)) "$WORK/f1d.out" | "$GREP" -v '^F1E-MARK$' | "$GREP" -c .)
            errline=$(tail -n +$((e0+1)) "$WORK/f1d.err" | head -n 1 | cut -c1-70)
            fixed=0
            if has server_version; then      # the requested marker command, if this binary claims it
                f1_send 'alter vnothere = 1
endreply F1E-END' && f1_wait_line "$WORK/f1d.out" '^F1E-END .*fail' && fixed=1
            fi
            if [ $fixed = 1 ]; then
                say "F1e no-status-in-the-reply: FIXED ($("$GREP" -m1 '^F1E-END ' "$WORK/f1d.out"))"
            elif [ "$extra" -eq 0 ] && [ -n "$errline" ]; then
                say "F1e no-status-in-the-reply: REPRODUCED (after a failed alter stdout carries only the marker the host sent; stderr: $errline)"
            else
                bad "F1e no-status-in-the-reply: NORESULT ($extra other stdout lines, stderr: $errline)"
            fi
        else
            bad "F1e no-status-in-the-reply: NORESULT (the marker never arrived)"
        fi
    else
        bad "F1d work-around-stdbuf-and-named-pipe: NORESULT (no reply within 10 s)"
        bad "F1e no-status-in-the-reply: NORESULT (needs the F1d server)"
    fi
    f1_stop
fi

# F1f: the existing -s flag reads one deck from standard input, runs it once and exits
( cd "$WORK" && env -u DISPLAY HOME="$RHOME" timeout "$TMO" "$NG" -s < f1_divider.spice > f1f.out 2> f1f.err )
RC=$?
if [ $RC -eq 124 ]; then
    say "F1f server-flag-is-one-shot: FIXED? (-s was still running after $TMO s: it may be a server now)"
elif "$GREP" -q '^Binary:' "$WORK/f1f.out"; then
    say "F1f server-flag-is-one-shot: REPRODUCED (-s ran the deck once, wrote $(wc -c < "$WORK/f1f.out") bytes of raw data to stdout and exited, rc $RC)"
else
    bad "F1f server-flag-is-one-shot: NORESULT (rc $RC, no raw data on stdout)"
fi

# ---------------------------------------------------------------- F2 reset after a bad bin
if [ $HAVELIB = 0 ]; then bad "F2 reset-after-bad-bin: NORESULT (library not found)"; else
    ng f2 -b f2_reset_bad_bin.spice
    id1=$(block f2.out F2-STEP1 F2-STEP2 | value id)
    id3=$(block f2.out F2-STEP3 F2-STEP4 | value id)
    id4=$(block f2.out F2-STEP4 F2-END | value id)
    if [ $RC -eq 124 ]; then bad "F2 reset-after-bad-bin: TIMEOUT (after $TMO s)"
    elif [ -z "$id1" ]; then bad "F2 reset-after-bad-bin: NORESULT (rc $RC, the deck gave no id at the start: $(first_err error f2.err))"
    elif same "$id3" "$id1"; then
        say "F2 reset-after-bad-bin: FIXED (id $id1 at L=0.15; after the failed reset, alterparam pl=0.15 and reset give id $id3 again)"
    elif "$GREP" -q 'No internal deck available' "$WORK/f2.err"; then
        say "F2 reset-after-bad-bin: REPRODUCED (No internal deck available; back at L=0.15 no id is printed; only a fresh source brings back id $id4)"
    else
        bad "F2 reset-after-bad-bin: NORESULT (no id after going back, and not the expected message: $(first_err error f2.err))"
    fi
fi

# ---------------------------------------------------------------- F3 library load
if [ $HAVELIB = 0 ]; then
    bad "F3a library-load-cost: NORESULT (library not found)"; bad "F3b listing-not-reloadable: NORESULT (library not found)"
else
    ngtimed f3full -b f3_full_library.spice;     fs=$SECS; fm=$MB; frc=$RC
    ngtimed f3pruned -b f3_pruned_includes.spice; ps=$SECS; pm=$MB; prc=$RC
    block f3full.out F3-VALUES-BEGIN F3-VALUES-END > "$WORK/f3full.v1"
    block f3full.out F3-VALUES2-BEGIN F3-VALUES2-END > "$WORK/f3full.v2"
    block f3pruned.out F3-VALUES-BEGIN F3-VALUES-END > "$WORK/f3pruned.v1"
    block f3pruned.out F3-VALUES2-BEGIN F3-VALUES2-END > "$WORK/f3pruned.v2"
    nv=$("$GREP" -c '^@' "$WORK/f3full.v1")
    if [ $frc -eq 124 ] || [ $prc -eq 124 ]; then bad "F3a library-load-cost: TIMEOUT (after $TMO s)"
    elif [ "$nv" -lt 60 ]; then bad "F3a library-load-cost: NORESULT (rc $frc, only $nv values from the full-library deck: $(first_err error f3full.err))"
    elif ! cmp -s "$WORK/f3full.v1" "$WORK/f3pruned.v1" || ! cmp -s "$WORK/f3full.v2" "$WORK/f3pruned.v2"; then
        bad "F3a library-load-cost: NORESULT (the pruned deck does not give the same values as the full library)"
    else
        fixed=0
        if has savedeck_version; then            # the requested commands, if this binary claims them
            rm -f "$WORK/f3_saved_deck.spice"
            ng f3save -b f3_accept_savedeck.spice
            if [ -s "$WORK/f3_saved_deck.spice" ]; then
                ngtimed f3load -b f3_accept_loaddeck.spice
                block f3load.out F3-VALUES-BEGIN F3-VALUES-END > "$WORK/f3load.v1"
                block f3load.out F3-VALUES2-BEGIN F3-VALUES2-END > "$WORK/f3load.v2"
                if cmp -s "$WORK/f3full.v1" "$WORK/f3load.v1" && cmp -s "$WORK/f3full.v2" "$WORK/f3load.v2"; then
                    fixed=1
                    say "F3a library-load-cost: FIXED (full .lib $fs s, $fm MB; the deck written by savedeck loads in $SECS s, $MB MB, with all $nv values identical at L=0.15 and at L=0.2 after a reset)"
                fi
            fi
        fi
        if [ $fixed = 1 ]; then :
        elif awk -v f="$fs" -v p="$ps" 'BEGIN{exit !(f > 5*p)}'; then
            say "F3a library-load-cost: REPRODUCED (whole run with the .lib line $fs s, $fm MB; with six pruned includes $ps s, $pm MB; all $nv values identical at L=0.15 and at L=0.2 after a reset)"
        else
            say "F3a library-load-cost: NOT REPRODUCED (whole run with the .lib line $fs s, $fm MB; with six pruned includes $ps s, $pm MB)"
        fi
    fi

    # F3b: write the stored deck with `listing logical`, strip the line numbers, load it again
    rm -f "$WORK/f3_listing_logical.txt"
    ng f3list -b f3_listing.spice
    nl=0; [ -r "$WORK/f3_listing_logical.txt" ] && nl=$(wc -l < "$WORK/f3_listing_logical.txt")
    if [ "$nl" -lt 10 ]; then
        bad "F3b listing-not-reloadable: NORESULT (rc $RC, the listing has $nl lines)"
    else
        { echo '* F3 reload: the listing with its line numbers removed'
          sed -n 's/^ *[0-9][0-9]* : //p' "$WORK/f3_listing_logical.txt" | "$GREP" -v -i '^\.end$'
          printf '.control\nop\nprint @%s[id]\nquit\n.endc\n.end\n' "$DEV"; } > "$WORK/f3_reload.spice"
        ngtimed f3reload -b f3_reload.spice
        idr=$(value id < "$WORK/f3reload.out"); idf=$(value id < "$WORK/f3full.v1")
        nm=$("$GREP" -c -i '^ *[0-9]* : \.model ' "$WORK/f3_listing_logical.txt")
        ns=$("$GREP" -c -i '^ *[0-9]* : \.subckt ' "$WORK/f3_listing_logical.txt")
        if same "$idr" "$idf"; then
            say "F3b listing-not-reloadable: FIXED (the $nl-line listing loads in $SECS s and gives id $idr)"
        elif [ -z "$idr" ]; then
            say "F3b listing-not-reloadable: REPRODUCED (the listing, $nl lines with $ns subcircuit and $nm model cards, does not load, rc $RC: $(first_err 'unknown subckt\|error' f3reload.err | cut -c1-58)...)"
        else
            bad "F3b listing-not-reloadable: NORESULT (the listing loads but gives id $idr, not $idf)"
        fi
    fi
fi

# ---------------------------------------------------------------- F4 reading the values
if [ $HAVELIB = 0 ]; then
    bad "F4a show-is-rounded: NORESULT (library not found)"; bad "F4b one-command-full-precision: NORESULT (library not found)"
    bad "F4c vector-substitution-digits: NORESULT (library not found)"
else
    ng f4 -b f4_read_values.spice
    showid=$(block f4.out F4-SHOW-BEGIN F4-SHOW-END | awk '$1=="id"{print $2}')
    showdev=$(block f4.out F4-SHOW-BEGIN F4-SHOW-END | awk '$1=="device"{print $2}')
    defid=$(block f4.out F4-DEFAULT-BEGIN F4-DEFAULT-END | value id)
    block f4.out F4-NAMED-BEGIN F4-NAMED-END | "$GREP" '^@' > "$WORK/f4.named"
    block f4.out F4-ALL-BEGIN F4-ALL-END | "$GREP" '^@' > "$WORK/f4.all"
    nnamed=$(wc -l < "$WORK/f4.named"); nall=$(wc -l < "$WORK/f4.all")
    missing=$("$GREP" -v -x -F -f "$WORK/f4.all" "$WORK/f4.named" | wc -l)
    allid=$(value id < "$WORK/f4.all")
    digits() { printf '%s' "$1" | sed 's/[eE].*//; s/[-+.]//g; s/^0*//' | wc -c; }
    if [ -z "$showid" ] || [ -z "$defid" ]; then
        bad "F4a show-is-rounded: NORESULT (rc $RC, no values: $(first_err error f4.err))"
    elif [ "$(digits "$showid")" -le 6 ]; then
        say "F4a show-is-rounded: REPRODUCED (show prints id $showid, $(digits "$showid") digits, device name cut to $showdev; print gives $defid by default)"
    else
        say "F4a show-is-rounded: FIXED (show prints id $showid)"
    fi
    if [ "$nnamed" -lt 60 ]; then
        bad "F4b one-command-full-precision: NORESULT (only $nnamed values printed by name)"
    elif [ "$nall" -ge "$nnamed" ] && [ "$missing" -eq 0 ] && [ "$(digits "$allid")" -ge 16 ]; then
        say "F4b one-command-full-precision: NOT REPRODUCED (already there: after set numdgt=16, print @dev[all] gives $nall values with $(digits "$allid") digits, id $allid; the $nnamed values printed by name are identical)"
    else
        say "F4b one-command-full-precision: REPRODUCED (print @dev[all] gives $nall values, $missing of the $nnamed named values differ or are missing, id $allid)"
    fi
    s6=$(sed -n 's/^F4-SUBST-DEFAULT //p' "$WORK/f4.out"); s17=$(sed -n 's/^F4-SUBST-CSNUMPREC //p' "$WORK/f4.out")
    if [ -z "$s6" ]; then bad "F4c vector-substitution-digits: NORESULT (no substitution line)"
    elif [ "$(digits "$s6")" -ge 15 ]; then
        say "F4c vector-substitution-digits: FIXED (0.123456789012345678 is substituted as $s6 by default)"
    elif [ "$(digits "$s17")" -ge 15 ]; then
        say "F4c vector-substitution-digits: NOT REPRODUCED as an obstacle (0.123456789012345678 is substituted as $s6 by default, but as $s17 after set csnumprec=17)"
    else
        say "F4c vector-substitution-digits: REPRODUCED (0.123456789012345678 is substituted as $s6, and as $s17 after set csnumprec=17)"
    fi
fi

# ---------------------------------------------------------------- F5 alter of L or W
# f5 <name> <file> <altered block> <end> <reference block> <end> <parameter> <its parsed value> <what> <stderr text to look for>
f5() {
    ida=$(block "$2" "$3" "$4" | value id); idr=$(block "$2" "$5" "$6" | value id)
    gda=$(block "$2" "$3" "$4" | value gds); gdr=$(block "$2" "$5" "$6" | value gds)
    geo=$(block "$2" "$3" "$4" | value "$7")
    ma=$(block "$2" "$3" "$4" | awk '$1=="model"{print $2}' | sed 's/.*\.//')
    mr=$(block "$2" "$5" "$6" | awk '$1=="model"{print $2}' | sed 's/.*\.//')
    msg=$(first_err "${10}" "${2%.out}.err")
    if [ -z "$ida" ] || [ -z "$idr" ]; then bad "$1: NORESULT (no values: $(first_err error "${2%.out}.err"))"
    elif same "$ida" "$idr" && same "$gda" "$gdr"; then say "$1: FIXED ($9: id $ida and gds $gda equal a device parsed at that size, model bin $ma)"
    elif same "$geo" "$8"; then say "$1: FIXED ($9 was refused: the device keeps $7 = $geo; stderr: $msg)"
    elif [ "$ma" = "$mr" ] && "$GREP" -q "alter of $7 on .* a device inside a subcircuit" "$WORK/${2%.out}.err"; then
        # FINDINGS.md request 5 point 3: alter cannot follow the expressions of the subcircuit, it warns
        say "$1: FIXED (as asked, a warning: $9 is still id $(percent "$ida" "$idr") %, gds $(percent "$gda" "$gdr") % off in the same model bin $ma, and alter now says: $("$GREP" -m1 "alter of $7 on .* a device inside a subcircuit" "$WORK/${2%.out}.err" | cut -c1-200))"
    else
        if [ "$ma" = "$mr" ]; then bins="same model bin $ma"; else bins="old bin $ma kept, parsed device uses bin $mr"; fi
        say "$1: REPRODUCED ($9: id $(percent "$ida" "$idr") %, gds $(percent "$gda" "$gdr") % against a device parsed at that size; $bins; stderr: ${msg:-nothing})"
    fi
}
if [ $HAVELIB = 0 ]; then
    bad "F5a alter-L-across-bins: NORESULT (library not found)"; bad "F5b alter-W-inside-a-bin: NORESULT (library not found)"
    bad "F5c alter-L-in-the-slow-corner: NORESULT (library not found)"
else
    ng f5tt -b f5_alter_tt.spice
    if [ $RC -eq 124 ]; then bad "F5a alter-L-across-bins: TIMEOUT"; bad "F5b alter-W-inside-a-bin: TIMEOUT"; else
        f5 "F5a alter-L-across-bins" f5tt.out F5-LALT F5-LREF F5-LREF F5-WALT l 1.500000e-07 "alter L 0.15 to 1.0" 'no model available.*l=  1.0000000e+00'
        f5 "F5b alter-W-inside-a-bin" f5tt.out F5-WALT F5-WREF F5-WREF F5-END w 1.000000e-06 "alter W 1 to 2 and ad as pd ps nrd nrs" 'no model available for w=  2.0000000e+00'
    fi
    ng f5ss -b f5_alter_ss.spice
    if [ $RC -eq 124 ]; then bad "F5c alter-L-in-the-slow-corner: TIMEOUT"; else
        f5 "F5c alter-L-in-the-slow-corner" f5ss.out F5-LALT F5-LREF F5-LREF F5-END l 1.500000e-07 "ss corner, alter L 0.15 to 0.17" 'no model available.*l=  1.7000000e-01'
    fi
fi

# ---------------------------------------------------------------- F6 a forced current that cannot flow
if [ $HAVELIB = 0 ]; then bad "F6 forced-current-not-carried: NORESULT (library not found)"; else
    ng f6 -b f6_forced_current.spice
    okid=$(block f6.out F6-OK-BEGIN F6-OK-END | value id)
    vd=$(block f6.out F6-BAD-BEGIN F6-BAD-END | sed -n 's/^v(d) = //p')
    st=$(block f6.out F6-BAD-BEGIN F6-BAD-END | sed -n 's/^F6-BAD-STATUS sim_status=//p')
    if [ $RC -eq 124 ]; then bad "F6 forced-current-not-carried: TIMEOUT (after $TMO s)"
    elif [ -z "$okid" ]; then bad "F6 forced-current-not-carried: NORESULT (rc $RC, the 10 uA case gave no values: $(first_err error f6.err))"
    elif [ -z "$vd" ] || { [ -n "$st" ] && [ "$st" != 0 ]; }; then
        say "F6 forced-current-not-carried: FIXED (1 mA at VDS 0.1 V is reported as a failure: sim_status ${st:-unset}, v(d) ${vd:-not printed})"
    elif awk -v v="$vd" 'BEGIN{exit !(v > 1000 || v < -1000)}'; then
        say "F6 forced-current-not-carried: REPRODUCED (1 mA at VDS 0.1 V: op succeeds, sim_status $st, v(d) = $vd V; stderr ends: $(tail -n 1 "$WORK/f6.err" | cut -c1-50))"
    else
        say "F6 forced-current-not-carried: NOT REPRODUCED (1 mA at VDS 0.1 V gives v(d) = $vd V, sim_status $st)"
    fi
fi

# ---------------------------------------------------------------- F6b a forced current far above what the device carries
# This one gets a short limit of its own: today the run does not end.
F6BTMO=${REPRO_F6B_TIMEOUT:-20}
if [ $HAVELIB = 0 ]; then bad "F6b forced-current-op-never-ends: NORESULT (library not found)"; else
    ( cd "$WORK" && env -u DISPLAY HOME="$RHOME" timeout "$F6BTMO" "$NG" -b f6b_forced_current_no_end.spice \
        > f6b.out 2> f6b.err < /dev/null )
    RC=$?
    vd=$(block f6b.out F6B-BEGIN F6B-END | sed -n 's/^v(d) = //p')
    st=$(sed -n 's/^F6B-STATUS sim_status=//p' "$WORK/f6b.out")
    if [ $RC -eq 124 ]; then
        say "F6b forced-current-op-never-ends: REPRODUCED (20 mA at VDS 0.9 V: op had not ended after $F6BTMO s; stderr ends: $(tail -n 1 "$WORK/f6b.err" | cut -c1-50))"
    elif "$GREP" -q '^F6B-END' "$WORK/f6b.out"; then
        say "F6b forced-current-op-never-ends: FIXED (op ended within $F6BTMO s: sim_status ${st:-unset}, v(d) ${vd:-not printed})"
    else bad "F6b forced-current-op-never-ends: NORESULT (rc $RC: $(first_err error f6b.err))"
    fi
fi

# ---------------------------------------------------------------- F7 circbyline and capital letters
ng f7lower -b f7_circbyline_lower.spice; lrc=$RC
lv=$(block f7lower.out F7-BEGIN F7-END | sed -n 's/^v(2) = //p')
ng f7mixed -b f7_circbyline_mixed.spice; mrc=$RC
mv=$(block f7mixed.out F7-BEGIN F7-END | sed -n 's/^v(2) = //p')
ng f7pres -b -D casemode=preserve f7_circbyline_mixed.spice
pv=$(block f7pres.out F7-BEGIN F7-END | sed -n 's/^v(2) = //p')
note="with -D casemode=preserve the same deck fails too"; [ -n "$pv" ] && note="with -D casemode=preserve the same deck loads, v(2) = $pv"
if [ -z "$lv" ]; then bad "F7 circbyline-lower-cases-paths: NORESULT (the all-lower-case control did not load, rc $lrc)"
elif [ -n "$mv" ]; then say "F7 circbyline-lower-cases-paths: FIXED (the include from MixedCase/ loads, v(2) = $mv)"
else say "F7 circbyline-lower-cases-paths: REPRODUCED (rc $mrc: $(first_err 'could not find' f7mixed.err); the lower-case control gives v(2) = $lv; $note)"
fi

# ---------------------------------------------------------------- F8 goal seek by a control loop
if [ $HAVELIB = 0 ]; then bad "F8 goal-seek-by-control-loop: NORESULT (library not found)"; else
    ng f8 -b f8_goal_seek.spice
    goal=$(sed -n 's/^F8-GOAL //p' "$WORK/f8.out")
    el=$(sed -n 's/^elapsed time since last call (seconds) = *//p' "$WORK/f8.out" | tail -n 1 | tr -d ' ')
    if [ $RC -eq 124 ]; then bad "F8 goal-seek-by-control-loop: TIMEOUT (after $TMO s)"
    elif [ -z "$goal" ]; then bad "F8 goal-seek-by-control-loop: NORESULT (rc $RC, no result line: $(first_err error f8.err))"
    else say "F8 goal-seek-by-control-loop: REPRODUCED (it works today: $goal in ${el:-?} s; there is no native command)"
    fi
fi

# ---------------------------------------------------------------- F9 option temp inside a sourced command script
if [ $HAVELIB = 0 ]; then bad "F9 option-temp-in-sourced-script: NORESULT (library not found)"; else
    ng f9 -b f9_temp_in_script.spice
    ib=$(block f9.out F9-BASE-BEGIN F9-BASE-END | value id)
    io=$(block f9.out F9-SCRIPT-OPTION-BEGIN F9-SCRIPT-OPTION-END | value id)
    is=$(block f9.out F9-SCRIPT-SET-BEGIN F9-SCRIPT-SET-END | value id)
    if [ $RC -eq 124 ]; then bad "F9 option-temp-in-sourced-script: TIMEOUT (after $TMO s)"
    elif [ -z "$ib" ] || [ -z "$io" ] || [ -z "$is" ]; then bad "F9 option-temp-in-sourced-script: NORESULT (rc $RC, a value is missing: $(first_err error f9.err))"
    elif [ "$io" = "$ib" ] && [ "$is" != "$ib" ]; then
        say "F9 option-temp-in-sourced-script: REPRODUCED (at 27 C id = $ib; after 'option temp = 85' in a sourced script id = $io, unchanged; after 'set temp = 85' in a sourced script id = $is)"
    elif [ "$io" = "$is" ] && [ "$is" != "$ib" ]; then
        say "F9 option-temp-in-sourced-script: FIXED (both give id = $is at 85 C; at 27 C id = $ib)"
    else say "F9 option-temp-in-sourced-script: NOT REPRODUCED (27 C id = $ib; option id = $io; set id = $is)"
    fi
fi

if [ $OWNWORK = 1 ]; then rm -rf "$WORK"; else echo "repro.sh: scratch folder kept: $WORK" >&2; fi
exit $BAD
