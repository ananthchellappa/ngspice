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

TESTS = infotimes-line.cir infotimes-card.cir infotimes-words.cir \
	infotimes-2000.cir infotimes-outside.cir \
	infotimes-exact.cir infotimes-count.cir infotimes-accuracy.cir \
	infotimes-break.cir infotimes-resume.cir infotimes-temp.cir \
	infotimes-klu.cir infotimes-snload.cir

# A circuit with event-driven nodes: the code model is loaded from the
# build tree.
if XSPICE_WANTED
TESTS += infotimes-event.cir
endif

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	infotimes-event.cir infotimes-event.out \
	infotimes-snload.sp

# what infotimes-snload.cir writes
CLEANFILES = infotimes-snload.snap

MAINTAINERCLEANFILES = Makefile.in
