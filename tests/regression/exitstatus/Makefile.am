## Process this file with automake to produce Makefile.in

## Decks whose subject is the exit status of a batch run, and what the run
## said and left behind while returning it.  Unlike every other directory
## under tests/regression, these are not driven by tests/bin/check.sh: that
## script runs 'ngspice --batch' and discards the result.  '$?' appears
## nowhere in it, stderr is never redirected, and its only failure path is the
## diff of filtered stdout against a committed .out.  So a check.sh directory
## cannot see a status at all, and its FILTER strips 'Error' and 'Warning' as
## unanchored substrings, which would delete the subject of a deck that is
## about a diagnostic.  tests/regression/pipe/ is the one directory whose
## verdict is an exit status, but it drives 'ngspice -p', which never enters
## batch mode.  Hence tests/bin/check_status.sh, whose header documents the
## per-deck assertion files: .status (required), .err, .files, .mustfail.
##
## tests/lint/ is the in-tree precedent for a test directory that runs its own
## driver, and selftest-status.cir follows its selftest.lint: a deck whose
## .status is deliberately wrong and whose .mustfail names the check that has
## to report it.  It passes only while the driver can still fail, which is the
## one thing a harness directory owes its own suite.
##
## selftest-invoke.cir is the same idea for the fifth assertion file, .invoke,
## which says how the deck is invoked:
##
##     route  batch | stdin | notty     (batch is the default and the
##                                       behaviour of a deck with no .invoke)
##     flags  <words put on the command line before the deck>
##
## An unknown key, an unknown route, a repeated key or a 'flags' with no words
## is a broken test spec, not a test failure: the driver exits 1 through
## spec_error() and .mustfail never inverts it.  selftest-invoke.cir declares
## both keys and its .files asserts one artefact per key, so the entry fails
## -- as a self-test, loudly -- if the sidecar is ever read and dropped.
##
## The assertion files deliberately avoid the .out extension, which
## tests/.gitignore ignores globally.
##
## The four sim-status-* decks are doc/codex/issues/0069 criterion 3: the
## $sim_status guard, in the client's own deck shape (an analysis dot card
## AND a .control run, which is the combination that otherwise exits 0), plus
## its negative control and the three properties 0069's Resolution measures.
## They are the first decks anywhere under tests/ that mention sim_status.
##
## The three op-empty-* decks are doc/codex/issues/0072 criterion 6, which
## says in as many words that no existing harness can assert that fix.  They
## are the three deck shapes its criterion 1 names -- an .op dot card alone,
## with a .tran card, and with a .control run block -- each on a netlist with
## no non-ground node, which is the state that used to reach
## assert(plot_cur->pl_dvecs != NULL) in ft_cktcoms() and kill the process
## with SIGABRT.  op-empty-netlist.cir is that issue's reproducer byte for
## byte and carries no comment block for that reason; its .status sibling
## holds the commentary.  The criterion is "terminates normally, non-zero,
## with a diagnostic", so all three assert a status AND the stderr text, and
## the driver's signal check turns a regression back into two named failures.
##
## op-empty-stdin.cir and op-empty-notty.cir are the same six bytes again, and
## they are here for the other dimension of that criterion: not the three deck
## shapes but the three ROUTES into the one ft_cktcoms() call at main.c:1581.
## Each carries an .invoke -- 'route stdin' is 'ngspice -b -n < deck', 'route
## notty' is 'ngspice -n deck < /dev/null', the row 0072 calls the trap because
## no tty and no -i is batch mode whether or not anyone typed -b
## (main.c:1175).  The three shapes x three routes cross product is
## deliberately not built: the route dimension is what nothing asserted, the
## shape dimension is already covered above under the default batch route, and
## nine decks for one code path reached three ways is not worth the EXTRA_DIST.
##
## What these two decks prove, exactly.  They prove that the six-byte
## reproducer returns 1 with the three-line diagnostic and no signal when the
## driver is told to run it these two ways -- which is the property criterion 1
## asks for, and which used to be rc=134 on all three routes.  They do NOT
## witness the route from inside: the deck returns before any control language
## runs, so it cannot read $?batchmode or $inputdir, and the diagnostic is
## byte-identical on all three routes (measured, sha256 equal, stdout too).
## Measured consequence: deleting the 'route' line from either .invoke leaves
## the entry passing, because the default batch route produces the same verdict
## for this deck.  What holds the route honest is elsewhere -- the driver
## prints its exact command line on every failure, and selftest-invoke.cir
## asserts the two cp variables that do separate the routes.
##
## op-empty-raw.cir is those same six bytes a third time, and it is the one
## op-empty-* deck whose expected status is 0.  It is doc/codex/issues/0072
## criterion 5, which asks the opposite question from criterion 1: not "does
## this route report the mistake" but "is this route, which never reported it,
## unchanged by the fix, and is what it writes a valid raw file rather than a
## third thing".  Its .invoke carries no route -- the route is the default
## batch -- and one 'flags -r op-empty-raw.raw' line.  Under -r the run streams
## to a file: OUTpBeginPlot() calls fileInit() instead of plotInit()
## (src/frontend/outitf.c:494-:497), no plot is linked into plot_list,
## setcplot("op") in ft_cktcoms() answers NULL, and the dotcards.c:225 guard
## that makes the other five op-empty-* decks exit 1 is never reached.  It also
## puts this deck on the rflag arm of the batch epilogue, main.c:1561, and so
## on the other of ft_cktcoms()'s two call sites, main.c:1573 with terse=TRUE;
## every other deck about the simulator's behaviour here arrives at main.c:1581
## with terse=FALSE.  (selftest-invoke.cir carries a 'flags -r' line too and
## takes the same arm, but its subject is the driver, not the simulator.)  Zero
## is therefore the correct status and not a bug; the .status sibling says so
## at length so that a reader who finds one 0 among five 1s does not "fix" it.
##
## Unlike the two route decks above, this one DOES witness its own sidecar.
## Its .files asserts the rawfile's presence and two header lines that are
## neither clock- nor build-specific -- 'No. Variables: 0', which is the whole
## of criterion 5, and 'Plotname: Operating Point'.  Delete the flags line and
## no rawfile is written, so all three fail.  It is, with selftest-invoke.cir,
## one of the only two committed decks in this directory whose .invoke is
## load-bearing.
##
## behav-r-model-warn.cir is here for its stderr, not its status, which is 0.
## It is the diagnostic half of the R->B model carry: when inp_compat()
## rewrites a resistor into a B source and cannot carry the card's .model (no
## such model, two of them that differ, tce, a model that uses temper), or carries a TC
## onto an expression that already has one, it says so on stderr, and
## check.sh's FILTER would delete every one of those lines.  The numbers are
## asserted by tests/regression/temper/temper-res-behav-1.cir.
##
## The nine model-* decks are doc/codex/issues/0074: a .model card with no
## type, or with no name either, used to kill a deck that has .if with
## SIGSEGV, where the same card without .if stops with "no model type given"
## and 1.  model-typeless-noif.cir is that unchanged control.
## model-typeless-if.cir and model-bare-if.cir are the two ways into the macro
## expander's crash, model-bare-if-subckt.cir the way into modtranslate()'s,
## and model-typeless-if-subckt.cir a subcircuit card that crashed in the
## expander and would otherwise have reached the parser as a warning.
## model-typeless-if-dead.cir puts the card in a branch that is not taken, so
## its status is 0.  model-typeless-after-if.cir has no .if itself: its
## .control block reads a deck with .if and then one with the bad card,
## because the flag that marks a deck as having .if is never cleared.
## model-typeless-if-dead-behav.cir and model-typeless-if-live-behav.cir add
## an R that the R->B rewrite converts and that names a .model, so the .model
## lists are built for the rewrite before the .if is decided: the dead-branch
## card must not stop that deck (status 0), and the live-branch card must
## still give the diagnostic and 1.
##
## interp-save-unknown.cir is here for its stderr and its status as well: a
## batch run into a rawfile with "option interp" and a saved name that does
## not exist. The warning for the name is given once, where it was repeated
## for the timepoints that get no row, and the run ends with 0, where the
## zeros written for those timepoints overran the buffer of a row of the
## binary file and the run ended with 1. Its .invoke is load-bearing: no -r,
## no rawfile. The rows are read in tests/regression/pipe.
##
## rawfile-ac-device.cir is a batch run of an ac analysis into an ASCII
## rawfile, with saved values of devices that are real numbers and an
## integer. Its .files holds the line of each value: a complex number with
## the imaginary part 0, where the value was written as one number and load
## refused the file. Status and stderr are those of a normal run with one
## unknown saved name. Its .invoke is load-bearing: no -r, no rawfile. The
## file is read back, in both formats, in tests/regression/pipe.
##
## rawfile-op-complex.cir and rawfile-device-flag.cir are batch runs into a
## rawfile with a saved value of a device that is not a real number. The
## first saves a complex value in an operating point, whose rows are real,
## into a binary file: one warning and a 0, where the two numbers of the
## value went behind the buffer of the row and the run ended with 134. The
## second saves two flags in an ac analysis and an operating point, into an
## ASCII file: its .files holds the line of each flag, 1 or 0 as an integer
## is written, where the writer printed "unsupported data type" at every
## point and left the row short. rawfile-device-instance.cir saves a value
## that names another device, the source that controls a current
## controlled source, in an operating point, into an ASCII file: one
## warning and a 0 with the resistance behind it, where the row was one
## value short. It holds the last arm of the rule, "not a number". Their
## .invoke is load-bearing: no -r, no rawfile. Such files are read back in
## tests/regression/pipe.
##
## accuracy-bad-word.cir is the option accuracy with a word that is none of
## its three: the message, which is on the standard error, and the run that
## goes on with status 0. What the option does to a transient is in
## tests/regression/pipe, accuracy-*.cmd.
##
## The tran-temp-refused-* decks are a schedule of the temperature on a
## transient analysis that cannot be read (doc/claude/specs/
## tran-temperature.md): it is refused with its reason and the analysis is
## not run without it. tran-temp-refused-card.cir and
## tran-temp-refused-uic.cir have it on the .tran card: status 1, the reason
## on the standard error, and no rawfile, which their .invoke asks for.
## tran-temp-refused-empty.cir and tran-temp-refused-empty-vec.cir are such
## cards with a word that has its '=' and no value, at the end of the card
## and before its next word: the reason is the one of the card reader, not
## an error of numparam.
## tran-temp-refused-line.cir has the ten kinds on 'tran' lines of a
## control section, which goes on behind each: status 0 when none of them
## left a plot, and their reasons. The reasons are read in the capture
## of the standard error that the driver makes, <base>.stderr, with the
## 'grep' of .files: the whole of it is not known before the messages are
## written, so there is no .err. What a schedule that can be read does is in
## tests/regression/temper, tran-temp-*.cir. tran-temp-refused-more.cir has
## the words of a schedule that stand alone or have no value, and a word
## behind 'uic' that the line does not know: five lines that are refused
## with their reason, and one whose words are given twice and whose last
## ones count. tran-temp-refused-cider.cir, of a build with CIDER, is a
## schedule that can be read in a circuit that cannot take it, one with a
## numerical device: the line is refused with an error that names the
## device, and 'option temp' in a transient of that circuit that is
## stopped leaves the run at its temperature and says so.
##
## The two tran-temp-number-* decks are the values of such a schedule
## (section 4.1 of that specification, doc/codex/issues/0124): a value is
## a number as a card has one, with a scale factor and letters behind it,
## and a word that only begins like a number is none. tran-temp-number-
## line.cir has the rows of the table of the specification on 'tran'
## lines, each as a time and as a temperature: the lines with a number run
## with its value, the others are refused with the value and its place.
## tran-temp-number-card.cir has 0x55 on the .tran card: status 1, the
## reason, and no rawfile.
##
## The tran-infotimes-* decks are the word infotimes of a transient
## analysis, a list of times (doc/claude/specs/tran-infotimes.md). What a
## list that can be read does to the run is in tests/regression/infotimes;
## here is what is said. tran-infotimes-refused-line.cir has the kinds of a
## list that cannot be read on 'tran' lines of a control section, which
## goes on behind each: status 0 when none of them left a plot, and the
## whole of the standard error in its .err, 'Error:' with the one reason
## of each line and the line behind it, in the order of the lines; the
## 'grep' of .files reads the reasons once more, one by one. The
## five other tran-infotimes-refused-* decks have one kind each on the
## .tran card: status 1, the reason on a line of its own, and no rawfile.
## -empty and -empty-uic are the word with its '=' and no value, at the end
## of the card and before 'uic': the reason is the one of the card reader,
## not an error of numparam. tran-infotimes-outside.cir has lists with
## times that the run does not reach, which is no error: every line runs,
## status 0, and the standard error is one warning for each such line and
## nothing else. Its .err holds the whole of it, so a second warning for a
## line that has several such times, and a warning for a line that has
## none, fail it; one of the latter has tstop in another spelling than
## that of the line, 100n beside 1e-7, which is read as a number that
## differs in its last digit. tran-infotimes-outside-card.cir is such a
## list on the .tran card of a batch run: status 0, the rawfile, and the
## one warning.
##
## The tran-infodevices-* decks are the word infodevices beside such a
## list, the names of the devices whose values are kept (section 5.12 of
## that specification; what the names do to the plot is in
## tests/regression/infotimes, infodevices*.cir). tran-infodevices-
## refused-line.cir has the kinds of a list that cannot be used on 'tran'
## lines, with the whole of the standard error in its .err, and the three
## other tran-infodevices-refused-* decks have one kind each on the .tran
## card: the word on a card without a list of times (-alone), brackets
## with no name (-empty), and the word with its '=' and 'uic' behind it
## (-empty-uic). tran-infodevices-nomatch.cir has names that no device of
## the circuit has, which is no error: every line runs, status 0, and the
## standard error is one warning for each such line, with the first three
## of the names and how many more there are, and nothing else.
## tran-infodevices-nomatch-card.cir is such a name on the .tran card of
## a batch run: status 0, the rawfile with its second plot, and the one
## warning.
##
## tran-temp-refused-vec-uic.cir and tran-temp-refused-step-uic.cir are
## 'param_vec=' and 'param_step=' with no value and 'uic' behind them on
## the .tran card: the reason is that of the word, as for 'infotimes= uic',
## and not 'Undefined parameter [uic]' of numparam.
##
## The two control-refused-* decks are a line of a control section that
## the command reader does not run, because it has more words than its
## command takes, or fewer (doc/codex/issues/0124). It is an error that
## names the command, the number of words and the bound.
## control-refused-analysis.cir has such a line of 'ac' behind an operating
## point that ran: $sim_status is 1 behind it and the run ends with status
## 1, as with an analysis that failed. control-refused-command.cir has two
## of 'strcmp', which is no analysis: status 0, as a command that fails
## and is no analysis leaves it.
##
## The five resume-* decks are 'resume', which goes on with a run that was
## stopped and says how it ended as the command that began the run does
## (doc/codex/issues/0129). resume-aborts.cir has a resumed part that is
## aborted: $sim_status is 1 behind it, 'endreply' counts the command, and
## the batch run, which reads the variable at its end, ends with status 1.
## resume-loop.cir is the deck of a program that runs a long transient in
## parts, 'stop after' and 'resume' in a loop that goes on while the run
## has the rows of its target, and the guard on $sim_status behind the
## loop, with no part that fails: status 0, the lines of the deck, the
## rows in the file that it writes, and the whole of the standard error in
## its .err. resume-loop-aborts.cir is that deck with a part that aborts:
## the loop is left, the guard fires, status 1. resume-ended.cir is a
## 'resume' behind a transient that has reached its end, which that loop
## gives when the run ends on a target: it starts the run of the deck,
## which has none, and $sim_status is 0 behind it as it was. resume-loop.cir
## and resume-ended.cir are the controls: they passed before the change as
## they do now. resume-refused.cir has the three ways in which 'resume'
## does not begin, the file of the run that cannot be opened, a circuit
## that is not parsed and no circuit: each is counted and leaves
## $sim_status alone, as 'tran' and 'run' do. What 'endreply' says to a
## program on a pipe is in tests/regression/pipeserver, serve-resume.srv.
##
## The two stop-ended-* decks are a transient that ends on the row of a
## stop: the stop is met and said, the simulator ends the run there, and
## the request to stop that was made for it is not taken by the analysis
## behind the run, which used to be given up (doc/codex/issues/0130).
## stop-ended-op.cir has an 'op' behind such a transient, with 'stop when'
## and with 'stop after', the stop met again by the next transient, and a
## stop that no row meets as its control. stop-ended-loop.cir is the deck
## of the program of resume-loop.cir with targets on which the run ends:
## the guard behind the loop passes, as it did, and the analysis behind the
## guard runs. What is left of the count of a 'step' behind such a run, and
## the answers on a pipe, are in tests/regression/pipeserver,
## serve-stop-ended.srv. step-left-quit.cir is a control of that count,
## which passed before as it does now: a 'step' whose run ends with a part
## of its count left, a transient that is aborted in its operating point,
## and 'quit'. The count is given up with the run, and the 'step' is then
## as one that was not given; with the count alone set to nothing, 'quit'
## would end the plot of the aborted transient a second time, a
## segmentation fault.
##
## The six resume-destroyed* and resume-changed decks are a run that is
## stopped, with its plot destroyed or vectors of it removed during the
## stop, and resumed: the run kept the plot and its vectors as it had made
## them and wrote its next rows into memory that was freed, a segmentation
## fault in six or seven runs of ten (doc/codex/issues/0127). They assert on
## what the run leaves, the plots of the list, the plot in use, the rows of
## each plot against those of a run that was stopped and resumed with
## nothing destroyed, $sim_status, the status and the whole of the standard
## error, and not on a crash. resume-destroyed.cir has 'destroy <the plot>'
## and 'destroy all': the run goes on, says so in one line, and the rows
## behind the stop are the first of a new plot, which is the plot in use;
## 'stop after' still counts the rows of the run, 'step' its next rows, and
## 'stop when' reads the new plot; with the plot of another run destroyed
## the run goes on in its own, as before; and a plot that 'load' or
## 'setplot new' makes behind the destroy, in the memory that the plot of
## the run had, is not taken for that plot. resume-destroyed-ac.cir is an
## ac analysis, a dc sweep and a noise analysis: the new plot has the
## logarithmic scale of the analysis, and 'print' puts its scale in front
## of the columns. resume-destroyed-interp.cir is
## the same with the variable interp, where the rows that the stop had kept
## back are the first of the new plot. resume-destroyed-infotimes.cir has
## the second plot of a transient with infotimes beside the plot of the
## run, and each of the two, and both, destroyed.
## resume-destroyed-rawfile.cir is a run into a file, which has no plot in
## memory: 'destroy all' during its stop changes nothing, before and now.
## resume-changed.cir has what leaves the plot in place: a vector without
## rows that 'remzerovec' removes, as before; a vector that 'unlet'
## removes, which gets no more rows; and a vector of an ac analysis that a
## 'let' has made real, where the resume ended with a segmentation fault
## every time. Then the scale of the plot removed: the plot is left with
## the rows that it has, and the run goes on in a new one. Its last part
## has a vector that the user makes by the name of one that was removed,
## in the memory that this one had: it is not a vector of the run.
## The answers on a pipe are in tests/regression/pipeserver,
## serve-resume-destroyed.srv, and an iplot across such a resume in
## tests/regression/pipe, resume-destroyed-iplot.cmd.
##
## The four *-rawfile decks named for a reset or a remcirc are a batch run
## into a rawfile, 'ngspice -b -r <file> <deck>', which is how a schematic
## editor starts a simulation: behind the control section the analyses of
## the cards are run into the file, and before that the event data of the
## circuit that the XSPICE layer names is switched off. 'reset' builds the
## new circuit beside the loaded one and gives the old one back, which
## left the layer with no circuit: that run ended with a segmentation
## fault and no file, with any deck (doc/codex/issues/0133).
## reset-rawfile.cir has a 'reset' that goes through, and
## reset-fails-rawfile.cir one that fails, where the circuit that stays is
## run: status 0, the lines of the control section, and the plot and the
## values of the file. remcirc-rawfile.cir removes the circuit, so the
## layer rightly names none: the run says that no circuit is loaded and
## ends with status 1, where it ended with the same fault.
## reset-rawfile-plain.cir is the control, the deck without the reset,
## which passed before as it does now. Their .invoke is load-bearing: no
## -r, no run behind the control section. What the commands of the event
## nodes answer behind a reset is in tests/xspice/digital,
## reset-event-nodes.cir, and a server in tests/regression/pipeserver,
## serve-reset-fails-event.srv.
##
## The four resume-cards-* decks have more than one analysis card and a
## run that is stopped and resumed (doc/codex/issues/0135). A 'resume'
## called every card of the run again, on the circuit that the stopped
## one stood in, and a stop did not hold the run: the cards behind the
## stopped one were done in the stopped part. Now a stop holds the run at
## the analysis that is stopped, and the 'resume' goes on with that one,
## leaves those in front of it alone and begins those behind it. Each
## deck does the whole run first and then the run in parts, with 'stop
## after', which asks for no point of its own, and asserts that the parts
## have the rows and the numbers of the whole. resume-cards-dc.cir is a
## .dc card in front of the stopped .tran card, and resume-cards-ac.cir
## an .ac card that is stopped with a .tran card behind it: both ended
## with a segmentation fault at the 'resume'. resume-cards-op.cir is a
## diode stage with an .op card in front of the stopped .tran card,
## where the status was 0 and the transient went on with wrong values,
## 225 rows and a peak of 1.5791 V for 220 and 1.27533 V.
## resume-cards-two.cir is a .dc and a .tran card that one stop stops one
## after the other, with two 'resume': the transient was aborted,
## "Timestep too small". A circuit with event nodes is in
## tests/xspice/digital, resume-cards-event.cir, and a server in
## tests/regression/pipeserver, serve-resume-cards.srv.
## resume-cards-refused-cider.cir, of a build with CIDER, holds one of
## the things that a card gets where the 'resume' begins it behind the
## stopped one: an .ac card that is stopped, and behind it a .tran card
## with a schedule of the temperature in a circuit with a numerical
## device. The transient is refused at the 'resume', with the one error
## that names the device, and is not run. The other calls of a card that
## begins so are in tests/xspice/digital, resume-cards-event-two.cir, and
## in tests/osdi, resume-cards-setup.cmd.
##
## The redirect-* decks are doc/codex/issues/0146: a redirection that
## fails in a batch run, so that its command is not run, ends the run
## with status 1. redirect-lost.cir has an output and an input into a
## directory that does not exist, and asserts the line of each command,
## that the deck goes on behind them, and the line at the end of the run
## with the count. redirect-lost-quit.cir and redirect-lost-quit-zero.cir
## end with 'quit' and 'quit 0', which are 1 as well;
## redirect-lost-quit-three.cir ends with 'quit 3', which stays 3 and has
## no line at the end. redirect-lost-dotcard.cir runs its analysis from
## the cards. redirect-refused.cir has a redirection without a file and
## one onto a file that noclobber keeps. redirect-kept.cir is the
## negative control: a redirection that is opened, and a command that
## fails without one, leave the status 0. A run that is no batch run is
## tests/regression/features/redirect-lost-pipe.cli, and a server
## tests/regression/pipeserver/serve-redirect-lost.srv.
##
## The two temper-brace-open decks have the word temper behind a brace
## that is opened and never closed (doc/codex/issues/0141). The reader
## prepares the expressions in braces that have the word, and looked for
## the closing brace of this one without asking whether there is one:
## the run ended with a segmentation fault, where the same card with
## another word gets two lines of numparam that name the piece.
## temper-brace-open.cir has the brace in a value of a diode line,
## area={2*temper, and temper-brace-open-text.cir in a text between
## double quotes on the line of a Verilog-A module, tag="x { temper y",
## which keeps its quotes in a build with OSDI. Both assert status 1 and
## the lines of numparam on the standard error; a death by a signal is
## the driver's own failure.

