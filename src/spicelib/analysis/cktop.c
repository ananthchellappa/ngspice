/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
Modified: 2000  AlansFixes
Modified: 2005 Paolo Nenzi - Restructured
**********/

#include "ngspice/ngspice.h"
#include "ngspice/cktdefs.h"
#include "ngspice/devdefs.h"
#include "ngspice/sperror.h"
#include "ngspice/cpextern.h"
#include "ngspice/fteext.h"

#ifdef XSPICE
#include "ngspice/enh.h"
#endif

#ifdef OSDI
#include "ngspice/osdiitf.h"
#endif

static int op_search(CKTcircuit *, long int, long int, int);
static int dynamic_gmin(CKTcircuit *, long int, long int, int);
static int spice3_gmin(CKTcircuit *, long int, long int, int);
static int new_gmin(CKTcircuit*, long int, long int, int);
static int gillespie_src(CKTcircuit *, long int, long int, int);
static int spice3_src(CKTcircuit *, long int, long int, int);


/* An interrupt while the operating point is sought.
 *
 * The search is a chain of methods, each a loop of Newton iterations, and
 * the transient analyses ask the front end once per time point whether to
 * stop; the operating point never asked.  Now every iteration that the
 * methods below start goes through op_iter(), which asks first.  When the
 * answer is yes the iteration is not made and counts as one that did not
 * converge, so each method ends by its own path for a failure and leaves
 * the circuit as it does after one (the gmin, the factor of the sources),
 * and CKTop() returns E_OPSTOPPED. */
static bool op_stopped = FALSE;

static int
op_iter(CKTcircuit *ckt, int maxiter)
{
    if (op_stopped || SPfrontEnd->IFpauseTest()) {
        op_stopped = TRUE;
        return E_ITERLIM;
    }
    return NIiter(ckt, maxiter);
}


/* .option opvmax: is every node voltage of the solution within it?
 *
 * A circuit that forces a current which nothing can carry may converge with
 * a node at 1e9 V: the iteration is satisfied and the result is no
 * operating point of any circuit.  With opvmax > 0 such a solution is not
 * taken: the method that found it counts as failed, and when the last
 * method has failed the analysis has.  The transient that is tried last is
 * given up at the first time point that leaves the range (optran.c).
 * Returns TRUE when the solution may be taken. */
bool
CKTopInRange(CKTcircuit *ckt)
{
    CKTnode *n;

    if (!(ckt->CKTopvmax > 0))
        return TRUE;

    for (n = ckt->CKTnodes; n; n = n->next) {
        double v;
        if (n->number == 0 || n->type != SP_VOLTAGE)
            continue;
        v = ckt->CKTrhsOld[n->number];
        /* written so that a value that is not a number is out of range */
        if (!(fabs(v) <= ckt->CKTopvmax)) {
            fprintf(cp_err,
                    "Error: no operating point: node %s is at %g V, beyond opvmax = %g V.\n",
                    n->name, v, ckt->CKTopvmax);
            return FALSE;
        }
    }

    return TRUE;
}


/* What op_reload() puts on the diagonal of a matrix for which the option
 * gmin has no conductance: the default of that option. */
#define OP_RELOAD_GMIN 1e-12


/* The transient method has found the operating point (OPtran()), and the
 * circuit is as the last time step of that transient left it.
 *
 * What a device keeps of an operating point for a small-signal analysis,
 * its conductances, is what its last load stored, and that load was one of
 * a transient: each conductance has the companion conductance of the
 * charge beside it in it (gpi + geq in a bipolar transistor, gd + geq in a
 * diode), and the matrix has the companion conductance of every
 * capacitance of the circuit.  The load that an ac, noise, distortion or
 * pole-zero analysis makes behind its operating point (MODEINITSMSIG)
 * stores the capacitances and leaves those conductances as they are, and a
 * transfer function and a sensitivity analysis solve with the matrix as it
 * is.  Behind an operating point that the iteration found they have the
 * conductances of its last load, without a companion, and its matrix.
 *
 * So the devices are loaded once more here, the way the last iteration of
 * an operating point loads them, in continuemode, and the matrix is
 * factored.  Nothing is solved and nothing is iterated: CKTrhsOld, the
 * solution, is not touched, and CKTrhs, which the load fills with the
 * right-hand side, is put back to what the transient left there.
 *
 * Bypass is off for this load: with it a device whose voltages have not
 * changed loads what it kept.
 *
 * The matrix is factored as an iteration factors it (NIiter()): in the
 * pivot order it has, SMPluFac(), and where it is singular in that order
 * in a new one, SMPreorder().  The order it has is the one of the
 * transient, so a transient analysis behind this operating point starts
 * from the order it started from before.  With KLU the matrix is factored
 * anew at once: a factorization in the old order (klu_refactor()) does not
 * see a singular block of one equation, and a new one depends on nothing
 * that came before it.
 *
 * A circuit may have no dc matrix at this solution: a node that only
 * capacitors hold has nothing on the diagonal but their companion
 * conductances.  A matrix that is singular in a new order too is factored
 * with gmin on its diagonal, CKTgmin, where that is more than the diagonal
 * has (CKTdiagGmin); an iteration has it there behind a source stepping
 * whose first solution converged (gillespie_src()).
 *
 * Where gmin is no more than the diagonal has, as with 'option gmin=0', or
 * the matrix is singular with gmin as well, it is factored with
 * OP_RELOAD_GMIN on its diagonal, if that is more than the diagonal had
 * in the attempts before, and a warning says so.  The operating point is
 * the one the transient found, and stands: an ac, a noise and a transient
 * analysis make their own matrix, and a transfer function and a dc
 * sensitivity analysis, which solve with this one, have no other.
 *
 * The conductance is in these factors only: CKTdiagGmin is not changed.
 *
 * Returns 0, or the error of the load, or E_SINGULAR for a matrix that is
 * singular even so. */
