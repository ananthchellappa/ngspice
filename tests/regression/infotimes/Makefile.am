## Process this file with automake to produce Makefile.in

## The word infotimes of a transient analysis, a list of times on the
## .tran card and on the 'tran' line (doc/claude/specs/tran-infotimes.md).
## The word is read, checked and kept in the job, and the run has a row
## at each time of the list. The first five decks hold the forms of the
## word: each form stands on the same instants. The others hold how the
## run comes to stand on a time: to its last digit (exact), at the cost
## of few rows (count), with the waveform of the run without the word
## (accuracy), with the row of a breakpoint where one is as near as two
## breakpoints may be (break), across a stop (resume), beside a schedule
## of the temperature (temp), with the solver KLU (klu), and not after
## 'snload' (snload). What is printed for a list that cannot be read, and
## for a value that the run does not reach, is on the standard error,
## which the driver of this directory does not look at:
## tests/regression/exitstatus, tran-infotimes-*.cir.
##
## The infotimes-plot*.cir hold the second plot of such a run, 'Infotimes
## Snapshot', with a row of the values of the circuit and of its devices
## for each time that the run reaches (section 5 of the spec): its name,
## its rows and the variable that names it (plot), the values of the
## devices, whatever is saved, with either solver (plot-devices), a run
## that is stopped, that ends with an error or whose circuit is removed
## (plot-ends), the rawfile of 'run <file>' (plot-rawfile), a schedule of
## the temperature and an interpolated plot beside it (plot-temp) and
## code models (plot-xspice). infotimes-2000.cir holds 2000 rows.
## infotimes-cards.cir holds that of three equal cards with a list each
## has the rows of the first, in the plot of the run and in the second
## plot (doc/codex/issues/0126). What a
## batch run prints for the plot, which is nothing, and the file of
## 'ngspice -b -r' are in tests/regression/features,
## tran-infotimes-*.cli; a Verilog-A instance is in tests/osdi,
## infotimes-plot.cmd; the server in tests/regression/pipeserver.
##
## The infodevices*.cir hold the word infodevices=[name ...] beside the
## list, which names the devices whose values that plot has (section 5.12 of
## the spec): the forms of the list on 'tran' lines, names and patterns,
## and that [*] is the plot of the line without the word (infodevices);
## the word on .tran cards, each card with its own list, and in the file
## of 'run <file>' (infodevices-card, which sources the three
## infodevices-card-*.sp); either solver, a second line, a stop and a
## schedule of the temperature (infodevices-runs); names that have square
## brackets, as the instances of an array have, on 'tran' lines and on a
## card (infodevices-brackets, which sources infodevices-brackets.sp).
## What is printed for a list that cannot be used and for a name that no
## device has is in tests/regression/exitstatus, tran-infodevices-*.cir.

TESTS = infotimes-line.cir infotimes-card.cir infotimes-words.cir \
	infotimes-2000.cir infotimes-outside.cir \
	infotimes-exact.cir infotimes-count.cir infotimes-accuracy.cir \
	infotimes-break.cir infotimes-resume.cir infotimes-temp.cir \
	infotimes-klu.cir infotimes-snload.cir \
	infotimes-plot.cir infotimes-plot-devices.cir infotimes-plot-ends.cir \
	infotimes-plot-rawfile.cir infotimes-plot-temp.cir \
	infotimes-cards.cir \
	infodevices.cir infodevices-card.cir infodevices-runs.cir \
	infodevices-brackets.cir

# A circuit with event-driven nodes: the code model is loaded from the
# build tree.
if XSPICE_WANTED
TESTS += infotimes-event.cir infotimes-plot-xspice.cir
endif

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	infotimes-event.cir infotimes-event.out \
	infotimes-plot-xspice.cir infotimes-plot-xspice.out \
	infotimes-snload.sp \
	infotimes-plot-devices.sp infotimes-plot-rawfile.sp \
	infotimes-plot-node.sp \
	infodevices-card-a.sp infodevices-card-b.sp infodevices-card-c.sp \
	infodevices-brackets.sp

# what infotimes-snload.cir, infotimes-plot.cir,
# infotimes-plot-devices.cir, infotimes-plot-rawfile.cir and the four
# infodevices*.cir write; the log is that of the MOS model of level 10 in
# infotimes-plot-devices.cir
CLEANFILES = infotimes-snload.snap \
	infotimes-plot-i.raw infotimes-plot-t.raw \
	infotimes-plot-devices-i.raw infotimes-plot-devices-n.raw \
	infotimes-plot-devices-t.raw infotimes-plot-rawfile.raw \
	b4soiv1check.log \
	infodevices-0.raw infodevices-b0.raw infodevices-b1.raw \
	infodevices-s.raw infodevices-card-s.raw infodevices-card-a.raw \
	infodevices-card-b.raw infodevices-card-c.raw infodevices-runs-s.raw \
	infodevices-brackets-s.raw

MAINTAINERCLEANFILES = Makefile.in
