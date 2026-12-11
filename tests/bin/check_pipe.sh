#!/bin/sh
#
# check_pipe.sh -- driver for tests/regression/pipe/.
#
# Invoked by automake the way tests/bin/check.sh is: the simulator first and
# the test appended as the last argument. A test is a command file that is
# fed to 'ngspice -p' on the standard input, and it asserts by exit code:
# 'quit 1' on the first check that fails. What the run prints is shown and
# is not compared.
#
# What this driver sees to, so that a test means the same on every account
# and leaves the account as it found it:
#
#   -n      the user's own .spiceinit is not read. It may select a
#           compatibility mode or switch output off.
#   spinit  the system init file is the one beside this script, which puts
#           the source directory on 'sourcepath'. SPICE_SCRIPTS of the
#           environment is not looked at: the user who runs 'make check'
#           may have exported it.
#   HOME    'ngspice -p' keeps the commands it is given and writes them to
#           .ngspice_history in HOME when it ends. The run gets a HOME of
#           its own, <test>.home in the build directory, which is removed
#           after it, so the history of the user is left as it was.
#
# The Makefile.am sets ngspice_vpath.
#
# The exit status is that of the simulator.

SPICE=$1
TEST=$2

if [ -z "$SPICE" ] || [ -z "$TEST" ] ; then
    echo "usage: check_pipe.sh <ngspice> <test.cmd>" >&2
    exit 1
fi

SPICE_SCRIPTS=`dirname $0`
export SPICE_SCRIPTS
if [ -z "$ngspice_vpath" ] ; then
    ngspice_vpath=.
    export ngspice_vpath
fi

home=`pwd`/`basename "$TEST" .cmd`.home
rm -rf "$home"
mkdir "$home" || exit 1

HOME="$home" $SPICE -p -n < "$TEST"
status=$?

rm -rf "$home"
exit $status