static int
op_reload(CKTcircuit *ckt, long int continuemode)
{
    double *rhs;
    double gmin = ckt->CKTdiagGmin;
    int size = SMPmatSize(ckt->CKTmatrix);
    int bypass = ckt->CKTbypass;
    int error = E_SINGULAR;
    int attempt = 0;

#ifdef KLU
    if (ckt->CKTkluMODE)
        attempt = 1;
#endif

    rhs = TMALLOC(double, size + 1);
    memcpy(rhs, ckt->CKTrhs, (size_t) (size + 1) * sizeof(double));

    ckt->CKTbypass = 0;
    ckt->CKTmode = continuemode;

    /* 0: the pivot order the matrix has, 1: a new one, 2: a new one with
       gmin on the diagonal, 3: a new one with OP_RELOAD_GMIN there */
    for (; attempt < 4; attempt++) {
        if (attempt == 2) {
            if (!(ckt->CKTgmin > gmin))
                continue;
            gmin = ckt->CKTgmin;
        }
        if (attempt == 3) {
            if (!(OP_RELOAD_GMIN > gmin))
                break;
            gmin = OP_RELOAD_GMIN;
        }

        error = CKTload(ckt);
        if (error)
            break;

#ifdef KLU
        /* KLU adds gmin to the values that were loaded, once for a load */
        if (ckt->CKTkluMODE)
            ckt->CKTmatrix->SMPkluMatrix->KLUloadDiagGmin = 1;
#endif
        if (attempt == 0)
            error = SMPluFac(ckt->CKTmatrix, ckt->CKTpivotAbsTol, gmin);
        else
            error = SMPreorder(ckt->CKTmatrix, ckt->CKTpivotAbsTol,
                               ckt->CKTpivotRelTol, gmin);
        if (error != E_SINGULAR)
            break;
    }

    ckt->CKTbypass = bypass;
    memcpy(ckt->CKTrhs, rhs, (size_t) (size + 1) * sizeof(double));
    FREE(rhs);

    if (error == 0 && attempt == 3)
        SPfrontEnd->IFerrorf (ERR_WARNING,
            "Transient op: the matrix of the operating point is singular, and gmin is %g; it is factored with %g S on its diagonal",
            ckt->CKTgmin, gmin);

    return error;
}


/* The operating point, with the events of Verilog-A modules that occur
 * in it.
 *
 * @(above()) occurs in an operating point if its expression is positive
 * there, and what its statement assigns is part of that operating point
 * (Verilog-AMS LRM 5.10.3.2). Whether the expression is positive is known
 * once the point is solved, so it is solved first as if there were no such
 * event: op_search() is the search for an operating point as it always
 * was. CKTopEvents() then solves it again for as long as events occur. A
 * named event (LRM 5.10.4) that a statement has triggered while the point
 * was solved occurs there in the same way. */
