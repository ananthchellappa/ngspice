## Process this file with automake to produce Makefile.in

TESTS = alter-1.cmd flow-keyword-case.cmd \
	analysis-keyword-case.cmd options-keyword-case.cmd \
	resource-keyword-case.cmd spiceif-keyword-case.cmd \
	inpcompat-keyword-case.cmd plot-keyword-case.cmd \
	breakp-keyword-case.cmd postcoms-keyword-case.cmd \
	variable-keyword-case.cmd spec-keyword-case.cmd \
	device-keyword-case.cmd exprcoms-keyword-case.cmd \
	xspice-keyword-case.cmd shell-keyword-case.cmd \
	define-const-body.cmd save-name-case.cmd \
	curcasemode-effect.cmd rawfile-option-parse-policy.cmd \
	rawfile-option-computed-name.cmd rawfile-casemode-header.cmd \
	rawfile-option-set-policy.cmd unset-computed-name.cmd \
	unset-readonly-name.cmd unset-simvar-name.cmd \
	unset-rawfile-option-key.cmd rawfile-casemode-rewrite.cmd \
	rawfile-casemode-gate-key.cmd rawfile-casemode-foreign.cmd \
	rawfile-casemode-keysyntax.cmd rawfile-casemode-derived.cmd \
	rawfile-casemode-batch.cmd bsim4-region.cmd \
	interp-integer.cmd \
	interp-integer-tie.cmd \
	rawfile-ac-reference.cmd \
	device-value-before-analysis.cmd \
	device-value-failed-temp.cmd \
	interp-unset.cmd \
	interp-tstart.cmd \
	interp-save-unknown.cmd \
	interp-binary.cmd \
	interp-longstep.cmd \
	interp-longstep-device.cmd \
	interp-tinystep.cmd \
	interp-stop-time.cmd \
	interp-stop-after.cmd \
	interp-stop-kept.cmd \
	interp-stop-oneline.cmd \
	interp-stop-twockt.cmd \
	rawfile-ac-device.cmd \
	showmod-cpl.cmd \
	snsave-no-analysis.cmd \
	disto-one-frequency.cmd \
	rawfile-device-kinds.cmd \
	emptyrow-values.cmd \
	emptyrow-singular.cmd \
	emptyrow-only.cmd \
	sens-klu.cmd \
	accuracy-preset.cmd \
	accuracy-precedence.cmd \
	accuracy-tran-only.cmd \
	option-defas.cmd \
	accuracy-xspice.cmd \
	accuracy-read.cmd \
	instance-net-analysis.cmd \
	sens-keep-tran.cmd \
	sens-keep-alter.cmd \
	sens-keep-model.cmd \
	sens-rows-lin.cmd \
	sens-rows-dec.cmd \
	sens-filter-words.cmd \
	sens-keep-ac.cmd \
	sens-keep-dtemp.cmd \
	sens-note.cmd \
	sens-phase.cmd \
	sens-rows-oct.cmd \
	sens-keep-sources.cmd \
	sens-ac-bias-diode.cmd \
	sens-ac-bias-amp.cmd \
	tf-nodeset.cmd \
	tf-op-failed.cmd \
	nodeset-klu-refused.cmd \
	nodeset-nocolumn.cmd \
	disto-klu.cmd \
	klu-complex-cards.cmd \
	klu-complex-left-real.cmd \
	klu-complex-pause.cmd \
	rshunt-klu.cmd \
	optran-smallsignal.cmd \
	optran-smallsignal-itself.cmd \
	klu-near-singular.cmd \
	klu-stale-pivots.cmd \
	tran-temp-resume.cmd \
	tran-temp-ltra.cmd \
	tran-temp-longline.cmd \
	tran-temp-2000.cmd \
	mult-levels.cmd \
	subckt-twice.cmd

# A value of a device that is a complex number: only the numerical devices
# of CIDER have one with a defined content, their admittances. And the ac
# sensitivity analysis of such a device with KLU, which is refused, and
# with Sparse, which leaves the device as its operating point left it at
# every frequency.
if CIDER_WANTED
TESTS += rawfile-ac-device-cider.cmd sens-klu-cider.cmd \
	sens-ac-bias-cider.cmd
endif

# The sensitivity analysis of a circuit with code models, which a build
# without XSPICE (--disable-xspice) does not have. The tests load analog.cm
# and digital.cm from the build tree. And an iplot of an event node across
# a resume behind a stop, with the plot of the run destroyed and with the
# vector of the iplot removed during the stop (doc/codex/issues/0127; the
# plots and the rows are in tests/regression/exitstatus, resume-destroyed*):
# the iplot is given with -d, so that it opens no window.
if XSPICE_WANTED
TESTS += sens-xspice-order.cmd sens-xspice-params.cmd \
	sens-xspice-event.cmd resume-destroyed-iplot.cmd
