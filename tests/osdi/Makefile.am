## Process this file with automake to produce Makefile.in

## Tests of the OSDI loader (src/osdi/) against Verilog-A models that are
## compiled ahead of time: 'make check' has no Verilog-A compiler, so the
## .osdi files are committed beside their .va sources. README says how they
## were built and what has to be rebuilt when a .va changes.
##
## A test is a command file for 'ngspice -p', as in tests/regression/pipe/,
## and asserts by exit code. The driver is tests/bin/check_osdi.sh, which
## skips the directory on a platform the committed .osdi files were not
## built for.
##
## The hidden-state tests are the ones that fail on a loader that does not
## pass the time step, call accept() or drive the transition() outputs;
## compact-passthrough.cmd and absdelay-tran.cmd hold the paths that such a
## loader already served. short-descriptor.cmd asserts on a message, through
## the .expect file the driver's header describes.
##
## The cross-*.cmd tests and timer.cmd are the ones that fail on a loader
## that does not schedule monitored events: the models load and their events
## never occur. event-kinds.cmd asserts on the message for the event
## functions that are not scheduled, cross-firststep.cmd on the warning for
## an event that could not be placed.

TESTS = \
	transition-ramp.cmd transition-delay.cmd transition-queue.cmd \
	transition-interrupt.cmd slew-crossing.cmd peak-hold.cmd \
	compact-passthrough.cmd absdelay-tran.cmd short-descriptor.cmd \
	cross-sine.cmd cross-lte.cmd cross-samplehold.cmd cross-or.cmd \
	cross-enable.cmd cross-firststep.cmd cross-timepoint.cmd timer.cmd \
	event-kinds.cmd

TESTS_ENVIRONMENT = \
	SPICE_SCRIPTS=$(top_srcdir)/tests/bin \
	ngspice_vpath=$(srcdir) \
	NGSPICE_OSDI_DIR=$(srcdir) \
	$(SHELL) $(top_srcdir)/tests/bin/check_osdi.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) README \
	quant.va quant_hs.osdi quant_compact.osdi quant_short.osdi \
	short-descriptor.expect \
	slewlc.va slewlc_hs.osdi \
	peak.va peak_hs.osdi \
	absdelay.va absdelay_compact.osdi \
	quant-ramp.cir quant-delay.cir quant-queue.cir quant-interrupt.cir \
	slewlc.cir peak.cir absdelay.cir \
	cross.va cross_hs.osdi crosstp.va crosstp.osdi \
	timer.va timer_hs.osdi evkinds.va evkinds_hs.osdi \
	event-kinds.expect cross-firststep.expect \
	cross-sine.cir cross-lte.cir cross-samplehold.cir cross-or.cir \
	cross-enable.cir cross-firststep.cir cross-timepoint.cir timer.cir \
	evkinds.cir

# The driver keeps the output of a failing test for the reader.
CLEANFILES = *.log

MAINTAINERCLEANFILES = Makefile.in
