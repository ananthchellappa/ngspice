#!/bin/sh
#
# check_userinit.sh -- driver for tests/regression/userinit/.
#
# Invoked by automake the way tests/bin/check.sh is: the simulator first and
# the deck appended as the last argument.
#
# What it is for: ngspice reads the init file of the user who runs it,
# .spiceinit in HOME, unless it is given -n. Such a file prepares a PDK: it
# selects a compatibility mode, sets options, switches output off. A driver
# of 'make check' that lets it in has tests that pass on one account and
# fail on the next, so every driver passes -n. This driver holds that for
# the two that take a deck, check.sh and check_status.sh, with a HOME it
# makes on the spot:
#
#   home      <base>.home in the build directory, with a .spiceinit that
#             prints a line and ends the run with status 3. The runs below
#             get it as HOME and as SPICE_USERINIT_DIR: ngspice looks in
#             the second before it looks in the first, so an init file in
#             a directory the user has named there would be read by the
#             control in place of this one, and the test would fail on
#             that account.
#   control   the deck is run in batch mode with that HOME and without -n.
#             The run has to print the line and to return 3. If it does
#             not, this simulator does not read the init file of the user,
#             and the checks that follow could not fail: the test fails
#             here.
#   drivers   check.sh and check_status.sh are run on the deck with that
#             HOME, as their directories run them. Both have to pass: the
#             first compares what the run printed with <base>.out, the
#             second its exit status with <base>.status.
#
# The other drivers are not run here. The command line of
# tests/regression/pipe is in the Makefile.am of that directory. The model
# QA (check_cmc.sh, ngspice.pm) prints its comparisons and ends with status
# 0 whatever they say, so a run of it here could not fail. check_osdi.sh
# passes -n like these, and check_server.sh gives every run an empty HOME
# of its own.
#
# What the control printed is kept in <base>.control in the build directory
# and is shown when the control fails. On success it and the HOME are
# removed.
#
# Exit 0 if every check passed, 1 otherwise.

if [ -z "$SPICE_SCRIPTS" ] ; then
    SPICE_SCRIPTS=`dirname $0`
    export SPICE_SCRIPTS
    if [ -z "$ngspice_vpath" ] ; then
        ngspice_vpath=.
        export ngspice_vpath
    fi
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

bindir=`dirname $0`
testname=`basename $TEST .cir`
testdir=`dirname $TEST`

deck=$testdir/$testname.cir
home=`pwd`/$testname.home
control=$testname.control

# In lower case throughout, so that it reads the same whether or not the
# simulator folds the case of an init file.
marker='the init file of the scratch home was read'

rm -rf "$home" "$control"
mkdir "$home" || exit 1
cat > "$home/.spiceinit" <<EOF
* written by tests/bin/check_userinit.sh
echo $marker
quit 3
EOF

HOME="$home" SPICE_USERINIT_DIR="$home" $SPICE --batch "$deck" > "$control" 2>&1
status=$?
if [ $status -ne 3 ] || ! grep -q -F -e "$marker" "$control" ; then
    echo "check_userinit: $testname: FAILED control: a batch run without -n did not read $home/.spiceinit" >&2
    echo "  expected the line '$marker' and the exit status 3, got the status $status and:" >&2
    sed -e 's/^/    | /' "$control" >&2
    exit 1
fi

failed=
for driver in check.sh check_status.sh ; do
    if HOME="$home" SPICE_USERINIT_DIR="$home" sh "$bindir/$driver" "$SPICE" "$TEST" ; then
        :
    else
        echo "check_userinit: $testname: FAILED $driver: the driver let the init file of HOME in, $home/.spiceinit" >&2
        failed=1
    fi
done

if [ -n "$failed" ] ; then
    exit 1
fi

rm -rf "$home" "$control"
exit 0
