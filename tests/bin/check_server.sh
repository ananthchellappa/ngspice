#!/bin/sh
#
# check_server.sh -- driver for tests/regression/pipeserver/.
#
# Invoked by automake the way tests/bin/check.sh is: the simulator first and
# the test file appended as the last argument.
#
# What it adds to check.sh: check.sh runs 'ngspice --batch <deck>'.  The
# subject here is a process that reads commands from a pipe, with no
# controlling terminal and no DISPLAY, so this driver feeds <base>.srv to
# the standard input of
#
#     ngspice -n <flags>
#
# after 'setsid' (when the host has it) has taken the controlling terminal
# away and with DISPLAY removed from the environment.  It then asserts on:
#
#   status   the exit status is 0, or the integer in <base>.status.
#   stdout   what <base>.out holds, line for line.  A prompt, an echo of the
#            command or a banner on the pipe is exactly what these tests
#            exist to refuse, so nothing is filtered but the lines listed
#            under FILTER below, which name the solver, the temperature or
#            the version and are no part of an answer.
#   home     no file was written into HOME (it points at an empty scratch
#            folder), so a history file fails the test.
#
# Per test <base>.srv, in the test's own directory:
#
#   <base>.srv      the lines sent to the standard input.  The input ends
#                   where the file ends: a test that has no 'quit' line
#                   tests the end of the input.
#   <base>.out      the standard output (see 'stdout' above).  Required,
#                   unless there is a <base>.lines.
#   <base>.lines    in place of <base>.out: lines that must each be a whole
#                   line of the standard output.  For a run whose output is
#                   not this tree's to fix, 'ngspice -p' under readline.
#                   The 'home' check is not made then.
#   <base>.flags    optional.  One line: the words put on the command line
#                   in place of '--pipe-server'.  A word may hold only
#                   letters, digits and . _ = + - and is used unquoted.
#   <base>.status   optional.  One integer: the exit status the run must
#                   return.  Default 0.
#   <base>.watch    optional, and it changes how the run is made.  One
#                   integer, a number of seconds.  The standard input is
#                   held open for that long after <base>.srv has been sent,
#                   and the standard output goes to a reader that ends after
#                   the first line.  The run must end by itself within 5
#                   seconds: a server whose reader is gone ends, although
#                   its input is still open.  Only the first line of the
#                   output is compared, and the status is not.
#
# The standard error of the run is kept in <base>.stderr in the build
# directory and is shown when a check fails.  It is not compared: the tests
# here state what the standard output of a server carries.
#
# Exit 0 if every check passed, 1 otherwise.

# The system init file, spinit, is the one beside this script. SPICE_SCRIPTS
# of the environment is not looked at: the user who runs 'make check' may
# have exported it, and a test has to mean the same on every account.
SPICE_SCRIPTS=`dirname $0`
export SPICE_SCRIPTS
if [ -z "$ngspice_vpath" ] ; then
    ngspice_vpath=.
    export ngspice_vpath
fi

if [ $# -lt 2 ] ; then
    echo "usage: check_server.sh <simulator> <test.srv>" >&2
    exit 1
fi

SPICE=$1
shift
for arg ; do
    TEST=$arg
done

testname=`basename $TEST .srv`
testdir=`dirname $TEST`

input=$testdir/$testname.srv
want=$testdir/$testname.out
lines_spec=$testdir/$testname.lines
flags_spec=$testdir/$testname.flags
status_spec=$testdir/$testname.status
watch_spec=$testdir/$testname.watch

out=$testname.stdout
err=$testname.stderr
home=$testname.home

spec_error () {
    echo "check_server: $testname: broken test spec: $1" >&2
    exit 1
}

one_line () {
    sed -e 's/#.*//' -e '/^[ 	]*$/d' "$1"
}

[ -r "$input" ] || spec_error "no $input"
if [ -r "$lines_spec" ] ; then
    [ -r "$want" ] && spec_error "both $want and $lines_spec"
else
    [ -r "$want" ] || spec_error "neither $want nor $lines_spec"
fi

flags=--pipe-server
if [ -r "$flags_spec" ] ; then
    flags=`one_line "$flags_spec"`
    [ -n "$flags" ] || spec_error "$flags_spec names no flag"
    case $flags in
        *[!A-Za-z0-9._=+\ -]*) spec_error "$flags_spec: a character outside letters, digits and . _ = + -" ;;
    esac
fi

