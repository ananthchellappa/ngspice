## Process this file with automake to produce Makefile.in

## ngspice --pipe-server: commands on the standard input, answers on the
## standard output, no terminal and no display.  Each <name>.srv is sent to
## the standard input of a simulator that tests/bin/check_server.sh has
## taken the controlling terminal and DISPLAY away from; the header of that
## driver describes the files beside it (.out, .lines, .flags, .status,
## .watch).  pipe-noterm.srv is 'ngspice -p' in the same surroundings, where
## it used to end in a segmentation fault.
## doc/claude/specs/pipe-server.md
##
## serve-accuracy.srv is here for its standard output, which the tests of
## the option accuracy in tests/regression/pipe cannot see: the line
## "Note: accuracy=..." at the start of a transient with a preset, with the
## values the preset came to, and the listing of the option command. The
## one listing stands behind a conservative transient and an
## "option accuracy=liberal": it has the preset as it is set now, and RELTOL
## and the method as they are set again behind the transient, not the
## 0.0001 and the gear it was run with. It has a .lines, because the filter
## of a .out takes every "Note: " line out.
## doc/claude/specs/accuracy.md
##
## serve-longline.srv is a 'tran' line with a schedule of the temperature
## of 600 pairs, 1203 words: it runs, where the command reader took 1000
## words behind 'tran' and answered a longer line with 'status=fail'. And a
## line of an analysis that the reader does not run, 'run' with two words,
## is counted as before and leaves $sim_status at 1, as an analysis that
## failed does. doc/codex/issues/0124, and for the values of a long
## schedule tests/regression/pipe/tran-temp-2000.cmd.
##
## serve-infotimes.srv is a 'tran' line with a list of times,
## infotimes=[...]: the server answers it as it answers the line without
## the list, the plot in use behind it is the one of the transient, and
## the plot of the values at those times is reached with
## 'setplot $infotimes_plot'. A line without a list behind it leaves no
## such variable. doc/claude/specs/tran-infotimes.md, section 5.
##
## serve-resume.srv is 'resume', and 'step', which is 'resume' for a number
## of time points: the line of 'endreply' and $sim_status behind each way
## in which the command ends. It is counted where the run is not at its
## end behind it, as 'tran' is: stopped again, aborted, not begun because
## no circuit is loaded; and $sim_status is 1 behind a part that aborted
## and 0 behind one that was stopped or ran to the end, also where a line
## of an analysis that is not run had left 1 in between. With no run to go
## on with it starts the run of the deck, which here has no analysis: that
## was counted, and left 1, before. A line of 'resume' or of 'step' with a
## word too many is not run and leaves 1, as such a line of 'run'.
## doc/codex/issues/0129; the exit status of a batch run is in
## tests/regression/exitstatus, resume-*.cir.
##
## serve-stop-ended.srv is what a run leaves behind that did not use it: the
## request to stop of a stop that is met on the last row, where the
## simulator ends the run and does not ask whether to pause, and what is
## left of the count of a 'step' when the run ends, is aborted or is given
## up before the count is used up. Neither reaches the next analysis: the
## line of 'endreply', $sim_status and the rows of that analysis. It took
## the request and was given up, or was stopped behind the rows that were
## left of the count. The next analysis may be one of the same 'run': a
## deck with an ac and a tran card, and the stop met on the last row of the
## ac analysis. It may be one of another circuit: the count that is left in
## the stopped run of one circuit, and the transient of a second one. The
## controls, which passed before as they do now: a dc sweep, which asks
## behind its last row and is stopped there; a 'step' in a run in progress
## and one that starts the run of the deck, also while the run of another
## circuit is stopped; the run that goes on behind a 'step' that a stop has
## cut short, which has the rest of the count; and an ac analysis with
## .options keepopinfo, whose operating point is a row in a plot of its own
## that is ended before the analysis asks for the first time: a stop, or the
## count of a 'step', that this row meets pauses the analysis in front of
## its first point, because the request is for the analysis and not for the
## plot of the row. doc/codex/issues/0130; the batch runs are in
## tests/regression/exitstatus, stop-ended-*.cir.
##
## serve-resume-destroyed.srv is a run that is stopped, with its plot
## destroyed during the stop, 'destroy all' and 'destroy <the plot>', and
## resumed: the line of 'endreply', $sim_status, the plots of the list, the
## plot in use and the rows behind each 'resume'. The run goes on in a new
## plot, which has the rows behind the stop and is the plot in use; 'stop
## after 80' is met by row 80 of the run, with 40 rows in the new plot, and
## 'step 10' is ten more. The server ended there with a segmentation fault,
## or answered with the rows in no plot. doc/codex/issues/0127; the batch
## runs are in tests/regression/exitstatus, resume-destroyed*.cir.
##
## serve-reset-cpl.srv is a deck with cpl lines (coupled lossy lines, the
## letter p) that 'reset' builds again, and a new deck with such lines
## behind 'remcirc': the server answers the line 'tran' behind each with the
## rows of the deck, and 16 vectors of 35 zeros that were made in between
## are zeros behind the run. The lines went on with the tree of node names
## of the circuit that was given back, and the run wrote the address of its
## first node into the block of one of those vectors: 15 of 16. Whether a
## block that was given back is handed out again for a vector is the
## business of the C library; where it is not, the count cannot see the
## write. The reference holds the three lines 'CPL GC ...' of the lines for
## every circuit that is given back. doc/codex/issues/0131; the batch run is
## tests/regression/misc/reset-cpl.cir.
##
## serve-reset-cpl-loop.srv is the same deck and five rounds of 'reset' and
## 'tran' with nothing in between, what a program that keeps one ngspice
## running sends: the server lives through every 'reset', and each run has
## as many rows as the first, at the same instants and with the same
## voltage at the far end, nothing allowed for rounding. 'reset' builds the
## new circuit before it gives the old one back, and the record that the
## front end keeps of a circuit is handed a block of the tree that the
## 'reset' before has given back: the next run wrote the address of a node
## into it, and the 'reset' behind that run, the third, ended the server
## (status 134); or the run behind the second 'reset' ended it (status
## 139). In serve-reset-cpl.srv the vectors take those blocks, and the
## server lives. Which block the record is handed is the business of the C
## library, as there.
## doc/codex/issues/0131; the batch run is
## tests/regression/misc/reset-cpl-loop.cir.
##
## serve-reset-cpl-fails.srv is a deck with cpl lines and a transistor
## with model bins, and a 'reset' that fails because no bin covers the
## length that 'alterparam' has written: the server says that the reset
## failed, and answers the line 'tran' behind it with the rows of the run
## before, at the same instants and with the same voltage at the far end.
## 'reset' builds the new circuit beside the one that is loaded and gives
## it back when the build fails. The lines keep their blocks in one table
## per process, and the delete of a line of the circuit that was given
## back, which no setup had seen, gave the table back: the blocks of the
## circuit that stayed. The next run, which takes the lines apart before
## it sets them up again, gave them back once more and ended the server
## (status 134 where the C library looks for that). The reference holds
## the lines 'CPL GC ...': none behind a reset that failed, where the
## fault printed 160 entries whatever the C library does, and 130 where
## the next run takes the lines of the loaded circuit apart.
## serve-remcirc-cpl-unrun.srv is the same for a second deck with cpl
## lines that is sent and removed without a run while the first is set
## up. serve-deck-cpl-fails.srv is the same for a second deck with cpl
## lines that cannot be built, a transistor of a length that no model
## bin covers: a server gives back every deck that it could not build,
## as 'reset' gives back the circuit that it could not build.
## serve-reset-cpl-fails-stopped.srv is a run that is stopped, a
## 'reset' that fails, and 'resume': the run goes on with the blocks of
## its lines, and has the rows that it has where nothing comes between
## the stop and the 'resume'. The blocks were given back by then, and the
## 'resume' ended the server (status 139).
## serve-cpl-setup-fails.srv is the control on the other side, a table
## that goes with its circuit as it always did. A deck whose model of
## the lines gives no r: the setup of the lines ends before it comes to
## a line, and the table that it made, which holds no block, goes
## (three lines 'CPL GC ...' with 0), although no line of that circuit
## has a block. And a deck whose line has no conductor, 'p1 0 0 pline':
## the line is set up and has two blocks in the table, but none of the
## vectors of a line with conductors, a request for 0 bytes is answered
## with no block; the table goes with the circuit (three lines with 2).
## That deck stands behind one with lines that was run and removed,
## because the setup of a line without a conductor ends the simulator in
## a process that has set up no line before ('A mode frequency is not
## positive'), and goes through behind one, on what that one left.
## doc/codex/issues/0132; the batch run is
## tests/regression/opserver/reset-keeps-cpl.cir.
##
## serve-reset-fails-event.srv is a circuit with code models, event nodes
## behind two bridges and an analog model that leaves its partial
## derivatives to .options autopartial, and what the XSPICE layer keeps
## for the circuit in use: the circuit itself, which the commands of the
## event nodes read, that option, and the kind of the analysis that is
## going on, which a run that goes on behind a stop does not set again.
## The build of a circuit sets all three anew. A deck that the server
## refuses and a 'reset' that fails build a circuit beside the loaded one
## and give it back, and the layer was left with what the build had set:
## 'edisplay' answered that no circuit is loaded, the next run of the
## circuit that stayed was made without its option (0.24 V off the run
## before), and 'resume' of its stopped run called the code models as an
## operating point does and ended the server (status 139). Now the layer
## is as it was before the build: the server lists the nodes of the
## circuit that stays, with the events of its last run or of its stopped
## run, the run behind a refused deck is the run before, and the run that
## goes on behind a reset that failed has the rows and the values of one
## that was stopped and resumed with nothing in between, nothing allowed
## for rounding. The test loads analog.cm and digital.cm from the build
## tree, which a build without XSPICE (--disable-xspice) does not have.
## doc/codex/issues/0133; the batch runs are
## tests/xspice/digital/reset-event-nodes.cir and, into a rawfile,
## tests/regression/exitstatus/reset-rawfile.cir.
##
## serve-resume-cards.srv is a deck with a .dc and a .tran card whose run
## is stopped in the transient. 'resume' called every card of the run
## again, the sweep that had ended among them, and ended the server
## (status 139). Now it goes on with the analysis that is stopped and
## leaves those in front of it alone: the server answers the endreply
## behind the 'resume' with status=ok, the transient in parts has the
## rows and the numbers of the whole run, and there is no third plot of
## the sweep. Its last part is a 'resume' with no run in progress, which
## starts the cards of the deck as 'run' does, before and now.
## doc/codex/issues/0135; the batch runs are
## tests/regression/exitstatus/resume-cards-*.cir.

