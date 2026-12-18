/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
Modified: 2000  AlansFixes
Modified: 2023 XSPICE breakpoint fix for shared ngspice by Vyacheslav Shevchuk
**********/

/* subroutine to do DC TRANSIENT analysis */


/* line   goto label:
   373    nextTime
   515    resume
   786    past_breakpoint
   985    chkStep */

#include "ngspice/ngspice.h"
#include "ngspice/cktdefs.h"
#include "cktaccept.h"
#include "ngspice/trandefs.h"
#include "ngspice/const.h"
#include "ngspice/sperror.h"
#include "ngspice/fteext.h"
#include "ngspice/missing_math.h"

/* for setting breakpoints required by dbs data base */
extern struct dbcomm *dbs;
#include "ngspice/ftedebug.h"

#ifdef XSPICE
#include "ngspice/miftypes.h"
#include "ngspice/evt.h"
#include "ngspice/enh.h"
#include "ngspice/mif.h"
#include "ngspice/evtproto.h"
#include "ngspice/ipctiein.h"
#endif

#ifdef OSDI
#include "ngspice/osdiitf.h"
#endif

#ifdef SHARED_MODULE
extern int add_bkpt(void);
extern int sharedsync(double*, double*, double, double, double, int, int*, int);
extern int ng_ident;      /* for debugging */
#endif

#define NEWRETRY

#define INIT_STATS() \
do { \
    startTime = SPfrontEnd->IFseconds();        \
    startIters = ckt->CKTstat->STATnumIter;     \
    startdTime = ckt->CKTstat->STATdecompTime;  \
    startsTime = ckt->CKTstat->STATsolveTime;   \
    startlTime = ckt->CKTstat->STATloadTime;    \
    startkTime = ckt->CKTstat->STATsyncTime;    \
} while(0)

#define UPDATE_STATS(analysis) \
do { \
    ckt->CKTcurrentAnalysis = analysis; \
    ckt->CKTstat->STATtranTime += SPfrontEnd->IFseconds() - startTime; \
    ckt->CKTstat->STATtranIter += ckt->CKTstat->STATnumIter - startIters; \
    ckt->CKTstat->STATtranDecompTime += ckt->CKTstat->STATdecompTime - startdTime; \
    ckt->CKTstat->STATtranSolveTime += ckt->CKTstat->STATsolveTime - startsTime; \
    ckt->CKTstat->STATtranLoadTime += ckt->CKTstat->STATloadTime - startlTime; \
    ckt->CKTstat->STATtranSyncTime += ckt->CKTstat->STATsyncTime - startkTime; \
} while(0)


/* A schedule of the temperature on the analysis: pairs of a time and a
 * temperature in degrees C (TRANan, doc/claude/specs/tran-temperature.md).
 * Without a step the temperature steps to the value of each pair at its
 * time. With a step h it follows the straight line between the pairs: it
 * is updated at the time of each pair and every h behind it, to the value
 * that the line has at that instant. Behind the last pair its value is
 * held.
 *
 * The job has the update that is next: TRANtempSeg is the pair at or
 * before it and TRANtempNext its time. */
#define SCHED_TIME(job, i)  ((job)->TRANtempVec[2 * (i)])
#define SCHED_VALUE(job, i) ((job)->TRANtempVec[2 * (i) + 1])

/* the temperature that the next update gives, in K */
static double
sched_temp(const TRANan *job)
{
    int i = job->TRANtempSeg;
    double value = SCHED_VALUE(job, i);

    /* on the line to the pair that follows */
    if (job->TRANtempStep > 0 && i + 1 < job->TRANtempPairs &&
            job->TRANtempNext > SCHED_TIME(job, i))
        value += (SCHED_VALUE(job, i + 1) - value) *
            (job->TRANtempNext - SCHED_TIME(job, i)) /
            (SCHED_TIME(job, i + 1) - SCHED_TIME(job, i));
    return value + CONSTCtoK;
}

/* the update behind the next one becomes the next one */
static void
sched_advance(TRANan *job)
{
    int i = job->TRANtempSeg;
    double h = job->TRANtempStep;

    /* On a line: the whole steps that lie between the pair and the next
       update, and one more. A step that would end at the pair that
       follows, or within a billionth of a step before it, is that pair.
       Between two pairs of one value there is nothing to update. */
    if (h > 0 && i + 1 < job->TRANtempPairs &&
            SCHED_VALUE(job, i + 1) != SCHED_VALUE(job, i)) {
        double k = floor((job->TRANtempNext - SCHED_TIME(job, i)) / h + 0.5);
        double t = SCHED_TIME(job, i) + (k + 1) * h;
        if (t > job->TRANtempNext && t < SCHED_TIME(job, i + 1) - 1e-9 * h) {
            job->TRANtempNext = t;
            return;
        }
    }
    job->TRANtempSeg = ++i;
    if (i < job->TRANtempPairs)
        job->TRANtempNext = SCHED_TIME(job, i);
}

/* Whether the run has an update left. One behind the final time is none:
 * the run does not come there. */
static int
sched_left(const TRANan *job)
{
    return job->TRANtempSeg < job->TRANtempPairs &&
        job->TRANtempNext <= job->TRANfinalTime;
}

/* The schedule begins: its first update is the next one. */
void
TRANtempStart(TRANan *job)
{
    job->TRANtempSeg = 0;
    job->TRANtempNext = SCHED_TIME(job, 0);
}

/* For CKTdoJob(), ahead of the run: the temperatures that the schedule
 * will give the circuit, in K, one at a call in the order of its updates;
 * 0 where none is left. A Verilog-A module can join two of its nodes at
 * some of them and not at others, and is asked at each before the circuit
 * is set up for the run (sched_setup() in cktdojob.c, OSDItempAhead()).
 * They are the values of the run itself: walk is a copy of the job, at
 * the start of its schedule, which is taken through the updates as
 * sched_update() takes the job. */
int
TRANtempAhead(void *walk, double *temp)
{
    TRANan *job = (TRANan *) walk;

    if (!sched_left(job))
        return 0;
    *temp = sched_temp(job);
    sched_advance(job);
    return 1;
}

/* The temperature function of every device, at the temperature that the
 * circuit has now. A Verilog-A module can join two of its nodes otherwise
 * at it than the circuit was set up for. The temperatures of a schedule
 * were asked ahead and the circuit is set up for them. A change that
 * nothing has announced, 'option temp' in a run that is stopped, is not
 * followed: the module says so in an error (OSDIoffSetup()) and the run
 * ends with it, not in the step control behind loads that are refused.
 * hand: it is such a change, which a schedule would have announced, and
 * the error says so; 0 for an update of a schedule. */
static int
temp_devices(CKTcircuit *ckt, int hand)
{
    int error = CKTtemp(ckt);

#ifdef OSDI
    if (!error)
        error = OSDIoffSetup(ckt, hand);
#else
    NG_IGNORE(hand);
#endif
    return error;
}

/* The circuit takes the temperature temp, in K, as a point of a sweep of
 * the temperature does (DCtrCurv()): what an expression of temper gives a
 * device or a model, then the temperature function of every device.
 * Nothing of the history of the run is touched. The charges and fluxes of
 * the last timepoint stay as they are, so what a device holds is conserved
 * across the change: a capacitor whose capacitance has a temperature
 * coefficient keeps its charge, and its voltage moves. The step that
 * comes is the first one behind a change, as behind a breakpoint, and
 * the one behind it is of order 1 too (TRANtempHold). Where the voltage
 * of such a capacitor is held, or where a Verilog-A module joins two
 * charged nodes at the new temperature, the first step moves charge at
 * once, with a current of that charge over the step. A step of order 2
 * right behind it would take that current for the slope of the charge:
 * the trapezoidal rule then turns its sign from row to row to the end of
 * the run, and Gear has one wrong row. */
