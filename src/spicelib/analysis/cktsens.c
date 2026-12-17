/**********
Copyright 1991 Regents of the University of California.  All rights reserved.
Modified: 2000 AlanFixes
**********/

#include "ngspice/ngspice.h"
#include "ngspice/fteext.h"
#include "ngspice/ifsim.h"
#include "ngspice/sperror.h"
#include "ngspice/spmatrix.h"
#include "ngspice/gendefs.h"
#include "ngspice/devdefs.h"
#include "ngspice/cktdefs.h"
#include "ngspice/smpdefs.h"
#include "ngspice/sensdefs.h"
#include "ngspice/sensgen.h"

#ifdef OSDI
#include "ngspice/osdiitf.h"
#endif

#ifdef XSPICE
#include "ngspice/evt.h"
#include "ngspice/mif.h"
#include "ngspice/evtproto.h"
#endif

/* #define ASDEBUG */
#ifdef ASDEBUG
#define DEBUG(X)	if ((X) < Sens_Debug)
static int Sens_Debug = 0;
#endif

static double Sens_Delta = 0.000001;
static double Sens_Abs_Delta = 0.000001;

static int sens_setp(sgen* sg, CKTcircuit* ckt, IFvalue* val);
static int sens_load(sgen* sg, CKTcircuit* ckt, int is_dc);
static int sens_temp(sgen* sg, CKTcircuit* ckt);
static int sens_eval(sgen* sg, CKTcircuit* ckt, double* op, double* scratch);
static int sens_evaluates(int dev);
static int sens_perturbs(int dev);
#ifdef OSDI
static int sens_inst_value(sgen* sg, CKTcircuit* ckt, IFvalue* val);
#endif
static int count_steps(int type, double low, double high, int steps, double* stepsize);
static double inc_freq(double freq, int type, double step_size);

#ifdef CIDER
/* The numerical devices of CIDER, by the names of their types. */
static char *numerical[] = { "NUMD", "NBJT", "NUMD2", "NBJT2", "NUMOS" };
#endif

/* What an instance, or its model, holds while one parameter is perturbed.
 *
 * The routine of a device that sets a parameter does more than store a
 * number. It notes that the parameter was given, and a parameter that is
 * given is not one that is left out, whatever its value: a resistor with
 * an ac resistance has two resistances, a bipolar model with ibe and ibc
 * takes them for its saturation currents, a voltage source whose power or
 * frequency is set is a port source. Setting the old value again undoes
 * none of that, and for a parameter that was left out the old value is
 * only what the device answers when it is asked, often 0. A device left
 * like that is another one for every parameter and every frequency that
 * follows, and for every analysis behind this one.
 *
 * So a perturbation is taken back by putting back the bits that the two
 * calls of that routine changed, the one that set the new value and the
 * one that set the old value again, and no other bit: the pointers into
 * the matrix of this pass, and what DEVtemperature and the load keep in
 * the device, belong to the device as it is now. A copy of all of it
 * would bring back pointers to memory that DEVtemperature has freed.
 *
 * DEVtemperature writes into parameters too. It fills in what the deck
 * leaves out, and what it fills in can hang on what is given: a resistor
 * with a temperature of its own gets the dtemp 0, a level 14 model with
 * toxe and no toxp gets its toxp from that. (A source with an ac phase
 * and no amplitude gets the amplitude 1, but not in a pass of this
 * analysis: see sens_temp().) While one parameter is perturbed it is
 * given, so another one may get such a value, which no call of the set
 * routine wrote and which DEVtemperature does not take back when the
 * perturbed one is no longer given. So the parameters of
 * an instance and of its model are asked before the first of them is
 * set. Where the last DEVtemperature leaves a word as it was under the
 * perturbed parameter, and not as it was before, they are asked once
 * more: one that answers another value is set to what it answered, and
 * the bits that this call changed are put back from the same copy. */
struct kept {
    void *place;            /* the instance or the model */
    size_t size;            /* its bytes */
    size_t words;           /* and the words that hold them */
    unsigned long *before;  /* what it held before the parameter was set */
    unsigned long *behind;  /* and before the last call that set one */
    unsigned long *now;     /* what it holds */
    unsigned long *changed; /* the bits that the calls changed */
    unsigned long *perturbed; /* what it held behind DEVtemperature with
                               * the new value */
};

static void keep(struct kept *k, void *place, int size);
static void keep_note(struct kept *k, const unsigned long *then);
static void keep_put_back(struct kept *k);
static int keep_moved(struct kept *k);
static void keep_free(struct kept *k);

/* What the parameters of an instance and of its model answer: those of
 * the instance first, those of the model behind them. */
struct answers {
    GENinstance *of;        /* the instance that was asked */
    int n_inst;             /* its parameters */
    int n;                  /* and with those of the model */
    double *value;          /* what each answered */
    char *has;              /* whether it is one to ask, and answered */
    double *jac;            /* a Verilog-A instance: what it has in its
                             * Jacobian with these values, or NULL
                             * (OSDIsensKeep()) */
};

static void ask_all(sgen *sg, CKTcircuit *ckt, struct answers *a);
static void ask_forget(struct answers *a);
static int set_again(sgen *sg, CKTcircuit *ckt, const struct answers *then,
                     struct kept *inst, struct kept *mod);

#ifdef OSDI
static int sens_value_holds(sgen *sg, CKTcircuit *ckt, GENinstance **set_up);
#endif

char **Sens_filter;

/* Match a potential vector name against a filter string. */

static int scan(char *filter, char *name)
{
    while (*filter && *name) {
        if (*filter == '*') {
            if (!filter[1])
                return 1;       // Terminal '*' matches all.
            while (*name && !scan(filter + 1, name))
                ++name;
            return *name != '\0';
        }
        if (*filter == *name || *filter == '?')
            ++name, ++filter;
        else
            return 0;
    }

    /* Match if both strings exhausted. */

    return !*name && (!*filter || (*filter == '*' && !filter[1]));
}

static int check_filter(char *name)
{
    char **pp, *filter;

    for (pp = Sens_filter; (filter = *pp); pp++) {
        if (scan(filter, name))
            return 1;
    }
    return 0;
}

#define save_context(thing, place) {	    \
    place = thing;			    \
}

#define release_context(thing, place)	    \
    if(place) {				    \
    thing = place;			    \
    place = NULL;			    \
    }


/*
 *	Procedure:
 *
 *		Determine operating point (call CKTop, or EVTop where the
 *			circuit has event-driven instances)
 *
 *		For each frequency point:
 *			(for AC) load the devices at the operating point, in
 *				the small-signal mode, as ACan() does
 *			(for AC) call NIacIter to get base node voltages
 *			For each element/parameter in the test list:
 *				construct the perturbation matrix
 *				(for AC: the device is evaluated with the
 *				 perturbed value at the voltages of the
 *				 operating point, which stays where it is)
 *				Solve for the sensitivities:
 *					delta_E = Y^-1 (delta_Y E - delta_I)
 *				save results
 */

