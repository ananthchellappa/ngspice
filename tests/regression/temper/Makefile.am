## Process this file with automake to produce Makefile.in


TESTS = temper-1.cir temper-2.cir temper-3.cir temper-res-1.cir \
	temper-res-behav-1.cir temper-res-behav-noise.cir \
	temper-res-behav-noise-subckt.cir temper-res-behav-dup.cir \
	tran-temp-step.cir tran-temp-ramp.cir tran-temp-card.cir \
	tran-temp-diode.cir tran-temp-charge.cir tran-temp-fails.cir \
	tran-temp-current.cir tran-temp-cards.cir tran-temp-stop-card.cir \
	temper-name-node.cir temper-name-port.cir temper-name-model.cir \
	temper-name-expr.cir temper-name-source.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	temper-res-behav-1.lib \
	temper-res-behav-noise.sp \
	temper-res-behav-noise-subckt.sp

MAINTAINERCLEANFILES = Makefile.in
