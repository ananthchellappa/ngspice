## Process this file with automake to produce Makefile.in


TESTS = bugs-1.cir bugs-2.cir dollar-1.cir empty-1.cir resume-1.cir log-functions-1.cir alter-vec.cir test-noise-2.cir test-noise-3.cir ac-zero.cir asrc-tc-1.cir asrc-tc-2.cir if-elseif.cir convergence.cir script-case.cir control-setcs.cir starhash-case.cir all-wildcard-case.cir \
	fold-mixed-case.cir print-tail-case.cir case-flag-noop.cir \
	device-letter-case.cir keyword-fold-guard.cir \
	gnd-command-text.cir diff-pairing-case.cir \
	bsource-undef-node-report.cir dotcard-undef-node-report.cir \
	define-const-body.cir define-const-body-listing.cir \
	define-formal-body.cir save-undef-report.cir \
	save-multianalysis-report.cir save-crossplot-report.cir \
	write-let-session.cir node-case-collision-report.cir \
	wildcard-rename.cir meas-deriv-two-points.cir \
	diode-rs-altermod.cir save-none.cir save-none-circuits.cir \
	save-none-node.cir save-none-node-cards.cir save-none-node-print.cir \
	save-none-node-diff.cir save-none-node-diff-print.cir \
	meas-dc-on-ac.cir meas-scale-length.cir meas-window-exact.cir \
	meas-when-length.cir meas-when-on-ac.cir meas-margin-length.cir minbreak-default.cir minbreak-pwl-corners.cir \
	tran-cards.cir tran-cards-forms.cir tran-cards-random.cir \
	tran-cards-optran.cir tran-cards-txl.cir tran-cards-cpl.cir \
	tran-cards-lines-optran.cir tran-lines-tra.cir reset-cpl.cir \
	reset-cpl-loop.cir meas-resume.cir meas-resume-cards.cir \
	meas-param-again.cir file-name-case.cir

# meas-sp-window.cir runs the .sp analysis, which --disable-sp leaves out.
if SP_WANTED
TESTS += meas-sp-window.cir
endif

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	MixedLib.lib \
	meas-sp-window.cir meas-sp-window.out

# print-tail-case.cir redirects print output into the build directory.
# diff-pairing-case.cir writes the two rawfiles it loads, because the second
# plot of a cross-plot diff has to spell a name the reader would have folded,
# and captures load's own output so the reference holds diff's answer alone.
# bsource-undef-node-report.cir and dotcard-undef-node-report.cir write the
# sub-decks they source, because the diagnostic they assert is written during
# the parse and 'source' is the only command a redirect can be attached to.
# save-undef-report.cir writes sub-decks for a related reason: its diagnostic
# is written during the run, so the redirect has to be in force across the
# 'source' that runs the sub-deck whose .save cards are the subject.
# save-multianalysis-report.cir is the same shape and asserts the cases that
# report must stay silent about, one of which needs a noise analysis and so
# needs a sub-deck of its own.
# save-crossplot-report.cir is the same shape again for the silence one plot
# of an analysis owes a name an earlier plot of it already resolved.
# write-let-session.cir writes the three rawfiles it asserts on and reads one
# of them back, so the files it wrote have to survive the run.
# node-case-collision-report.cir writes sub-decks for bsource-undef-node-report.cir's
# reason, and is the fold-mode half of doc/codex/issues/0068: its BODY case is
# the one the other two modes report and this one cannot, so the deck freezes
# a silence that is a stated gap rather than an accident.
# wildcard-rename.cir writes the two rawfiles it reads back, because
# doc/codex/issues/0064 is about the name a wildcard puts in a written file.
# file-name-case.cir makes the directories Fnc_Dir and fnc_low and removes
# them itself; clean-local is for a run that stopped half way.
CLEANFILES = PrintTail.txt dpc_*.raw dpc_*.txt bun_*.cir bun_*.txt \
	dun_*.cir dun_*.txt sur_*.cir sur_*.txt smr_*.cir smr_*.txt \
	scr_*.cir scr_*.txt wls_*.raw ncc_*.cir ncc_*.txt wcr_*.raw

clean-local:
	rm -rf Fnc_Dir fnc_low

MAINTAINERCLEANFILES = Makefile.in