static int
tran_temp(CKTcircuit *ckt, TRANan *job, double temp)
{
    job->TRANtemp = ckt->CKTtemp = temp;
    ckt->CKTorder = 1;
    job->TRANtempHold = 1;
    inp_evaluate_temper(ft_curckt);
    return temp_devices(ckt, 0);
}

/* The updates of the schedule whose time has come. The time of an update
 * is a breakpoint, so a timepoint stands there; it has been written, with
 * the values of the temperature before the update. A breakpoint that is
 * closer than CKTminBreak to another one is not kept (CKTsetBreak()), and
 * the timepoints go as near as that to one that is: an update is due from
 * there on, and every update that the timepoint has passed is due.
 *
 * Then the update that is next gets its breakpoint. One that leaves the
 * temperature as it is is no change: it is passed over, and the run has
 * no timepoint for it.
 *
 * An update behind the final time is not made, however near it is: the
 * updates of the run are those that were asked ahead (TRANtempAhead()).
 *
 * start: the analysis begins, at time 0. A first pair at 0 is due, and
 * is the temperature of the operating point too. */
static int
sched_update(CKTcircuit *ckt, TRANan *job, int start)
{
    double temp = job->TRANtemp;
    int moved = start;
    int error;

    while (sched_left(job)) {
        if (job->TRANtempNext <= ckt->CKTtime + ckt->CKTminBreak ||
                AlmostEqualUlps(job->TRANtempNext, ckt->CKTtime, 100))
            temp = sched_temp(job);
        else if (!moved || sched_temp(job) != temp)
            break;
        sched_advance(job);
        moved = 1;
    }
    if (!moved)
        return OK;

    if (job->TRANtempSeg < job->TRANtempPairs &&
            job->TRANtempNext < ckt->CKTfinalTime) {
        error = CKTsetBreak(ckt, job->TRANtempNext);
        if (error)
            return error;
    }
    if (temp == job->TRANtemp)
        return OK;
    return tran_temp(ckt, job, temp);
}

/* the one line that a schedule prints, when the analysis begins */
static void
sched_note(const TRANan *job)
{
    double low = SCHED_VALUE(job, 0), high = low;
    int i;

    for (i = 1; i < job->TRANtempPairs; i++) {
        low = MIN(low, SCHED_VALUE(job, i));
        high = MAX(high, SCHED_VALUE(job, i));
    }
    fprintf(stdout, "Note: schedule of the temperature: %d pair%s, lowest "
            "%g and highest %g degrees C, ", job->TRANtempPairs,
            job->TRANtempPairs == 1 ? "" : "s", low, high);
    if (job->TRANtempStep > 0)
        fprintf(stdout, "on the line between them, updated every %g s\n",
                job->TRANtempStep);
    else
        fprintf(stdout, "a step at the time of each\n");
}


/* The times of infotimes=[...] on the analysis (TRANan,
 * doc/claude/specs/tran-infotimes.md): the run has a timepoint at each.
 * Such a timepoint is no breakpoint. The step that would pass the time is
 * shortened so that it ends on it; the order of the integration is not
 * cut, and CKTbreak is not set, which the devices take for a breakpoint
 * of their own.
 *
 * The job has the time that is next, TRANinfoNext, and whether the run
 * stands on a timepoint that a step was shortened for, TRANinfoAt. */

static int
info_order(const void *a, const void *b)
{
    double x = *(const double *) a, y = *(const double *) b;

    return (x > y) - (x < y);
}

/* The run begins: the times in rising order, each once, and the first of
 * them is next. */
static void
info_start(TRANan *job)
{
    double *t = job->TRANinfoTimes;
    int i, n = 1;

    qsort(t, (size_t) job->TRANinfoCount, sizeof(double), info_order);
    for (i = 1; i < job->TRANinfoCount; i++)
        if (t[i] != t[n - 1])
            t[n++] = t[i];
    job->TRANinfoCount = n;
    job->TRANinfoNext = 0;
}

/* A timepoint is accepted: the times that it reaches are behind the run.
 * It reaches the one it stands on, and one that is no further behind it
 * than the smallest distance the run keeps between two breakpoints,
 * CKTminBreak: no step as short as that is made for a time. */
static void
info_reached(const CKTcircuit *ckt, TRANan *job)
{
    while (job->TRANinfoNext < job->TRANinfoCount &&
            job->TRANinfoTimes[job->TRANinfoNext] <=
            ckt->CKTtime + ckt->CKTminBreak)
        job->TRANinfoNext++;
}

/* The step that is chosen, CKTdelta, and the time that is next. A step
 * that would pass the time, or end on it, is shortened to end on it:
 * *lands is 1, and the step as it was is returned, because the step
 * behind the time may be as long. Where two steps of this size would pass
 * the time and one does not, the way to it is made in two equal steps, as
 * the way to a breakpoint is: no sliver of a step is left in front of the
 * time.
 *
 * Nothing is done for a time while a breakpoint lies between the
 * timepoint and it, or as near to it as CKTminBreak, before it or behind
 * it. The timepoint of the breakpoint comes first, and one that near
 * reaches the time (info_reached()). The end of the run is the last
 * breakpoint.
 *
 * A time may stand shortly before a breakpoint. The step from it is cut
 * to end on the breakpoint, and the run would begin behind the breakpoint
 * with no more than twice that short step. The step as it was before the
 * cut is returned for it, with *lands 0.
 *
 * Returns 0 where the step is no such one. */
static double
info_step(CKTcircuit *ckt, const TRANan *job, int *lands)
{
    double step = ckt->CKTdelta, end = ckt->CKTtime + step;
    double t, brk;
    int i;

    *lands = 0;
    if (job->TRANinfoNext < job->TRANinfoCount &&
            job->TRANinfoTimes[job->TRANinfoNext] <
            ckt->CKTtime + 1.9 * step) {
        t = job->TRANinfoTimes[job->TRANinfoNext];

        /* the breakpoint that is next */
        for (i = 0; i < ckt->CKTbreakSize - 1 &&
                ckt->CKTbreaks[i] <= ckt->CKTtime + ckt->CKTminBreak; i++)
            ;
        brk = ckt->CKTbreaks[i];
#ifdef XSPICE
        /* the step ends on a breakpoint that a code model has asked for */
        if (end >= g_mif_info.breakpoint.last && end < brk)
            brk = end;
#endif
        if (t < brk - ckt->CKTminBreak) {
            if (end >= t) {
                ckt->CKTdelta = t - ckt->CKTtime;
                /* a step that was cut to end on the breakpoint does not
                   end on it now */
                ckt->CKTbreak = 0;
#ifdef XSPICE
                g_mif_info.breakpoint.last = 1.0e30;
#endif
                *lands = 1;
                return step;
            }
            if (!ckt->CKTbreak) {
                ckt->CKTdelta = (t - ckt->CKTtime) / 2;
                return 0;
            }
        }
    }
    if (job->TRANinfoAt && ckt->CKTbreak)
        return ckt->CKTsaveDelta;
    return 0;
}