int
CKTop (CKTcircuit *ckt, long int firstmode, long int continuemode,
       int iterlim)
{
    int converged;

#ifdef OSDI
    /* no event has occurred at the point that is sought now */
    OSDIopBegin(ckt);
#endif

    converged = op_search(ckt, firstmode, continuemode, iterlim);

    /* What the statement of a Verilog-A event asks for ($finish, $stop) is
     * for the point it is asked at, and nothing has been asked for at this
     * one yet. Not by an analysis before this one that ended before it came
     * to act, and not at a timepoint of the transient that the search may
     * have run (optran): those are no points of the analysis. */
    ckt->CKTeventRequest = 0;

    if (converged == 0)
        converged = CKTopEvents(ckt, firstmode, continuemode, iterlim);

#ifdef OSDI
    /* The search is over. What the display tasks of Verilog-A modules
     * said at the point it has found is printed, where the analysis does
     * not accept the point itself (src/osdi/osdiaccept.c). */
    OSDIopEnd(ckt, firstmode, converged);
#endif

    return converged;
}


/* An operating point, or a point of a DC sweep, has been solved: ckt holds
 * its solution. Let the events occur that occur there, and solve the point
 * again with them.
 *
 * OSDIopEvents() says how many events occur that have not occurred at this
 * point yet, and makes their statements run in every evaluation from now
 * on. The point is solved again from the solution it has. That may bring
 * about another event, so the question is asked again; an event occurs once
 * at a point, so the answer is 0 after no more rounds than there are
 * events. If the iteration does not get there from the old solution, the
 * operating point is sought from the start, with the statements running.
 *
 * Returns 0 with the solution in ckt, or what the search returned. Without
 * such events in the circuit nothing is solved and nothing is changed. */
int
CKTopEvents (CKTcircuit *ckt, long int firstmode, long int continuemode,
             int iterlim)
{
    int converged = 0;

#ifdef OSDI
    while (converged == 0 && OSDIopEvents(ckt) > 0) {
        op_stopped = FALSE;
        ckt->CKTmode = continuemode;
        converged = op_iter(ckt, iterlim);
        if (converged != 0 || !CKTopInRange(ckt))
            converged = op_search(ckt, firstmode, continuemode, iterlim);
    }
#else
    NG_IGNORE(ckt);
    NG_IGNORE(firstmode);
    NG_IGNORE(continuemode);
    NG_IGNORE(iterlim);
#endif

    return converged;
}


/* The search for an operating point: the iteration from firstmode, and the
 * methods that are tried when it does not converge. */
static int
op_search (CKTcircuit *ckt, long int firstmode, long int continuemode,
           int iterlim)
{
    int converged;

    op_stopped = FALSE;

#ifdef HAS_PROGREP
    /* If this is called from dc simulation, don't set "op" */
    if (ckt->CKTcurJob->JOBtype != 2 && (!ckt->CKTnoOpIter || ckt->CKTnumGminSteps >= 1 || ckt->CKTnumSrcSteps >= 1))
        SetAnalyse("op", 0);
#endif

    ckt->CKTmode = firstmode;

    if (!ckt->CKTnoOpIter) {
#ifdef XSPICE
        /* gtri - wbk - add convergence problem reporting flags */
        ckt->enh->conv_debug.last_NIiter_call =
            (ckt->CKTnumGminSteps <= 0) && (ckt->CKTnumSrcSteps <= 0);
#endif
        converged = op_iter (ckt, iterlim);
        if (converged == 0 && CKTopInRange(ckt))
            return converged;   /* successfull */
        if (converged == 0)
            converged = E_OPVMAX;
    } else {
        converged = 1;          /* the 'go directly to gmin stepping' option */
    }

    if (op_stopped)
        goto stopped;


    /* no convergence on the first try, so we do something else */
    /* first, check if we should try gmin stepping */

    if (ckt->CKTnumGminSteps >= 1) {
        if (ckt->CKTnumGminSteps == 1) {
            /* only the old gmin */
            if (cp_getvar("dyngmin", CP_BOOL, NULL, 0)) {
                converged = dynamic_gmin(ckt, firstmode, continuemode, iterlim);
            }
            /* first the old gmin, then the new gmin */
            else {
                converged = dynamic_gmin(ckt, firstmode, continuemode, iterlim);
                if(converged != 0) {
                    converged = new_gmin(ckt, firstmode, continuemode, iterlim);
                }

            }
        }
        else {
            converged = spice3_gmin(ckt, firstmode, continuemode, iterlim);
        }
        if (converged == 0 && CKTopInRange(ckt)) /* If gmin-stepping worked... move out */
            return converged;
        if (converged == 0)
            converged = E_OPVMAX;
        if (op_stopped)
            goto stopped;
    }

    /* ... otherwise try stepping sources ...
     * now, we'll try source stepping - we scale the sources
     * to 0, converge, then start stepping them up until they
     * are at their normal values
     */

    if (ckt->CKTnumSrcSteps >= 1) {
        if (ckt->CKTnumSrcSteps == 1)
            converged = gillespie_src(ckt, firstmode, continuemode, iterlim);
        else
            converged = spice3_src(ckt, firstmode, continuemode, iterlim);
        if (converged == 0 && CKTopInRange(ckt)) /* If gmin-stepping worked... move out */
            return converged;
        if (converged == 0)
            converged = E_OPVMAX;
        if (op_stopped)
            goto stopped;
    }

    /* If command 'optran' is not given, the function
       returns immediately with the previous 'converged' */
    int prevconverged = converged;
    converged = OPtran(ckt, converged);
    if (converged == E_OPSTOPPED)
        goto stopped;
    if (converged == 106)
        fprintf(cp_err, "Error: Transient op failed, timestep too small\n\n");
    else if (converged == E_OPVMAX)
        ;   /* said where it was found */
    else if (converged != 0 && converged != prevconverged)
        fprintf(cp_err, "Error: Transient op failed, cause unrecorded\n\n");
    else if (converged == 0) {
        /* the devices and the matrix as an operating point that the
           iteration found leaves them */
        converged = op_reload(ckt, continuemode);
        if (converged == 0)
            return converged;
        fprintf(cp_err, "Error: Transient op: the circuit cannot be loaded and factored at the solution it found\n\n");
    }

#ifdef XSPICE
    /* gtri - wbk - add convergence problem reporting flags */
    ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif

    fprintf(cp_err, "\nError: The operating point could not be simulated successfully.\n");
    if (ft_stricterror)
        controlled_exit(1);
    fprintf(cp_err, "    Any of the following steps may fail.!\n\n");

    return converged;

stopped:
    /* an interrupt: no method was left to try, and none has succeeded */
    op_stopped = FALSE;
#ifdef XSPICE
    ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif
    return E_OPSTOPPED;
}