static int	error;
int sens_sens(CKTcircuit* ckt, int restart)
{
    /*
    #ifdef KLU
        if (ckt->CKTkluMODE)
        {
            fprintf (stderr, "\n\n\tThe Sensitivity Analysis is not supported in KLU environment\n\tPlease add '.options sparse' in you netlist\n\n\n") ;
            return OK ;
        } else {
    #endif
    */
    SENS_AN* job = (SENS_AN*)ckt->CKTcurJob;

    static int	size;
    static double* delta_I, * delta_iI,
                 * delta_I_delta_Y, * delta_iI_delta_Y;
    sgen* sg;
    static double	freq;
    static int nfreqs;
    static int i;
    static SMPmatrix* delta_Y = NULL, * Y;
    static double step_size;
    double* E, * iE;
    IFvalue value, nvalue;
    double* output_values;
    IFcomplex* output_cvalues;
    double delta_var;
    int    (*fn) (SMPmatrix*, GENmodel*, CKTcircuit*, int*);
    static int	is_dc;
    int k, j, n;
    int	num_vars, branch_eq = 0;
    runDesc* sen_data = NULL;
    IFuid *vec_names, *output_names, freq_name;
    int bypass;
    int type;
    double* saved_rhs = NULL,
          * saved_irhs = NULL;
    SMPmatrix* saved_matrix = NULL;
    struct kept kept_inst, kept_mod;
    struct answers asked = { NULL, 0, 0, NULL, NULL, NULL };
    double* op_sol = NULL,
          * op_state0 = NULL,
          * op_rhs = NULL;
    int op_states = 0;
    long mode;
    int ac_pass, evaluated;
    int eval_dev = -1, eval_it = 0;
    int left_out = 0;
#ifdef OSDI
    GENinstance *set_up = NULL;
    int unknown = 0;
    char first_unknown[513];
#endif

#ifdef KLU
    int size_CSC;
#endif

#ifndef notdef
#ifdef notdef
    for (sg = sgen_init(ckt, 0); sg; sgen_next(&sg)) {
        if (sg->is_instparam)
            printf("%s:%s:%s -> param %s\n",
                DEVices[sg->dev]->DEVpublic.name,
                sg->model->GENmodName,
                sg->instance->GENname,
                sg->ptable[sg->param].keyword);
        else
            printf("%s:%s:%s -> mparam %s\n",
                DEVices[sg->dev]->DEVpublic.name,
                sg->model->GENmodName,
                sg->instance->GENname,
                sg->ptable[sg->param].keyword);
    }
#endif
#ifdef ASDEBUG
    DEBUG(1)
        printf(">>> restart : %d\n", restart);
#endif

    /* an output that was named as a node is a node of the circuit */
    if (job->output_volt) {
        error = CKTnamedNode(job->output_pos, "sens");
        if (!error)
            error = CKTnamedNode(job->output_neg, "sens");
        if (error)
            return error;
    }

    /* get to work */

    restart = 1;
    if (restart) {

        freq = 0.0;
        is_dc = (job->step_type == SENS_DC);
        nfreqs = count_steps(job->step_type, job->start_freq,
            job->stop_freq, job->n_freq_steps,
            &step_size);

        if (!is_dc)
            freq = job->start_freq;

#if defined(KLU) && defined(CIDER)
        /* The small signal code of CIDER has no KLU. Its routines refuse by
         * the mode of the circuit (small_signal_check() in src/ciderlib),
         * which the ac analysis sets and this one does not: the ac load of
         * a numerical device went on into the factorization of the matrix
         * of the device and ended with a segmentation fault there. */
        if (!is_dc && ckt->CKTkluMODE) {
            GENmodel *model;

            for (k = 0; k < (int) NUMELEMS(numerical); k++) {
                type = CKTtypelook(numerical[k]);
                if (type < 0)
                    continue;
                for (model = ckt->CKThead[type]; model;
                     model = model->GENnextModel)
                    if (model->GENinstances) {
                        fprintf(stderr, "Error: The ac sensitivity analysis of a circuit with a CIDER device (%s) is not (yet) supported with 'option klu'.\n", numerical[k]);
                        fprintf(stderr, "    Use 'option sparse' instead.\n");
                        return E_UNSUPP;
                    }
            }
        }
#endif

#ifdef XSPICE
        /* Tell the code models what mode we're in. One routine loads a
         * code model in every analysis and reads here what it is to
         * load: for the operating point what a DC analysis loads,
         * whatever the analysis ahead of this one has left (ACan()
         * leaves the ac analysis, in which a code model loads its ac
         * gains and no output; DCtran() the transient analysis, in
         * which a model that integrates does so). */
        g_mif_info.circuit.anal_type = MIF_DC;
        g_mif_info.circuit.anal_init = MIF_TRUE;

        /* With event-driven instances the operating point is the one
         * that the analog and the event-driven solution reach in turn,
         * as in DCop() and ACan(). CKTop() alone leaves every
         * event-driven node as the setup of the analysis has made it,
         * and a bridge with the output of a 0. The nodes are saved as
         * there: who prints them behind the analysis (eprint) reads
         * what is saved. */
        if (ckt->evt->counts.num_insts != 0) {
            error = EVTop(ckt,
                (ckt->CKTmode & MODEUIC) | MODEDCOP | MODEINITJCT,
                (ckt->CKTmode & MODEUIC) | MODEDCOP | MODEINITFLOAT,
                ckt->CKTdcMaxIter,
                MIF_TRUE);
            EVTop_save(ckt, MIF_TRUE, 0.0);
        }
        else
#endif
        error = CKTop(ckt,
            (ckt->CKTmode & MODEUIC) | MODEDCOP | MODEINITJCT,
            (ckt->CKTmode & MODEUIC) | MODEDCOP | MODEINITFLOAT,
            ckt->CKTdcMaxIter);

#ifdef notdef
        ckt->CKTmode = (ckt->CKTmode & MODEUIC)
            | MODEDCOP | MODEINITSMSIG;
#endif
        if (error)
            return error;

        size = SMPmatSize(ckt->CKTmatrix);

        /* Create the perturbation matrix. It is a Sparse matrix with either
         * solver: its CKTkluMODE is left 0 here, so SMPnewMatrix() makes no
         * KLU matrix for it and every SMP routine takes it as one of Sparse.
         * Only the circuit matrix, which is solved, is the solver's. */
        delta_Y = TMALLOC(SMPmatrix, 1);

        error = SMPnewMatrix(delta_Y, size);
        if (error)
            return error;

#ifdef KLU
        /* NULL, as delta_Y is no KLU matrix */
        if(delta_Y->SMPkluMatrix)
            delta_Y->SMPkluMatrix->KLUmatrixDiag = NULL;
#endif

        // SMPprint(delta_Y, NULL);
        size += 1;

        /* Create an extra rhs */
        delta_I = TMALLOC(double, size);
        delta_iI = TMALLOC(double, size);

        delta_I_delta_Y = TMALLOC(double, size);
        delta_iI_delta_Y = TMALLOC(double, size);

        num_vars = 0;
        for (sg = sgen_init(ckt, is_dc); sg; sgen_next(&sg)) {
            num_vars += 1;
        }

        if (!num_vars)
            return OK; /* XXXX Should be E_ something */

        output_names = TMALLOC(IFuid, num_vars);
        k = 0;
        num_vars = 0;
        for (sg = sgen_init(ckt, is_dc); sg; sgen_next(&sg)) {
            char namebuf[513];

            if (!sg->is_instparam) {
                snprintf(namebuf, sizeof namebuf, "%s:%s",
                         sg->instance->GENname,
                         sg->ptable[sg->param].keyword);
            }
            else if ((sg->ptable[sg->param].dataType
                & IF_PRINCIPAL) && sg->is_principle == 1)
            {
                snprintf(namebuf, sizeof namebuf, "%s", sg->instance->GENname);
            }
            else {
                snprintf(namebuf, sizeof namebuf, "%s_%s",
                         sg->instance->GENname,
                         sg->ptable[sg->param].keyword);
            }

            /* Check against the filter list. A parameter of a code
             * model is left out as one that the list does not name
             * (sens_perturbs()), and the analysis says so, once. So is
             * a parameter of a Verilog-A model that the instance does
             * not work with at the value which the analysis has for it
             * (sens_value_holds()); the line for those is behind the
             * loop, with their number. */

            if (!Sens_filter || check_filter(namebuf)) {
                if (!sens_perturbs(sg->dev)) {
                    if (!left_out++)
                        SPfrontEnd->IFerrorf(ERR_WARNING, "sens: no sensitivity is worked out for the parameters of XSPICE code models; they are left out of the result (the first of them is %s).", namebuf);
                }
#ifdef OSDI
                else if (!sens_value_holds(sg, ckt, &set_up)) {
                    if (!unknown++)
                        strcpy(first_unknown, namebuf);
                }
#endif
                else {
                    num_vars++;
                    SPfrontEnd->IFnewUid(ckt, output_names + k, NULL,
                                         namebuf, UID_OTHER, NULL);
                }
            }
            k += 1;
        }
#ifdef OSDI
        if (unknown)
            SPfrontEnd->IFerrorf(ERR_WARNING, "sens: no sensitivity is worked out for %d model parameter(s) of Verilog-A modules; they are left out of the result (the first of them is %s). The module sets its instance up differently once such a parameter is given, so a step of its value is no derivative. A parameter that the model card gives is worked out.", unknown, first_unknown);
#endif
        if (num_vars == k) {
            vec_names = output_names;
        } else {
            if (!num_vars) {
                FREE(output_names);
                return OK;
            }

            /* Make a non-sparse array of names for OUTpBeginPlot(). */

            vec_names = TMALLOC(IFuid, num_vars);
            for (i = 0, j = 0; j < num_vars; ++i) {
                if (output_names[i])
                    vec_names[j++] = output_names[i];
            }
        }
        if (is_dc) {
            type = IF_REAL;
            freq_name = NULL;
        }
        else {
            type = IF_COMPLEX;
            SPfrontEnd->IFnewUid(ckt,
                &freq_name, NULL,
                "frequency", UID_OTHER, NULL);
        }

        error = SPfrontEnd->OUTpBeginPlot(ckt, ckt->CKTcurJob,
                                          ckt->CKTcurJob->JOBname,
                                          freq_name, IF_REAL,
                                          num_vars, vec_names,
                                          type, &sen_data);
        if (vec_names != output_names)
            FREE(vec_names);
        if (error) {
        err:
            FREE(output_names);
            ask_forget(&asked);
            FREE(op_sol);
            FREE(op_state0);
            FREE(op_rhs);
            return error;
        }
        if (is_dc) {
            output_values = TMALLOC(double, num_vars);
            output_cvalues = NULL;
        }
        else {
            output_values = NULL;
            output_cvalues = TMALLOC(IFcomplex, num_vars);
            if (job->step_type != SENS_LINEAR)
                SPfrontEnd->OUTattributes(sen_data, NULL, OUT_SCALE_LOG, NULL);

        }

    }
    else {
        /*XXX Restore saved state */
        output_values = NULL;
        output_cvalues = NULL;
        fprintf(stderr, "ERROR: restore is not implemented for cktsens\n");
        controlled_exit(1);
    }

#ifdef ASDEBUG
    DEBUG(1)
        printf("start: %f, num: %d, dc: %d\n", freq, nfreqs, is_dc);
#endif

    if (!job->output_volt)
        branch_eq = CKTfndBranch(ckt, job->output_src);
    bypass = ckt->CKTbypass;
    ckt->CKTbypass = 0;

    /* CKTop solves into CKTrhs and CKTmatrix->SPmatrix,
     *	 CKTirhs is hopefully zero (fresh allocated ?) */

    E = ckt->CKTrhs;
    iE = ckt->CKTirhs;
    Y = ckt->CKTmatrix;

#ifdef KLU
    if (ckt->CKTkluMODE) {

        /* Convert the KLU Circuit Matrix to Complex */
        for (i = 0; i < (int)Y->SMPkluMatrix->KLUmatrixNZ; i++) {
            Y->SMPkluMatrix->KLUmatrixAxComplex[2 * i] = Y->SMPkluMatrix->KLUmatrixAx[i];
            Y->SMPkluMatrix->KLUmatrixAxComplex[2 * i + 1] = 0.0;
        }

        Y->SMPkluMatrix->KLUmatrixIsComplex = KLUMatrixComplex;

        SMPcReorder(Y, ckt->CKTpivotAbsTol, ckt->CKTpivotRelTol, &size_CSC); // size_CSC is just a placeholder here
    }
#endif

#ifdef ASDEBUG
    DEBUG(1) {
        printf("Operating point:\n");
        for (i = 0; i < size; i++)
            printf("          E [%d] = %20.15g\n", i, E[i]);
    }
#endif

#ifdef notdef
    for (j = 0; j <= ckt->CKTmaxOrder + 1; j++) {
        save_states[j] = ckt->CKTstates[j];
        ckt->CKTstates[j] = NULL;
    }
#endif

    /* What the devices are evaluated from at the operating point, as
     * CKTop() has left it: the solution that its last load read, and
     * what the devices keep of that load. An ac pass needs both again:
     * it sets the circuit up anew for each frequency, which gives the
     * circuit new vectors, all 0, and solves into them. And a vector
     * for what a device loads into the right-hand side where it is
     * evaluated only (sens_eval()). */
    if (!is_dc) {
        op_rhs = TMALLOC(double, size);
        op_sol = TMALLOC(double, size);
        memcpy(op_sol, ckt->CKTrhsOld, (size_t) size * sizeof(double));
        op_states = ckt->CKTnumStates;
        if (op_states > 0 && ckt->CKTstate0) {
            op_state0 = TMALLOC(double, op_states);
            memcpy(op_state0, ckt->CKTstate0,
                   (size_t) op_states * sizeof(double));
        }
    }

    for (i = 0; i < nfreqs; i++) {
        /* XXX handle restart */

        n = 0;
        ac_pass = !is_dc && freq != 0.0;

        if (SPfrontEnd->IFpauseTest()) {
            /* XXX Save State */
            error = E_PAUSE;
            goto err;
        }

        for (j = 0; j < size; j++) {
            delta_I[j] = 0.0;
            delta_iI[j] = 0.0;
        }

        if (freq != 0.0) {

            /* This generates Y in LU form */
            ckt->CKTomega = 2.0 * M_PI * freq;

            /* Yes, all this has to be re-done */
            /* XXX Free old states */
            error = CKTunsetup(ckt);
            if (error)
                goto err;

            /* XXX ckt->CKTmatrix->SPmatrix = Y; */

            error = CKTsetup(ckt);
            if (error)
                goto err;

#ifdef notdef
            for (j = 0; j <= ckt->CKTmaxOrder + 1; j++) {
                /* XXX Free new states */
                ckt->CKTstates[j] = save_states[j];
            }
#endif
            /* the temperature pass of the analysis was made before its
             * operating point; this one, for each frequency, has
             * nothing new to say (see sens_temp()) */
            ckt->CKTsensTemp = 1;
            error = CKTtemp(ckt);
            ckt->CKTsensTemp = 0;
            if (error)
                goto err;

            /* The devices are loaded as the ac analysis loads them
             * behind its operating point (ACan()): from the solution
             * and the states of that point, and in the small-signal
             * mode, in which a device works out its capacitances as
             * well. From the vectors of the new setup, in the mode that
             * CKTop() leaves, every device was the one that has no
             * voltage at its terminals, without the capacitance of a
             * junction. What follows finds the mode as it was. */
            memcpy(ckt->CKTrhsOld, op_sol, (size_t) size * sizeof(double));
            if (op_state0 && ckt->CKTstate0)
                memcpy(ckt->CKTstate0, op_state0,
                       (size_t) MIN(op_states, ckt->CKTnumStates)
                           * sizeof(double));
            mode = ckt->CKTmode;
            ckt->CKTmode = (mode & MODEUIC) | MODEDCOP | MODEINITSMSIG;
            error = CKTload(ckt);
            ckt->CKTmode = mode;
            if (error)
                goto err;

#ifdef KLU
            if (ckt->CKTmatrix->CKTkluMODE)
            {
                /* ReOrder */
                error = SMPpreOrder(ckt->CKTmatrix);

                /* Conversion from Real Circuit Matrix to Complex Circuit Matrix */
                if (!ckt->CKTmatrix->SMPkluMatrix->KLUmatrixIsComplex)
                {
                    /* Enhancement-179: this loop used to reuse `i` -- the
                     * OUTER frequency-loop variable -- so after the first
                     * point `i` was DEVmaxnum and the AC sensitivity sweep
                     * silently stopped at ONE frequency under KLU. */
                    int di;
                    for (di = 0; di < DEVmaxnum; di++)
                        if (DEVices[di] && DEVices[di]->DEVbindCSCComplex && ckt->CKThead[di])
                            DEVices[di]->DEVbindCSCComplex(ckt->CKThead[di], ckt);

                    ckt->CKTmatrix->SMPkluMatrix->KLUmatrixIsComplex = KLUMatrixComplex;
                }
            }
#endif

#ifdef XSPICE
            /* For a code model the load above was one of a DC
             * analysis, as the load of ACan() behind its operating
             * point is: the model has read its inputs from the
             * solution of that point. The loads of the ac matrix are
             * told to be those of an ac analysis, in which a code
             * model gives its ac gains from the inputs that it has.
             * Told a DC analysis there, it puts the constant part of
             * its linearised model into the right-hand side, a source
             * of the small-signal circuit.
             *
             * Behind the solution the variable says a DC analysis
             * again, as the load of the next frequency is one. So
             * that is what the analysis leaves by every way out from
             * its operating point on, as 'source' and an operating
             * point leave it: an analysis behind this one that does
             * not set the variable (tf, pz, disto) solves its
             * operating point first. (An analysis that is refused
             * ahead of its operating point, as for an output that is
             * no node of the circuit, leaves the variable as it finds
             * it.) No code model is loaded for a parameter in between
             * (sens_perturbs()). */
            g_mif_info.circuit.anal_init = MIF_TRUE;
            g_mif_info.circuit.anal_type = MIF_AC;
#endif

            error = NIacIter(ckt);
#ifdef XSPICE
            g_mif_info.circuit.anal_type = MIF_DC;
#endif
            if (error)
                goto err;

#ifdef notdef
            /* XXX Why? */
            for (j = 0; j <= ckt->CKTmaxOrder + 1; j++) {
                ckt->CKTstates[j] = NULL;
            }
#endif

            /* NIacIter solves into CKTrhsOld, CKTirhsOld and CKTmatrix->SPmatrix */
            E = ckt->CKTrhsOld;
            iE = ckt->CKTirhsOld;
            Y = ckt->CKTmatrix;
        }

        /* Use a different vector & matrix */

        save_context(ckt->CKTrhs, saved_rhs);
        save_context(ckt->CKTirhs, saved_irhs);
        save_context(ckt->CKTmatrix, saved_matrix);

        ckt->CKTrhs = delta_I;
        ckt->CKTirhs = delta_iI;
        ckt->CKTmatrix = delta_Y;

        /* calc. effect of each param */

        k = 0;
        ask_forget(&asked);
        for (sg = sgen_init(ckt, is_dc /* job->plist */);
            sg; sgen_next(&sg))
        {
            if (!output_names[k++])
                continue;       // Ignore filtered parameters.
#ifdef ASDEBUG
            DEBUG(2) {
                printf("E/iE: %x/%x; delta_I/iI: %x/%x\n",
                    E, iE, delta_I, delta_iI);
                printf("cktrhs/irhs: %x/%x\n",
                    ckt->CKTrhs, ckt->CKTirhs);

                if (sg->is_instparam)
                    printf("%s:%s:%s -> param %s\n",
                        DEVices[sg->dev]->DEVpublic.name,
                        sg->model->GENmodName,
                        sg->instance->GENname,
                        sg->ptable[sg->param].keyword);
                else
                    printf("%s:%s:%s -> mparam %s\n",
                        DEVices[sg->dev]->DEVpublic.name,
                        sg->model->GENmodName,
                        sg->instance->GENname,
                        sg->ptable[sg->param].keyword);
            }
#endif

            SMPcClear(delta_Y);

            for (j = 0; j < size; j++) {
                delta_I[j] = 0.0;
                delta_iI[j] = 0.0;
            }

            /* ? should this just call CKTsetup
             * ? but then CKThead would have to get fiddled with */

            ckt->CKTnumStates = sg->istate;

            fn = DEVices[sg->dev]->DEVsetup;
            if (fn) {
                CKTnode* node = ckt->CKTlastNode;
                /* XXXX insert old state base here ?? */
                fn(delta_Y, sg->model, ckt, &ckt->CKTnumStates);
                if (node != ckt->CKTlastNode) {
                    fprintf(stderr, "Internal Error: node allocation in DEVsetup() during sensitivity analysis, this will cause serious troubles !, please report this issue !\n");
                    controlled_exit(EXIT_FAILURE);
                }
            }

#ifdef KLU
            if (ckt->CKTmatrix->CKTkluMODE)
            {
                /* Populate the delta_Y KLU Matrix */

                /* Convert the COO Storage to CSC for KLU and Fill the Binding Table */
                SMPconvertCOOtoCSC(delta_Y);

                /* KLU Pointers Assignment */
                if (DEVices[sg->dev]->DEVbindCSC)
                    DEVices[sg->dev]->DEVbindCSC(sg->model, ckt);

                delta_Y->SMPkluMatrix->KLUmatrixIsComplex = KLUmatrixReal;

                /* Clear KLU Vectors (local index: `i` is the outer
                 * frequency-loop variable -- see the E-179 fix above) */
                { int nzi;
                  for (nzi = 0; nzi < (int)delta_Y->SMPkluMatrix->KLUmatrixNZ; nzi++)
                  {
                    delta_Y->SMPkluMatrix->KLUmatrixAx[nzi] = 0;
                    delta_Y->SMPkluMatrix->KLUmatrixAxComplex[2 * nzi] = 0;
                    delta_Y->SMPkluMatrix->KLUmatrixAxComplex[2 * nzi + 1] = 0;
                  } }
            }
#endif

            /* ? CKTsetup would call NIreinit instead */
            ckt->CKTniState = NISHOULDREORDER | NIACSHOULDREORDER;

            /* XXX instead of calling temp here, just swap
             * back to the original states */
            (void)sens_temp(sg, ckt);

            /* XXX Leave original E until here!! so that temp reads
             * the right node voltages */

#ifdef KLU
            /* As the block above, for a delta_Y that is a KLU matrix only:
             * ckt->CKTmatrix is delta_Y here. Asked of ckt->CKTkluMODE, the
             * solver of the circuit, these lines would bind the device to
             * the complex elements of the circuit matrix, away from delta_Y,
             * and write through delta_Y->SMPkluMatrix, which is NULL. */
            if (ckt->CKTmatrix->CKTkluMODE)
            {
                if (!is_dc)
                {
                    if (DEVices[sg->dev]->DEVbindCSCComplex)
                        DEVices[sg->dev]->DEVbindCSCComplex(sg->model, ckt);

                    delta_Y->SMPkluMatrix->KLUmatrixIsComplex = KLUMatrixComplex;
                }
            }
#endif
            if (sens_load(sg, ckt, is_dc)) {
                if (error && error != E_BADPARM)
                    goto err;
                continue;
            }

            /* Alter the parameter */

#ifdef ASDEBUG
            DEBUG(1) printf("Original value: %g\n", sg->value);
#endif

#ifdef ASDEBUG
            DEBUG(2) {
                printf("Effect of device:\n");
                SMPprint(delta_Y, NULL);
                printf("LHS:\n");
                for (j = 0; j < size; j++)
                    printf("%d: %g, %g\n", j,
                        delta_I[j], delta_iI[j]);
            }
#endif

            if (sg->value != 0.0)
                delta_var = sg->value * Sens_Delta;
            else
                delta_var = Sens_Abs_Delta;

            nvalue.rValue = sg->value + delta_var;

#ifdef ASDEBUG
            DEBUG(1)
                printf("New value: %g\n", nvalue.rValue);
#endif

            /* what the instance and its model hold now, they hold
             * again behind the load: see struct kept */
            keep(&kept_inst, sg->instance, *DEVices[sg->dev]->DEVinstSize);
            keep(&kept_mod, sg->model, *DEVices[sg->dev]->DEVmodSize);
            if (asked.of != sg->instance)
                ask_all(sg, ckt, &asked);

            sens_setp(sg, ckt, &nvalue);
            keep_note(&kept_inst, kept_inst.before);
            keep_note(&kept_mod, kept_mod.before);
            if (error && error != E_BADPARM) {
                keep_put_back(&kept_inst);
                keep_put_back(&kept_mod);
                keep_free(&kept_inst);
                keep_free(&kept_mod);
                goto err;
            }

            SMPconstMult(delta_Y, -1.0);

            for (j = 0; j < size; j++) {
                delta_I[j] *= -1.0;
                delta_iI[j] *= -1.0;
            }

#ifdef ASDEBUG
            DEBUG(2) {
                printf("Effect of negating matrix:\n");
                SMPprint(delta_Y, NULL);
                for (j = 0; j < size; j++)
                    printf("%d: %g, %g\n", j,
                        delta_I[j], delta_iI[j]);
            }
#endif

            /* XXX swap back to temp states ??   Naw ... */
            (void)sens_temp(sg, ckt);
            memcpy(kept_inst.perturbed, kept_inst.place, kept_inst.size);
            memcpy(kept_mod.perturbed, kept_mod.place, kept_mod.size);

#ifdef ASDEBUG
            DEBUG(1) {
                if (sens_getp(sg, ckt, &value)) {
                    continue;
                }

                printf("New value in device: %g\n",
                    value.rValue);
            }
#endif

            /* In an ac pass the two loads are of the ac matrix, which a
             * device fills from what its last evaluation left: in its
             * states, in the instance, in the entries of a Verilog-A
             * module. So the device is evaluated with the moved value
             * ahead of the second load, as CKTload() above has
             * evaluated it with the value of the deck: at the operating
             * point, in the small-signal mode. Without that a parameter
             * whose effect is in the evaluation has 0, the saturation
             * current of a diode or the r of a module that works its
             * conductance out there, or it has the part of its effect
             * that the ac load computes, the width of a transistor.
             * What the moved value does to the operating point is not
             * in the result: the voltages are those of the deck's.
             *
             * Many devices load the matrix in that evaluation, and the
             * matrix holds the first load, which has to stay as it is
             * to the last bit: the two loads differ by a millionth. So
             * the values in it are scaled out of reach of what is added
             * to them, by 2^700, and back, which changes no number
             * that is not 0. One that is 0 has what was added over
             * 2^700 then: scaled by 2^-600, that is less than the
             * smallest number, and the others come back from there as
             * they were. That holds for values in the matrix from
             * 2^-422 to 2^324, 1e-127 to 1e97, and for less than 2^225
             * added to one. What the evaluation loads into the
             * right-hand side goes into a vector of its own.
             *
             * A numerical device of CIDER is not evaluated, and its
             * matrix is left alone: see sens_evaluates(), which is
             * asked once for each type of device. */
            evaluated = 0;
            if (ac_pass && sg->dev != eval_dev) {
                eval_dev = sg->dev;
                eval_it = sens_evaluates(eval_dev);
            }
            if (ac_pass && eval_it) {
                SMPconstMult(delta_Y, ldexp(1.0, 700));
                (void) sens_eval(sg, ckt, op_sol, op_rhs);
                SMPconstMult(delta_Y, ldexp(1.0, -700));
                SMPconstMult(delta_Y, ldexp(1.0, -600));
                SMPconstMult(delta_Y, ldexp(1.0, 600));
                evaluated = 1;
            }

#ifdef OSDI
            /* A Verilog-A module can have two of its nets as one node of
             * the circuit while a parameter is what the deck gives, a
             * resistance of 0, and a current between the two with the
             * new value. A load of that tells nothing: the current is
             * between a node and itself, and the entries of 1e6 S that
             * it brings have rounded what the instance loads beside
             * them. So nothing of the first load is kept, and the
             * loader says what the new value does, a voltage between
             * the two nets: in the right-hand side alone. It works
             * that out with what the instance had in its Jacobian
             * when it was asked, with the values of the deck. Where it
             * has no number for the parameter, it loads nothing and
             * says so: the parameter has 0, which is said once in the
             * analysis, at its first frequency. */
            if (asked.jac && OSDIsensApart(sg->model)) {
                SMPcClear(delta_Y);
                for (j = 0; j < size; j++) {
                    delta_I[j] = 0.0;
                    delta_iI[j] = 0.0;
                }
                if (OSDIsensLoad(sg->model, ckt, asked.jac, E, iE, is_dc)
                    && i == 0)
                    fprintf(stderr,
                        "Warning: %s: module %s: the sensitivity to %s is not worked out, and 0 is given for it.\n"
                        "    With its value in the deck the module has a tie that it does not have with\n"
                        "    the value moved. The analysis works out what that does where the tie alone\n"
                        "    holds a net inside the module, or alone joins two nodes of the circuit,\n"
                        "    and this one does neither. With a value at which the module has no tie,\n"
                        "    the parameter is worked out as any other.\n",
                        sg->instance->GENname,
                        DEVices[sg->dev]->DEVpublic.name,
                        sg->ptable[sg->param].keyword);
            }
            else
#endif
                sens_load(sg, ckt, is_dc);

#ifdef ASDEBUG
            DEBUG(2) {
                printf("Effect of changing the parameter:\n");
                SMPprint(delta_Y, NULL);
                for (j = 0; j < size; j++)
                    printf("%d: %g, %g\n", j,
                        delta_I[j], delta_iI[j]);
            }
#endif
            /* Set the perturbed variable back to it's
             * original value, for a device that keeps it outside its
             * instance and its model, and put back what the two calls
             * changed in these. DEVtemperature then computes what it
             * derives from the parameters as they were.
             */

            memcpy(kept_inst.behind, kept_inst.place, kept_inst.size);
            memcpy(kept_mod.behind, kept_mod.place, kept_mod.size);
            value.rValue = sg->value;
            sens_setp(sg, ckt, &value);
            keep_note(&kept_inst, kept_inst.behind);
            keep_note(&kept_mod, kept_mod.behind);
            keep_put_back(&kept_inst);
            keep_put_back(&kept_mod);
            (void)sens_temp(sg, ckt);

            /* What DEVtemperature wrote into another parameter while
             * this one was given, and has not written back by now. */
            if ((keep_moved(&kept_inst) || keep_moved(&kept_mod)) &&
                set_again(sg, ckt, &asked, &kept_inst, &kept_mod)) {
                keep_put_back(&kept_inst);
                keep_put_back(&kept_mod);
                (void)sens_temp(sg, ckt);
            }
            keep_free(&kept_inst);
            keep_free(&kept_mod);

            /* Back to business . . . */

#ifdef ASDEBUG
            DEBUG(2)
                for (j = 0; j < size; j++)
                    printf("          E [%d] = %20.15g\n",
                        j, E[j]);
#endif

            /* delta_Y E */
//            fprintf(stderr, "\n\nPRIMA\n");
//            SMPprint(delta_Y, NULL);
            SMPmultiply(delta_Y, delta_I_delta_Y, E,
                delta_iI_delta_Y, iE);
//            fprintf(stderr, "\n\nDOPO\n");
//            SMPprint(delta_Y, NULL);

#ifdef ASDEBUG
            DEBUG(2)
                for (j = 0; j < size; j++)
                    printf("delta_Y * E [%d] = %20.15g\n",
                        j, delta_I_delta_Y[j]);
#endif

//                        fprintf (stderr, "\n\nPRIMA 1\n") ;
//                        for (j = 0 ; j < size ; j++)
//                        {
//                            fprintf (stderr, "RHS [%d]: %-.9g j%-.9g\n", j, delta_I [j], delta_iI [j]) ;
//                        }

            /* delta_I - delta_Y E */
            for (j = 0; j < size; j++) {
                delta_I[j] -= delta_I_delta_Y[j];
                delta_iI[j] -= delta_iI_delta_Y[j];
            }

//                        fprintf (stderr, "\n\nDOPO 1\n") ;
//                        for (j = 0 ; j < size ; j++)
//                        {
//                            fprintf (stderr, "RHS [%d]: %-.9g j%-.9g\n", j, delta_I [j], delta_iI [j]) ;
//                        }

#ifdef ASDEBUG
            DEBUG(2) {
                printf(">>> Y:\n");
                SMPprint(Y, NULL);
                for (j = 0; j < size; j++)
                    printf("%d: %g, %g\n", j,
                        delta_I[j], delta_iI[j]);
            }
#endif

//                        fprintf (stderr, "\n\nPRIMA\n") ;
//                        for (j = 0 ; j < size ; j++)
//                        {
//                            fprintf (stderr, "RHS [%d]: %-.14g j%-.14g\n", j, delta_I [j], delta_iI [j]) ;
//                        }

                        /* Solve; Y already factored */
            SMPcSolve(Y, delta_I, delta_iI, NULL, NULL);

//                        fprintf (stderr, "\n\nDOPO\n") ;
//                        for (j = 0 ; j < size ; j++)
//                        {
//                            fprintf (stderr, "RHS [%d]: %-.14g j%-.14g\n", j, delta_I [j], delta_iI [j]) ;
//                        }

            /* the special `0' node
            *    the matrix indizes are [1..n]
            *    yet the vector indizes are [0..n]
            *    with [0] being implicit === 0
            */
            delta_I[0] = 0.0;
            delta_iI[0] = 0.0;

#ifdef ASDEBUG
            DEBUG(2) {
                for (j = 1; j < size; j++) {

                    if (sg->is_instparam)
                        printf("%d/%s.%s = %g, %g\n",
                            j,
                            sg->instance->GENname,
                            sg->ptable[sg->param].keyword,
                            delta_I[j], delta_iI[j]);
                    else
                        printf("%d/%s:%s = %g, %g\n",
                            j,
                            sg->instance->GENname,
                            sg->ptable[sg->param].keyword,
                            delta_I[j], delta_iI[j]);

                }
            }
#endif

            /* delta_I is now equal to delta_E */

            if (is_dc) {
                if (job->output_volt) {
                    output_values[n] =
                        delta_I[job->output_pos->number]
                        - delta_I[job->output_neg->number];
//                                    fprintf (stderr, "Pos: %d\tNeg: %d\n", job->output_pos->number, job->output_neg->number) ;
                }
                else {
                    output_values[n] = delta_I[branch_eq];
                }
//                fprintf (stderr, "output_values real PRIMA: %-.14g\n", output_values [n]) ;
                output_values[n] /= delta_var;
//                fprintf(stderr, "output_values real DOPO: %-.14g - delta_var: %-.9g\n", output_values [n], delta_var);
            }
            else {
                if (job->output_volt) {
                    output_cvalues[n].real =
                        delta_I[job->output_pos->number]
                        - delta_I[job->output_neg->number];
                    output_cvalues[n].imag =
                        delta_iI[job->output_pos->number]
                        - delta_iI[job->output_neg->number];
                }
                else {
                    output_cvalues[n].real =
                        delta_I[branch_eq];
                    output_cvalues[n].imag =
                        delta_iI[branch_eq];
                }
//                                fprintf (stderr, "output_values complex: %-.9g j%-.9g\n", output_cvalues [n].real, output_cvalues [n].imag) ;
                output_cvalues[n].real /= delta_var;
                output_cvalues[n].imag /= delta_var;
            }
            n += 1;

            /* The device is evaluated with the value of the deck again:
             * its next parameter, and whoever asks it behind the
             * analysis, finds it as CKTload() has left it. Nothing is
             * read from the matrix of this parameter any more. */
            if (evaluated)
                (void) sens_eval(sg, ckt, op_sol, op_rhs);
        }

        release_context(ckt->CKTrhs, saved_rhs);
        release_context(ckt->CKTirhs, saved_irhs);
        release_context(ckt->CKTmatrix, saved_matrix);

        if (is_dc)
            nvalue.v.vec.rVec = output_values;
        else
            nvalue.v.vec.cVec = output_cvalues;

        value.rValue = freq;

        SPfrontEnd->OUTpData(sen_data, &value, &nvalue);

        freq = inc_freq(freq, job->step_type, step_size);

    }
    FREE(output_names);
    ask_forget(&asked);
    FREE(op_sol);
    FREE(op_state0);
    FREE(op_rhs);

    SPfrontEnd->OUTendPlot(sen_data);

    if (is_dc) {
        FREE(output_values);	/* XXX free various vectors */
    }
    else {
        FREE(output_cvalues);	/* XXX free various vectors */
    }

    release_context(ckt->CKTrhs, saved_rhs);
    release_context(ckt->CKTirhs, saved_irhs);

    release_context(ckt->CKTmatrix, saved_matrix);

    SMPdestroy(delta_Y);
    FREE(delta_I);
    FREE(delta_iI);

    FREE(delta_I_delta_Y);
    FREE(delta_iI_delta_Y);

    ckt->CKTbypass = bypass;

#ifdef notdef
    for (j = 0; j <= ckt->CKTmaxOrder + 1; j++) {
        if (ckt->CKTstates[j])
            FREE(ckt->CKTstates[j]);
        ckt->CKTstates[j] = save_states[j];
    }
#endif
#endif

    return OK;
    /*
    #ifdef KLU
        }
    #endif
    */
}

