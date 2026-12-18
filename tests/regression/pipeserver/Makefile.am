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

TESTS = serve-basic.srv serve-eof.srv serve-errors.srv serve-circuit.srv \
	serve-fatal.srv serve-watch.srv serve-savedeck.srv pipe-noterm.srv \
	serve-fatal-binmodel.srv serve-accuracy.srv serve-longline.srv \
	serve-infotimes.srv serve-resume.srv

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_server.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	serve-basic.out serve-eof.out serve-errors.out serve-circuit.out \
	serve-fatal.out serve-watch.out serve-watch.watch \
	serve-savedeck.out serve-fatal-binmodel.out serve-longline.out \
	serve-infotimes.out serve-resume.out \
	pipe-noterm.flags pipe-noterm.lines \
	serve-accuracy.lines

CLEANFILES = *.stdout *.stderr srv_*.deck

clean-local:
	rm -rf *.home

MAINTAINERCLEANFILES = Makefile.in