TESTS = serve-basic.srv serve-eof.srv serve-errors.srv serve-circuit.srv \
	serve-fatal.srv serve-watch.srv serve-savedeck.srv pipe-noterm.srv \
	serve-fatal-binmodel.srv serve-accuracy.srv serve-longline.srv \
	serve-infotimes.srv serve-resume.srv serve-stop-ended.srv \
	serve-resume-destroyed.srv serve-reset-cpl.srv \
	serve-reset-cpl-loop.srv serve-reset-cpl-fails.srv \
	serve-remcirc-cpl-unrun.srv serve-cpl-setup-fails.srv \
	serve-reset-cpl-fails-stopped.srv serve-deck-cpl-fails.srv \
	serve-resume-cards.srv serve-redirect-lost.srv

# A circuit with code models: they are loaded from the build tree.
if XSPICE_WANTED
TESTS += serve-reset-fails-event.srv
endif

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_server.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	serve-basic.out serve-eof.out serve-errors.out serve-circuit.out \
	serve-redirect-lost.out \
	serve-fatal.out serve-watch.out serve-watch.watch \
	serve-savedeck.out serve-fatal-binmodel.out serve-longline.out \
	serve-infotimes.out serve-resume.out serve-stop-ended.out \
	serve-resume-destroyed.out serve-reset-cpl.out \
	serve-reset-cpl-loop.out serve-reset-cpl-fails.out \
	serve-remcirc-cpl-unrun.out serve-cpl-setup-fails.out \
	serve-reset-cpl-fails-stopped.out serve-deck-cpl-fails.out \
	serve-resume-cards.out \
	serve-reset-fails-event.srv serve-reset-fails-event.out \
	pipe-noterm.flags pipe-noterm.lines \
	serve-accuracy.lines

CLEANFILES = *.stdout *.stderr srv_*.deck

clean-local:
	rm -rf *.home

MAINTAINERCLEANFILES = Makefile.in