double
inc_freq(double freq, int type, double step_size)
{
    if (type != SENS_LINEAR)
        freq *= step_size;
    else
        freq += step_size;

    return freq;
}
/*
static double
next_freq(int type, double freq, double stepsize)
{
    double	s=0;

    switch (type) {
    case SENS_DC:
        s = 0;
        break;

    case SENS_LINEAR:
        s = freq + stepsize;
        break;

    case SENS_DECADE:
    case SENS_OCTAVE:
        s = freq * stepsize;
        break;
    }
    return s;
}
*/
int
count_steps(int type, double low, double high, int steps, double* stepsize)
{
    double	s;
    int	n;

    if (steps < 1)
        steps = 1;

    switch (type) {
    default:
    case SENS_DC:
        n = 0;
        s = 0;
        break;

    case SENS_LINEAR:
        /* steps points from low to high, both among them */
        n = steps;
        s = (steps > 1) ? (high - low) / (steps - 1) : 0.0;
        break;

    case SENS_DECADE:
        if (low <= 0.0)
            low = 1e-3;
        if (high <= low)
            high = 10.0 * low;
        n = (int)(steps * log10(high / low) + 1.01);
        s = pow(10.0, 1.0 / steps);
        break;

    case SENS_OCTAVE:
        if (low <= 0.0)
            low = 1e-3;
        if (high <= low)
            high = 2.0 * low;
        /* steps points in each octave: the logarithm to the base 2 */
        n = (int)(steps * log(high / low) * M_LOG2E + 1.01);
        s = pow(2.0, 1.0 / steps);
        break;
    }

    if (n <= 0)
        n = 1;

    *stepsize = s;
    return n;
}

