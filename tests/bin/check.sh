#!/bin/sh

# set -x

# The system init file, spinit, is the one beside this script, unless the
# Makefile.am of the directory names the directory of another one in
# ngspice_scripts (tests/xspice: the spinit that configure writes there
# loads the code models of the build). SPICE_SCRIPTS of the environment is
# not looked at: the user who runs 'make check' may have exported it, and a
# test has to mean the same on every account.
if [ -n "$ngspice_scripts" ] ; then
    SPICE_SCRIPTS=$ngspice_scripts
else
    SPICE_SCRIPTS=`dirname $0`
    if [ -z "$ngspice_vpath" ] ; then
        ngspice_vpath=.
        export ngspice_vpath
    fi
fi
export SPICE_SCRIPTS

# ls -ld $(realpath $SPICE_SCRIPTS) $SPICE_SCRIPTS/spinit
# echo "---ngspice_vpath = $ngspice_vpath"

SPICE=$1
TEST=$2

# "^Run: " is the run log of a batch run (doc/claude/specs/run-log.md):
# its lines carry the host, the date and the load.
FILTER="SPARSE|KLU|CPU|Dynamic|Note|Circuit|Trying|Reference|Date|Doing|---|v-sweep|time|est|Error|Warning|Data|Index|trans|acan|oise|nalysis|ole|Total|memory|urrent|Got|Added|BSIM|bsim|B4SOI|b4soi|codemodel|^binary raw file|^ngspice.*done|Operating|^Run: "

testname=`basename $TEST .cir`
testdir=`dirname $TEST`

HOST_TYPE=`uname -srvm`

# -n: the user's own .spiceinit is not read. It may select a compatibility
# mode or switch output off, and a test has to mean the same on every account.
# The system init file, spinit, is read all the same.
case $HOST_TYPE in
    Linux*|Darwin*|CYGWIN*|MINGW*|MSYS*)
      $SPICE --batch -n $testdir/$testname.cir >$testname.test
      # contrary to the c standard windows may print floating point values
      #   with three instead of two exponential digits
      sed -e 's/\([.0-9][eE][+-]\?\)0\([0-9]\{2\}\)/\1\2/g' \
          <$testname.test | \
      egrep -v "$FILTER" > $testname.test_tmp
      egrep -v "$FILTER" $testdir/$testname.out > $testname.out_tmp
      if diff -B -w -u $testname.out_tmp $testname.test_tmp; then
          rm $testname.test $testname.test_tmp $testname.out_tmp
          exit 0
      fi
      rm -f $testname.test_tmp $testname.out_tmp
      ;;
    FreeBSD*|SunOS*|OpenBSD*)
      $SPICE --batch -n $testdir/$testname.cir >$testname.test
      sed -e '/^$/d' $testname.test | egrep -v "$FILTER" > $testname.test_tmp
      sed -e '/^$/d' $testdir/$testname.out | egrep -v "$FILTER" > $testname.out_tmp
      if diff -b -w $testname.out_tmp $testname.test_tmp; then
          rm $testname.test $testname.test_tmp $testname.out_tmp
          exit 0
      fi
      rm -f $testname.test_tmp $testname.out_tmp
      ;;
    *)
      echo Unknown system type!
      echo $HOST_TYPE
      echo ./tests/bin/checks.sh may need updating for your system
      ;;
esac

exit 1
