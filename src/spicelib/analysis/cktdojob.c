/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
Modified: 2000 AlansFixes
**********/

#include "ngspice/ngspice.h"
#include "ngspice/cktdefs.h"
#include "ngspice/sperror.h"
#include "ngspice/trandefs.h"
#include "ngspice/cpextern.h"
#include "ngspice/fteext.h"

#include "analysis.h"

#ifdef CIDER
#include "ngspice/devdefs.h"
#endif

#ifdef XSPICE
/* gtri - add - wbk - 11/26/90 - add include for MIF and EVT global data */
#include "ngspice/mif.h"
#include "ngspice/evtproto.h"
/* gtri - end - wbk - 11/26/90 */
/* gtri - add - 12/12/90 - wbk - include ipc stuff */
#include "ngspice/ipctiein.h"
/* gtri - end - 12/12/90 */
#endif

#ifdef OSDI
#include "ngspice/osdiitf.h"
#include "ngspice/trcvdefs.h"
#endif

extern SPICEanalysis* analInfo[];

#ifdef OSDI
/* The circuit is set up once more, as CKTdoJob() sets it up for a run. */
static int
setup_once_more(CKTcircuit *ckt)
{
    int error = CKTunsetup(ckt);

    if (!error)
        error = CKTsetup(ckt);
    if (!error) {
        error = CKTtemp(ckt);
        /* as behind the setup of a run, see CKTdoJob() */
        if (error)
            CKTunsetup(ckt);
    }
    return error;
}

/* A sweep of the temperature is about to start, with the circuit set up
 * at its own temperature. A Verilog-A module can join two of its nodes at
 * some temperatures and not at others, and the nodes of the circuit are
 * those of its setup at every point of a sweep. So the modules are asked
 * ahead of the sweep what they join at each of its temperatures,
 * OSDItempSweep(). Where that is not the same throughout, the circuit is
 * set up once more, as it is for a run: that setup gives each such pair
 * of nodes a branch which is a wire at the points at which the module
 * joins them. A sweep that switches nothing keeps the setup it has.
 *
 * This is ahead of everything that a job does with the setup: the
 * initial conditions, which take their entries of the matrix, the
 * event-driven data, and the plot, which has the unknowns of the setup.
 * A sweep variable is the temperature if it is named so and nothing else:
 * DCtrCurv() looks for a source or a resistor of the name first, and none
 * can have this one. */
static int
sweep_setup(CKTcircuit *ckt, TRCV *job)
{
    int i, error;

    for (i = 0; i <= job->TRCVnestLevel; i++) {
        int again = 0;

        if (!cieq(job->TRCVvName[i], "temp"))
            continue;
        error = OSDItempSweep(ckt, job->TRCVvStart[i], job->TRCVvStop[i],
                              job->TRCVvStep[i], &again);
        if (error)
            return error;
        if (!again)
            continue;

        error = setup_once_more(ckt);
        if (error)
            return error;
    }
    return OK;
}

/* A transient analysis with a schedule of the temperature is about to
 * start (doc/claude/specs/tran-temperature.md). The schedule says its
 * temperatures ahead of the run as a sweep does, so the Verilog-A modules
 * are asked in the same way what they join at each of them,
 * OSDItempAhead(), and the circuit is set up once more where that is not
 * the same throughout: the temperature updates of the run then open and
 * close the branch of each such pair of nodes. The temperatures are
 * those of the updates that the run will make, from a copy of the job
 * that is walked as the run walks the job (TRANtempAhead()). A schedule
 * that switches nothing keeps the setup it has. */
static int
sched_setup(CKTcircuit *ckt, const TRANan *job)
{
    TRANan walk = *job;
    int again = 0;
    int error;

    TRANtempStart(&walk);
    error = OSDItempAhead(ckt, TRANtempAhead, &walk, &again);
    if (!error && again)
        error = setup_once_more(ckt);
    return error;
}
#endif

/* The option accuracy is a preset of the transient analysis and of no
 * other job. The jobs of a task share the circuit, and those that run
 * before and behind a transient have RELTOL and the method as they are
 * set. So the preset is not written into the task: it is put on the
 * circuit when the transient job starts, from what the task holds then,
 * and taken off when the job has ended. RELTOL is scaled whatever was
 * set, the method is changed only if none was given. The largest time
 * step is TRANinit()'s, which has read CKTaccuracy before this is called. */