/* Copy what is at place, before a parameter is set. The copies are
 * arrays of words, so that a model of some thousand bytes is compared a
 * word at a time; the bytes behind the end of the place stay 0 in each. */
static void
keep(struct kept *k, void *place, int size)
{
    k->place = place;
    k->size = (size_t) size;
    k->words = (k->size + sizeof(unsigned long) - 1) / sizeof(unsigned long);
    k->before = TMALLOC(unsigned long, 5 * k->words);
    k->behind = k->before + k->words;
    k->now = k->behind + k->words;
    k->changed = k->now + k->words;
    k->perturbed = k->changed + k->words;
    memcpy(k->before, k->place, k->size);
}

/* Note the bits in which the place differs from what it held then. */
static void
keep_note(struct kept *k, const unsigned long *then)
{
    size_t i;

    memcpy(k->now, k->place, k->size);
    for (i = 0; i < k->words; i++)
        k->changed[i] |= then[i] ^ k->now[i];
}

/* Put back the bits that were noted. The notes begin anew. */
static void
keep_put_back(struct kept *k)
{
    size_t i;

    memcpy(k->now, k->place, k->size);
    for (i = 0; i < k->words; i++) {
        k->now[i] = (k->now[i] & ~k->changed[i])
                    | (k->before[i] & k->changed[i]);
        k->changed[i] = 0;
    }
    memcpy(k->place, k->now, k->size);
}