int
DCtran(CKTcircuit *ckt,
       int restart)   /* forced restart flag */
{
    TRANan *job = (TRANan *) ckt->CKTcurJob;

    int i;
    double olddelta;
    double delta;
    double newdelta;
    double *temp;
    double startdTime;
    double startsTime;
    double startlTime;
    double startkTime;
    double startTime;
    int startIters;
    int converged;
    int firsttime;
    int event_finish = 0;   /* $finish, $stop in an event statement: see nextTime */
    int event_stop = 0;
    int error;
#ifdef WANT_SENSE2
    int save, save2, size;
    long save1;
#endif
    int save_order;
    long save_mode;
    IFuid timeUid;
    IFuid *nameList;
    int numNames;
    double maxstepsize = 0.0;
    /* infotimes, see info_step(): a step that is shortened to end on the
       time of the list that is next (info_land), or that is cut to end on
       a breakpoint shortly behind such a time. info_save is the step as
       it was chosen, 0 where the step is no such one; info_delta is what
       it was shortened to. */
    double info_save = 0.0;
    double info_delta = 0.0;
    int info_land = 0;

    bool have_autostop = FALSE, flag_autostop = FALSE;

    int ltra_num;
    CKTnode *node;
#ifdef XSPICE
    /* xspice_breakpoints_processed 0:
       XSPICE models didn't have breakpoints in [last_accepted_time, CKTtime].
       xspice_breakpoints_processed 1:
       convergence criteria are satisfied but XSPICE breakpoint(s) is in the
       time interval [last_accepted_time, CKTtime]. */
    int xspice_breakpoints_processed = 0;

#ifdef SHARED_MODULE
    double olddelta_for_shared_sync = 0.0;
#endif
#endif
#if defined SHARED_MODULE
    int redostep;
#endif
    /* A run that was stopped goes on. One with a schedule has the
       temperature it had, which CKTdoJob() has given the circuit again.
       One without has the temperature of the circuit: if 'option temp'
       has changed that while the run was stopped, the run steps to it
       here, at the time of the stop. What reads temper has its values
       already (CKTdoJob()), the devices follow, and the step that comes
       is the first one behind a change.
       Nothing has said that step ahead of the run. Where a Verilog-A
       module joins two of its nodes otherwise at the new temperature than
       the circuit was set up for, the run is not gone on with: it ends
       with the error of the module, and its plot with the rows that it
       has (the plot is linked again first, as below, for a rawfile). */
    if (!restart && job->TRANtempPairs == 0 && ckt->CKTtemp != job->TRANtemp) {
        error = temp_devices(ckt, 1);
        if (error) {
            if (job->TRANplot &&
                    SPfrontEnd->OUTpBeginPlot (NULL, NULL, NULL, NULL, 0,
                                               666, NULL, 666,
                                               &(job->TRANplot)) == OK)
                SPfrontEnd->OUTendPlot(job->TRANplot);
            job->TRANplot = NULL;
            ckt->CKTag[0] = ckt->CKTag[1] = 0.;
            return(error);
        }
        job->TRANtemp = ckt->CKTtemp;
        ckt->CKTorder = 1;
        job->TRANtempHold = 1;  /* as behind an update, see tran_temp() */
        ckt->CKTdelta /= 10;
        fprintf(stdout, "Note: the temperature is %g degrees C from %.7g s "
                "on, set while the transient was stopped\n",
                ckt->CKTtemp - CONSTCtoK, ckt->CKTtime);
    }

    if(restart || ckt->CKTtime == 0) {
        /* dctran() is entered here upon starting transient simulation
           with time 0 and restart 1.
           ckt->CKTstep, CKTfinalTime, CKTinitTime, CKTmaxStep have been
           set already in fcn TRANinit() of traninit.c according to
           TSTEP TSTOP TSTART TMAX given on the .tran line. TMAX is set to TSTEP,
           if 'set nostepsizelimit' is not given in .spiceinit.*/

        /* A run that begins has no second plot yet (infotimes), whatever
           an earlier run of the job has made: the run log is told of the
           plot that this run makes, and of none where it ends before it
           has made one. So this stands in front of every return. */
        job->TRANinfoVecs = 0;
        job->TRANinfoInsts = 0;
        job->TRANinfoName[0] = '\0';

        /* Set the first delta (step) time, typically depending on TSTEP */
        delta=MIN(ckt->CKTfinalTime/100,ckt->CKTstep)/10;

#ifdef STEPDEBUG
        printf("delta = %g    finalTime/100: %g    CKTstep: %g\n",delta,ckt->CKTfinalTime/100,ckt->CKTstep);
#endif
        /* begin LTRA code addition */
        if (ckt->CKTtimePoints != NULL)
            FREE(ckt->CKTtimePoints);

        if (ckt->CKTstep >= ckt->CKTmaxStep)
            maxstepsize = ckt->CKTstep;
        else
            maxstepsize = ckt->CKTmaxStep;

        ckt->CKTsizeIncr = 100;
        ckt->CKTtimeIndex = -1; /* before the DC soln has been stored */
        ckt->CKTtimeListSize = (int) ceil( ckt->CKTfinalTime / maxstepsize );
        ltra_num = CKTtypelook("LTRA");
        if (ltra_num >= 0 && ckt->CKThead[ltra_num] != NULL)
            ckt->CKTtimePoints = TMALLOC(double, ckt->CKTtimeListSize);
        /* end LTRA code addition */

        /* Reset the breakpoint list.
           Add breakpoints at 0 time and TSTOP (final) time */
        if(ckt->CKTbreaks) FREE(ckt->CKTbreaks);
        ckt->CKTbreaks = TMALLOC(double, 2);
        if(ckt->CKTbreaks == NULL) return(E_NOMEM);
        ckt->CKTbreaks[0] = 0;
        ckt->CKTbreaks[1] = ckt->CKTfinalTime;
        ckt->CKTbreakSize = 2;

#ifdef XSPICE
        /* Modify setting of CKTminBreak
           Set to 10 times delmin (minimum delta step time). */
        if(ckt->CKTminBreak == 0)
            ckt->CKTminBreak = MAX(CKT_MINBREAK_FLOOR, 10.0 * ckt->CKTdelmin);

#else
        if(ckt->CKTminBreak == 0)
            ckt->CKTminBreak = MAX(CKT_MINBREAK_FLOOR, ckt->CKTmaxStep * 5e-5);
#endif

#ifdef SHARED_MODULE
        add_bkpt();
#endif

#ifdef XSPICE
        /* set anal_init and anal_type */
        /* Tell the code models what mode we're in */
        g_mif_info.circuit.anal_type = MIF_DC;
        g_mif_info.circuit.anal_init = MIF_TRUE;
#endif
        /* The second plot of the run, with a row for each time of
           infotimes, is made with its first row. Every transient is told
           here, with a list or without: the variable that names such a
           plot is that of the transient that ran last. */
        OUTinfoBegin(&job->TRANinfoPlot, 1);

        /* Scan ckt->CKTnodes and create list of node names */
        error = CKTnames(ckt,&numNames,&nameList);
        if(error) return(error);
        SPfrontEnd->IFnewUid (ckt, &timeUid, NULL, "time", UID_OTHER, NULL);
        error = SPfrontEnd->OUTpBeginPlot (ckt, ckt->CKTcurJob,
                                           ckt->CKTcurJob->JOBname,
                                           timeUid, IF_REAL,
                                           numNames, nameList, IF_REAL,
                                           &(job->TRANplot));
        tfree(nameList);
        if(error) return(error);

        /* initialize CKTsoaCheck 'warn' counters */
        if (ckt->CKTsoaCheck)
            error = CKTsoaInit();

        ckt->CKTtime = 0;
        ckt->CKTdelta = 0;
        ckt->CKTbreak = 1;
        firsttime = 1;
        save_mode = (ckt->CKTmode&MODEUIC) | MODETRANOP | MODEINITJCT;
        save_order = ckt->CKTorder;

        have_autostop = cp_getvar("autostop", CP_BOOL, NULL, 0);

/* Add breakpoints here which have been requested by the user setting the
   stop command as 'stop when time = xx'.
   Get data from the global dbs data base.
*/
        if (dbs) {
            struct dbcomm *d;
            for (d = dbs; d; d = d->db_next)
                if ((d->db_type == DB_STOPWHEN) && cieq(d->db_nodename1,"time")
                    && (d->db_value2 > 0)) {
                    CKTsetBreak(ckt, d->db_value2);
                    if (ft_ngdebug)
                        printf("breakpoint set to time = %g\n", d->db_value2);
                }
        }

        /* The run has the temperature of the circuit. A schedule begins
           with its first pair: one at time 0 is the temperature of the
           operating point too. */
        job->TRANtemp = ckt->CKTtemp;
        if (job->TRANtempPairs > 0) {
            sched_note(job);
            TRANtempStart(job);
            error = sched_update(ckt, job, 1);
            if (error) {
                SPfrontEnd->OUTendPlot(job->TRANplot);
                job->TRANplot = NULL;
                return(error);
            }
        }
        /* no charge is there yet for a first pair at 0 to move */
        job->TRANtempHold = 0;

        /* the times of infotimes: the first of them is next */
        if (job->TRANinfoCount > 0)
            info_start(job);

#ifdef XSPICE
        /* set a breakpoint at end of supply ramping time.
           Must do this after CKTtime is set to 0 above */
        if(ckt->enh->ramp.ramptime > 0.0)
            CKTsetBreak(ckt, ckt->enh->ramp.ramptime);

        /* Call EVTop if event-driven instances exist */
        if(ckt->evt->counts.num_insts != 0) {
            /* use new DCOP algorithm */
            converged = EVTop(ckt,
                        (ckt->CKTmode & MODEUIC) | MODETRANOP | MODEINITJCT,
                        (ckt->CKTmode & MODEUIC) | MODETRANOP | MODEINITFLOAT,
                        ckt->CKTdcMaxIter,
                        MIF_TRUE);
            EVTdump(ckt, IPC_ANAL_DCOP, 0.0);

            EVTop_save(ckt, MIF_FALSE, 0.0);
        } else
#endif
            /* Get operating point for analogue circuit */
            converged = CKTop(ckt,
                (ckt->CKTmode & MODEUIC) | MODETRANOP | MODEINITJCT,
                (ckt->CKTmode & MODEUIC) | MODETRANOP | MODEINITFLOAT,
                ckt->CKTdcMaxIter);

        if(converged != 0) {
            fprintf(stderr,"\nError: Finding the operating point for transient simulation failed \n");
            CKTncDump(ckt);
            fprintf(stderr,"\n");
            fflush(stderr);
        } else if (ckt->CKTmode & MODEUIC && !ft_ngdebug) {
            fprintf(stdout,"Operating point simulation skipped by 'uic',\n");
            fprintf(stdout,"  now using transient initial conditions.\n");
            fflush(stdout);
        } else if (!ft_noacctprint && !ft_noinitprint) {
            fprintf(stdout,"\nInitial Transient Solution\n");
            fprintf(stdout,"--------------------------\n\n");
            fprintf(stdout,"%-30s %15s\n", "Node", "Voltage");
            fprintf(stdout,"%-30s %15s\n", "----", "-------");
            for(node=ckt->CKTnodes->next;node;node=node->next) {
                if (strstr(node->name, "#branch") || !strchr(node->name, '#'))
                    fprintf(stdout,"%-30s %15g\n", node->name,
                                              ckt->CKTrhsOld[node->number]);
            }
            fprintf(stdout,"\n");
            fflush(stdout);
        }

        /* return upon failure to converge during op */
        if (converged != 0) {
            SPfrontEnd->OUTendPlot(job->TRANplot);
            return(converged);
        }
#ifdef XSPICE
        /* set anal_init and anal_type */
        g_mif_info.circuit.anal_init = MIF_TRUE;

        /* Tell the code models what mode we're in */
        g_mif_info.circuit.anal_type = MIF_TRAN;

        /* Breakpoint stuff */
        /* Initialize the temporary breakpoint variables to infinity */
        g_mif_info.breakpoint.current = 1.0e30;
        g_mif_info.breakpoint.last    = 1.0e30;
#endif
        ckt->CKTstat->STATtimePts ++;
        ckt->CKTorder = 1;
        /* Initialze CKTdeltaOld with maximum value */
        for(i=0;i<7;i++) {
            ckt->CKTdeltaOld[i]=ckt->CKTmaxStep;
        }
        ckt->CKTdelta = delta; /* delta set in line 130 */
#ifdef STEPDEBUG
        (void)printf("delta initialized to %g\n",ckt->CKTdelta);
#endif
        ckt->CKTsaveDelta = ckt->CKTfinalTime/50;

#ifdef WANT_SENSE2
        if(ckt->CKTsenInfo && (ckt->CKTsenInfo->SENmode & TRANSEN)){
#ifdef SENSDEBUG
            printf("\nTransient Sensitivity Results\n\n");
            CKTsenPrint(ckt);
#endif /* SENSDEBUG */
            save = ckt->CKTsenInfo->SENmode;
            ckt->CKTsenInfo->SENmode = TRANSEN;
            save1 = ckt->CKTmode;
            save2 = ckt->CKTorder;
            ckt->CKTmode = save_mode;
            ckt->CKTorder = save_order;
            error = CKTsenDCtran(ckt);
            if (error)
                return(error);

            ckt->CKTmode = save1;
            ckt->CKTorder = save2;
        }
#endif
        /* modeinittran set here */
        ckt->CKTmode = (ckt->CKTmode&MODEUIC) | MODETRAN | MODEINITTRAN;
        /* Reset the gear variable coefficient matrix. */
        ckt->CKTag[0]=ckt->CKTag[1]=0;
        if (ckt->CKTstate1 && ckt->CKTstate0) {
            memcpy(ckt->CKTstate1, ckt->CKTstate0,
                  (size_t) ckt->CKTnumStates * sizeof(double));
        }

#ifdef WANT_SENSE2
        if(ckt->CKTsenInfo && (ckt->CKTsenInfo->SENmode & TRANSEN)){
            size = SMPmatSize(ckt->CKTmatrix);
            for(i = 1; i<=size ; i++)
                ckt->CKTrhsOp[i] = ckt->CKTrhsOld[i];
        }
#endif

        INIT_STATS();

    /* End of (restart || ckt->CKTtime == 0) */
    } else {
        /* traninit resets CKTmode */
        ckt->CKTmode = (ckt->CKTmode&MODEUIC) | MODETRAN | MODEINITPRED;

        INIT_STATS();
        if(ckt->CKTminBreak == 0)
            ckt->CKTminBreak = MAX(CKT_MINBREAK_FLOOR, ckt->CKTmaxStep * 5e-5);
        firsttime=0;
        /* To get rawfile working */
        error = SPfrontEnd->OUTpBeginPlot (NULL, NULL,
                                           NULL,
                                           NULL, 0,
                                           666, NULL, 666,
                                           &(job->TRANplot));
        if(error) {
            fprintf(stderr, "Couldn't relink rawfile\n");
            return error;
        }
        /* the second plot of the run, with the rows of infotimes from
           before the stop: the run goes on with it */
        OUTinfoBegin(&job->TRANinfoPlot, 0);
        /* Not with one that the commands since the stop have destroyed
           or changed: the run has no such plot then until a time that is
           left begins a new one, and the run log names none. */
        if (!job->TRANinfoPlot)
            job->TRANinfoName[0] = '\0';
        goto resume; /* line 515 */
    }

    nextTime:

    /* begin LTRA code addition */
    if (ckt->CKTtimePoints) {
    ckt->CKTtimeIndex++;
        if (ckt->CKTtimeIndex >= ckt->CKTtimeListSize) {
            /* need more space */
            int need;
            need = (int) ceil( (ckt->CKTfinalTime - ckt->CKTtime) / maxstepsize );
            if (need < ckt->CKTsizeIncr)
                need = ckt->CKTsizeIncr;
            ckt->CKTtimeListSize += need;
            ckt->CKTtimePoints = TREALLOC(double, ckt->CKTtimePoints, ckt->CKTtimeListSize);
            ckt->CKTsizeIncr = (int) ceil(1.4 * ckt->CKTsizeIncr);
        }
        ckt->CKTtimePoints[ckt->CKTtimeIndex] = ckt->CKTtime;
    }
    /* end LTRA code addition */

    error = CKTaccept(ckt);
#ifdef NEWRETRY
    /* Keep the accepted solution: a retry after non-convergence starts from it */
    if (ckt->CKTrhsAccepted)
        memcpy(ckt->CKTrhsAccepted, ckt->CKTrhs,
               (size_t) (ckt->CKTrhsSize + 1) * sizeof(double));
#endif
    /* check if current breakpoint is outdated; if so, clear */
    if (ckt->CKTtime > ckt->CKTbreaks[0])
        CKTclrBreak(ckt);

    if (ckt->CKTsoaCheck)
        error = CKTsoaCheck(ckt);

    /*
 * Breakpoint handling scheme:
 * When a timepoint t is accepted (by CKTaccept), clear all previous
 * breakpoints, because they will never be needed again.
 *
 * t may itself be a breakpoint, or indistinguishably close. DON'T
 * clear t itself; recognise it as a breakpoint and act accordingly
 *
 * if t is not a breakpoint, limit the timestep so that the next
 * breakpoint is not crossed
 */

#ifdef STEPDEBUG
    printf("Delta %g accepted at time %g (finaltime: %g)\n",ckt->CKTdelta,ckt->CKTtime,ckt->CKTfinalTime);
    fflush(stdout);
#endif /* STEPDEBUG */
    ckt->CKTstat->STATaccepted ++;
    ckt->CKTbreak = 0;
    /* XXX Error will cause single process to bail. */
    if(error)  {
        UPDATE_STATS(DOING_TRAN);
        return(error);
    }

#ifdef XSPICE
    /*  Send evt data stuff in shared library */
    if (wantevtdata) {
        /* Send event-driven results */
        EVTdump(ckt, IPC_ANAL_TRAN, 0.0);
        /* Then follow with analog results... */
    }
#endif

    /* Output the data of the current accepted time point */
    if ((ckt->CKTmode & MODEUIC && ckt->CKTtime > 0 && ckt->CKTtime >= ckt->CKTinitTime)
        || (!(ckt->CKTmode & MODEUIC) && ckt->CKTtime >= ckt->CKTinitTime)) {
        CKTdump(ckt, ckt->CKTtime, job->TRANplot);
    }

    /* The times of infotimes that this timepoint reaches are behind the
       run, before the run can be stopped here. A timepoint that reaches
       one is a row of the second plot of the run, with the values that
       the plot of the run has just been given, and where that plot has no
       row too: before tstart. With uic the instant 0 is not solved, and
       it is no row. */
    if (job->TRANinfoCount > 0) {
        int info_before = job->TRANinfoNext;

        job->TRANinfoAt = info_save > 0 && info_land;
        info_reached(ckt, job);
        if (job->TRANinfoNext > info_before &&
                !(ckt->CKTmode & MODEUIC && ckt->CKTtime == 0))
            OUTinfoRow(&job->TRANinfoPlot, ckt, job->TRANplot,
                       job->TRANinfoCount - info_before);
    }
#ifdef XSPICE
    /* Update event queues/data for accepted timepoint */
    /* Note: this must be done AFTER sending results to SI so it can't
       go next to CKTaccept() above */
    if(ckt->evt->counts.num_insts > 0)
        EVTaccept(ckt, ckt->CKTtime);
#endif
    ckt->CKTstat->STAToldIter = ckt->CKTstat->STATnumIter;

    /* The schedule of the temperature: the timepoint is written, and an
       update whose time it is changes the circuit before the run can be
       stopped here, so a run that is stopped at an update has made it. */
    if (job->TRANtempPairs > 0) {
        error = sched_update(ckt, job, 0);
        if (error) {
            SPfrontEnd->OUTendPlot(job->TRANplot);
            job->TRANplot = NULL;
            UPDATE_STATS(0);
            ckt->CKTag[0] = ckt->CKTag[1] = 0.;
            return(error);
        }
    }

    /* $finish or $stop in the statement of a Verilog-A event that occurred
     * at this timepoint (src/osdi/osdievent.c). The timepoint has been
     * written. $finish makes it the last one. $stop returns to the command
     * line the way an interrupt does, and 'resume' goes on from here. A
     * transient that is resumed at time 0 starts over, though, with its
     * operating point and the $stop in it: there the suspension waits for
     * the next timepoint. */
    event_finish = (ckt->CKTeventRequest & CKT_EVENT_FINISH) != 0;
    if (ckt->CKTeventRequest & CKT_EVENT_STOP) {
        event_stop = 1;
        if (ckt->CKTtime == 0 && !event_finish)
            fprintf(stdout, "Note: $stop: a transient that is suspended at time 0 "
                    "starts over when it is resumed, so this one is suspended at "
                    "its next timepoint\n");
    }
    ckt->CKTeventRequest = 0;

    /* Check for the end of the tran simulation, either by stop time given,
       or final time has been reached. */
    if (have_autostop)
    /* time consuming autostop check only, when variable 'autostop' has been set
       before tran is started.*/
        flag_autostop = check_autostop("tran");
    /* If CKTtime and CKTfinalTime are almost equal, then finish */
    if (flag_autostop || event_finish || ckt->CKTtime >= ckt->CKTfinalTime ||
        AlmostEqualUlps(ckt->CKTtime, ckt->CKTfinalTime, 100)) {
#ifdef STEPDEBUG
        printf(" done:  time is %g, final time is %g, and tol is %g\n",
        ckt->CKTtime, ckt->CKTfinalTime, ckt->CKTminBreak);
#endif
        SPfrontEnd->OUTendPlot (job->TRANplot);
        job->TRANplot = NULL;
        UPDATE_STATS(0);
#ifdef WANT_SENSE2
        if(ckt->CKTsenInfo && (ckt->CKTsenInfo->SENmode & TRANSEN)){
            ckt->CKTsenInfo->SENmode = save;
        }
#endif
        if (flag_autostop)
            fprintf(stdout, "\nNote: Autostop after %e s, all measurement conditions are fulfilled.\n", ckt->CKTtime);
        if (event_finish)
            fprintf(stdout, "Note: $finish: the transient ends at %.7g s\n", ckt->CKTtime);

        /* Final return from tran upon success */
        ckt->CKTag[0] = ckt->CKTag[1] = 0.;
        return(OK);
    }
    if (event_stop && ckt->CKTtime > 0) {
        fprintf(stdout, "Note: $stop: the transient is suspended at %.7g s, "
                "'resume' continues it\n", ckt->CKTtime);
        UPDATE_STATS(DOING_TRAN);
        return(E_PAUSE);
    }
    if(SPfrontEnd->IFpauseTest()) {
        /* user requested pause... */
        UPDATE_STATS(DOING_TRAN);
        return(E_PAUSE);
    }
resume:
#ifdef STEPDEBUG
    if( (ckt->CKTdelta <= ckt->CKTfinalTime/50) &&
        (ckt->CKTdelta <= ckt->CKTmaxStep)) {
        ;
    } else {
        if(ckt->CKTfinalTime/50<ckt->CKTmaxStep) {
            (void)printf("limited by Tstop/50\n");
        } else {
            (void)printf("limited by Tmax == %g\n",ckt->CKTmaxStep);
        }
    }
#endif
#ifdef HAS_PROGREP
    if (ckt->CKTtime == 0.)
        SetAnalyse( "tran init", 0);
    else
        SetAnalyse( "tran", (int)((ckt->CKTtime * 1000.) / ckt->CKTfinalTime + 0.5));
#endif

    ckt->CKTdelta = MIN(ckt->CKTdelta,ckt->CKTmaxStep);

#ifdef XSPICE
    /* Cut integration order if first timepoint after breakpoint */
    if ( AlmostEqualUlps( ckt->CKTtime, g_mif_info.breakpoint.last, 100 ) )
        ckt->CKTorder = 1;
#endif

    /* Are we at a breakpoint, or indistinguishably close? */
    if ( AlmostEqualUlps( ckt->CKTtime, ckt->CKTbreaks[0], 100 ) ||
         ckt->CKTbreaks[0] - ckt->CKTtime <= ckt->CKTdelmin) {
        /* First timepoint after a breakpoint: cut integration order
           and limit timestep to .1 times minimum of time to next breakpoint,
           and previous timestep. */
        ckt->CKTorder = 1;
#ifdef STEPDEBUG
        if( (ckt->CKTdelta > .1*ckt->CKTsaveDelta) ||
            (ckt->CKTdelta > .1*(ckt->CKTbreaks[1] - ckt->CKTbreaks[0])) ) {
            if(ckt->CKTsaveDelta < (ckt->CKTbreaks[1] - ckt->CKTbreaks[0]))  {
                (void)printf("limited by pre-breakpoint delta (saveDelta: %g, nxt_breakpt: %g, curr_breakpt: %g\n",
                  ckt->CKTsaveDelta, ckt->CKTbreaks[1], ckt->CKTbreaks[0]);
            } else {
                (void)printf("limited by next breakpoint\n");
            }
        }
#endif

        ckt->CKTdelta = MIN(ckt->CKTdelta, .1 * MIN(ckt->CKTsaveDelta,
            ckt->CKTbreaks[1] - ckt->CKTbreaks[0]));

        if(firsttime) {
            /* set a breakpoint to reduce ringing of current in devices */
            if (ckt->CKTmode & MODEUIC)
                CKTsetBreak(ckt, ckt->CKTstep);

            ckt->CKTdelta /= 10;
#ifdef STEPDEBUG
            (void)printf("delta cut for initial timepoint\n");
#endif
        }

#ifndef XSPICE
        /* don't want to get below delmin for no reason */
        ckt->CKTdelta = MAX(ckt->CKTdelta, ckt->CKTdelmin*2.0);
#endif

    }

#ifndef XSPICE
    /* Force the breakpoint if appropriate */
    else if(ckt->CKTtime + ckt->CKTdelta >= ckt->CKTbreaks[0]) {
        ckt->CKTsaveDelta = ckt->CKTdelta;
        ckt->CKTdelta = ckt->CKTbreaks[0] - ckt->CKTtime;
#ifdef STEPDEBUG
        (void)printf("delta cut to %g to hit breakpoint\n",ckt->CKTdelta);
        fflush(stdout);
#endif
        ckt->CKTbreak = 1; /* why? the current pt. is not a bkpt. */
    }
    /* Try to equalise the last two time steps before the breakpoint,
       if the second step would be smaller than CKTdelta otherwise.*/
    else if (ckt->CKTtime + 1.9 * ckt->CKTdelta > ckt->CKTbreaks[0]) {
        ckt->CKTsaveDelta = ckt->CKTdelta;
        ckt->CKTdelta = (ckt->CKTbreaks[0] - ckt->CKTtime) / 2.;
#ifdef STEPDEBUG
        fprintf(stdout, "Delta equalising step at time %e with delta %e\n", ckt->CKTtime, ckt->CKTdelta);
#endif
    }
#endif /* !XSPICE */


#ifdef XSPICE
    /* More Breakpoint stuff */
    if(ckt->CKTtime + ckt->CKTdelta >= g_mif_info.breakpoint.current) {
        /* If next time > temporary breakpoint, force it to the breakpoint,
           and mark that timestep was set by temporary breakpoint */
        ckt->CKTsaveDelta = ckt->CKTdelta;
        ckt->CKTdelta = g_mif_info.breakpoint.current - ckt->CKTtime;
        g_mif_info.breakpoint.last = ckt->CKTtime + ckt->CKTdelta;
    } else {
        /* Else, mark that timestep was not set by temporary breakpoint */
        g_mif_info.breakpoint.last = 1.0e30;
    }

    /* Throw out any permanent breakpoint with time <= current time or in the
       very near future, unless it is the final stop break. */
#ifdef STEPDEBUG
    printf("    brk_pt: %g    ckt_time: %g    ckt_min_break: %g\n",
           ckt->CKTbreaks[0], ckt->CKTtime, ckt->CKTminBreak);
#endif
    while ((ckt->CKTbreaks[0] <= ckt->CKTtime + ckt->CKTminBreak ||
            AlmostEqualUlps(ckt->CKTbreaks[0], ckt->CKTtime, 100)) &&
           ckt->CKTbreaks[0] < ckt->CKTfinalTime) {
#ifdef STEPDEBUG
        printf("throwing out permanent breakpoint times <= current time "
               "(brk pt: %g)\n",
               ckt->CKTbreaks[0]);
        printf("    ckt_time: %g    ckt_min_break: %g\n",
               ckt->CKTtime, ckt->CKTminBreak);
#endif
        CKTclrBreak(ckt);
    }
    /* Force the breakpoint if appropriate */
    if(ckt->CKTtime + ckt->CKTdelta > ckt->CKTbreaks[0]) {
        ckt->CKTbreak = 1;
        ckt->CKTsaveDelta = ckt->CKTdelta;
        ckt->CKTdelta = ckt->CKTbreaks[0] - ckt->CKTtime;
    }
    /* Try to equalise the last two time steps before the breakpoint,
       if the second step would be smaller than CKTdelta otherwise.*/
    else if (!AlmostEqualUlps(ckt->CKTtime + ckt->CKTdelta, ckt->CKTfinalTime, 100)
             && ckt->CKTtime + 1.9 * ckt->CKTdelta > ckt->CKTbreaks[0]) {
        ckt->CKTsaveDelta = ckt->CKTdelta;
        ckt->CKTdelta = (ckt->CKTbreaks[0] - ckt->CKTtime) / 2.0;
#ifdef STEPDEBUG
        fprintf(stdout, "Delta equalising step at time %e with new delta %e,\n remaining time %e and breakpoint at %e\n",
            ckt->CKTtime, ckt->CKTdelta, ckt->CKTbreaks[0] - ckt->CKTtime, ckt->CKTbreaks[0]);
#endif
    }
#ifdef SHARED_MODULE
        /* Either directly go to next time step, or modify ckt->CKTdelta depending on
           synchronization requirements. sharedsync() returns 0. */
    sharedsync(&ckt->CKTtime, &ckt->CKTdelta, 0, ckt->CKTfinalTime,
        ckt->CKTdelmin, 0, &ckt->CKTstat->STATrejected, 0);
#endif

#else /* no XSPICE */

#ifdef SHARED_MODULE
    /* Either directly go to next time step, or modify ckt->CKTdelta depending on
       synchronization requirements. sharedsync() returns 0.
    */
    sharedsync(&ckt->CKTtime, &ckt->CKTdelta, 0, ckt->CKTfinalTime,
        ckt->CKTdelmin, 0, &ckt->CKTstat->STATrejected, 0);
#endif

#endif  /* no XSPICE */

    /* The time of infotimes that is next: a step that would pass it ends
       on it. Behind the breakpoints, which come first, and before the
       events of the step are worked off, which are those up to its
       end. */
    info_save = 0.0;
    if (job->TRANinfoCount > 0) {
        info_save = info_step(ckt, job, &info_land);
        info_delta = ckt->CKTdelta;
    }

#ifdef XSPICE
    /* Do event solution */
    if(ckt->evt->counts.num_insts > 0) {

        /* If time = 0 and op_alternate was specified as false during
           dcop analysis, call any changed instances to let them
           post their outputs with their associated delays */
        if((ckt->CKTtime == 0.0) && (! ckt->evt->options.op_alternate))
            EVTiter(ckt);

        /* While there are events on the queue with event time <= next */
        /* projected analog time, process them */
        while((g_mif_info.circuit.evt_step = EVTnext_time(ckt))
               <= (ckt->CKTtime + ckt->CKTdelta)) {

            /* Initialize temp analog bkpt to infinity */
            g_mif_info.breakpoint.current = 1e30;

            /* Pull items off queue and process them */
            EVTdequeue(ckt, g_mif_info.circuit.evt_step);
            EVTiter(ckt);

            /* If any instances have forced an earlier
               next analog time, cut the delta */
            if(ckt->CKTbreaks[0] < g_mif_info.breakpoint.current)
                if(ckt->CKTbreaks[0] > ckt->CKTtime + ckt->CKTminBreak)
                    g_mif_info.breakpoint.current = ckt->CKTbreaks[0];
            if(g_mif_info.breakpoint.current < ckt->CKTtime + ckt->CKTdelta) {
                /* Breakpoint must be > last accepted timepoint
                   and >= current event time */
                if(g_mif_info.breakpoint.current >  ckt->CKTtime + ckt->CKTminBreak  &&
                   g_mif_info.breakpoint.current >= g_mif_info.circuit.evt_step) {
                    ckt->CKTsaveDelta = ckt->CKTdelta;
                    ckt->CKTdelta = g_mif_info.breakpoint.current - ckt->CKTtime;
                    g_mif_info.breakpoint.last = ckt->CKTtime + ckt->CKTdelta;
                }
            }

        } /* end while next event time <= next analog time */
    } /* end if there are event instances */
#endif /* XSPICE */

    for(i=5; i>=0; i--)
        ckt->CKTdeltaOld[i+1] = ckt->CKTdeltaOld[i];
    ckt->CKTdeltaOld[0] = ckt->CKTdelta;

    temp = ckt->CKTstates[ckt->CKTmaxOrder+1];
    for(i=ckt->CKTmaxOrder;i>=0;i--) {
        ckt->CKTstates[i+1] = ckt->CKTstates[i];
    }
    ckt->CKTstates[0] = temp;

/* 600 */
    for (;;) {
#if defined SHARED_MODULE
        redostep = 1;
#endif
#ifdef XSPICE
/* This is needed here to allow CAPask to output currents
   during Transient analysis. */
        ckt->CKTcurrentAnalysis = DOING_TRAN;

        xspice_breakpoints_processed = 0;
#endif
        olddelta=ckt->CKTdelta;
        /* time abort? */
        ckt->CKTtime += ckt->CKTdelta;
        /* A step that was shortened to end on a time of infotimes ends
           on it to the last digit. One that an event has cut since, or
           that is tried again after it was refused, is shorter and does
           not end there. */
        if (info_save > 0) {
            if (ckt->CKTdelta != info_delta)
                info_save = 0.0;
            else if (info_land)
                ckt->CKTtime = job->TRANinfoTimes[job->TRANinfoNext];
        }
        ckt->CKTdeltaOld[0]=ckt->CKTdelta;
        NIcomCof(ckt);
#ifdef PREDICTOR
        error = NIpred(ckt);
#endif /* PREDICTOR */
        save_mode = ckt->CKTmode;
        save_order = ckt->CKTorder;
#ifdef XSPICE

        /* Initialize temporary breakpoint to infinity */
        g_mif_info.breakpoint.current = 1.0e30;

        /* Add convergence problem reporting flags */
        /* delta is forced to equal delmin on last attempt near line 650 */
        if(ckt->CKTdelta <= ckt->CKTdelmin)
            ckt->enh->conv_debug.last_NIiter_call = MIF_TRUE;
        else
            ckt->enh->conv_debug.last_NIiter_call = MIF_FALSE;

/* Call all hybrids */

        /* Set evt_step */
        if(ckt->evt->counts.num_insts > 0) {
            g_mif_info.circuit.evt_step = ckt->CKTtime;
        }
#endif
        /* Central solver step */
        converged = NIiter(ckt,ckt->CKTtranMaxIter);

        ckt->CKTstat->STATtimePts ++;
        ckt->CKTmode = (ckt->CKTmode&MODEUIC)|MODETRAN | MODEINITPRED;
        if(firsttime && ckt->CKTstate1 && ckt->CKTstate2 && ckt->CKTstate3) {
            memcpy(ckt->CKTstate2, ckt->CKTstate1,
                   (size_t) ckt->CKTnumStates * sizeof(double));
            memcpy(ckt->CKTstate3, ckt->CKTstate1,
                   (size_t) ckt->CKTnumStates * sizeof(double));
        }
        /* txl, cpl addition */
        if (converged == 1111) {
                return(converged);
        }

        /* If no convergence in Central solver step */
        if(converged != 0) {

#ifndef SHARED_MODULE
            ckt->CKTtime = ckt->CKTtime -ckt->CKTdelta;
            ckt->CKTstat->STATrejected ++;
#else
            redostep = 1;
#endif
            ckt->CKTdelta = ckt->CKTdelta/8;
#ifdef NEWRETRY
            /* Retry from the last accepted solution, not from the failed
               attempt's last iterate. Built-in semiconductors predict their
               junction voltages from their states in MODEINITPRED, but
               B sources (asrcload.c) and other devices without a
               predictor read CKTrhsOld directly: an iterate that ran
               away, to NaN or far off, would poison every retry, down
               to "timestep too small". */
            if (ckt->CKTrhsAccepted)
                memcpy(ckt->CKTrhsOld, ckt->CKTrhsAccepted,
                       (size_t) (ckt->CKTrhsSize + 1) * sizeof(double));
#endif
#ifdef STEPDEBUG
            (void)printf("delta cut to %g for non-convergence\n",ckt->CKTdelta);
            fflush(stdout);
#endif
            if(firsttime) {
                ckt->CKTmode = (ckt->CKTmode&MODEUIC) | MODETRAN | MODEINITTRAN;
            }
            ckt->CKTorder = 1;

#ifdef XSPICE
        /* Add Breakpoint stuff */
        } else if(g_mif_info.breakpoint.current < ckt->CKTtime) {
            /* Force backup if temporary breakpoint is < current time:
               - save old delta
               - retract time by old delta
               - new delta by difference between by retracted time and breakpoint */

        past_breakpoint:
            ckt->CKTsaveDelta = ckt->CKTdelta;
            ckt->CKTtime -= ckt->CKTdelta;
            ckt->CKTdelta = g_mif_info.breakpoint.current - ckt->CKTtime;
            g_mif_info.breakpoint.last = ckt->CKTtime + ckt->CKTdelta;
            xspice_breakpoints_processed = 1;

            if(firsttime) {
                ckt->CKTmode = (ckt->CKTmode&MODEUIC)|MODETRAN | MODEINITTRAN;
            }
            ckt->CKTorder = 1;
#endif

        } else {
            /* If converged:
               - go to next time step if this was the first time.
               - If not the first time step, don not accept, but check the truncation errors,
                 and reduce delta accordingly, thenm redo the step, to bound the error. */
            if (firsttime) {
#ifdef WANT_SENSE2
                if(ckt->CKTsenInfo && (ckt->CKTsenInfo->SENmode & TRANSEN)){
                    save1 = ckt->CKTmode;
                    save2 = ckt->CKTorder;
                    ckt->CKTmode = save_mode;
                    ckt->CKTorder = save_order;
                    error = CKTsenDCtran (ckt);
                    if (error)
                        return(error);

                    ckt->CKTmode = save1;
                    ckt->CKTorder = save2;
                }
#endif
                firsttime = 0;
                /* the first step was shortened to end on a time of
                   infotimes: the second is as long as the first was
                   chosen, as it is in every run */
                if (info_save > 0)
                    ckt->CKTdelta = info_save;
#if !defined SHARED_MODULE
                /* no check on first time point */
                goto nextTime; /* line 373 */
#else
                redostep = 0;
                goto chkStep; /* line 987 */
#endif
            }
            newdelta = ckt->CKTdelta;
            /* Scan through all devices, estimate the truncation error,
               and reduce the time step, if necessary.*/
            error = CKTtrunc(ckt,&newdelta);
            if(error) {
                UPDATE_STATS(DOING_TRAN);
                return(error);
            }
            if (newdelta > .9 * ckt->CKTdelta) {
#if defined(XSPICE)
                /* The timestep has succeeded.  XSPICE instances with
                 * both analog and event ports ("hybrids") and others
                 * that have called cm_irreversible() receive an EVENT
                 * call here that allows them to capture their final
                 * port values and advance co-simulations.  As this is an EVENT
                 * call, they are not expected to do any integrations,
                 * so there is no need for a further convergence test.
                 */

                if (ckt->evt->counts.num_hybrids > 0) {
                    g_mif_info.circuit.evt_step = ckt->CKTtime;
                    EVTcall_hybrids(ckt);
                    if (g_mif_info.breakpoint.current < ckt->CKTtime) {
                        /* A hybrid requested a breakpoint in the past. */
                        goto past_breakpoint; /* line 786 */
                    }
                }
#endif
                /* don't raise the order for backward Euler */
                if (job->TRANtempHold) {
                    /* nor behind the first step that follows a change
                       of the temperature, see tran_temp() */
                    job->TRANtempHold = 0;
                } else if ((ckt->CKTorder == 1) && (ckt->CKTmaxOrder > 1)) {
                    newdelta = ckt->CKTdelta;
                    ckt->CKTorder = 2;
                    error = CKTtrunc(ckt, &newdelta);
                    if (error) {
                        UPDATE_STATS(DOING_TRAN);
                        return(error);
                    }
                    if (newdelta <= 1.05 * ckt->CKTdelta) {
                        ckt->CKTorder = 1;
                    }
                }
                /* The step was shortened for a time of infotimes
                   (info_step()), and the truncation error allows twice
                   that step, which is as far as CKTtrunc() goes. The step
                   behind it is what the error allows, up to the step as
                   it was chosen: twice a short step would cost the run
                   several steps for each time. */
                if (info_save > newdelta && newdelta == 2 * ckt->CKTdelta) {
                    newdelta = info_save / 2;
                    error = CKTtrunc(ckt, &newdelta);
                    if (error) {
                        UPDATE_STATS(DOING_TRAN);
                        return(error);
                    }
                }
                /* time point OK  - 630 */
                ckt->CKTdelta = newdelta;

#ifdef NDEV
                if (!ft_norefprint) {
                    /* show a time process indicator, by Gong Ding, gdiso@ustc.edu */
                    if (ckt->CKTtime / ckt->CKTfinalTime * 100 < 10.0)
                        printf("%%%3.2lf\b\b\b\b\b", ckt->CKTtime / ckt->CKTfinalTime * 100);
                    else  if (ckt->CKTtime / ckt->CKTfinalTime * 100 < 100.0)
                        printf("%%%4.2lf\b\b\b\b\b\b", ckt->CKTtime / ckt->CKTfinalTime * 100);
                    else
                        printf("%%%5.2lf\b\b\b\b\b\b\b", ckt->CKTtime / ckt->CKTfinalTime * 100);
                    fflush(stdout);
                }
#endif

#ifdef STEPDEBUG
                (void)printf(
                  "delta set to truncation error result: %g. Point accepted at CKTtime: %g\n",
                  ckt->CKTdelta,ckt->CKTtime);
                fflush(stdout);
#endif

#ifdef WANT_SENSE2
                if(ckt->CKTsenInfo && (ckt->CKTsenInfo->SENmode & TRANSEN)){
                    save1 = ckt->CKTmode;
                    save2 = ckt->CKTorder;
                    ckt->CKTmode = save_mode;
                    ckt->CKTorder = save_order;
                    error = CKTsenDCtran(ckt);
                    if (error)
                        return (error);

                    ckt->CKTmode = save1;
                    ckt->CKTorder = save2;
                }
#endif

#if !defined SHARED_MODULE
                /* trapezoidal */
                goto nextTime;  /* line 373 */
#else
                redostep = 0;
                goto chkStep;  /* line 987 */
#endif
            } else {
                /* not (newdelta > .9 * ckt->CKTdelta): reject the step
                - redo the time
                - apply the new (reduced) delta */
#ifndef SHARED_MODULE
                ckt->CKTtime = ckt->CKTtime -ckt->CKTdelta;
                ckt->CKTstat->STATrejected ++;
#else
                redostep = 1;
#endif
                ckt->CKTdelta = newdelta;
#ifdef STEPDEBUG
                (void)printf(
                    "delta set to truncation error result: point rejected\n");
#endif
            }
        }
        /* Set the new delta to delmin (minimum delta allowed). However:
           If the new delta has been less than the minimum delta
           for the second time, bail out with 'Timestep too small'. */
        if (ckt->CKTdelta <= ckt->CKTdelmin) {
            if (olddelta > ckt->CKTdelmin) {
                ckt->CKTdelta = ckt->CKTdelmin;
#ifdef STEPDEBUG
                (void)printf("delta at delmin\n");
#endif
            } else {
                UPDATE_STATS(DOING_TRAN);
                errMsg = CKTtrouble(ckt, "Timestep too small");
                SPfrontEnd->OUTendPlot(job->TRANplot);
                job->TRANplot = NULL;
                UPDATE_STATS(0);
                ckt->CKTag[0] = ckt->CKTag[1] = 0.;
                /* return upon convergence failure */
                return(E_TIMESTEP);
            }
        }
#ifdef XSPICE
        /* Do event backup */
        if(ckt->evt->counts.num_insts > 0) {
#ifdef SHARED_MODULE
            double discard_start_time = ckt->CKTtime + ckt->CKTdelta;
            /* ngspice in executable mode subtracts olddelta from the time
               before new delta calculation, but it keeps delta in CKTtime and
               postpones subtraction in library mode. Delayed subtraction leads
               to incorrect points dropping because ckt->CKTdelta is almost always
               less than olddelta if there are convergence issues, and EVTbackup
               may drop valid events that need to be processed within
               [last_accepted_time, last_accepted_time + ckt->CKTdelta] range
               after delta adjustment. */
            if (redostep && xspice_breakpoints_processed == 0)
                discard_start_time -= olddelta;
            EVTbackup(ckt, discard_start_time);
#else
            EVTbackup(ckt, ckt->CKTtime + ckt->CKTdelta);
#endif
        }

#endif

#ifdef SHARED_MODULE
        /* redostep == 0:
           Either directly go to next time step, or modify ckt->CKTdelta depending on
           synchronization requirements. sharedsync() returns 0.
           redostep == 1:
           No convergence, or too large truncation error.
           Redo the last time step by subtracting olddelta, and modify ckt->CKTdelta
           depending on synchronization requirements. sharedsync() returns 1.
           User-supplied redo request:
           sharedsync() may return 1 if the user has decided to do so in the callback
           function.
        */
chkStep:
#ifdef XSPICE
       // There is no need to subtract olddelta from ckt->CKTtime one more time
       // if it has been subtracted during XSPICE breakpoint processing.
       // olddelta will be reinitialized on
       // the new iteration, so it reassigning here should be safe. It can't be
       // zeroed during breakpoint processing because it takes part in the
       // "timestep too small" check.
        olddelta_for_shared_sync = olddelta;
        if (xspice_breakpoints_processed)
                 olddelta_for_shared_sync = 0.0;
        if(sharedsync(&ckt->CKTtime, &ckt->CKTdelta, olddelta_for_shared_sync, ckt->CKTfinalTime,
                 ckt->CKTdelmin, redostep, &ckt->CKTstat->STATrejected, 1) == 0)
            goto nextTime; /* line 373 */
#else
        if(sharedsync(&ckt->CKTtime, &ckt->CKTdelta, olddelta, ckt->CKTfinalTime,
                 ckt->CKTdelmin, redostep, &ckt->CKTstat->STATrejected, 1) == 0)
            goto nextTime; /* line 373 */
#endif // XSPICE
#endif // SHARED_MODULE

    }
    /* NOTREACHED */
}


/* If we have a 'step' command, and then 'quit' before reaching the final time,
   remove the run plot memory. */
int
DCtran_step_quit(CKTcircuit* ckt) {
    if (!ckt || !ckt->CKTcurJob) /* nothing to delete */
        return 0;
    if (ckt->CKTcurJob->JOBtype != 4) /* only tran sim */
        return 0;
    if (!ft_stepcheck()) /* only after 'step' */
        return 0;
    TRANan* job = (TRANan*)ckt->CKTcurJob;
    if (!job->TRANplot) /* already done */
        return 0;
    SPfrontEnd->OUTendPlot(job->TRANplot);
    job->TRANplot = NULL;
    return(OK);
}