/* CKTconvTest(ckt)
 *    this is a driver program to iterate through all the various
 *    convTest functions provided for the circuit elements in the
 *    given circuit
 */

int
CKTconvTest (CKTcircuit *ckt)
{
    int i;

    for (i = 0; i < DEVmaxnum; i++) {

        if (DEVices[i] && DEVices[i]->DEVconvTest && ckt->CKThead[i]) {
            int error = DEVices[i]->DEVconvTest (ckt->CKThead[i], ckt);
            if (error)
                return error;
        }

        if (ckt->CKTnoncon) {
            /* printf("convTest: device %s failed\n",
             * DEVices[i]->DEVpublic.name); */
            return OK;
        }
    }

    return OK;
}


/* Dynamic gmin stepping
 * Algorithm by Alan Gillespie
 * Modified 2005 - Paolo Nenzi (extracted from CKTop.c code)
 *
 * return value:
 * 0 -> method converged
 * 1 -> method failed
 *
 * Note that no path out of this code allows ckt->CKTdiagGmin to be
 * anything but CKTgshunt.
 */

static int
dynamic_gmin (CKTcircuit *ckt, long int firstmode,
              long int continuemode, int iterlim)
{
    double OldGmin, gtarget, factor;
    int converged;

    int NumNodes, iters, i;
    double *OldRhsOld, *OldCKTstate0;
    CKTnode *n;

    ckt->CKTmode = firstmode;
    SPfrontEnd->IFerrorf (ERR_INFO, "Starting dynamic gmin stepping");

    NumNodes = 0;
    for (n = ckt->CKTnodes; n; n = n->next)
        NumNodes++;

    OldRhsOld = TMALLOC(double, NumNodes + 1);
    OldCKTstate0 = TMALLOC(double, ckt->CKTnumStates + 1);

    for (n = ckt->CKTnodes; n; n = n->next)
        ckt->CKTrhsOld [n->number] = 0;

    for (i = 0; i < ckt->CKTnumStates; i++)
        ckt->CKTstate0 [i] = 0;

    factor = ckt->CKTgminFactor;
    OldGmin = 1e-2;
    ckt->CKTdiagGmin = OldGmin / factor;
    gtarget = MAX (ckt->CKTgmin, ckt->CKTgshunt);

    for (;;) {
        if (ft_ngdebug)
            fprintf (stderr, "Trying gmin = %12.4E ", ckt->CKTdiagGmin);

        ckt->CKTnoncon = 1;
        iters = ckt->CKTstat->STATnumIter;
        converged = op_iter (ckt, ckt->CKTdcTrcvMaxIter);
        iters = ckt->CKTstat->STATnumIter - iters;

        if (converged == 0) {
            ckt->CKTmode = continuemode;
            if (ft_ngdebug)
                SPfrontEnd->IFerrorf (ERR_INFO, "One successful gmin step");

            if (ckt->CKTdiagGmin <= gtarget)
                break;          /* successfull */

            for (i = 0, n = ckt->CKTnodes; n; n = n->next)
                OldRhsOld[i++] = ckt->CKTrhsOld[n->number];

            memcpy(OldCKTstate0, ckt->CKTstate0,
                   (size_t) ckt->CKTnumStates * sizeof(double));

            if (iters <= (ckt->CKTdcTrcvMaxIter / 4)) {
                factor *= sqrt (factor);
                if (factor > ckt->CKTgminFactor)
                    factor = ckt->CKTgminFactor;
            }

            if (iters > (3 * ckt->CKTdcTrcvMaxIter / 4))
                factor = MAX(sqrt (factor), 1.00005);

            OldGmin = ckt->CKTdiagGmin;

            if (ckt->CKTdiagGmin < factor * gtarget) {
                factor = ckt->CKTdiagGmin / gtarget;
                ckt->CKTdiagGmin = gtarget;
            } else {
                ckt->CKTdiagGmin /= factor;
            }
        } else {
            if (factor < 1.00005) {
                if (ft_ngdebug)
                    SPfrontEnd->IFerrorf (ERR_WARNING, "Last gmin step failed");
                break;          /* failed */
            }
            if (ft_ngdebug)
                SPfrontEnd->IFerrorf (ERR_WARNING, "Further gmin increment");
            factor = sqrt (sqrt (factor));
            ckt->CKTdiagGmin = OldGmin / factor;

            for (i = 0, n = ckt->CKTnodes; n; n = n->next)
                ckt->CKTrhsOld[n->number] = OldRhsOld[i++];

            memcpy(ckt->CKTstate0, OldCKTstate0,
                   (size_t) ckt->CKTnumStates * sizeof(double));
        }
    }

    ckt->CKTdiagGmin = ckt->CKTgshunt;
    FREE (OldRhsOld);
    FREE (OldCKTstate0);

#ifdef XSPICE
    /* gtri - wbk - add convergence problem reporting flags */
    ckt->enh->conv_debug.last_NIiter_call = (ckt->CKTnumSrcSteps <= 0);
#endif

    converged = op_iter (ckt, iterlim);

    if (converged != 0) {
        SPfrontEnd->IFerrorf (ERR_WARNING, "Dynamic gmin stepping failed");
    } else {
        SPfrontEnd->IFerrorf (ERR_INFO, "Dynamic gmin stepping completed");
#ifdef XSPICE
        /* gtri - wbk - add convergence problem reporting flags */
        ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif
    }

    return converged;
}