/* Whether a word of the place is still what it was behind
 * DEVtemperature with the new value, and not what it was before the
 * parameter was set. A value that DEVtemperature derives from the
 * parameters is what it was by now, and a pointer that it makes anew at
 * each call is one more pointer. */
static int
keep_moved(struct kept *k)
{
    size_t i;

    memcpy(k->now, k->place, k->size);
    for (i = 0; i < k->words; i++)
        if (k->now[i] != k->before[i] && k->now[i] == k->perturbed[i])
            return 1;

    return 0;
}

/* Let the copies go. */
static void
keep_free(struct kept *k)
{
    FREE(k->before);
}

/* Whether a parameter is one that the analysis perturbs: a real number
 * that can be set and asked, as set_param() of cktsgen.c takes it. */
static int
is_perturbed(const IFparm *p)
{
    return p->keyword &&
           (p->dataType & (IF_SET | IF_ASK | IF_REAL | IF_VECTOR
                           | IF_REDUNDANT | IF_NONSENSE))
               == (IF_SET | IF_ASK | IF_REAL);
}

/* Ask parameter i of the answers, without a word if the device has no
 * answer. Returns 0 if it has one. */
static int
ask_one(sgen *sg, CKTcircuit *ckt, int n_inst, int i, double *answer)
{
    SPICEdev *dev = DEVices[sg->dev];
    IFparm *p;
    IFvalue v;
    int err;

    v.rValue = 0.0;
    if (i < n_inst) {
        p = dev->DEVpublic.instanceParms + i;
        if (!dev->DEVask || !is_perturbed(p))
            return 1;
        err = dev->DEVask(ckt, sg->instance, p->id, &v, NULL);
    }
    else {
        p = dev->DEVpublic.modelParms + (i - n_inst);
        if (!dev->DEVmodAsk || !is_perturbed(p))
            return 1;
        err = dev->DEVmodAsk(ckt, sg->model, p->id, &v);
    }
    *answer = v.rValue;

    return err;
}