endif

# The periodic steady state analysis, which a build has with --enable-pss:
# it keeps the node it is given and does not use it, so it runs with a name
# that is no node of the circuit.
if PSS_WANTED
TESTS += instance-net-pss.cmd
endif

# The S-parameter analysis, which --disable-sp leaves out.
if SP_WANTED
TESTS += sp-too-few-ports.cmd klu-complex-sp.cmd klu-complex-pause-sp.cmd \
	rshunt-klu-sp.cmd optran-smallsignal-sp.cmd
endif

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_pipe.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
    alter-1.cir \
    bsim4-region.cir \
    interp-integer.cir \
    interp-integer-tie.cir \
    rawfile-ac-reference.cir \
    device-value-before-analysis.cir \
    device-value-failed-temp.cir \
    interp-unset.cir \
    interp-unset-option.cir \
    interp-tstart.cir \
    interp-save-unknown.cir \
    interp-longstep.cir \
    interp-longstep-start.cir \
    interp-tinystep.cir \
    interp-stop-op.cir \
    interp-stop-op-longstep.cir \
    rawfile-ac-device.cir \
    rawfile-device-kinds.cir \
    showmod-cpl.cir \
    rawfile-ac-device-cider.cmd \
    rawfile-ac-device-cider.cir \
    sens-klu-cider.cmd \
    sens-ac-bias-cider.cmd \
    emptyrow-middle.cir \
    emptyrow-last.cir \
    emptyrow-zero.cir \
    emptyrow-zero-behind.cir \
    emptyrow-nocolumn.cir \
    emptyrow-only.cir \
    sens-klu-resistors.cir \
    sens-klu-diode.cir \
    sens-rows-rc.cir \
    sens-keep-bjt.cir \
    sens-keep-supply.cir \
    sens-keep-dtemp.cir \
    sens-note.cir \
    sens-keep-sources.cir \
    sens-ac-bias-diode.cir \
    sens-ac-bias-bjt.cir \
    sens-ac-bias-mos.cir \
    sens-ac-bias-bsim4.cir \
    sens-xspice-order.cmd \
    sens-xspice-params.cmd \
    sens-xspice-event.cmd \
    resume-destroyed-iplot.cmd \
    resume-destroyed-iplot.cir \
    sens-xspice-mult.cir \
    sens-xspice-gain.cir \
    sens-xspice-states.cir \
    sens-xspice-sxfer.cir \
    sens-xspice-event.cir \
    accuracy-rc.inc \
    accuracy-ran.sp \
    accuracy-equal.sp \
    accuracy-differ.sp \
    accuracy-init.sp \
    accuracy-word.sp \
    accuracy-listed.sp \
    instance-net-analysis.cir \
    instance-net-analysis-card.cir \
    instance-net-pss.cmd \
    instance-net-pss.cir \
    instance-net-pss-card.cir \
    tf-nodeset-divider-with.cir \
    tf-nodeset-divider-without.cir \
    tf-nodeset-diode-with.cir \
    tf-nodeset-diode-without.cir \
    tf-nodeset-icsource-with.cir \
    tf-nodeset-icsource-without.cir \
    tf-nodeset-icbistable-with.cir \
    tf-nodeset-icbistable-without.cir \
    tf-op-failed.cir \
    tf-op-failed-opvmax.cir \
    nodeset-klu-refused-nodeset.cir \
    nodeset-klu-refused-ic.cir \
    nodeset-nocolumn-ic.cir \
    nodeset-nocolumn-isrc.cir \
    nodeset-nocolumn-isrc-ic.cir \
    disto-klu-linear.cir \
    disto-klu-diode.cir \
    disto-klu-bjt.cir \
    disto-klu-run.cir \
    disto-klu-nof2.cir \
    disto-klu-singular.cir \
    klu-complex-run.sp \
    klu-complex-compare.sp \
    klu-complex-sp.cmd \
    klu-complex-pause-sp.cmd \
    rshunt-klu-run.sp \
    rshunt-klu-compare.sp \
    rshunt-klu-sp.cmd \
    optran-smallsignal-ran.sp \
    optran-smallsignal-compare.sp \
    optran-smallsignal-sp.cmd \
    klu-near-singular-count.sp \
    klu-stale-pivots.sp \
    sp-too-few-ports.cmd \
    sp-too-few-ports-none.cir \
    sp-too-few-ports-one.cir \
    tran-temp-resume.cir \
    tran-temp-ltra.cir \
    mult-levels-row.sp \
    mult-levels-base.cir \
    mult-levels-above.cir \
    mult-levels-inner-m1.cir \
    mult-levels-noparam.cir \
    mult-levels-below.cir \
    mult-levels-expr.cir \
    mult-levels-twice.cir \
    mult-levels-top.cir \
    mult-levels-deep-m3.cir \
    mult-levels-inner-m3.cir \
    mult-levels-r-m3.cir \
    mult-levels-deep.cir \
    mult-levels-deep-below.cir \
    mult-levels-blocks.cir \
    mult-levels-blocks-one.cir \
    mult-levels-diamond.cir \
    mult-levels-calls.cir \
    mult-levels-inner-param.cir \
    mult-levels-params.cir \
    mult-levels-own-m.cir \
    mult-levels-above-m3.cir \
    mult-levels-deep-m3-below.cir \
    mult-levels-nested-above.cir \
    mult-levels-nested-below.cir \
    mult-levels-nested-behind.cir \
    mult-levels-nested-m3.cir \
    mult-levels-nested-deep.cir \
    mult-levels-nodeset.cir \
    mult-levels-ic.cir \
    mult-levels-options.cir \
    mult-levels-ic-cell.cir \
    mult-levels-nom.cir \
    mult-levels-upper.cir \
    mult-levels-notfound.cir \
    subckt-twice-defaults.cir \
    subckt-twice-three.cir \
    subckt-twice-nested.cir \
    subckt-twice-nested-three.cir \
    subckt-twice-scopes-inner.cir \
    subckt-twice-lib-sections.cir \
    subckt-twice-nodes.cir \
    subckt-twice-upper.cir \
    subckt-twice-bodies.cir \
    subckt-twice-call-param.cir \
    subckt-twice-block.cir \
    subckt-twice-scopes.cir \
    subckt-twice-param-more.cir \
    subckt-twice-m.cir \
    subckt-twice-m-beside.cir \
    subckt-twice-block-m.cir \
    subckt-twice-m3.cir \
    subckt-twice-nested-m.cir \
    subckt-twice-calls.cir \
    subckt-twice-include.cir \
    subckt-twice-include-block.cir \
    subckt-twice-lib.cir \
    subckt-twice-if.cir \
    subckt-twice-underscore.cir \
    subckt-twice-unit.inc \
    subckt-twice-unit.lib