static void
accuracy_put_on(CKTcircuit* ckt, TSKtask* task, int reset)
{
    double reltol = task->TSKreltol;

    switch (task->TSKaccuracy) {
    case ACCURACY_LIBERAL:
        /* ten times as loose, up to 1e-2, and never tighter than it is set */
        ckt->CKTreltol = MAX(reltol, MIN(10 * reltol, 1e-2));
        break;
    case ACCURACY_CONSERVATIVE:
        ckt->CKTreltol = 0.1 * reltol;
        if (!task->TSKmethodGiven)
            ckt->CKTintegrateMethod = GEAR;
        break;
    default:
        return;
    }

    /* at the start of a transient, not when one that was stopped goes on */
    if (reset)
        fprintf(stdout, "Note: accuracy=%s: reltol=%g method=%s maxstep=%g\n",
            CKTaccuracyWord(task->TSKaccuracy), ckt->CKTreltol,
            ckt->CKTintegrateMethod == GEAR ? "gear" : "trap",
            ckt->CKTmaxStep);
}

static void
accuracy_take_off(CKTcircuit* ckt, TSKtask* task)
{
    ckt->CKTreltol = task->TSKreltol;
    ckt->CKTintegrateMethod = task->TSKintegrateMethod;
}

/* A transient analysis can change the temperature of the circuit, by a
 * schedule on its card (DCtran(), doc/claude/specs/tran-temperature.md).
 * The jobs of a task share the circuit and its setup. So when the
 * transient has ended, also in an error, the circuit is given the
 * temperature of the task again, as a sweep of the temperature gives it
 * back (DCtrCurv()): what reads temper, then the devices. A job behind it,
 * and what is read from a device, have the values of that temperature. A
 * run that is stopped keeps the temperature it has. */
static int
tran_temp_take_off(CKTcircuit* ckt, TSKtask* task)
{
    if (ckt->CKTtemp == task->TSKtemp)
        return OK;
    ckt->CKTtemp = task->TSKtemp;
    inp_evaluate_temper(ft_curckt);
    return CKTtemp(ckt);
}

/* A numerical device of CIDER keeps the solution of the last timepoint
 * inside itself, in units that its temperature function sets anew
 * (NUMDtemp(): GLOBcomputeGlobals(), ONEnormalize()). What it holds does
 * not follow a change of the temperature during a transient analysis: a
 * diode under 1 mA had 0.97 V behind a step from 27 to 85 degrees, and
 * has 0.76 V at 85. So a circuit with such a device takes no change in a
 * transient. The name of its first numerical device, or NULL when it has
 * none. */
static const char *
numerical_device(CKTcircuit* ckt)
{
#ifdef CIDER
    GENmodel* model;
    int i;

    /* the numerical devices are the ones with a DEVdump (CKTdump()) */
    for (i = 0; i < DEVmaxnum; i++)
        if (DEVices[i] && DEVices[i]->DEVdump)
            for (model = ckt->CKThead[i]; model; model = model->GENnextModel)
                if (model->GENinstances)
                    return model->GENinstances->GENname;
#else
    NG_IGNORE(ckt);
#endif
    return NULL;
}