/* Ask every parameter of the instance and of its model that the
 * analysis perturbs. What they answer holds for all of them: each
 * perturbation leaves the device as it was. */
static void
ask_all(sgen *sg, CKTcircuit *ckt, struct answers *a)
{
    SPICEdev *dev = DEVices[sg->dev];
    int i;

    ask_forget(a);
    a->of = sg->instance;
    a->n_inst = dev->DEVpublic.instanceParms ?
                *dev->DEVpublic.numInstanceParms : 0;
    a->n = a->n_inst + (dev->DEVpublic.modelParms ?
                        *dev->DEVpublic.numModelParms : 0);
    a->value = TMALLOC(double, a->n);
    a->has = TMALLOC(char, a->n);

    for (i = 0; i < a->n; i++)
        a->has[i] = (char) !ask_one(sg, ckt, a->n_inst, i, &a->value[i]);

#ifdef OSDI
    /* The load ahead of this was one with these values, as the first
     * load of every parameter of the instance is: what a Verilog-A
     * instance has in its Jacobian behind it holds for all of them
     * too. */
    a->jac = OSDIsensKeep(sg->model);
#endif
}

/* Let the answers go. */
static void
ask_forget(struct answers *a)
{
    a->of = NULL;
    FREE(a->value);
    FREE(a->has);
    FREE(a->jac);
}