TESTS = tran-empty-netlist.cir selftest-status.cir selftest-invoke.cir \
	sim-status-guard.cir sim-status-guard-ok.cir \
	sim-status-properties.cir sim-status-unset.cir \
	op-empty-netlist.cir op-empty-tran.cir op-empty-control.cir \
	op-empty-stdin.cir op-empty-notty.cir op-empty-raw.cir \
	behav-r-model-warn.cir \
	model-typeless-noif.cir model-typeless-if.cir model-bare-if.cir \
	model-typeless-if-subckt.cir model-bare-if-subckt.cir \
	model-typeless-if-dead.cir model-typeless-after-if.cir \
	model-typeless-if-dead-behav.cir model-typeless-if-live-behav.cir \
	interp-save-unknown.cir rawfile-ac-device.cir \
	rawfile-op-complex.cir rawfile-device-flag.cir \
	rawfile-device-instance.cir \
	accuracy-bad-word.cir \
	tran-temp-refused-card.cir tran-temp-refused-uic.cir \
	tran-temp-refused-line.cir tran-temp-refused-more.cir \
	tran-temp-refused-empty.cir tran-temp-refused-empty-vec.cir \
	tran-temp-number-line.cir tran-temp-number-card.cir \
	tran-infotimes-refused-line.cir tran-infotimes-refused-empty.cir \
	tran-infotimes-refused-empty-uic.cir \
	tran-infotimes-refused-number.cir tran-infotimes-refused-comma.cir \
	tran-infotimes-refused-finite.cir \
	tran-infotimes-outside.cir tran-infotimes-outside-card.cir \
	tran-infodevices-refused-line.cir tran-infodevices-refused-alone.cir \
	tran-infodevices-refused-empty.cir \
	tran-infodevices-refused-empty-uic.cir \
	tran-infodevices-nomatch.cir tran-infodevices-nomatch-card.cir \
	tran-temp-refused-vec-uic.cir tran-temp-refused-step-uic.cir \
	control-refused-analysis.cir control-refused-command.cir \
	resume-aborts.cir resume-loop.cir resume-loop-aborts.cir \
	resume-ended.cir resume-refused.cir \
	stop-ended-op.cir stop-ended-loop.cir step-left-quit.cir \
	resume-destroyed.cir resume-destroyed-interp.cir \
	resume-destroyed-infotimes.cir resume-destroyed-rawfile.cir \
	resume-changed.cir resume-destroyed-ac.cir \
	reset-rawfile.cir reset-rawfile-plain.cir \
	reset-fails-rawfile.cir remcirc-rawfile.cir \
	resume-cards-dc.cir resume-cards-ac.cir \
	resume-cards-op.cir resume-cards-two.cir \
	temper-brace-open.cir \
	redirect-lost.cir redirect-lost-quit.cir \
	redirect-lost-quit-zero.cir redirect-lost-quit-three.cir \
	redirect-lost-dotcard.cir redirect-refused.cir redirect-kept.cir

