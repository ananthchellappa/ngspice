#!/bin/sh
#
# check_userinit.sh -- driver for tests/regression/userinit/.
#
# Invoked by automake the way tests/bin/check.sh is: the simulator first and
# the deck appended as the last argument.
#
# What it is for: 'make check' has to mean the same on every account, and it
# has to leave the account as it found it. Three things of the user who runs
# it can reach a test, and every driver that starts the simulator keeps them
# out:
#
#   the init file   .spiceinit in HOME, which ngspice reads unless it is
#                   given -n. Such a file prepares a PDK: it selects a
#                   compatibility mode, sets options, switches output off.
#                   Every driver passes -n.
#   the scripts     SPICE_SCRIPTS, the directory of the system init file,
#                   spinit. With the variable exported ngspice reads another
#                   spinit than the one the tests are written for. Every
#                   driver sets the variable itself or takes it out of the
#                   environment.
#   the history     'ngspice -p' keeps the commands it is given and writes
#                   them to .ngspice_history in HOME when it ends. A driver
#                   that starts the simulator that way gives it a HOME of
#                   its own.
#
# This driver holds that for every driver, with an account it makes on the
# spot:
#
#   home      <base>.home in the build directory, with a .spiceinit that
#             prints a line, leaves a line in <base>.witness and ends the
#             run with status 3. The runs below get it as HOME and as
#             SPICE_USERINIT_DIR: ngspice looks in the second before it
#             looks in the first, so an init file in a directory the user
#             has named there would be read by the control in place of this
#             one, and the test would fail on that account.
#   scripts   <base>.scripts in the build directory, with a spinit that
#             leaves a line in <base>.witness and does nothing else.
#   controls  the deck is run in batch mode with that HOME and without -n:
#             the run has to print the line and to return 3. Then it is run
#             with -n and with SPICE_SCRIPTS naming that directory. Each run
#             has to leave its line in the witness. If one does not, this
#             simulator does not read what the drivers keep out, and the
#             checks that follow could not fail: the test fails here.
#   drivers   every driver is run on a sample, with that HOME and with
#             SPICE_SCRIPTS exported and naming that directory:
#                 check.sh, check_status.sh   the deck, with <base>.out and
#                                             <base>.status
#                 check_server.sh             <base>-server.srv, with
#                                             <base>-server.out
#                 check_pipe.sh, check_osdi.sh
#                                             <base>-pipe.cmd
#                 check_cmc.sh                <base>-qa/qaSpec, with
#                                             <base>-qa/reference
#                 check_cli.sh                <base>-cli.cli, which runs
#                                             the deck
#             The driver has to pass, there must be no witness after it, and
#             HOME must hold nothing but the .spiceinit. (A history is
#             written only by a simulator that was built with readline or
#             editline.)
#   makefiles the drivers are not listed here, they are the scripts of
#             tests/bin that the Makefile.am files under tests/ name in
#             their TESTS_ENVIRONMENT. One that has no sample above fails
#             the test, and so does a Makefile.am that has TESTS and names
#             no script of tests/bin there: what it starts is out of the
#             reach of this test. That is a TESTS_ENVIRONMENT that is a
#             command line of its own, and a directory whose tests are
#             run as they are, without one. A script that is named in a
#             comment does not count. A new driver is so held to the three
#             rules from the day a directory uses it. What a driver starts
#             besides the simulator, and a test that starts a simulator
#             of its own, are not seen. check_shared.sh is passed over:
#             what it starts is linked with libngspice, which a tree has
#             in the place of the simulator (--with-ngshared), and such a
#             tree does not enter this directory. That driver fails a run
#             that did not read the init file it wrote or that left
#             something in its HOME.
#
# What the controls printed is kept in <base>.control in the build directory
# and is shown when a control fails. On success it, the account and what the
# samples left behind are removed.
#
# Exit 0 if every check passed, 1 otherwise.

bindir=`dirname $0`

# For the controls, which start the simulator from here.
SPICE_SCRIPTS=$bindir
export SPICE_SCRIPTS
if [ -z "$ngspice_vpath" ] ; then
    ngspice_vpath=.
    export ngspice_vpath
fi