/* Set every parameter that answers another value than it answered then
 * to that value, and note what each call changes in the instance and in
 * the model. Returns how many were set. */
static int
set_again(sgen *sg, CKTcircuit *ckt, const struct answers *then,
          struct kept *inst, struct kept *mod)
{
    SPICEdev *dev = DEVices[sg->dev];
    IFvalue v;
    double now;
    int i, id, n = 0;

    for (i = 0; i < then->n; i++) {
        if (!then->has[i] || ask_one(sg, ckt, then->n_inst, i, &now))
            continue;
        /* bit by bit: a value that is no number is equal to itself */
        if (!memcmp(&now, &then->value[i], sizeof(double)))
            continue;

        memcpy(inst->behind, inst->place, inst->size);
        memcpy(mod->behind, mod->place, mod->size);
        v.rValue = then->value[i];
        if (i < then->n_inst) {
            id = dev->DEVpublic.instanceParms[i].id;
            if (dev->DEVparam)
                (void) dev->DEVparam(id, &v, sg->instance, NULL);
        }
        else {
            id = dev->DEVpublic.modelParms[i - then->n_inst].id;
            /* not the rco of a bipolar transistor: see sens_setp() */
            if (dev->DEVmodParam && !(sg->dev == 2 && id == 147))
                (void) dev->DEVmodParam(id, &v, sg->model);
        }
        keep_note(inst, inst->behind);
        keep_note(mod, mod->behind);
        n++;
    }

    return n;
}

static int
sens_load(sgen* sg, CKTcircuit* ckt, int is_dc)
{
//    fprintf (stderr, "LOAD - is_dc: %d\n", is_dc) ;
    int	(*fn) (GENmodel*, CKTcircuit*);

    error = 0;

    if (!is_dc)
        fn = DEVices[sg->dev]->DEVacLoad;
    else
        fn = DEVices[sg->dev]->DEVload;

    if (fn)
        error = fn(sg->model, ckt);
    else
        return 1;

    return error;
}


static int
sens_temp(sgen* sg, CKTcircuit* ckt)
{
    int	(*fn) (GENmodel*, CKTcircuit*);

    error = 0;

    fn = DEVices[sg->dev]->DEVtemperature;

    /* A device can read in CKTsensTemp that this is not the temperature
     * pass of an analysis: a parameter may be given here only because
     * it is perturbed, and the call comes three times for every
     * parameter. A source says nothing of a value that it lacks then,
     * and takes no amplitude for a phase that is perturbed (VSRCtemp(),
     * ISRCtemp()). The flag is set around the call and nowhere else,
     * so no way out of the analysis leaves it set. */
    if (fn) {
        ckt->CKTsensTemp = 1;
        error = fn(sg->model, ckt);
        ckt->CKTsensTemp = 0;
    }
    else
        return 1;

    return error;
}

/* Evaluate the one instance that is in the lists of the model at the
 * operating point, from `op`, the solution that the last load of the
 * operating point analysis read, as that analysis and CKTload() of an
 * ac pass have evaluated it between them: with the load of an
 * iteration, which leaves the conductances of a device where its ac
 * load reads them, and with the load in the small-signal mode, which
 * leaves the capacitances there (a diode or a bipolar transistor has
 * nothing but those from the second). The voltages are the ones that
 * the device keeps from that point, so nothing is limited in the first.
 * A Verilog-A module works all of it out in the second, where it loads
 * nothing, and gets that one alone.
 *
 * CKTrhsOld holds the ac solution here and CKTrhs the right-hand side
 * of the parameter: the device reads `op` and writes what it loads into
 * `scratch`. What it loads into the matrix is the caller's to take care
 * of. */
static int
sens_eval(sgen* sg, CKTcircuit* ckt, double* op, double* scratch)
{
    int	(*fn) (GENmodel*, CKTcircuit*) = DEVices[sg->dev]->DEVload;
    double* rhs = ckt->CKTrhs;
    double* rhsOld = ckt->CKTrhsOld;
    long mode = ckt->CKTmode;
    int result = OK;

    if (!fn)
        return 1;

    ckt->CKTrhs = scratch;
    ckt->CKTrhsOld = op;
#ifdef OSDI
    if (!DEVices[sg->dev]->DEVpublic.registry_entry)
#endif
    {
        ckt->CKTmode = (mode & MODEUIC) | MODEDCOP | MODEINITFLOAT;
        result = fn(sg->model, ckt);
    }
    if (!result) {
        ckt->CKTmode = (mode & MODEUIC) | MODEDCOP | MODEINITSMSIG;
        result = fn(sg->model, ckt);
    }
    ckt->CKTrhsOld = rhsOld;
    ckt->CKTrhs = rhs;
    ckt->CKTmode = mode;

    return result;
}

/* Is a device of this type evaluated with the moved value in an ac
 * pass (sens_eval())? Not a numerical device of CIDER. Its load does not
 * work the device out from the voltages that it is given: it solves the
 * equations of the device anew, to a tolerance, from the solution that
 * the device keeps inside itself and in the matrix that the device has
 * for it, which is the matrix of its ac load as well. Solved between
 * the two ac loads of a parameter of its own, the device has another ac
 * matrix from its next ac load on: its next parameter gets a number of
 * no meaning, and every parameter of the circuit a wrong one at the
 * frequencies behind (doc/codex/issues/0123). Such a device is left as
 * the load of the pass has solved it: a parameter of
 * it has what its ac load makes of the moved value, which is the value
 * for its area and not the one for its temperature. */
static int
sens_evaluates(int dev)
{
#ifdef CIDER
    int k;

    for (k = 0; k < (int) NUMELEMS(numerical); k++)
        if (dev == CKTtypelook(numerical[k]))
            return 0;
#else
    NG_IGNORE(dev);
#endif
    return 1;
}

/* Is a parameter of a device of this type perturbed? Not one of a code
 * model of XSPICE. For each parameter the one device is set up a second
 * time, into the matrix of the parameter, and a code model cannot be set
 * up twice (MIFsetup()). Its setup makes a branch equation for each
 * voltage output and each current input, where the setup of every other
 * device keeps the one it has: the analysis takes a new equation for an
 * internal error and ends the program. It forgets the states that the
 * model has allocated, and the model then gets no pointer to them. And
 * it numbers the states of the inputs from the state of the instance,
 * which a code model does not keep: from 0, where another device has its
 * own, and the load of the model writes its inputs there. Such a
 * parameter is left out of the analysis and of its plot, as one that
 * the words of the command do not name. */
