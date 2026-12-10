#!/bin/sh
#
# check_osdi.sh -- driver for tests/osdi/.
#
# Invoked by automake the way tests/bin/check.sh is: the simulator first and
# the test appended as the last argument. A test is a command file that is
# fed to 'ngspice -p' on the standard input, as in tests/regression/pipe/,
# and it asserts by exit code: 'quit 1' on the first check that fails.
#
# What this driver adds to that directory's one-line TESTS_ENVIRONMENT:
#
#   The platform check. The .osdi files beside the tests are shared objects
#   built for Linux on x86-64, because 'make check' has no Verilog-A compiler
#   to build them with (tests/osdi/README says how they were built). On any
#   other platform the dynamic loader refuses them, which says nothing about
#   ngspice, so the test is not run and the driver exits 77, which automake
#   reports as SKIP.
#
#   <test>.expect, optional, beside <test>.cmd. One basic regular expression
#   per line, each of which has to match a line of what the run printed on
#   its standard output or standard error; '#' starts a comment and blank
#   lines are ignored. It is for a test whose subject is a message, which an
#   exit code cannot carry: the control language has no way to ask whether a
#   file was loaded.
#
#   <test>.absent, optional, beside <test>.cmd. The same form, and the
#   opposite demand: none of its expressions may match a line of what the
#   run printed. It is for a message that must not be there, a warning for
#   something that is in order.
#
#   <test>.once, optional, beside <test>.cmd. The same form: each of its
#   expressions has to match exactly one line. It is for a message that is
#   to be printed once however often its cause comes up.
#
#   Two limits on the run. A loader that is broken in the wrong way does
#   not fail a test, it never ends it: an event rule that lets no step pass
#   has the transient take steps of its smallest length for as long as it
#   is left to, and every timepoint is kept. One such build took 16 GB in
#   seven minutes. So the simulator is given 300 seconds and 4 GB of address
#   space, and a test that needs more than either has failed. The tests of
#   this directory take seconds and well under 1 GB. NGSPICE_OSDI_TIMEOUT
#   (seconds) and NGSPICE_OSDI_VMEM (kB) change the limits, and 'none' takes
#   one away, which a run under valgrind or an address sanitizer needs for
#   the second. Without a 'timeout' program there is no time limit.
#
# The Makefile.am sets SPICE_SCRIPTS (the 'spinit' that puts the source
# directory on 'sourcepath'), ngspice_vpath and NGSPICE_OSDI_DIR (where the
# 'osdi' command looks for a file that is named without a directory).

SPICE=$1
TEST=$2

if [ -z "$SPICE" ] || [ -z "$TEST" ] ; then
    echo "usage: check_osdi.sh <ngspice> <test.cmd>" >&2
    exit 1
fi

case "`uname -s` `uname -m`" in
    "Linux x86_64")
        ;;
    *)
        echo "SKIP: the .osdi files of tests/osdi are built for Linux on x86-64"
        exit 77
        ;;
esac

testname=`basename "$TEST" .cmd`
testdir=`dirname "$TEST"`
expect="$testdir/$testname.expect"
absent="$testdir/$testname.absent"
once="$testdir/$testname.once"

seconds=${NGSPICE_OSDI_TIMEOUT-300}
vmem=${NGSPICE_OSDI_VMEM-4000000}
if [ "$vmem" != none ] ; then
    ulimit -v "$vmem" 2>/dev/null
fi

# -n: the user's own .spiceinit is not read. It may select a compatibility
# mode or switch output off, and a test has to mean the same on every account.
if [ "$seconds" != none ] && command -v timeout > /dev/null 2>&1 ; then
    timeout -k 5 "$seconds" $SPICE -p -n < "$TEST" > "$testname.log" 2>&1
    status=$?
    if [ $status -eq 124 ] || [ $status -eq 137 ] ; then
        tail -n 20 "$testname.log"
        # what the run printed last may have no end of line
        echo
        echo "FAILED: the run did not end within $seconds seconds"
        exit 1
    fi
else
    $SPICE -p -n < "$TEST" > "$testname.log" 2>&1
    status=$?
fi
cat "$testname.log"

if [ $status -ne 0 ] ; then
    echo
    echo "FAILED: exit status $status"
    exit 1
fi

if [ -f "$expect" ] ; then
    missing=0
    while IFS= read -r line ; do
        case "$line" in
            ''|'#'*) continue ;;
        esac
        if ! grep -q -e "$line" "$testname.log" ; then
            echo "FAILED: nothing printed matches: $line"
            missing=1
        fi
    done < "$expect"
    if [ $missing -ne 0 ] ; then
        exit 1
    fi
fi

if [ -f "$absent" ] ; then
    present=0
    while IFS= read -r line ; do
        case "$line" in
            ''|'#'*) continue ;;
        esac
        if grep -q -e "$line" "$testname.log" ; then
            echo "FAILED: something printed matches: $line"
            present=1
        fi
    done < "$absent"
    if [ $present -ne 0 ] ; then
        exit 1
    fi
fi

if [ -f "$once" ] ; then
    wrong=0
    while IFS= read -r line ; do
        case "$line" in
            ''|'#'*) continue ;;
        esac
        count=`grep -c -e "$line" "$testname.log"`
        if [ "$count" -ne 1 ] ; then
            echo "FAILED: $count lines printed match, not one: $line"
            wrong=1
        fi
    done < "$once"
    if [ $wrong -ne 0 ] ; then
        exit 1
    fi
fi

rm -f "$testname.log"
exit 0