/* Spice3 gmin stepping
 * Modified 2000 - Alan Gillespie (added gshunt)
 * Modified 2005 - Paolo Nenzi (extracted from CKTop.c code)
 *
 * return value:
 * 0 -> method converged
 * 1 -> method failed
 *
 * Note that no path out of this code allows ckt->CKTdiagGmin to be
 * anything but CKTgshunt.
 */

static int
spice3_gmin (CKTcircuit *ckt, long int firstmode,
             long int continuemode, int iterlim)
{
    int converged, i;

    ckt->CKTmode = firstmode;
    SPfrontEnd->IFerrorf (ERR_INFO, "Starting spice3 gmin stepping");

    ckt->CKTdiagGmin =
        (ckt->CKTgshunt == 0) ? ckt->CKTgmin :  ckt->CKTgshunt;

    for (i = 0; i < ckt->CKTnumGminSteps; i++)
        ckt->CKTdiagGmin *= ckt->CKTgminFactor;

    for (i = 0; i <= ckt->CKTnumGminSteps; i++) {
        if (ft_ngdebug)
            fprintf (stderr, "Trying gmin = %12.4E ", ckt->CKTdiagGmin);

        ckt->CKTnoncon = 1;
        converged = op_iter (ckt, ckt->CKTdcTrcvMaxIter);

        if (converged != 0) {
            ckt->CKTdiagGmin = ckt->CKTgshunt;
            if (ft_ngdebug)
                SPfrontEnd->IFerrorf (ERR_WARNING, "gmin step failed");
            break;
        }

        ckt->CKTdiagGmin /= ckt->CKTgminFactor;
        ckt->CKTmode = continuemode;
        if (ft_ngdebug)
            SPfrontEnd->IFerrorf (ERR_INFO, "One successful gmin step");
    }

    ckt->CKTdiagGmin = ckt->CKTgshunt;

#ifdef XSPICE
    /* gtri - wbk - add convergence problem reporting flags */
    ckt->enh->conv_debug.last_NIiter_call = (ckt->CKTnumSrcSteps <= 0);
#endif

    converged = op_iter (ckt, iterlim);

    if (converged == 0) {
        SPfrontEnd->IFerrorf (ERR_INFO, "spice3 gmin stepping completed");

#ifdef XSPICE
        /* gtri - wbk - add convergence problem reporting flags */
        ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif

    } else {
        SPfrontEnd->IFerrorf (ERR_WARNING, "spice3 gmin stepping failed");
    }

    return converged;
}

