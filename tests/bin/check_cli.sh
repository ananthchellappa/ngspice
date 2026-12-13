#!/bin/sh
#
# check_cli.sh -- driver for tests/regression/runlog/ and
# tests/regression/features/.
#
# Invoked by automake the way tests/bin/check.sh is: the simulator first and
# the test appended as the last argument.
#
# What it adds to the other drivers: the subject is one command line and
# what the run prints for it, in any mode and with or without a deck.
# check.sh and check_status.sh run batch mode only, check_pipe.sh and
# check_osdi.sh 'ngspice -p' only, check_server.sh compares the standard
# output line for line. Here the test gives the words of the command line,
# and what it asserts are regular expressions that a line of the standard
# output, or of the standard error, has to match, has to match once, or
# must not match: the lines of a run log carry the host, the date and
# times, which no reference file can hold.
#
# A test is <name>.cli, one statement on a line. '#' in the first column
# starts a comment and blank lines are ignored. The statements that say
# what is run:
#
#   args <words>     the words of the command line, behind 'ngspice -n'.
#                    At most once. A word may hold only letters, digits and
#                    . _ / = + , : - and may not be an absolute path or
#                    contain '..': the words are used unquoted.
#   deck <file>      a file beside the test, named as the last word of the
#                    command line. At most once.
#   stdin <file>     a file beside the test, sent to the standard input.
#                    At most once. Without it the standard input is
#                    /dev/null.
#   status <n>       the exit status the run must return. Default 0.
#   writes <file>    a file that the run writes into the build directory,
#                    named without a directory. It is removed before the
#                    run, so that what an earlier run left cannot satisfy a
#                    check, and after a run that passed.
#   reader gone      the standard output of the run is a pipe that nobody
#                    reads: its reader has ended before the run starts, as
#                    that of 'ngspice ... | head -3' has soon after its
#                    third line. The run starts one second behind the
#                    reader. What it prints is lost, so 'out' is empty, and
#                    there is no 'both'.
#   requires linux   the test is for Linux, where every datum of the log
#                    has a source; elsewhere it is not run and the driver
#                    exits 77, which automake reports as SKIP.
#   args2 <words>    a second run, 'ngspice -n <words>', made before the
#                    first: no deck, /dev/null as its standard input, the
#                    init files and the limits of this driver, whatever
#                    the statements below say for the first run. It has
#                    to return 0 and to leave its HOME empty. Its standard
#                    output is the stream 'out2'. At most once; the words
#                    as in 'args'.
#   spinit <file>    the system init file of the run is this file beside
#                    the test, not the one beside this script:
#                    SPICE_SCRIPTS names a directory that holds a copy of
#                    it, <name>.scripts in the build directory.
#   spiceinit <file> the run has an init file of the user, this file
#                    beside the test: it is .spiceinit in the HOME of the
#                    run, and the run is made without -n. It is the one
#                    file that HOME may hold when the run has ended.
#   env none         the run is made with an empty environment ('env -i'):
#                    no HOME, no SPICE_SCRIPTS, no PATH, no DISPLAY.
#   seconds <n>      the runs of this test have to end within <n> seconds,
#                    not within the 300 of 'limits' below.
#   mustfail <text>  the spec shows that checks fail when they should. Each
#                    such statement names one failure, by a part of the
#                    line 'FAILED ...' that the driver prints for it. The
#                    test passes when each of them is reported and there
#                    are as many failures as statements; it fails
#                    otherwise. A broken spec is an error as ever.
#
# The statements that assert, '<stream> <check> <expression>':
#
#   <stream>         out          the standard output
#                    out2         the standard output of the 'args2' run
#                    err          the standard error
#                    both         the two in one pipe, as a program has
#                                 them that starts ngspice with '2>&1 |'.
#                                 The run is made a second time for it.
#                    file=<file>  a file named by a 'writes' statement
#   has <ERE>        a line of the stream matches the extended regular
#                    expression
#   once <ERE>       exactly one line matches
#   lacks <ERE>      no line matches
#   count <lo> <hi> <ERE>
#                    at least <lo> and at most <hi> lines match
#   seq <ERE>        the 'seq' statements of a stream, in the order they
#                    are written: each matches a line behind the line that
#                    the one before it matched
#   same <file>      (out and err only) the stream is byte for byte the
#                    file beside the test
#   as <stream>      the stream is byte for byte the other stream
#   first <ERE>      the first line of the stream matches
#   all <ERE>        every line of the stream matches
#   distinct <ERE>   the part of a line that the expression matches is the
#                    same on no two lines. A line that it does not match
#                    is passed over. The expression is given to awk.
#
# The expression is what follows the one blank behind the check, to the end
# of the line. In it @size:<file>@ stands for the size in bytes of a file
# named by a 'writes' statement, and @out:<key>@ and @out2:<key>@ stand
# for the value of the one line '<key>=<value>' of that stream, with every
# character that an expression gives a meaning to made a plain one. A key
# holds letters, digits and . _ - only. A check fails when the stream has
# no such line or more than one. The two integers of 'count' may be given
# in this way too.
#
# What this driver sees to, as the others do, so that a test means the same
# on every account and leaves the account as it found it:
#
#   -n      the user's own .spiceinit is not read. A run with a
#           'spiceinit' statement has no -n: it finds the file of the test
#           in its HOME, which SPICE_USERINIT_DIR names too, the place
#           that ngspice looks in before HOME.
#   spinit  the system init file is the one beside this script, which puts
#           the source directory on 'sourcepath', or the file of a
#           'spinit' statement. SPICE_SCRIPTS of the environment is not
#           looked at.
#   HOME    the run gets a HOME of its own, <name>.home in the build
#           directory. It has to be empty when the run has ended. The one
#           file that is passed over is .ngspice_history, and only when
#           '-p' is among the words: 'ngspice -p' that was built with
#           readline writes its history there when it ends.
#   limits  300 seconds and 4 GB of address space, as in check_osdi.sh.
#           NGSPICE_CLI_TIMEOUT (seconds) and NGSPICE_CLI_VMEM (kB) change
#           them, and 'none' takes one away. Without a 'timeout' program
#           there is no time limit.
#
# The Makefile.am sets ngspice_vpath.
#
# What the run printed is kept in <name>.stdout, <name>.stderr and
# <name>.both in the build directory, what the 'args2' run printed in
# <name>.out2 and <name>.err2, and is shown when a check fails.
#
# Exit 0 if every check passed, 77 if a 'requires' is not met, 1 otherwise.