int
CKTdoJob(CKTcircuit* ckt, int reset, TSKtask* task)
{
    JOB* job;
    JOB* held = NULL;   /* a run that goes on: the job that the stop holds */
    int held_seen = 0;  /* the loop over the jobs has come to it */
    double	startTime;
    int		error, i, error2;

    int         ANALmaxnum = spice_num_analysis();

#ifdef WANT_SENSE2
    int		senflag;
    static int	sens_num = -1;

    /* Sensitivity is special */
    if (sens_num < 0) {
        for (i = 0; i < ANALmaxnum; i++)
            if (!strcmp("SENS2", analInfo[i]->if_analysis.name))
                break;
        sens_num = i;
    }
#endif

    startTime = SPfrontEnd->IFseconds();

    ckt->CKTtemp = task->TSKtemp;
    /* A transient analysis with a schedule of the temperature that was
       stopped goes on at the temperature it has, not at that of the task:
       what reads temper is evaluated at it below, and the devices are at
       it already. So does one without a schedule that 'option temp' has
       given another temperature while it was stopped, if the circuit has
       a numerical device: the run does not step to it (DCtran()), and
       the circuit takes it when the run has ended. */
    if (!reset && ckt->CKTcurJob &&
            analInfo[ckt->CKTcurJob->JOBtype]->an_func == DCtran) {
        TRANan *tran = (TRANan *) ckt->CKTcurJob;
        const char *fixed;

        if (tran->TRANtempPairs > 0) {
            ckt->CKTtemp = tran->TRANtemp;
        } else if (ckt->CKTtemp != tran->TRANtemp &&
                (fixed = numerical_device(ckt)) != NULL) {
            fprintf(stderr, "Warning: the transient goes on at %g degrees C, "
                    "not at %g: the numerical device %s (CIDER) cannot "
                    "follow a change of the temperature during a transient "
                    "analysis\n", tran->TRANtemp - CONSTCtoK,
                    ckt->CKTtemp - CONSTCtoK, fixed);
            ckt->CKTtemp = tran->TRANtemp;
        }
    }
    ckt->CKTnomTemp = task->TSKnomTemp;
    ckt->CKTmaxOrder = task->TSKmaxOrder;
    ckt->CKTintegrateMethod = task->TSKintegrateMethod;
    ckt->CKTindverbosity = task->TSKindverbosity;
    ckt->CKTxmu = task->TSKxmu;
    ckt->CKTbypass = task->TSKbypass;
    ckt->CKTdcMaxIter = task->TSKdcMaxIter;
    ckt->CKTdcTrcvMaxIter = task->TSKdcTrcvMaxIter;
    ckt->CKTtranMaxIter = task->TSKtranMaxIter;
    ckt->CKTnumSrcSteps = task->TSKnumSrcSteps;
    ckt->CKTnumGminSteps = task->TSKnumGminSteps;
    ckt->CKTgminFactor = task->TSKgminFactor;
    ckt->CKTminBreak = task->TSKminBreak;
    ckt->CKTabstol = task->TSKabstol;
    ckt->CKTpivotAbsTol = task->TSKpivotAbsTol;
    ckt->CKTpivotRelTol = task->TSKpivotRelTol;
    ckt->CKTreltol = task->TSKreltol;
    ckt->CKTchgtol = task->TSKchgtol;
    ckt->CKTvoltTol = task->TSKvoltTol;
    ckt->CKTgmin = task->TSKgmin;
    ckt->CKTgshunt = task->TSKgshunt;
    ckt->CKTopvmax = task->TSKopvmax;
    ckt->CKTcshunt = task->TSKcshunt;
    ckt->CKTdelmin = task->TSKdelmin;
    ckt->CKTtrtol = task->TSKtrtol;
#ifdef XSPICE
    /* Lower value of trtol to give smaller stepsize and more accuracy,
       but only if there are 'A' devices in the circuit,
       may be overridden by 'set xtrtol=newval' */
    if (ckt->CKTadevFlag && (ckt->CKTtrtol > 1)) {
        int newtol;
        if (cp_getvar("xtrtol", CP_NUM, &newtol, 0)) {
            printf("Override trtol to %d for xspice 'A' devices\n", newtol);
            ckt->CKTtrtol = newtol;
        }
        else {
            printf("Reducing trtol to 1 for xspice 'A' devices\n");
            ckt->CKTtrtol = 1;
        }
    }
#endif
    ckt->CKTdefaultMosM = task->TSKdefaultMosM;
    ckt->CKTdefaultMosL = task->TSKdefaultMosL;
    ckt->CKTdefaultMosW = task->TSKdefaultMosW;
    ckt->CKTdefaultMosAD = task->TSKdefaultMosAD;
    ckt->CKTdefaultMosAS = task->TSKdefaultMosAS;
    ckt->CKTfixLimit = task->TSKfixLimit;
    ckt->CKTnoOpIter = task->TSKnoOpIter;
    ckt->CKTtryToCompact = task->TSKtryToCompact;
    ckt->CKTbadMos3 = task->TSKbadMos3;
    ckt->CKTkeepOpInfo = task->TSKkeepOpInfo;
    ckt->CKTcopyNodesets = task->TSKcopyNodesets;
    ckt->CKTnodeDamping = task->TSKnodeDamping;
    ckt->CKTabsDv = task->TSKabsDv;
    ckt->CKTrelDv = task->TSKrelDv;
    ckt->CKTtroubleNode = 0;
    ckt->CKTtroubleElt = NULL;
    ckt->CKTnoopac = task->TSKnoopac && ckt->CKTisLinear;
    ckt->CKTepsmin = task->TSKepsmin;

#ifdef KLU
    ckt->CKTkluMODE = task->TSKkluMODE;
    ckt->CKTkluMemGrowFactor = task->TSKkluMemGrowFactor ;
#endif

    ckt->CKTlteReltol = task->TSKlteReltol;
    ckt->CKTlteAbstol = task->TSKlteAbstol;
    ckt->CKTlteTrtol = task->TSKlteTrtol;
    ckt->CKTnewtrunc = task->TSKnewtrunc;
    ckt->CKTaccuracy = task->TSKaccuracy;

    fprintf(stdout, "Doing analysis at TEMP = %f and TNOM = %f\n\n",
        ckt->CKTtemp - CONSTCtoK, ckt->CKTnomTemp - CONSTCtoK);

    if (ckt->CKTnewtrunc)
        fprintf(stdout, "Note: Voltage based truncation error correction selected\n");

    /* call altermod and alter on device and model parameters assembled in
       devtlist and modtlist (if using temper) because we have a new temperature */
    inp_evaluate_temper(ft_curckt);

    error = 0;

    if (reset) {

        ckt->CKTdelta = 0.0;
        ckt->CKTtime = 0.0;
        ckt->CKTcurrentAnalysis = 0;

#ifdef WANT_SENSE2
        senflag = 0;
        if (sens_num < ANALmaxnum)
            for (job = task->jobs; !error && job; job = job->JOBnextJob) {
                if (job->JOBtype == sens_num) {
                    senflag = 1;
                    ckt->CKTcurJob = job;
                    ckt->CKTsenInfo = (SENstruct*)job;
                    error = analInfo[sens_num]->an_func(ckt, reset);
                }
            }

        if (ckt->CKTsenInfo && (!senflag || error))
            FREE(ckt->CKTsenInfo);
#endif

        /* make sure this is either up do date or NULL */
        ckt->CKTcurJob = NULL;

        /* normal reset */
        if (!error)
            error = CKTunsetup(ckt);

        if (!error)
            error = CKTsetup(ckt);

        if (!error) {
            error = CKTtemp(ckt);
            /* A temperature step that failed has stopped at the first
             * device that refused its card, and the devices behind it
             * have not computed what the step is there for. The circuit
             * is not set up: undo the setup, so that nothing takes it
             * for one that is. The front end reads a result of a device
             * when the solution vectors are there. The next analysis
             * sets the circuit up again, as it does after any other. */
            if (error)
                CKTunsetup(ckt);
        }

        if (error) {
            return error;
        }
    }

    error2 = OK;

#ifdef OSDI
    /* The files that the Verilog-A modules write are those of a run: one
     * that begins here knows no name of the run before, so that its first
     * open of a name makes the file anew, and one that goes on appends
     * (src/osdi/osdicallbacks.c). Every return behind this has OSDIrunEnd(),
     * which writes the files out and closes them. */
    OSDIrunBegin(ckt, reset);
#endif

    /* The run of a task is a sequence, and a stop holds it at the job
     * that is stopped: the loop below is left there, so the jobs behind
     * it are not begun in the stopped part. A run that goes on (reset 0)
     * goes on with that job, which is the one that the circuit names,
     * leaves the jobs in front of it alone, which have ended, and begins
     * those behind it, each as a job of a run is begun.
     *
     * That is so because the jobs share the circuit. A job that has ended
     * and is called as one that goes on takes what another job has left
     * in the circuit for its own (DCtrCurv() the sweep that it has
     * finished, DCtran() a time that is not 0), and one that is done
     * again from its start writes over the state that the stopped job
     * goes on from.
     *
     * Where the circuit names no job of this task, every job is called
     * as one that goes on. */
    if (!reset)
        for (job = task->jobs; job; job = job->JOBnextJob)
            if (job == ckt->CKTcurJob)
                held = job;

    /* Analysis order is important */
    for (i = 0; i < ANALmaxnum; i++) {

#ifdef WANT_SENSE2
        if (i == sens_num)
            continue;
#endif

        for (job = task->jobs; job; job = job->JOBnextJob) {
            if (job->JOBtype == i) {
                /* the job begins, or it goes on behind a stop */
                int begin = reset;

                if (held) {
                    if (!held_seen) {
                        /* a job in front of the stopped one: it has ended */
                        if (job != held)
                            continue;
                        held_seen = 1;
                    } else {
                        /* a job behind the stopped one: it begins now */
                        begin = 1;
                    }
                }
                ckt->CKTcurJob = job;
                error = OK;
#ifdef OSDI
                /* a sweep of the temperature may need a setup of its own */
                if (begin && analInfo[i]->an_func == DCtrCurv)
                    error = sweep_setup(ckt, (TRCV *) job);
                /* An analysis that was stopped goes on in the setup that
                 * it has, and one that begins behind it when the run
                 * goes on has that setup too: no setup is made for it,
                 * but for a sweep above. A Verilog-A module is told what
                 * 'alter' has given its instances since, and the analysis
                 * ends here if the module then joins two nodes otherwise
                 * than the circuit was set up for. A transient that ends
                 * so has ended as one that has run: the circuit is given
                 * the temperature of the task again, which a schedule may
                 * have changed. */
                if (!error && !reset) {
                    error = OSDIresume(ckt);
                    if (error && analInfo[i]->an_func == DCtran)
                        (void) tran_temp_take_off(ckt, task);
                }
#endif
                /* a schedule of the temperature in a circuit with a
                 * numerical device is refused before anything is run */
                if (!error && begin && analInfo[i]->an_func == DCtran &&
                        ((TRANan *) job)->TRANtempPairs > 0) {
                    const char *fixed = numerical_device(ckt);

                    if (fixed) {
                        fprintf(stderr, "Error: the schedule of the "
                                "temperature is refused: the numerical "
                                "device %s (CIDER) cannot follow a change "
                                "of the temperature during a transient "
                                "analysis\n", fixed);
                        error = E_UNSUPP;
                    }
                }
#ifdef OSDI
                /* a transient with a schedule of the temperature may need
                 * a setup of its own, as a sweep of the temperature may */
                if (!error && begin && analInfo[i]->an_func == DCtran &&
                        ((TRANan *) job)->TRANtempPairs > 0)
                    error = sched_setup(ckt, (TRANan *) job);
#endif
                if (!error && analInfo[i]->an_init)
                    error = analInfo[i]->an_init(ckt, job);
                if (!error && analInfo[i]->do_ic)
                    error = CKTic(ckt);
                if (!error) {
#ifdef XSPICE
                    if (begin) {
                        /* gtri - begin - 6/10/91 - wbk - Setup event-driven data */
                        error = EVTsetup(ckt);
                        if (error) {
                            ckt->CKTstat->STATtotAnalTime +=
                                SPfrontEnd->IFseconds() - startTime;
#ifdef OSDI
                            OSDIrunEnd(ckt);
#endif
                            return(error);
                        }
                        /* gtri - end - 6/10/91 - wbk - Setup event-driven data */
                    }
#endif
#ifdef OSDI
                    /* The setup above serves every analysis of this run. A
                     * Verilog-A module that keeps variables from one point
                     * to the next starts each analysis with the values of
                     * the setup, not with what the analysis before left. */
                    if (begin)
                        error = OSDIanalysisStart(ckt);
#endif
                    if (!error) {
                        int preset = analInfo[i]->an_func == DCtran &&
                            task->TSKaccuracy != ACCURACY_MODERATE;
                        if (preset)
                            accuracy_put_on(ckt, task, begin);
                        /* the run log: the settings the analysis is
                           run with, and what it took */
                        runlog_begin(ckt, analInfo[i]->if_analysis.name,
                            analInfo[i]->an_func == DCtran);
                        error = analInfo[i]->an_func(ckt, begin);
                        runlog_end(ckt, error);
                        if (preset)
                            accuracy_take_off(ckt, task);
                        if (analInfo[i]->an_func == DCtran &&
                                error != E_PAUSE) {
                            int error3 = tran_temp_take_off(ckt, task);
                            if (!error)
                                error = error3;
                        }
                    }
                    /* txl, cpl addition */
                    if (error == 1111) break;
                }
                if (error)
                    error2 = error;
                /* the stop holds the run at this job: those behind it
                 * begin when the run goes on */
                if (error == E_PAUSE)
                    goto stopped;
            }
        }
    }
stopped:

#ifdef OSDI
    /* the run has ended, or it is stopped: the files of the modules */
    OSDIrunEnd(ckt);
#endif

    ckt->CKTstat->STATtotAnalTime += SPfrontEnd->IFseconds() - startTime;

#ifdef WANT_SENSE2
    if (ckt->CKTsenInfo)
        SENdestroy(ckt->CKTsenInfo);
#endif

    return(error2);
}