/* just step the real gmin found in every device model */
static int
new_gmin(CKTcircuit* ckt, long int firstmode,
    long int continuemode, int iterlim)
{
    double OldGmin, gtarget, factor, startgmin;
    int converged;

    int NumNodes, iters, i;
    double* OldRhsOld, * OldCKTstate0;
    CKTnode* n;

    ckt->CKTmode = firstmode;
    SPfrontEnd->IFerrorf(ERR_INFO, "Starting true gmin stepping");

    NumNodes = 0;
    for (n = ckt->CKTnodes; n; n = n->next)
        NumNodes++;

    OldRhsOld = TMALLOC(double, NumNodes + 1);
    OldCKTstate0 = TMALLOC(double, ckt->CKTnumStates + 1);

    for (n = ckt->CKTnodes; n; n = n->next)
        ckt->CKTrhsOld[n->number] = 0;

    for (i = 0; i < ckt->CKTnumStates; i++)
        ckt->CKTstate0[i] = 0;

    startgmin = ckt->CKTgmin;
    factor = ckt->CKTgminFactor;
    OldGmin = 1e-2;
    /*ckt->CKTdiagGmin = */ckt->CKTgmin = OldGmin / factor;
    gtarget = MAX(startgmin, ckt->CKTgshunt);

    for (;;) {
        if (ft_ngdebug)
            fprintf(stderr, "Trying gmin = %12.4E ", ckt->CKTgmin);

        ckt->CKTnoncon = 1;
        iters = ckt->CKTstat->STATnumIter;
        converged = op_iter(ckt, ckt->CKTdcTrcvMaxIter);
        iters = ckt->CKTstat->STATnumIter - iters;

        if (converged == 0) {
            ckt->CKTmode = continuemode;
            if (ft_ngdebug)
                SPfrontEnd->IFerrorf(ERR_INFO, "One successful gmin step");

            if (ckt->CKTgmin <= gtarget)
                break;          /* successfull */

            for (i = 0, n = ckt->CKTnodes; n; n = n->next)
                OldRhsOld[i++] = ckt->CKTrhsOld[n->number];

            memcpy(OldCKTstate0, ckt->CKTstate0,
                (size_t)ckt->CKTnumStates * sizeof(double));

            if (iters <= (ckt->CKTdcTrcvMaxIter / 4)) {
                factor *= sqrt(factor);
                if (factor > ckt->CKTgminFactor)
                    factor = ckt->CKTgminFactor;
            }

            if (iters > (3 * ckt->CKTdcTrcvMaxIter / 4))
                factor = MAX(sqrt(factor), 3);

            OldGmin = ckt->CKTgmin;

            if (ckt->CKTgmin < factor * gtarget) {
                factor = ckt->CKTgmin / gtarget;
                /*ckt->CKTdiagGmin = */ckt->CKTgmin = gtarget;
            }
            else {
                /*ckt->CKTdiagGmin = */ckt->CKTgmin /= factor;
            }
        }
        else {
            if (factor < 1.00005) {
                if (ft_ngdebug)
                    SPfrontEnd->IFerrorf(ERR_WARNING, "Last gmin step failed");
                break;          /* failed */
            }
            if (ft_ngdebug)
                SPfrontEnd->IFerrorf(ERR_WARNING, "Further gmin increment");
            factor = sqrt(sqrt(factor));
            /*ckt->CKTdiagGmin = */ckt->CKTgmin = OldGmin / factor;

            for (i = 0, n = ckt->CKTnodes; n; n = n->next)
                ckt->CKTrhsOld[n->number] = OldRhsOld[i++];

            memcpy(ckt->CKTstate0, OldCKTstate0,
                (size_t)ckt->CKTnumStates * sizeof(double));
        }
    }

    /*ckt->CKTdiagGmin = */ckt->CKTgmin = MAX(startgmin, ckt->CKTgshunt);
    FREE(OldRhsOld);
    FREE(OldCKTstate0);

#ifdef XSPICE
    /* gtri - wbk - add convergence problem reporting flags */
    ckt->enh->conv_debug.last_NIiter_call = (ckt->CKTnumSrcSteps <= 0);
#endif

    converged = op_iter(ckt, iterlim);

    if (converged != 0) {
        SPfrontEnd->IFerrorf(ERR_WARNING, "True gmin stepping failed");
    }
    else {
        SPfrontEnd->IFerrorf(ERR_INFO, "True gmin stepping completed");
#ifdef XSPICE
        /* gtri - wbk - add convergence problem reporting flags */
        ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif
    }

    return converged;
}


