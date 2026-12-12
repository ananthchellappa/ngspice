#!/bin/sh
#
# check_shared.sh -- driver for tests/shared/.
#
# Invoked by automake the way tests/bin/check.sh is, with one difference:
# the first argument is not the simulator but a program that calls it,
# tests/shared/shared_driver, which is linked with the libngspice of the
# build tree. (A tree that is configured --with-ngshared builds that library
# in the place of the ngspice binary, and only such a tree has these tests.)
# The test is appended as the last argument: a script that the program
# plays, and the header of shared_driver.c describes its lines. The test
# passes if the program returns 0, which is that every check of the script
# held, and if the two checks below hold.
#
# What this driver does around the run:
#
#   The platform check. A script with an 'osdi' line loads a compiled
#   Verilog-A model of tests/osdi, which are shared objects for Linux on
#   x86-64 (tests/osdi/README). On any other platform such a script is not
#   run and the driver exits 77, which automake reports as SKIP.
#
#   The init files. The library has no -n. It reads .spiceinit in the
#   current directory and, only if there is none, the one in the home
#   directory of the account, which it asks getpwuid() for: HOME is not
#   looked at. So the run is started in a directory of its own, <test>.dir
#   in the build directory, with a .spiceinit that this driver writes. It
#   sets num_threads to 1 and prints a line, and the test fails if the run
#   did not print that line: the init file that was read was not this one.
#   The system init file is the 'spinit' beside this script, which puts the
#   directory of the test on 'sourcepath'. SPICE_SCRIPTS of the environment
#   is not looked at: the user who runs 'make check' may have exported it,
#   and a test has to mean the same on every account.
#
#   A HOME of the run's own, <test>.home in the build directory. It has to
#   be empty when the run has ended: the library is to leave no history and
#   nothing else in the account of the user who runs 'make check'.
#
#   The library of the build tree. The program is linked with a run path
#   to it and has no wrapper script, and the dynamic loader looks through
#   LD_LIBRARY_PATH before it looks at a run path: a libngspice that the
#   user has installed on that path would be the one that is tested. So
#   the directory of the library of this tree, ngspice_shared_libdir, is
#   put in front of LD_LIBRARY_PATH for the run.
#
#   Two limits on the run, as in check_osdi.sh: 300 seconds and 4 GB of
#   address space. NGSPICE_SHARED_TIMEOUT (seconds) and NGSPICE_SHARED_VMEM
#   (kB) change them, and 'none' takes one away, which a run under valgrind
#   needs for the second. Without a 'timeout' program there is no time
#   limit.
#
#   One thread. Every script sets num_threads to 1, which the setup of a
#   circuit hands to OpenMP for the thread it runs in. A thread of the
#   library that takes up a run it has not set up would start a team of as
#   many threads as the machine has processors. OMP_NUM_THREADS=1 makes
#   one thread the default there too.
#
# For a run by hand (tests/tools/README): NGSPICE_SHARED_WRAP holds words
# that are put in front of the program, valgrind and its options, and
# NGSPICE_SHARED_ARGS words that are given to the program in front of the
# script, such as "-n 6". Both are used unquoted, and a file that the words
# name has to be named with its whole path: the run is not started here.
#
# The Makefile.am sets ngspice_vpath, the directory of the scripts and the
# decks, NGSPICE_OSDI_DIR, where the 'osdi' command looks for a file that
# is named without a directory, and ngspice_shared_libdir.
#
# What the run printed is kept in <test>.log in the build directory and is
# shown when the test fails.

DRIVER=$1
TEST=$2

if [ -z "$DRIVER" ] || [ -z "$TEST" ] ; then
    echo "usage: check_shared.sh <shared_driver> <test.play>" >&2
    exit 1
fi

if grep -q '^osdi ' "$TEST" ; then
    case "`uname -s` `uname -m`" in
        "Linux x86_64")
            ;;
        *)
            echo "SKIP: the .osdi files of tests/osdi are built for Linux on x86-64"
            exit 77
            ;;
    esac
fi

# The run is started in another directory, so every path is made a whole
# one first.
whole_dir () {
    ( cd "$1" && pwd )
}

SPICE_SCRIPTS=`whole_dir \`dirname $0\``
export SPICE_SCRIPTS
if [ -z "$ngspice_vpath" ] ; then
    ngspice_vpath=`dirname "$TEST"`
fi
ngspice_vpath=`whole_dir "$ngspice_vpath"`
export ngspice_vpath
if [ -n "$NGSPICE_OSDI_DIR" ] ; then
    NGSPICE_OSDI_DIR=`whole_dir "$NGSPICE_OSDI_DIR"`
    export NGSPICE_OSDI_DIR
fi
OMP_NUM_THREADS=1
export OMP_NUM_THREADS
if [ -n "$ngspice_shared_libdir" ] && [ -d "$ngspice_shared_libdir" ] ; then
    ngspice_shared_libdir=`whole_dir "$ngspice_shared_libdir"`
    LD_LIBRARY_PATH=$ngspice_shared_libdir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
    export LD_LIBRARY_PATH
fi

DRIVER=`whole_dir \`dirname "$DRIVER"\``/`basename "$DRIVER"`
testname=`basename "$TEST" .play`
TEST=`whole_dir \`dirname "$TEST"\``/$testname.play
home=`pwd`/$testname.home
work=`pwd`/$testname.dir
log=`pwd`/$testname.log

# In lower case, so that it reads the same whether or not the library folds
# the case of an init file.
marker='the init file of the run directory was read'

seconds=${NGSPICE_SHARED_TIMEOUT-300}
vmem=${NGSPICE_SHARED_VMEM-4000000}
if [ "$vmem" != none ] ; then
    ulimit -v "$vmem" 2>/dev/null
fi

rm -rf "$home" "$work"
mkdir "$home" "$work" || exit 1
cat > "$work/.spiceinit" <<EOF
* written by tests/bin/check_shared.sh
set num_threads=1
echo $marker
EOF

if [ "$seconds" != none ] && command -v timeout > /dev/null 2>&1 ; then
    ( cd "$work" && HOME="$home" timeout -k 5 "$seconds" \
        $NGSPICE_SHARED_WRAP "$DRIVER" -e $NGSPICE_SHARED_ARGS "$TEST" ) > "$log" 2>&1
    status=$?
else
    ( cd "$work" && HOME="$home" \
        $NGSPICE_SHARED_WRAP "$DRIVER" -e $NGSPICE_SHARED_ARGS "$TEST" ) > "$log" 2>&1
    status=$?
fi

failed=
if [ "$seconds" != none ] && { [ $status -eq 124 ] || [ $status -eq 137 ] ; } ; then
    failed="the run did not end within $seconds seconds"
elif [ $status -ne 0 ] ; then
    failed="exit status $status"
fi

if ! grep -q -F -e "$marker" "$log" ; then
    failed="$failed${failed:+; }the run did not read the .spiceinit of its directory"
fi

left=`ls -A "$home" 2>/dev/null`
if [ -n "$left" ] ; then
    failed="$failed${failed:+; }the run wrote into HOME: $left"
fi

if [ -n "$failed" ] ; then
    cat "$log"
    # what the run printed last may have no end of line
    echo
    echo "FAILED: $failed"
    rm -rf "$home" "$work"
    exit 1
fi

grep '^RESULT' "$log" | tail -n 1
rm -rf "$home" "$work"
rm -f "$log"
exit 0
