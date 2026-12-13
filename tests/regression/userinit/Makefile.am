## Process this file with automake to produce Makefile.in

## 'make check' does not depend on the account of the user who runs it and
## leaves nothing in it: every driver that starts the simulator gives it -n,
## sets SPICE_SCRIPTS itself and, where the simulator keeps a history, gives
## it a HOME of its own.  The deck here is run by
## tests/bin/check_userinit.sh, which makes a HOME whose .spiceinit ends a
## run with status 3 and a directory with another spinit, shows that the
## simulator reads both when it is not kept from them, and then runs every
## driver that a Makefile.am under tests/ names on a sample, with that HOME
## and with SPICE_SCRIPTS naming that directory.  Each has to pass, to read
## neither file and to leave HOME as it was.  The header of the driver has
## the rest.

TESTS = userinit-ignored.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_userinit.sh $(top_builddir)/src/ngspice

## the samples: a file for the drivers that are given commands, a file and
## its answer for the pipe server, a specification and its reference for the
## model QA, a command line for the driver of the run log

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	$(TESTS:.cir=.status) \
	$(TESTS:.cir=-pipe.cmd) \
	$(TESTS:.cir=-server.srv) \
	$(TESTS:.cir=-server.out) \
	$(TESTS:.cir=-cli.cli) \
	$(TESTS:.cir=-qa)

# what a failing run leaves behind
CLEANFILES = *.control *.test *.stdout *.stderr *.log *.witness *.makefiles \
	ngspiceCkt

clean-local:
	rm -rf *.home *.scripts userinit-ignored-qa/results

MAINTAINERCLEANFILES = Makefile.in