/* Gillespie's Source stepping
 * Modified 2005 - Paolo Nenzi (extracted from CKTop.c code)
 *
 * return value:
 * 0 -> method converged
 * 1 -> method failed
 *
 * Note that no path out of this code allows ckt->CKTsrcFact to be
 * anything but 1.00000.
 */

static int
gillespie_src (CKTcircuit *ckt, long int firstmode,
               long int continuemode, int iterlim)
{
    int converged, i, iters;
    double ConvFact;
    CKTnode *n;
    double gminstart = ckt->CKTgmin;

    NG_IGNORE(iterlim);

    ckt->CKTmode = firstmode;
    SPfrontEnd->IFerrorf (ERR_INFO, "Starting source stepping");

    ckt->CKTsrcFact = 0;
    ConvFact = 0;

    for (n = ckt->CKTnodes; n; n = n->next)
        ckt->CKTrhsOld[n->number] = 0;

    for (i = 0; i < ckt->CKTnumStates; i++)
        ckt->CKTstate0[i] = 0;

    /*  First, try a straight solution with all sources at zero */
    if (ft_ngdebug)
        fprintf (stderr, "Supplies reduced to %8.4f%% ", ckt->CKTsrcFact * 100);
    converged = op_iter (ckt, ckt->CKTdcTrcvMaxIter);

    /*  If this doesn't work, try gmin stepping as well for the first solution */

    if (converged != 0) {
        if (ft_ngdebug)
            fprintf (stderr, "\n");

        ckt->CKTdiagGmin =
            (ckt->CKTgshunt <= 0) ? ckt->CKTgmin : ckt->CKTgshunt;

        for (i = 0; i < 10; i++)
            ckt->CKTdiagGmin *= 10;

        for (i = 0; i <= 10; i++) {
            if (ft_ngdebug)
                fprintf (stderr, "Trying gmin = %12.4E ", ckt->CKTdiagGmin);

#ifdef XSPICE
            /* gtri - wbk - add convergence problem reporting flags */
            ckt->enh->conv_debug.last_NIiter_call = MIF_TRUE;
#endif

            ckt->CKTnoncon = 1;
            converged = op_iter (ckt, ckt->CKTdcTrcvMaxIter);

            if (converged != 0) {
                ckt->CKTdiagGmin = ckt->CKTgshunt;
                if (ft_ngdebug)
                    SPfrontEnd->IFerrorf (ERR_WARNING, "gmin step failed");
#ifdef XSPICE
                /* gtri - wbk - add convergence problem reporting flags */
                ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif
                break;
            }

            ckt->CKTdiagGmin /= 10;
            ckt->CKTmode = continuemode;
            if (ft_ngdebug)
                SPfrontEnd->IFerrorf (ERR_INFO, "One successful gmin step");
        }
        ckt->CKTdiagGmin = ckt->CKTgshunt;
    }

    /*  If we've got convergence, then try stepping up the sources  */

    if (converged == 0) {

        double *OldRhsOld, *OldCKTstate0, raise = 0.001;

        int NumNodes = 0;
        for (n = ckt->CKTnodes; n; n = n->next)
            NumNodes++;

        OldRhsOld = TMALLOC(double, NumNodes + 1);
        OldCKTstate0 = TMALLOC(double, ckt->CKTnumStates + 1);

        for (i = 0, n = ckt->CKTnodes; n; n = n->next)
            OldRhsOld[i++] = ckt->CKTrhsOld[n->number];

        memcpy(OldCKTstate0, ckt->CKTstate0,
               (size_t) ckt->CKTnumStates * sizeof(double));

        if (ft_ngdebug)
            SPfrontEnd->IFerrorf (ERR_INFO, "One successful source step");
        ckt->CKTsrcFact = ConvFact + raise;

        do {
            if (ft_ngdebug)
                fprintf (stderr,
                         "Supplies reduced to %8.4f%% ", ckt->CKTsrcFact * 100);

#ifdef XSPICE
            /* gtri - wbk - add convergence problem reporting flags */
            ckt->enh->conv_debug.last_NIiter_call = MIF_TRUE;
#endif

            iters = ckt->CKTstat->STATnumIter;
            converged = op_iter (ckt, ckt->CKTdcTrcvMaxIter);
            iters = ckt->CKTstat->STATnumIter - iters;

            ckt->CKTmode = continuemode;

            if (converged == 0) {
                ConvFact = ckt->CKTsrcFact;

                for (i = 0, n = ckt->CKTnodes; n; n = n->next)
                    OldRhsOld[i++] = ckt->CKTrhsOld[n->number];

                memcpy(OldCKTstate0, ckt->CKTstate0,
                       (size_t) ckt->CKTnumStates * sizeof(double));
                if (ft_ngdebug)
                    SPfrontEnd->IFerrorf (ERR_INFO, "One successful source step");

                ckt->CKTsrcFact = ConvFact + raise;

                if (iters <= (ckt->CKTdcTrcvMaxIter / 4))
                    raise *= 1.5;

                if (iters > (3 * ckt->CKTdcTrcvMaxIter / 4))
                    raise *= 0.5;

                /* if (raise > 0.01)
                 *     raise = 0.01;
                 */

            }
/*            else if (ckt->CKTgmin < 1e-3){
                ckt->CKTdiagGmin = ckt->CKTgmin *= 10;
                fprintf(stderr,
                    "gmin raised to %8.4e\n", ckt->CKTgmin);
            }*/
            else {

                if (ckt->CKTsrcFact - ConvFact < 1e-8)
                    break;

                raise /= 10;

                if (raise > 0.01)
                    raise = 0.01;

                ckt->CKTsrcFact = ConvFact;

                for (i = 0, n = ckt->CKTnodes; n; n = n->next)
                    ckt->CKTrhsOld[n->number] = OldRhsOld[i++];

                memcpy(ckt->CKTstate0, OldCKTstate0,
                       (size_t) ckt->CKTnumStates * sizeof(double));
            }

            if (ckt->CKTsrcFact > 1)
                ckt->CKTsrcFact = 1;

        } while ((raise >= 1e-7) && (ConvFact < 1));

        ckt->CKTdiagGmin = ckt->CKTgmin = gminstart;
        FREE (OldRhsOld);
        FREE (OldCKTstate0);
    }

    ckt->CKTsrcFact = 1;

    if (ConvFact != 1) {
        ckt->CKTcurrentAnalysis = DOING_TRAN;
        SPfrontEnd->IFerrorf (ERR_WARNING, "source stepping failed");
        return E_ITERLIM;
    } else {
        SPfrontEnd->IFerrorf (ERR_INFO, "Source stepping completed");
        return 0;
    }
}