# The keyword-case tests assert on values they read back off disk, so they
# write rawfiles, plot output and scratch markers into the build directory.
CLEANFILES = \
	rawspice.raw \
	devkc_*.txt devkc_*.mod \
	exprcoms-pn-*.raw \
	ic_eg_*.raw \
	optcase-*.raw optcase-*.tmp optcase-*.txt optcase-*.m0 optcase-*.m1 \
	optcase-*.m2 \
	pkc_*.svg pkc_*.txt pkc_*.raw \
	rusage-case.tmp \
	shkc_*.txt shkc_*.raw shkc_*.svg \
	variable-keyword-case*.raw variable-keyword-case*.tmp \
	ccp_*.cir ccp_*.raw \
	acr_*.raw acr_*.txt \
	rop_*.cir rop_*.raw \
	rcn_*.raw rcn_*.txt \
	rch_*.cir rch_*.raw rch_*.txt \
	rcb_*.cir rcb_*.raw \
	rcw_*.cir rcw_*.raw rcw_*.txt \
	rcf_*.cir rcf_*.raw rcf_*.txt \
	rcd_*.cir rcd_*.raw rcd_*.txt \
	rck_*.cir rck_*.raw rck_*.txt \
	rcg_*.cir rcg_*.raw \
	rsp_*.cir rsp_*.raw \
	unc_*.cir uns_*.cir uro_*.cir uro_*.raw \
	filesource.txt \
	b4region_show.txt \
	ii_grid.raw \
	iit_grid.raw \
	rar_ascii.raw rar_binary.raw \
	dvba_*.txt dvba_*.cir \
	dvft_*.txt dvft_*.cir bsim4.out \
	snna_*.txt snna_*.snap \
	iu_after.raw \
	it_grid.raw \
	isu_grid.raw \
	ib_*.raw \
	il_*.raw \
	ild_*.raw \
	itiny_*.raw \
	isa_*.raw \
	rad_*.raw \
	radc_*.raw \
	rdk_*.raw \
	ers_*.txt \
	ina_*.txt \
	snt_*.txt \
	nkr_*.txt \
	spp_*.txt \
	dkl_*.txt \
	kcl_*.txt \
	kcs_*.txt \
	kcp_*.txt \
	kcq_*.txt \
	ots_*.txt \
	kns_*.txt \
	sxs_*.txt

# the HOME of a run that was stopped before the driver had removed it
clean-local:
	rm -rf *.home

MAINTAINERCLEANFILES = Makefile.in