# A numerical device, which a build has with --enable-cider.
if CIDER_WANTED
TESTS += tran-temp-refused-cider.cir resume-cards-refused-cider.cir
endif

# The line of a Verilog-A module keeps the quotes of a text in a build
# with OSDI, and the text of numparam has the closing one.
if OSDI_WANTED
TESTS += temper-brace-open-text.cir
endif

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) \
	$(SHELL) $(top_srcdir)/tests/bin/check_status.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	tran-empty-netlist.status \
	tran-empty-netlist.err \
	tran-empty-netlist.files \
	selftest-status.status \
	selftest-status.mustfail \
	selftest-invoke.status \
	selftest-invoke.mustfail \
	selftest-invoke.invoke \
	selftest-invoke.files \
	sim-status-guard.status \
	sim-status-guard.files \
	sim-status-guard-ok.status \
	sim-status-guard-ok.files \
	sim-status-properties.status \
	sim-status-unset.status \
	sim-status-unset.err \
	op-empty-netlist.status \
	op-empty-netlist.err \
	op-empty-netlist.files \
	op-empty-tran.status \
	op-empty-tran.err \
	op-empty-control.status \
	op-empty-control.err \
	op-empty-stdin.status \
	op-empty-stdin.err \
	op-empty-stdin.invoke \
	op-empty-notty.status \
	op-empty-notty.err \
	op-empty-notty.invoke \
	op-empty-raw.status \
	op-empty-raw.invoke \
	op-empty-raw.files \
	behav-r-model-warn.status \
	behav-r-model-warn.err \
	model-typeless-noif.status \
	model-typeless-noif.err \
	model-typeless-if.status \
	model-typeless-if.err \
	model-bare-if.status \
	model-bare-if.err \
	model-typeless-if-subckt.status \
	model-typeless-if-subckt.err \
	model-bare-if-subckt.status \
	model-bare-if-subckt.err \
	model-typeless-if-dead.status \
	model-typeless-if-dead.err \
	model-typeless-after-if.status \
	model-typeless-after-if.err \
	model-typeless-if-dead-behav.status \
	model-typeless-if-dead-behav.err \
	model-typeless-if-live-behav.status \
	model-typeless-if-live-behav.err \
	interp-save-unknown.status \
	interp-save-unknown.invoke \
	interp-save-unknown.err \
	interp-save-unknown.files \
	rawfile-ac-device.status \
	rawfile-ac-device.invoke \
	rawfile-ac-device.err \
	rawfile-ac-device.files \
	rawfile-op-complex.status \
	rawfile-op-complex.invoke \
	rawfile-op-complex.err \
	rawfile-op-complex.files \
	rawfile-device-flag.status \
	rawfile-device-flag.invoke \
	rawfile-device-flag.err \
	rawfile-device-flag.files \
	rawfile-device-instance.status \
	rawfile-device-instance.invoke \
	rawfile-device-instance.err \
	rawfile-device-instance.files \
	accuracy-bad-word.status \
	accuracy-bad-word.err \
	tran-temp-refused-card.status \
	tran-temp-refused-card.invoke \
	tran-temp-refused-card.files \
	tran-temp-refused-uic.status \
	tran-temp-refused-uic.invoke \
	tran-temp-refused-uic.files \
	tran-temp-refused-line.status \
	tran-temp-refused-line.files \
	tran-temp-refused-more.status \
	tran-temp-refused-more.files \
	tran-temp-refused-empty.status \
	tran-temp-refused-empty.invoke \
	tran-temp-refused-empty.files \
	tran-temp-refused-empty-vec.status \
	tran-temp-refused-empty-vec.invoke \
	tran-temp-refused-empty-vec.files \
	tran-temp-refused-cider.cir \
	tran-temp-refused-cider.status \
	tran-temp-refused-cider.files \
	tran-temp-number-line.status \
	tran-temp-number-line.files \
	tran-temp-number-card.status \
	tran-temp-number-card.invoke \
	tran-temp-number-card.files \
	tran-infotimes-refused-line.status \
	tran-infotimes-refused-line.err \
	tran-infotimes-refused-line.files \
	tran-infotimes-refused-empty.status \
	tran-infotimes-refused-empty.invoke \
	tran-infotimes-refused-empty.files \
	tran-infotimes-refused-empty-uic.status \
	tran-infotimes-refused-empty-uic.invoke \
	tran-infotimes-refused-empty-uic.files \
	tran-infotimes-refused-number.status \
	tran-infotimes-refused-number.invoke \
	tran-infotimes-refused-number.files \
	tran-infotimes-refused-comma.status \
	tran-infotimes-refused-comma.invoke \
	tran-infotimes-refused-comma.files \
	tran-infotimes-refused-finite.status \
	tran-infotimes-refused-finite.invoke \
	tran-infotimes-refused-finite.files \
	tran-infotimes-outside.status \
	tran-infotimes-outside.err \
	tran-infotimes-outside-card.status \
	tran-infotimes-outside-card.invoke \
	tran-infotimes-outside-card.err \
	tran-infotimes-outside-card.files \
	tran-infodevices-refused-line.status \
	tran-infodevices-refused-line.err \
	tran-infodevices-refused-line.files \
	tran-infodevices-refused-alone.status \
	tran-infodevices-refused-alone.invoke \
	tran-infodevices-refused-alone.files \
	tran-infodevices-refused-empty.status \
	tran-infodevices-refused-empty.invoke \
	tran-infodevices-refused-empty.files \
	tran-infodevices-refused-empty-uic.status \
	tran-infodevices-refused-empty-uic.invoke \
	tran-infodevices-refused-empty-uic.files \
	tran-infodevices-nomatch.status \
	tran-infodevices-nomatch.err \
	tran-infodevices-nomatch-card.status \
	tran-infodevices-nomatch-card.invoke \
	tran-infodevices-nomatch-card.err \
	tran-infodevices-nomatch-card.files \
	tran-temp-refused-vec-uic.status \
	tran-temp-refused-vec-uic.invoke \
	tran-temp-refused-vec-uic.files \
	tran-temp-refused-step-uic.status \
	tran-temp-refused-step-uic.invoke \
	tran-temp-refused-step-uic.files \
	control-refused-analysis.status \
	control-refused-analysis.files \
	control-refused-command.status \
	control-refused-command.files \
	resume-aborts.status \
	resume-aborts.files \
	resume-loop.status \
	resume-loop.err \
	resume-loop.files \
	resume-loop-aborts.status \
	resume-loop-aborts.files \
	resume-ended.status \
	resume-ended.err \
	resume-ended.files \
	resume-refused.status \
	resume-refused.files \
	stop-ended-op.status \
	stop-ended-op.err \
	stop-ended-op.files \
	stop-ended-loop.status \
	stop-ended-loop.err \
	stop-ended-loop.files \
	step-left-quit.status \
	step-left-quit.files \
	resume-destroyed.status \
	resume-destroyed.err \
	resume-destroyed.files \
	resume-destroyed-interp.status \
	resume-destroyed-interp.err \
	resume-destroyed-interp.files \
	resume-destroyed-infotimes.status \
	resume-destroyed-infotimes.err \
	resume-destroyed-infotimes.files \
	resume-destroyed-rawfile.status \
	resume-destroyed-rawfile.err \
	resume-destroyed-rawfile.files \
	resume-changed.status \
	resume-changed.err \
	resume-changed.files \
	resume-destroyed-ac.status \
	resume-destroyed-ac.err \
	resume-destroyed-ac.files \
	reset-rawfile.status \
	reset-rawfile.invoke \
	reset-rawfile.err \
	reset-rawfile.files \
	reset-rawfile-plain.status \
	reset-rawfile-plain.invoke \
	reset-rawfile-plain.files \
	reset-fails-rawfile.status \
	reset-fails-rawfile.invoke \
	reset-fails-rawfile.err \
	reset-fails-rawfile.files \
	remcirc-rawfile.status \
	remcirc-rawfile.invoke \
	remcirc-rawfile.err \
	remcirc-rawfile.files \
	resume-cards-dc.status \
	resume-cards-dc.err \
	resume-cards-dc.files \
	resume-cards-ac.status \
	resume-cards-ac.err \
	resume-cards-ac.files \
	resume-cards-op.status \
	resume-cards-op.err \
	resume-cards-op.files \
	resume-cards-two.status \
	resume-cards-two.err \
	resume-cards-two.files \
	resume-cards-refused-cider.cir \
	resume-cards-refused-cider.status \
	resume-cards-refused-cider.err \
	resume-cards-refused-cider.files \
	temper-brace-open.status \
	temper-brace-open.err \
	temper-brace-open-text.cir \
	temper-brace-open-text.status \
	temper-brace-open-text.err \
	redirect-lost.status redirect-lost.files \
	redirect-lost-quit.status redirect-lost-quit.files \
	redirect-lost-quit-zero.status redirect-lost-quit-zero.files \
	redirect-lost-quit-three.status redirect-lost-quit-three.err \
	redirect-lost-dotcard.status redirect-lost-dotcard.files \
	redirect-refused.status redirect-refused.files \
	redirect-kept.status redirect-kept.files redirect-kept.err

