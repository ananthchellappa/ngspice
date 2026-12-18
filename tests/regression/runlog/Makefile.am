## Process this file with automake to produce Makefile.in

## The run log: the lines that start with "Run: ", which ngspice -b prints
## by default and every other mode when the variable runlog is set. They
## name the version, the executable, the host and its load, the directory
## and the command line; the settings each analysis is run with and what
## it took; the time and the peak memory of the run and the rawfile.
## doc/claude/specs/run-log.md
##
## The lines carry the host, the date and times, so no reference file can
## hold them. A test here is a <name>.cli that tests/bin/check_cli.sh
## reads: the words of the command line, the deck or the file for the
## standard input, and regular expressions that a line of the standard
## output or of the standard error has to match, has to match once or
## must not match. The header of the driver has the statements.
##
## batch-norunlog.cli is the one test with a reference: with -D norunlog
## the run prints byte for byte what the build before the run log printed,
## and batch-norunlog.ref is that output. batch-fails.cli and
## batch-merged.cli read the two streams from one pipe, as a program does
## that shows them in one window. batch-reader-gone.cli runs into a pipe
## whose reader has ended and asks for the whole rawfile. batch-linux.cli and peak-linux.cli are
## run on Linux only: the first asks for every datum of the start, the
## second for a "Maximum ngspice program size" that is a peak.
## batch-tran-temp.cli is the third settings line of a transient that has
## a schedule of the temperature (doc/claude/specs/tran-temperature.md).
## batch-tran-infotimes.cli is the line of a transient with a list of
## times that has made its second plot (doc/claude/specs/
## tran-infotimes.md), batch-raw-infotimes.cli that line of a run into a
## file, and batch-norunlog-infotimes.cli that there is none with the log
## off. batch-again-infotimes.cli holds that a run which makes no such
## plot has no such line after an earlier run of the same card made one,
## and batch-gone-infotimes.cli that the line of a run which goes on
## behind a stop names no plot that was destroyed during the stop.

TESTS = batch-raw.cli batch-linux.cli batch-log.cli batch-control.cli \
	batch-loop.cli \
	batch-conservative.cli batch-fails.cli batch-merged.cli \
	batch-norunlog.cli pipe-default.cli server-default.cli \
	pipe-runlog.cli server-runlog.cli spiceserver-runlog.cli \
	batch-reader-gone.cli peak-linux.cli batch-tran-temp.cli \
	batch-tran-infotimes.cli batch-raw-infotimes.cli \
	batch-norunlog-infotimes.cli batch-again-infotimes.cli \
	batch-gone-infotimes.cli

# A circuit with a code model: the model is loaded from the build tree.
if XSPICE_WANTED
TESTS += batch-codemodel.cli
endif

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_cli.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	batch-codemodel.cli \
	batch-norunlog.ref \
	rc-tran.cir rc-control.cir rc-conservative.cir rc-codemodel.cir \
	tran-fails.cir op-control.cir rc-loop.cir rc-tran-temp.cir \
	rc-tran-infotimes.cir rc-infotimes-card.cir \
	rc-infotimes-again.cir rc-infotimes-gone.cir \
	tran.cmd tran-runlog.cmd peak.cmd

# what a failing run leaves behind
CLEANFILES = *.stdout *.stderr *.both *.seq *.status *.raw *.log

clean-local:
	rm -rf *.home

MAINTAINERCLEANFILES = Makefile.in