if [ $# -lt 2 ] ; then
    echo "usage: check_userinit.sh <simulator> <deck.cir>" >&2
    exit 1
fi

SPICE=$1
shift
for arg ; do
    TEST=$arg
done

testname=`basename $TEST .cir`
testdir=`dirname $TEST`

deck=$testdir/$testname.cir
home=`pwd`/$testname.home
scripts=`pwd`/$testname.scripts
witness=`pwd`/$testname.witness
control=$testname.control
makefiles=$testname.makefiles
qa=$testname-qa

# In lower case throughout, so that they read the same whether or not the
# simulator folds the case of an init file.
marker='the init file of the scratch home was read'
home_line='the init file of the user in the home directory'
scripts_line='the init script in the directory of the exported variable'

make_home () {
    rm -rf "$home"
    mkdir "$home" || exit 1
    cat > "$home/.spiceinit" <<EOF
* written by tests/bin/check_userinit.sh
echo $marker
echo $home_line >> $witness
quit 3
EOF
}

rm -rf "$scripts" "$witness" "$control" "$makefiles"
make_home
mkdir "$scripts" || exit 1
cat > "$scripts/spinit" <<EOF
* written by tests/bin/check_userinit.sh
echo $scripts_line >> $witness
EOF

control_failed () {
    echo "check_userinit: $testname: FAILED control: $1" >&2
    echo "  the run returned the status $status and printed:" >&2
    sed -e 's/^/    | /' "$control" >&2
    exit 1
}

HOME="$home" SPICE_USERINIT_DIR="$home" $SPICE --batch "$deck" > "$control" 2>&1
status=$?
if [ $status -ne 3 ] || ! grep -q -F -e "$marker" "$control" ||
        ! grep -q -x -F -e "$home_line" "$witness" 2>/dev/null ; then
    control_failed "a batch run without -n did not read $home/.spiceinit: expected the line '$marker', the exit status 3 and a line in $witness"
fi
rm -f "$witness"

HOME="$home" SPICE_USERINIT_DIR="$home" SPICE_SCRIPTS="$scripts" \
    $SPICE --batch -n "$deck" > "$control" 2>&1
status=$?
if ! grep -q -x -F -e "$scripts_line" "$witness" 2>/dev/null ; then
    control_failed "a batch run with SPICE_SCRIPTS=$scripts did not read the spinit there: expected a line in $witness"
fi

failed=

# The drivers in use, and the directories that have none.
drivers=
find "$bindir/.." -name Makefile.am -print > "$makefiles"
while IFS= read -r mk ; do
    grep -q '^TESTS[ 	]*+\{0,1\}=' "$mk" || continue
    # The lines of TESTS_ENVIRONMENT, with those it is continued on.
    named=`sed -n -e '/^TESTS_ENVIRONMENT/{' -e ':a' -e 'p' -e '/\\\\$/{' -e 'n' -e 'ba' -e '}' -e '}' "$mk" |
           sed -n -e 's,.*tests/bin/\([A-Za-z0-9_]*\.sh\).*,\1,p'`
    if [ -z "$named" ] ; then
        echo "check_userinit: $testname: FAILED makefiles: $mk has tests and its TESTS_ENVIRONMENT names no script of tests/bin, so no check here reaches what it starts" >&2
        failed=1
    fi
    drivers="$drivers $named"
done < "$makefiles"
drivers=`echo $drivers | tr ' ' '\n' | sort -u`

for driver in $drivers ; do
    case $driver in
        check.sh|check_status.sh)    sample=$TEST ;;
        check_server.sh)             sample=$testdir/$testname-server.srv ;;
        check_pipe.sh|check_osdi.sh) sample=$testdir/$testname-pipe.cmd ;;
        check_cmc.sh)                sample=$testdir/$qa/qaSpec ;;
        check_cli.sh)                sample=$testdir/$testname-cli.cli ;;
        # this driver
        check_userinit.sh)           continue ;;
        # starts no simulator
        identity_lint.sh)            continue ;;
        # starts a caller of libngspice, which is built in the place of
        # this simulator and only in a tree that does not come here; it
        # holds itself to the rules, see its header
        check_shared.sh)             continue ;;
        *)
            echo "check_userinit: $testname: FAILED makefiles: a Makefile.am names the driver $driver, and this test has no sample to run it on" >&2
            failed=1
            continue ;;
    esac

    make_home
    rm -f "$witness"
    HOME="$home" SPICE_USERINIT_DIR="$home" SPICE_SCRIPTS="$scripts" \
        sh "$bindir/$driver" "$SPICE" "$sample"
    status=$?

    # 77: the driver does not run its tests on this platform
    if [ $status -ne 0 ] && [ $status -ne 77 ] ; then
        echo "check_userinit: $testname: FAILED $driver: the driver did not pass on $sample, status $status" >&2
        failed=1
    fi
    if [ -e "$witness" ] ; then
        echo "check_userinit: $testname: FAILED $driver: the simulator it started read:" >&2
        sort -u "$witness" | sed -e 's/^/    /' >&2
        failed=1
    fi
    left=`ls -A "$home" | grep -v -x -F -e .spiceinit`
    if [ -n "$left" ] ; then
        echo "check_userinit: $testname: FAILED $driver: the run wrote into HOME:" $left >&2
        failed=1
    fi
done

if [ -n "$failed" ] ; then
    exit 1
fi

rm -rf "$home" "$scripts" "$witness" "$control" "$makefiles"
# what the model QA keeps
rm -rf "$qa/results" ngspiceCkt
rmdir "$qa" 2>/dev/null
exit 0
