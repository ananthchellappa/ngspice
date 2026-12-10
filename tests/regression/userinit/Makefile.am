## Process this file with automake to produce Makefile.in

## 'make check' does not depend on the init file of the user who runs it:
## every driver that starts the simulator gives it -n.  The deck here is run
## by tests/bin/check_userinit.sh, which makes a HOME whose .spiceinit ends a
## run with status 3, shows that a batch run without -n ends that way, and
## then runs check.sh and check_status.sh on the deck with that HOME.  Both
## have to pass.  The header of the driver has the rest.

TESTS = userinit-ignored.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_userinit.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	$(TESTS:.cir=.status)

# what a failing run leaves behind
CLEANFILES = *.control *.test *.stdout *.stderr

clean-local:
	rm -rf *.home

MAINTAINERCLEANFILES = Makefile.in