SPICE=$1
TEST=$2

if [ -z "$SPICE" ] || [ -z "$TEST" ] ; then
    echo "usage: check_cli.sh <ngspice> <test.cli>" >&2
    exit 1
fi

SPICE_SCRIPTS=`dirname $0`
export SPICE_SCRIPTS
if [ -z "$ngspice_vpath" ] ; then
    ngspice_vpath=.
    export ngspice_vpath
fi

testname=`basename "$TEST" .cli`
testdir=`dirname "$TEST"`

out=$testname.stdout
err=$testname.stderr
both=$testname.both
out2=$testname.out2
err2=$testname.err2
home=`pwd`/$testname.home
scripts=`pwd`/$testname.scripts
seqlist=$testname.seq
statusfile=$testname.status
mflist=$testname.mustfail
faillist=$testname.failed
rm -f "$mflist" "$faillist"

spec_error () {
    echo "check_cli: $testname: broken test spec: $1" >&2
    exit 1
}

[ -r "$TEST" ] || spec_error "no $TEST"

# ---- what is run

args=
deck=
input=
status_want=0
writes=
requires=
reader=
have_args=
want_both=
args2=
have_args2=
spinit=
spiceinit=
clean=
limit=

plain_name () {
    case $1 in
        ''|*/*|*..*|*[!A-Za-z0-9._-]*) return 1 ;;
    esac
    return 0
}

declared () {
    for w in $writes ; do
        [ "$w" = "$1" ] && return 0
    done
    return 1
}

# the words of a command line: $1 the statement, $2 the words
plain_words () {
    for w in $2 ; do
        case $w in
            /*|*..*) spec_error "$1: an absolute path or '..' in '$w'" ;;
            *[!A-Za-z0-9._/=+,:-]*) spec_error "$1: a character outside letters, digits and . _ / = + , : - in '$w'" ;;
        esac
    done
}

while IFS= read -r line ; do
    case $line in
        ''|'#'*) continue ;;
    esac
    key=${line%% *}
    rest=${line#* }
    [ "$rest" = "$line" ] && rest=
    case $key in
        args)
            [ -z "$have_args" ] || spec_error "args twice"
            have_args=1
            args=$rest
            plain_words args "$args"
            ;;
        args2)
            [ -z "$have_args2" ] || spec_error "args2 twice"
            have_args2=1
            args2=$rest
            plain_words args2 "$args2"
            ;;
        spinit)
            [ -z "$spinit" ] || spec_error "spinit twice"
            plain_name "$rest" || spec_error "spinit: '$rest' is not a plain file name"
            spinit=$testdir/$rest
            [ -r "$spinit" ] || spec_error "no $spinit"
            ;;
        spiceinit)
            [ -z "$spiceinit" ] || spec_error "spiceinit twice"
            plain_name "$rest" || spec_error "spiceinit: '$rest' is not a plain file name"
            spiceinit=$testdir/$rest
            [ -r "$spiceinit" ] || spec_error "no $spiceinit"
            ;;
        env)
            [ "$rest" = none ] || spec_error "env: unknown '$rest'"
            clean="env -i"
            ;;
        seconds)
            case $rest in
                ''|*[!0-9]*) spec_error "seconds does not hold one integer" ;;
            esac
            limit=$rest
            ;;
        deck)
            [ -z "$deck" ] || spec_error "deck twice"
            plain_name "$rest" || spec_error "deck: '$rest' is not a plain file name"
            deck=$testdir/$rest
            [ -r "$deck" ] || spec_error "no $deck"
            ;;
        stdin)
            [ -z "$input" ] || spec_error "stdin twice"
            plain_name "$rest" || spec_error "stdin: '$rest' is not a plain file name"
            input=$testdir/$rest
            [ -r "$input" ] || spec_error "no $input"
            ;;
        status)
            case $rest in
                ''|*[!0-9]*) spec_error "status does not hold one integer" ;;
            esac
            status_want=$rest
            ;;
        writes)
            plain_name "$rest" || spec_error "writes: '$rest' is not a plain file name"
            writes="$writes $rest"
            ;;
        requires)
            [ "$rest" = linux ] || spec_error "requires: unknown '$rest'"
            requires=$rest
            ;;
        reader)
            [ "$rest" = gone ] || spec_error "reader: unknown '$rest'"
            reader=$rest
            ;;
        mustfail)
            [ -n "$rest" ] || spec_error "mustfail: no text"
            printf '%s\n' "$rest" >> "$mflist"
            ;;
        out|out2|err|both|file=*)
            [ "$key" = both ] && want_both=1
            ;;
        *)
            spec_error "unknown statement '$key'"
            ;;
    esac
done < "$TEST"

[ -n "$input" ] || input=/dev/null
if [ -n "$reader" ] && [ -n "$want_both" ] ; then
    spec_error "reader gone: there is no 'both'"
fi

if [ "$requires" = linux ] && [ "`uname -s`" != Linux ] ; then
    echo "SKIP: $testname is for Linux"
    exit 77
fi

seconds=${NGSPICE_CLI_TIMEOUT-${limit:-300}}
vmem=${NGSPICE_CLI_VMEM-4000000}
if [ "$vmem" != none ] ; then
    ulimit -v "$vmem" 2>/dev/null
fi
LIMIT=
if [ "$seconds" != none ] && command -v timeout > /dev/null 2>&1 ; then
    LIMIT="timeout -k 5 $seconds"
fi

fresh () {
    rm -rf "$home"
    mkdir "$home" || exit 1
    for w in $writes ; do
        rm -f "$w"
    done
}

failed=

fail () {
    echo "check_cli: $testname: FAILED $1" >&2
    printf '%s\n' "$1" >> "$faillist"
    failed=1
}

# what a run may leave in its HOME: $1 the words of its command line
home_left () {
    case " $1 " in
        *" -p "*) ls -A "$home" | grep -v -x -F -e .ngspice_history ;;
        *)        ls -A "$home" ;;
    esac
}

# The HOME of the first run, before the run and after it. The init file
# of a 'spiceinit' statement is there, and is not what the run left.
home_first () {
    fresh
    if [ -n "$spiceinit" ] ; then
        cp "$spiceinit" "$home/.spiceinit" || exit 1
    fi
}

left_first () {
    if [ -n "$spiceinit" ] ; then
        rm -f "$home/.spiceinit"
    fi
    home_left "$args"
}

rm -f "$out" "$err" "$both" "$seqlist" "$statusfile" "$out2" "$err2"

# The second run, as every test of this driver is run.
if [ -n "$have_args2" ] ; then
    fresh
    HOME="$home" $LIMIT $SPICE -n $args2 < /dev/null > "$out2" 2> "$err2"
    status=$?
    if [ $status -ne 0 ] ; then
        fail "args2: status: expected 0, got $status"
    fi
    left=`home_left "$args2"`
    if [ -n "$left" ] ; then
        fail "args2: the run wrote into HOME: $left"
    fi
fi

# What the statements say for the first run.
nflag=-n
if [ -n "$spiceinit" ] ; then
    nflag=
    SPICE_USERINIT_DIR=$home
    export SPICE_USERINIT_DIR
fi
if [ -n "$spinit" ] ; then
    rm -rf "$scripts"
    mkdir "$scripts" || exit 1
    cp "$spinit" "$scripts/spinit" || exit 1
    SPICE_SCRIPTS=$scripts
fi

cmdline="$clean $SPICE $nflag $args $deck < $input"

if [ -n "$want_both" ] ; then
    home_first
    ( HOME="$home" $LIMIT $clean $SPICE $nflag $args $deck < "$input" ) 2>&1 | cat > "$both"
    left=`left_first`
    if [ -n "$left" ] ; then
        fail "home: the run wrote into HOME: $left"
    fi
fi

home_first
if [ -n "$reader" ] ; then
    # The reader is 'true', which ends at once and reads nothing. The
    # status of a pipeline is that of its reader, so the run's own goes
    # through a file.
    cmdline="$cmdline | (a reader that has ended)"
    {
        sleep 1
        HOME="$home" $LIMIT $clean $SPICE $nflag $args $deck < "$input" 2> "$err"
        echo $? > "$statusfile"
    } | true
    : > "$out"
    status=`cat "$statusfile" 2>/dev/null`
    case $status in
        ''|*[!0-9]*) status=999 ;;
    esac
else
    HOME="$home" $LIMIT $clean $SPICE $nflag $args $deck < "$input" > "$out" 2> "$err"
    status=$?
fi

if [ $status -eq 124 ] || [ $status -eq 137 ] ; then
    if [ -n "$LIMIT" ] ; then
        fail "the run did not end within $seconds seconds"
    fi
fi
if [ "$status" -ne "$status_want" ] ; then
    fail "status: expected $status_want, got $status"
fi

left=`left_first`
if [ -n "$left" ] ; then
    fail "home: the run wrote into HOME: $left"
fi

# ---- what is asserted

# the file of a stream; nothing if the stream names a file that no
# 'writes' statement has
stream_file () {
    case $1 in
        out)  echo "$out" ;;
        out2) [ -n "$have_args2" ] && echo "$out2" ;;
        err)  echo "$err" ;;
        both) echo "$both" ;;
        file=*)
            f=${1#file=}
            declared "$f" && echo "$f"
            ;;
    esac
}

# every character of $1 that an extended regular expression gives a
# meaning to, made a plain one
plain_re () {
    printf '%s\n' "$1" | sed -e 's/[][\.*^$+?(){}|]/\\&/g'
}

# sets $re: the expression with every @size:<file>@, @out:<key>@ and
# @out2:<key>@ replaced, and $novalue: the keys that a stream has on no
# line or on more than one. Not called in a command substitution, so that
# a broken spec ends the driver.
expand () {
    re=$1
    novalue=
    for s in out2 out ; do
        while : ; do
            case $re in
                *"@$s:"*@*) ;;
                *) break ;;
            esac
            k=`printf '%s\n' "$re" | sed -e "s/^.*@$s:\([^@]*\)@.*\$/\1/"`
            case $k in
                ''|*[!A-Za-z0-9._-]*) spec_error "@$s:$k@: a key holds letters, digits and . _ - only" ;;
            esac
            f=`stream_file $s`
            [ -n "$f" ] || spec_error "@$s:$k@: no 'args2' statement"
            n=0
            value=
            if [ -f "$f" ] ; then
                while IFS= read -r l ; do
                    case $l in
                        "$k="*)
                            n=$((n + 1))
                            value=${l#"$k="}
                            ;;
                    esac
                done < "$f"
            fi
            if [ $n -ne 1 ] ; then
                novalue="$novalue $s:$k"
                value=
            fi
            value=`plain_re "$value"`
            re=${re%%"@$s:$k@"*}$value${re#*"@$s:$k@"}
        done
    done
    while : ; do
        case $re in
            *@size:*@*) ;;
            *) break ;;
        esac
        f=`printf '%s\n' "$re" | sed -e 's/^.*@size:\([^@]*\)@.*$/\1/'`
        declared "$f" || spec_error "@size:$f@: no 'writes $f'"
        if [ -f "$f" ] ; then
            n=`wc -c < "$f" | tr -d ' '`
        else
            n="(no file $f)"
        fi
        re=`printf '%s\n' "$re" | sed -e "s/@size:$f@/$n/"`
    done
}

# expand, for a check: it fails when a stream has no value for a key
expanded () {
    expand "$1"
    if [ -n "$novalue" ] ; then
        fail "$stream $check: no line, or more than one, has the key:$novalue"
        return 1
    fi
    return 0
}

seq_stream=
seq_last=0
seq_ok=1

while IFS= read -r line ; do
    case $line in
        ''|'#'*) continue ;;
    esac
    stream=${line%% *}
    case $stream in
        out|out2|err|both|file=*) ;;
        *) continue ;;
    esac
    rest=${line#* }
    check=${rest%% *}
    expr=${rest#* }
    [ "$expr" = "$rest" ] && expr=

    if [ "$stream" = out2 ] && [ -z "$have_args2" ] ; then
        spec_error "out2: no 'args2' statement"
    fi
    file=`stream_file "$stream"`
    [ -n "$file" ] || spec_error "$stream: no 'writes' statement names the file"
    if [ ! -f "$file" ] ; then
        fail "$stream $check: the run left no $file"
        continue
    fi

    case $check in
        has)
            expanded "$expr" || continue
            if ! grep -q -E -e "$re" "$file" ; then
                fail "$stream has: no line matches: $re"
            fi
            ;;
        once)
            expanded "$expr" || continue
            n=`grep -c -E -e "$re" "$file"`
            if [ "$n" -ne 1 ] ; then
                fail "$stream once: $n lines match, not one: $re"
            fi
            ;;
        lacks)
            expanded "$expr" || continue
            if grep -q -E -e "$re" "$file" ; then
                fail "$stream lacks: a line matches: $re"
                grep -n -E -e "$re" "$file" | sed -e 's/^/    | /' -e 5q >&2
            fi
            ;;
        count)
            expanded "$expr" || continue
            expr=$re
            lo=${expr%% *}
            expr=${expr#* }
            hi=${expr%% *}
            expr=${expr#* }
            case $lo in
                ''|*[!0-9]*) spec_error "$stream count: two integers and an expression are wanted" ;;
            esac
            case $hi in
                ''|*[!0-9]*) spec_error "$stream count: two integers and an expression are wanted" ;;
            esac
            re=$expr
            n=`grep -c -E -e "$re" "$file"`
            if [ "$n" -lt "$lo" ] || [ "$n" -gt "$hi" ] ; then
                fail "$stream count: $n lines match, not $lo to $hi: $re"
            fi
            ;;
        seq)
            if [ "$stream" != "$seq_stream" ] ; then
                seq_stream=$stream
                seq_last=0
                seq_ok=1
            fi
            expanded "$expr" || continue
            if [ -n "$seq_ok" ] ; then
                grep -n -E -e "$re" "$file" | sed -e 's/:.*//' > "$seqlist"
                next=
                while read -r n ; do
                    if [ "$n" -gt "$seq_last" ] ; then
                        next=$n
                        break
                    fi
                done < "$seqlist"
                rm -f "$seqlist"
                if [ -n "$next" ] ; then
                    seq_last=$next
                else
                    fail "$stream seq: no line behind line $seq_last matches: $re"
                    seq_ok=
                fi
            fi
            ;;
        same)
            case $stream in
                out|err) ;;
                *) spec_error "$stream same: for out and err only" ;;
            esac
            plain_name "$expr" || spec_error "$stream same: '$expr' is not a plain file name"
            [ -r "$testdir/$expr" ] || spec_error "no $testdir/$expr"
            if ! cmp -s "$testdir/$expr" "$file" ; then
                fail "$stream same: differs from $testdir/$expr"
                diff "$testdir/$expr" "$file" | sed -e 's/^/    | /' -e 20q >&2
            fi
            ;;
        as)
            other=`stream_file "$expr"`
            [ -n "$other" ] || spec_error "$stream as: no stream '$expr'"
            if [ ! -f "$other" ] ; then
                fail "$stream as: the run left no $other"
            elif ! cmp -s "$other" "$file" ; then
                fail "$stream as: differs from $expr"
                diff "$other" "$file" | sed -e 's/^/    | /' -e 20q >&2
            fi
            ;;
        first)
            expanded "$expr" || continue
            if ! sed -e 1q "$file" | grep -q -E -e "$re" ; then
                fail "$stream first: the first line does not match: $re"
            fi
            ;;
        all)
            expanded "$expr" || continue
            if grep -q -v -E -e "$re" "$file" ; then
                fail "$stream all: a line does not match: $re"
                grep -n -v -E -e "$re" "$file" | sed -e 's/^/    | /' -e 5q >&2
            fi
            ;;
        distinct)
            expanded "$expr" || continue
            twice=`CHECK_CLI_RE=$re awk '{
                if (match($0, ENVIRON["CHECK_CLI_RE"])) {
                    part = substr($0, RSTART, RLENGTH)
                    if (part in seen)
                        print part
                    seen[part] = 1
                }
            }' "$file" | sed -e 5q | tr '\n' ' '`
            if [ -n "$twice" ] ; then
                fail "$stream distinct: on more than one line: $twice"
            fi
            ;;
        *)
            spec_error "$stream: unknown check '$check'"
            ;;
    esac