status_want=0
if [ -r "$status_spec" ] ; then
    status_want=`one_line "$status_spec"`
    case $status_want in
        ''|*[!0-9]*) spec_error "$status_spec does not hold one integer" ;;
    esac
fi

watch=
if [ -r "$watch_spec" ] ; then
    watch=`one_line "$watch_spec"`
    case $watch in
        ''|*[!0-9]*) spec_error "$watch_spec does not hold one integer" ;;
    esac
fi

rm -rf "$home" "$out" "$err"
mkdir "$home" || exit 1

SETSID=
if command -v setsid >/dev/null 2>&1 ; then
    SETSID="setsid -w"
    # an old setsid has no -w and would not wait for the simulator
    $SETSID true >/dev/null 2>&1 || SETSID=
fi

# The lines that are no part of an answer: they name the solver of this
# build, the temperature, the circuit that was read, or the version.  Blank
# lines go with them.  Everything else is compared as it is.
FILTER='^Using (SPARSE|KLU) |^Doing analysis at TEMP|^No\. of Data Rows|^Note: |^Circuit: |^Reset re-loads circuit |^[ 	]*$'

filter () {
    sed -e 's/^ngspice-[^ ]* done$/ngspice done/' | grep -v -E "$FILTER"
}

failed=

if [ -n "$watch" ] ; then
    # The reader ends after one line; the writer stays for $watch seconds.
    cmdline="( cat $input; sleep $watch ) | env -u DISPLAY HOME=$home $SETSID $SPICE -n $flags | head -n 1"
    t0=`date +%s`
    ( cat "$input"; sleep "$watch" ) |
        env -u DISPLAY HOME="$home" $SETSID $SPICE -n $flags 2> "$err" |
        head -n 1 > "$out" &
    # Wait for the simulator, not for the writer, which stays for $watch
    # seconds: the simulator has ended when its last words are in the error
    # file.  Five seconds, in steps of a tenth.
    i=0
    while [ $i -lt 50 ] ; do
        if grep -q 'the pipe server ends' "$err" 2>/dev/null ; then
            break
        fi
        sleep 0.1
        i=`expr $i + 1`
    done
    t1=`date +%s`
    if ! grep -q 'the pipe server ends' "$err" 2>/dev/null ; then
        echo "check_server: $testname: FAILED watch: the server was still running `expr $t1 - $t0` s after its reader had gone" >&2
        failed=1
    fi
    wait
    head -n 1 "$want" | filter > "$testname.out_tmp"
    filter < "$out" > "$testname.test_tmp"
    if ! diff -u "$testname.out_tmp" "$testname.test_tmp" ; then
        echo "check_server: $testname: FAILED stdout: the first line differs from $want" >&2
        failed=1
    fi
    rm -f "$testname.out_tmp" "$testname.test_tmp"
else
    cmdline="env -u DISPLAY HOME=$home $SETSID $SPICE -n $flags < $input"
    env -u DISPLAY HOME="$home" $SETSID $SPICE -n $flags < "$input" > "$out" 2> "$err"
    status=$?

    if [ "$status" -ne "$status_want" ] ; then
        echo "check_server: $testname: FAILED status: expected $status_want, got $status" >&2
        failed=1
    fi

    if [ -r "$lines_spec" ] ; then
        while IFS= read -r line ; do
            [ -n "$line" ] || continue
            if ! grep -q -x -F -e "$line" "$out" ; then
                echo "check_server: $testname: FAILED stdout: no line '$line'" >&2
                failed=1
            fi
        done < "$lines_spec"
    else
        filter < "$want" > "$testname.out_tmp"
        filter < "$out"  > "$testname.test_tmp"
        if ! diff -u "$testname.out_tmp" "$testname.test_tmp" ; then
            echo "check_server: $testname: FAILED stdout: differs from $want" >&2
            failed=1
        fi
        rm -f "$testname.out_tmp" "$testname.test_tmp"

        left=`ls -A "$home" 2>/dev/null`
        if [ -n "$left" ] ; then
            echo "check_server: $testname: FAILED home: the run wrote into HOME: $left" >&2
            failed=1
        fi
    fi
fi

if [ -n "$failed" ] ; then
    echo "check_server: $testname: command: $cmdline" >&2
    echo "check_server: $testname: standard error of the run:" >&2
    sed -e 's/^/    | /' "$err" >&2
    exit 1
fi

rm -rf "$home" "$out" "$err"
exit 0