# The driver captures each run's stdout and stderr into the build directory
# and filters the latter in place; tran-empty-netlist.files asserts that the
# default rawfile was not written, and the driver deletes that path before the
# run, so a stale one has to be cleanable too.  sim-status-guard-ok.cir writes
# its rawfile from inside its .control block and sim-status-guard.cir would if
# its guard ever stopped firing, so both names are listed here whether or not
# the run that produced them passed.  selftest-invoke.cir leaves two artefacts
# behind on a passing run, one per .invoke key: selftest-invoke.raw, which the
# 'flags -r' line causes, and selftest-invoke.evidence, which its .control
# block writes so that the route can be read off a file.  op-empty-raw.cir
# leaves one for the same reason -- op-empty-raw.raw, which its own 'flags -r'
# line causes and which its .files asserts on.  model-typeless-after-if.cir
# leaves the two decks its .control block writes, mtai_if.cir and
# mtai_bad.cir, and resume-refused.cir the one that its block writes,
# resume-refused-bad.cir.  resume-loop.cir and resume-loop-aborts.cir each
# leave the rawfile that the deck writes behind its loop, and
# stop-ended-loop.cir the file of the last part of its run, under the name
# that its loop gives it, or under the one it is written with if the run
# ends between the two.  resume-destroyed-rawfile.cir leaves the file that
# its run writes, and resume-destroyed.cir the one that it writes the plot
# of a stopped run into, to load it.  reset-rawfile.cir,
# reset-rawfile-plain.cir and reset-fails-rawfile.cir each leave the file
# that their 'flags -r' line causes; remcirc-rawfile.cir leaves none, and
# its name is here for a run that goes wrong.
#
# 'core' and 'core.*' are here for five of the six op-empty-* decks -- every
# one but op-empty-raw.cir, whose whole subject is that its route never
# aborted.  No committed deck dumps one now, and that is the point of them:
# the state the other five assert used to abort, and an abort leaves a core
# file in whichever directory the run was made from, which is this one.  A
# regression that fails those decks should not also leave an unlisted artefact
# behind.
CLEANFILES = \
	tran-empty-netlist.stdout tran-empty-netlist.stderr \
	tran-empty-netlist.stderr.filtered tran-empty-netlist.stderr.expected \
	selftest-status.stdout selftest-status.stderr \
	selftest-status.stderr.filtered selftest-status.stderr.expected \
	selftest-invoke.stdout selftest-invoke.stderr \
	selftest-invoke.stderr.filtered selftest-invoke.stderr.expected \
	selftest-invoke.raw selftest-invoke.evidence \
	sim-status-guard.stdout sim-status-guard.stderr \
	sim-status-guard.stderr.filtered sim-status-guard.stderr.expected \
	sim-status-guard.raw \
	sim-status-guard-ok.stdout sim-status-guard-ok.stderr \
	sim-status-guard-ok.stderr.filtered sim-status-guard-ok.stderr.expected \
	sim-status-guard-ok.raw \
	sim-status-properties.stdout sim-status-properties.stderr \
	sim-status-properties.stderr.filtered sim-status-properties.stderr.expected \
	sim-status-unset.stdout sim-status-unset.stderr \
	sim-status-unset.stderr.filtered sim-status-unset.stderr.expected \
	op-empty-netlist.stdout op-empty-netlist.stderr \
	op-empty-netlist.stderr.filtered op-empty-netlist.stderr.expected \
	op-empty-tran.stdout op-empty-tran.stderr \
	op-empty-tran.stderr.filtered op-empty-tran.stderr.expected \
	op-empty-control.stdout op-empty-control.stderr \
	op-empty-control.stderr.filtered op-empty-control.stderr.expected \
	op-empty-stdin.stdout op-empty-stdin.stderr \
	op-empty-stdin.stderr.filtered op-empty-stdin.stderr.expected \
	op-empty-notty.stdout op-empty-notty.stderr \
	op-empty-notty.stderr.filtered op-empty-notty.stderr.expected \
	op-empty-raw.stdout op-empty-raw.stderr \
	op-empty-raw.stderr.filtered op-empty-raw.stderr.expected \
	behav-r-model-warn.stdout behav-r-model-warn.stderr \
	behav-r-model-warn.stderr.filtered behav-r-model-warn.stderr.expected \
	model-typeless-noif.stdout model-typeless-noif.stderr \
	model-typeless-noif.stderr.filtered model-typeless-noif.stderr.expected \
	model-typeless-if.stdout model-typeless-if.stderr \
	model-typeless-if.stderr.filtered model-typeless-if.stderr.expected \
	model-bare-if.stdout model-bare-if.stderr \
	model-bare-if.stderr.filtered model-bare-if.stderr.expected \
	model-typeless-if-subckt.stdout model-typeless-if-subckt.stderr \
	model-typeless-if-subckt.stderr.filtered \
	model-typeless-if-subckt.stderr.expected \
	model-bare-if-subckt.stdout model-bare-if-subckt.stderr \
	model-bare-if-subckt.stderr.filtered model-bare-if-subckt.stderr.expected \
	model-typeless-if-dead.stdout model-typeless-if-dead.stderr \
	model-typeless-if-dead.stderr.filtered \
	model-typeless-if-dead.stderr.expected \
	model-typeless-after-if.stdout model-typeless-after-if.stderr \
	model-typeless-after-if.stderr.filtered \
	model-typeless-after-if.stderr.expected \
	model-typeless-if-dead-behav.stdout model-typeless-if-dead-behav.stderr \
	model-typeless-if-dead-behav.stderr.filtered \
	model-typeless-if-dead-behav.stderr.expected \
	model-typeless-if-live-behav.stdout model-typeless-if-live-behav.stderr \
	model-typeless-if-live-behav.stderr.filtered \
	model-typeless-if-live-behav.stderr.expected \
	interp-save-unknown.stdout interp-save-unknown.stderr \
	interp-save-unknown.stderr.filtered interp-save-unknown.stderr.expected \
	interp-save-unknown.raw \
	rawfile-ac-device.stdout rawfile-ac-device.stderr \
	rawfile-ac-device.stderr.filtered rawfile-ac-device.stderr.expected \
	rawfile-ac-device.raw \
	rawfile-op-complex.stdout rawfile-op-complex.stderr \
	rawfile-op-complex.stderr.filtered rawfile-op-complex.stderr.expected \
	rawfile-op-complex.raw \
	rawfile-device-flag.stdout rawfile-device-flag.stderr \
	rawfile-device-flag.stderr.filtered rawfile-device-flag.stderr.expected \
	rawfile-device-flag.raw \
	rawfile-device-instance.stdout rawfile-device-instance.stderr \
	rawfile-device-instance.stderr.filtered \
	rawfile-device-instance.stderr.expected \
	rawfile-device-instance.raw \
	accuracy-bad-word.stdout accuracy-bad-word.stderr \
	accuracy-bad-word.stderr.filtered accuracy-bad-word.stderr.expected \
	tran-temp-refused-card.stdout tran-temp-refused-card.stderr \
	tran-temp-refused-card.raw \
	tran-temp-refused-uic.stdout tran-temp-refused-uic.stderr \
	tran-temp-refused-uic.raw \
	tran-temp-refused-line.stdout tran-temp-refused-line.stderr \
	tran-temp-refused-more.stdout tran-temp-refused-more.stderr \
	tran-temp-refused-empty.stdout tran-temp-refused-empty.stderr \
	tran-temp-refused-empty.raw \
	tran-temp-refused-empty-vec.stdout tran-temp-refused-empty-vec.stderr \
	tran-temp-refused-empty-vec.raw \
	tran-temp-refused-cider.stdout tran-temp-refused-cider.stderr \
	tran-temp-number-line.stdout tran-temp-number-line.stderr \
	tran-temp-number-card.stdout tran-temp-number-card.stderr \
	tran-temp-number-card.raw \
	tran-infotimes-refused-line.stdout tran-infotimes-refused-line.stderr \
	tran-infotimes-refused-line.stderr.filtered \
	tran-infotimes-refused-line.stderr.expected \
	tran-infotimes-refused-empty.stdout tran-infotimes-refused-empty.stderr \
	tran-infotimes-refused-empty.raw \
	tran-infotimes-refused-empty-uic.stdout \
	tran-infotimes-refused-empty-uic.stderr \
	tran-infotimes-refused-empty-uic.raw \
	tran-infotimes-refused-number.stdout \
	tran-infotimes-refused-number.stderr \
	tran-infotimes-refused-number.raw \
	tran-infotimes-refused-comma.stdout tran-infotimes-refused-comma.stderr \
	tran-infotimes-refused-comma.raw \
	tran-infotimes-refused-finite.stdout \
	tran-infotimes-refused-finite.stderr \
	tran-infotimes-refused-finite.raw \
	tran-infotimes-outside.stdout tran-infotimes-outside.stderr \
	tran-infotimes-outside.stderr.filtered \
	tran-infotimes-outside.stderr.expected \
	tran-infotimes-outside-card.stdout tran-infotimes-outside-card.stderr \
	tran-infotimes-outside-card.stderr.filtered \
	tran-infotimes-outside-card.stderr.expected \
	tran-infotimes-outside-card.raw \
	tran-infodevices-refused-line.stdout \
	tran-infodevices-refused-line.stderr \
	tran-infodevices-refused-line.stderr.filtered \
	tran-infodevices-refused-line.stderr.expected \
	tran-infodevices-refused-alone.stdout \
	tran-infodevices-refused-alone.stderr \
	tran-infodevices-refused-alone.raw \
	tran-infodevices-refused-empty.stdout \
	tran-infodevices-refused-empty.stderr \
	tran-infodevices-refused-empty.raw \
	tran-infodevices-refused-empty-uic.stdout \
	tran-infodevices-refused-empty-uic.stderr \
	tran-infodevices-refused-empty-uic.raw \
	tran-infodevices-nomatch.stdout tran-infodevices-nomatch.stderr \
	tran-infodevices-nomatch.stderr.filtered \
	tran-infodevices-nomatch.stderr.expected \
	tran-infodevices-nomatch-card.stdout \
	tran-infodevices-nomatch-card.stderr \
	tran-infodevices-nomatch-card.stderr.filtered \
	tran-infodevices-nomatch-card.stderr.expected \
	tran-infodevices-nomatch-card.raw \
	tran-temp-refused-vec-uic.stdout tran-temp-refused-vec-uic.stderr \
	tran-temp-refused-vec-uic.raw \
	tran-temp-refused-step-uic.stdout tran-temp-refused-step-uic.stderr \
	tran-temp-refused-step-uic.raw \
	control-refused-analysis.stdout control-refused-analysis.stderr \
	control-refused-command.stdout control-refused-command.stderr \
	resume-aborts.stdout resume-aborts.stderr \
	resume-loop.stdout resume-loop.stderr \
	resume-loop.stderr.filtered resume-loop.stderr.expected \
	resume-loop.raw \
	resume-loop-aborts.stdout resume-loop-aborts.stderr \
	resume-loop-aborts.raw \
	resume-ended.stdout resume-ended.stderr \
	resume-ended.stderr.filtered resume-ended.stderr.expected \
	resume-refused.stdout resume-refused.stderr \
	resume-refused-bad.cir \
	stop-ended-op.stdout stop-ended-op.stderr \
	stop-ended-op.stderr.filtered stop-ended-op.stderr.expected \
	stop-ended-loop.stdout stop-ended-loop.stderr \
	stop-ended-loop.stderr.filtered stop-ended-loop.stderr.expected \
	stop-ended-loop.ck stop-ended-loop.raw \
	step-left-quit.stdout step-left-quit.stderr \
	resume-destroyed.stdout resume-destroyed.stderr \
	resume-destroyed.stderr.filtered resume-destroyed.stderr.expected \
	resume-destroyed-interp.stdout resume-destroyed-interp.stderr \
	resume-destroyed-interp.stderr.filtered resume-destroyed-interp.stderr.expected \
	resume-destroyed-infotimes.stdout resume-destroyed-infotimes.stderr \
	resume-destroyed-infotimes.stderr.filtered resume-destroyed-infotimes.stderr.expected \
	resume-destroyed-rawfile.stdout resume-destroyed-rawfile.stderr \
	resume-destroyed-rawfile.stderr.filtered resume-destroyed-rawfile.stderr.expected \
	resume-changed.stdout resume-changed.stderr \
	resume-changed.stderr.filtered resume-changed.stderr.expected \
	resume-destroyed-ac.stdout resume-destroyed-ac.stderr \
	resume-destroyed-ac.stderr.filtered resume-destroyed-ac.stderr.expected \
	reset-rawfile.stdout reset-rawfile.stderr \
	reset-rawfile.stderr.filtered reset-rawfile.stderr.expected \
	reset-rawfile-plain.stdout reset-rawfile-plain.stderr \
	reset-fails-rawfile.stdout reset-fails-rawfile.stderr \
	reset-fails-rawfile.stderr.filtered reset-fails-rawfile.stderr.expected \
	remcirc-rawfile.stdout remcirc-rawfile.stderr \
	remcirc-rawfile.stderr.filtered remcirc-rawfile.stderr.expected \
	resume-cards-dc.stdout resume-cards-dc.stderr \
	resume-cards-dc.stderr.filtered resume-cards-dc.stderr.expected \
	resume-cards-ac.stdout resume-cards-ac.stderr \
	resume-cards-ac.stderr.filtered resume-cards-ac.stderr.expected \
	resume-cards-op.stdout resume-cards-op.stderr \
	resume-cards-op.stderr.filtered resume-cards-op.stderr.expected \
	resume-cards-two.stdout resume-cards-two.stderr \
	resume-cards-two.stderr.filtered resume-cards-two.stderr.expected \
	resume-cards-refused-cider.stdout resume-cards-refused-cider.stderr \
	resume-cards-refused-cider.stderr.filtered \
	resume-cards-refused-cider.stderr.expected \
	temper-brace-open.stdout temper-brace-open.stderr \
	temper-brace-open.stderr.filtered temper-brace-open.stderr.expected \
	temper-brace-open-text.stdout temper-brace-open-text.stderr \
	temper-brace-open-text.stderr.filtered \
	temper-brace-open-text.stderr.expected \
	redirect-lost.stdout redirect-lost.stderr \
	redirect-lost.stderr.filtered redirect-lost.stderr.expected \
	redirect-lost-quit.stdout redirect-lost-quit.stderr \
	redirect-lost-quit.stderr.filtered redirect-lost-quit.stderr.expected \
	redirect-lost-quit-zero.stdout redirect-lost-quit-zero.stderr \
	redirect-lost-quit-zero.stderr.filtered redirect-lost-quit-zero.stderr.expected \
	redirect-lost-quit-three.stdout redirect-lost-quit-three.stderr \
	redirect-lost-quit-three.stderr.filtered redirect-lost-quit-three.stderr.expected \
	redirect-lost-dotcard.stdout redirect-lost-dotcard.stderr \
	redirect-lost-dotcard.stderr.filtered redirect-lost-dotcard.stderr.expected \
	redirect-refused.stdout redirect-refused.stderr \
	redirect-refused.stderr.filtered redirect-refused.stderr.expected \
	redirect-kept.stdout redirect-kept.stderr \
	redirect-kept.stderr.filtered redirect-kept.stderr.expected \
	redirect-refused.kept redirect-kept.txt \
	reset-rawfile.raw reset-rawfile-plain.raw \
	reset-fails-rawfile.raw remcirc-rawfile.raw \
	resume-destroyed-rawfile.raw resume-destroyed.raw \
	mtai_if.cir mtai_bad.cir \
	op-empty-raw.raw \
	rawspice.raw core core.*

# resume-refused.cir makes a directory for the rawfile of its run, gives it
# another name and the first one back, and removes it. A run that ends in
# between leaves it under one of the two names.
clean-local:
	rm -rf resume-refused.d resume-refused.gone

MAINTAINERCLEANFILES = Makefile.in