done < "$TEST"

# a spec that shows checks failing: the failures it names and no other
if [ -f "$mflist" ] ; then
    wrong=
    [ -f "$faillist" ] || : > "$faillist"
    while IFS= read -r t ; do
        if ! grep -q -F -e "$t" "$faillist" ; then
            echo "check_cli: $testname: FAILED mustfail: no failure holds: $t" >&2
            wrong=1
        fi
    done < "$mflist"
    want=`wc -l < "$mflist" | tr -d ' '`
    got=`wc -l < "$faillist" | tr -d ' '`
    if [ "$got" -ne "$want" ] ; then
        echo "check_cli: $testname: FAILED mustfail: $got failures, $want are named" >&2
        wrong=1
    fi
    if [ -z "$wrong" ] ; then
        echo "check_cli: $testname: these $want failures are the ones the spec names" >&2
        failed=
    else
        failed=1
    fi
fi
rm -f "$mflist" "$faillist"

if [ -n "$failed" ] ; then
    echo "check_cli: $testname: command: $cmdline" >&2
    echo "check_cli: $testname: standard output of the run:" >&2
    sed -e 's/^/    | /' "$out" >&2
    echo "check_cli: $testname: standard error of the run:" >&2
    sed -e 's/^/    | /' "$err" >&2
    if [ -n "$want_both" ] ; then
        echo "check_cli: $testname: the two in one pipe:" >&2
        sed -e 's/^/    | /' "$both" >&2
    fi
    if [ -n "$have_args2" ] ; then
        echo "check_cli: $testname: second run: $SPICE -n $args2 < /dev/null" >&2
        echo "check_cli: $testname: standard output of the second run:" >&2
        sed -e 's/^/    | /' "$out2" >&2
        echo "check_cli: $testname: standard error of the second run:" >&2
        sed -e 's/^/    | /' "$err2" >&2
    fi
    rm -rf "$home" "$scripts"
    exit 1
fi

rm -rf "$home" "$scripts" "$out" "$err" "$both" "$statusfile" "$out2" "$err2"
for w in $writes ; do
    rm -f "$w"
done
exit 0