/* Spice3 Source stepping
 * Modified 2005 - Paolo Nenzi (extracted from CKTop.c code)
 *
 * return value:
 * 0 -> method converged
 * 1 -> method failed
 *
 * Note that no path out of this code allows ckt->CKTsrcFact to be
 * anything but 1.00000.
 */

static int
spice3_src (CKTcircuit *ckt, long int firstmode,
            long int continuemode, int iterlim)
{
    int converged, i;

    NG_IGNORE(iterlim);

    ckt->CKTmode = firstmode;
    SPfrontEnd->IFerrorf (ERR_INFO, "Starting source stepping");

    for (i = 0; i <= ckt->CKTnumSrcSteps; i++) {
        ckt->CKTsrcFact = ((double) i) / ((double) ckt->CKTnumSrcSteps);
#ifdef XSPICE
        /* gtri - wbk - add convergence problem reporting flags */
        ckt->enh->conv_debug.last_NIiter_call = MIF_TRUE;
#endif
        converged = op_iter (ckt, ckt->CKTdcTrcvMaxIter);
        ckt->CKTmode = continuemode;
        if (converged != 0) {
            ckt->CKTsrcFact = 1;
            ckt->CKTcurrentAnalysis = DOING_TRAN;
            SPfrontEnd->IFerrorf (ERR_WARNING, "source stepping failed");
#ifdef XSPICE
            /* gtri - wbk - add convergence problem reporting flags */
            ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif
            return converged;
        }
        if (ft_ngdebug)
            SPfrontEnd->IFerrorf (ERR_INFO, "One successful source step");
    }

    if (ft_ngdebug)
        SPfrontEnd->IFerrorf (ERR_INFO, "Source stepping completed");
    ckt->CKTsrcFact = 1;

#ifdef XSPICE
    /* gtri - wbk - add convergence problem reporting flags */
    ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;
#endif

    return 0;
}