static int
sens_perturbs(int dev)
{
#ifdef XSPICE
    if (DEVices[dev]->DEVpublic.cm_func)
        return 0;
#else
    NG_IGNORE(dev);
#endif
    return 1;
}

#ifdef OSDI
/* The value that the instance works with for the parameter of its model
 * that sg is at, where the instance has one of its own and its library
 * hands it out: a parameter of a Verilog-A model whose default reads a
 * parameter of the instance, p = 2 * w, is 8 in an instance whose w is
 * 4, and the model answers 2 for it, twice the default of w, where no
 * card gives p (OSDIask() in src/osdi/osdiparam.c). Returns 0 with the
 * value in *val; otherwise not 0, and *val is left as it is: for a
 * parameter that the instance takes from its model, for a library that
 * hands out no value of an instance, and for any other device. */
static int
sens_inst_value(sgen* sg, CKTcircuit* ckt, IFvalue* val)
{
    SPICEdev *dev = DEVices[sg->dev];
    IFvalue v;

    if (sg->is_instparam || !dev->DEVpublic.registry_entry || !dev->DEVask)
        return 1;
    if (dev->DEVask(ckt, sg->instance,
                    dev->DEVpublic.modelParms[sg->param].id, &v, NULL))
        return 1;
    *val = v;

    return 0;
}

/* Is the one instance in the lists of the model another one once its
 * model has the parameter that sg is at as a given one, with the value
 * that the analysis has for it and moves, sg->value?
 *
 * The instance comes here as its setup code has left it with the model
 * as it is, and leaves so. The model is given the value, the module
 * sets the instance up, and what the instance holds then is held
 * against what it held. Nothing is loaded. What the call changed is
 * put back as behind a perturbation (struct kept), and the module sets
 * the instance up once more. */
static int
given_differs(sgen *sg, CKTcircuit *ckt)
{
    SPICEdev *dev = DEVices[sg->dev];
    struct kept inst, mod;
    IFvalue v;
    int differs;

    if (!dev->DEVmodParam)
        return 0;

    keep(&inst, sg->instance, *dev->DEVinstSize);
    keep(&mod, sg->model, *dev->DEVmodSize);

    v.rValue = sg->value;
    (void) dev->DEVmodParam(dev->DEVpublic.modelParms[sg->param].id, &v,
                            sg->model);
    /* what the call changed: nothing else has written into the two
     * since they were copied */
    keep_note(&inst, inst.before);
    keep_note(&mod, mod.before);
    (void) sens_temp(sg, ckt);
    differs = memcmp(inst.before, inst.place, inst.size) != 0;

    keep_put_back(&inst);
    keep_put_back(&mod);
    (void) sens_temp(sg, ckt);
    keep_free(&inst);
    keep_free(&mod);

    return differs;
}

/* Does the instance work with the value that the analysis has for the
 * parameter that sg is at (sens_getp())? It does for a parameter of an
 * instance, and for a parameter of the model of a device that is no
 * Verilog-A module.
 *
 * For a parameter of a Verilog-A model the analysis has the value of
 * the instance where the library hands one out, and the value that the
 * model answers otherwise. An instance need not work with either. Where
 * no card gives the parameter, the module may have a value of its own
 * in the instance that the analysis is not handed: the default that
 * reads a parameter of the instance, in a library of a compiler that
 * hands no such value out, or what the module takes in the place of a
 * parameter that is not given, be its value in the instance handed out
 * or not. The analysis gives the model the moved value for its second
 * load, and an instance that works with another number than the
 * analysis has makes the step from its own to that: 3e6 where -1 is
 * right (doc/codex/issues/0122).
 *
 * So it is tried what giving does, with the value unchanged: an
 * instance that is the same behind its setup code works with the value
 * (given_differs()). Each parameter of the model is tried alone, as the
 * second load has it. The parameters of one instance are not tried
 * together: a module may take one number where two of them are given
 * and another where one of the two is. That is two calls of the setup
 * code for a parameter, once in an analysis, and one more for an
 * instance, which is set up before the first of its parameters is
 * tried: `set_up` is the instance that was. Returns 0 for a parameter
 * that makes the instance another one: the value that the instance
 * works with is not known, and the caller leaves the parameter out. */
static int
sens_value_holds(sgen *sg, CKTcircuit *ckt, GENinstance **set_up)
{
    if (sg->is_instparam || !DEVices[sg->dev]->DEVpublic.registry_entry)
        return 1;

    /* as the setup code leaves it, before anything is given */
    if (*set_up != sg->instance) {
        *set_up = sg->instance;
        (void) sens_temp(sg, ckt);
    }

    return !given_differs(sg, ckt);
}
#endif

/* Get parameter value */
int
sens_getp(sgen* sg, CKTcircuit* ckt, IFvalue* val)
{
    int	pid;

    NG_IGNORE(ckt);

    error = 0;

    if (sg->is_instparam) {
        int (*fn) (CKTcircuit*, GENinstance*, int, IFvalue*, IFvalue*);
        fn = DEVices[sg->dev]->DEVask;
        pid = DEVices[sg->dev]->DEVpublic.instanceParms[sg->param].id;
        if (fn)
            error = fn(ckt, sg->instance, pid, val, NULL);
        else
            return 1;
    }
    else {
        int (*fn) (CKTcircuit*, GENmodel*, int, IFvalue*);
        fn = DEVices[sg->dev]->DEVmodAsk;
        pid = DEVices[sg->dev]->DEVpublic.modelParms[sg->param].id;
        if (fn)
            error = fn(ckt, sg->model, pid, val);
        else
            return 1;
#ifdef OSDI
        /* The value that the analysis moves is the one that the
         * instance works with, which it has alone with its model here.
         * A Verilog-A instance can have a value of its own for a
         * parameter of its model, and the model then answers another
         * one: see sens_inst_value(). The first load is one with the
         * value of the instance and the second one with that value
         * moved, which the model is given. */
        if (!error)
            (void) sens_inst_value(sg, ckt, val);
#endif
    }

    if (error) {
        if (sg->is_instparam)
            printf("GET ERROR: %s:%s:%s -> param %s (%d)\n",
                DEVices[sg->dev]->DEVpublic.name,
                sg->model->GENmodName,
                sg->instance->GENname,
                sg->ptable[sg->param].keyword, pid);
        else
            printf("GET ERROR: %s:%s:%s -> mparam %s (%d)\n",
                DEVices[sg->dev]->DEVpublic.name,
                sg->model->GENmodName,
                sg->instance->GENname,
                sg->ptable[sg->param].keyword, pid);
    }

    return error;
}

/* Set parameter value */
int
sens_setp(sgen* sg, CKTcircuit* ckt, IFvalue* val)
{
    int	pid;

    NG_IGNORE(ckt);

    error = 0;

    if (sg->is_instparam) {
        int (*fn) (int, IFvalue*, GENinstance*, IFvalue*);
        fn = DEVices[sg->dev]->DEVparam;
        pid = DEVices[sg->dev]->DEVpublic.instanceParms[sg->param].id;
        if (fn)
            error = fn(pid, val, sg->instance, NULL);
        else
            return 1;
    }
    else {
        int (*fn) (int, IFvalue*, GENmodel*);
        fn = DEVices[sg->dev]->DEVmodParam;
        pid = DEVices[sg->dev]->DEVpublic.modelParms[sg->param].id;

        /* FIXME: just a preliminary hack.
         * Exclude bipolar parameter RCO, as it crashes ngspice
         * during sensitivity analysis due to missing node allocations */
        if (fn && !(sg->dev == 2 && pid == 147))
            error = fn(pid, val, sg->model);
        else
            return 1;
    }

    if (error) {
        if (sg->is_instparam)
            printf("SET ERROR: %s:%s:%s -> param %s (%d)\n",
                DEVices[sg->dev]->DEVpublic.name,
                sg->model->GENmodName,
                sg->instance->GENname,
                sg->ptable[sg->param].keyword, pid);
        else
            printf("SET ERROR: %s:%s:%s -> mparam %s (%d)\n",
                DEVices[sg->dev]->DEVpublic.name,
                sg->model->GENmodName,
                sg->instance->GENname,
                sg->ptable[sg->param].keyword, pid);
    }

    return error;
}
