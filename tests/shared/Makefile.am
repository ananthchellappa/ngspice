## Process this file with automake to produce Makefile.in

## Tests of libngspice, the shared library that a tree configured
## --with-ngshared builds in the place of the ngspice binary
## (src/sharedspice.c).  tests/Makefile.am enters this directory only in
## such a tree.  In any other tree this Makefile has no test and builds
## nothing, because there is no library to link with.
##
## A test is a script (<name>.play) for shared_driver, a caller of the
## library that is built here for 'make check' and linked with the library
## of the build tree.  tests/bin/check_shared.sh runs it.  The header of
## shared_driver.c describes the lines of a script, README what each script
## asserts and how such a tree is configured.
##
## The scripts with a Verilog-A model load the compiled models of
## tests/osdi; no .osdi file is kept here.  They are left out in a tree
## that was configured --disable-osdi.

plain_scripts = driver-selftest.play

model_scripts = \
	reload-after-reset.play \
	cycles-remcirc.play cycles-reset.play cycles-ngreset.play \
	cycles-threads.play \
	warning-once.play \
	refused-setup.play

if SHARED_MODULE

check_PROGRAMS = shared_driver

shared_driver_SOURCES = shared_driver.c
shared_driver_CPPFLAGS = -I$(top_srcdir)/src/include
shared_driver_LDADD = $(top_builddir)/src/libngspice.la
## the program itself and no wrapper script of libtool, so that valgrind
## can be given it
shared_driver_LDFLAGS = -no-install

TESTS = $(plain_scripts)
if OSDI_WANTED
TESTS += $(model_scripts)
endif

## ngspice_shared_libdir is where libtool puts the library of this tree.
## The driver puts it in front of LD_LIBRARY_PATH: the dynamic loader looks
## there before it looks at the run path of the program, and a libngspice
## that the user has on that path would be the one that is tested.
TESTS_ENVIRONMENT = \
	ngspice_vpath=$(srcdir) \
	NGSPICE_OSDI_DIR=$(top_srcdir)/tests/osdi \
	ngspice_shared_libdir=$(abs_top_builddir)/src/.libs \
	$(SHELL) $(top_srcdir)/tests/bin/check_shared.sh ./shared_driver$(EXEEXT)

endif SHARED_MODULE

EXTRA_DIST = \
	README shared_driver.c \
	$(plain_scripts) $(model_scripts) \
	rc.cir setup-data.cir delay-warning.cir \
	refused-setup.cir refused-setup-good.cir

CLEANFILES = *.log

# the directories of a run that was stopped before the driver had removed
# them
clean-local:
	rm -rf *.home *.dir

MAINTAINERCLEANFILES = Makefile.in
