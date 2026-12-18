/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
**********/


#ifndef ngspice_TRANDEFS_H
#define ngspice_TRANDEFS_H


#include "ngspice/cktdefs.h"
#include "ngspice/jobdefs.h"
#include "ngspice/tskdefs.h"
    /*
     * TRANdefs.h - defs for transient analyses 
     */

typedef struct {
    int JOBtype;
    JOB *JOBnextJob;
    char *JOBname;
    double TRANfinalTime;
    double TRANstep;
    double TRANmaxStep;
    double TRANinitTime;
    long TRANmode;
    runDesc *TRANplot;
    /* A schedule of the temperature, param=temp param_vec=[...] on the
       card: pairs of a time in seconds and a temperature in degrees C,
       the times rising (doc/claude/specs/tran-temperature.md). */
    int TRANtempPairs;      /* the number of pairs; 0: no schedule */
    double *TRANtempVec;    /* the time and the temperature of each pair;
                               the job owns it, CKTdelTask() frees it */
    double TRANtempStep;    /* param_step. 0: the temperature steps at each
                               pair; above 0: it follows the line between
                               the pairs and is updated this often */
    /* The run, kept here because a run that is stopped goes on with it
       (DCtran()). */
    double TRANtemp;        /* the temperature that the run has, in K */
    int TRANtempSeg;        /* the pair at or before the update that is
                               next; TRANtempPairs behind the last one */
    double TRANtempNext;    /* the time of the update that is next */
    int TRANtempHold;       /* not 0 behind a change of the temperature,
                               until its first step is accepted: the
                               order is not raised behind that step */
    /* The times of infotimes=[t1 t2 ...] on the card, in seconds, without
       those that the run does not reach
       (doc/claude/specs/tran-infotimes.md). The reader of the card puts
       them here in the order written. The run puts them in rising order,
       each once, when it begins, and has a timepoint at each
       (DCtran()). */
    int TRANinfoCount;      /* the number of times; 0: no list */
    double *TRANinfoTimes;  /* the times; the job owns the vector,
                               CKTdelTask() frees it */
    /* The run, kept here because a run that is stopped goes on with
       it. */
    int TRANinfoNext;       /* the time that is next: the run has reached
                               those before it; TRANinfoCount behind the
                               last one */
    int TRANinfoAt;         /* not 0 where the timepoint that the run
                               stands on is one that a step was shortened
                               for */
    runDesc *TRANinfoPlot;  /* the second plot of the run, which has a row
                               of the values of the circuit and its devices
                               for each timepoint that reached a time of
                               the list; NULL until the first such row and
                               behind the end of the run. The job owns it
                               (OUTinfoRow(), OUTinfoFree() in
                               frontend/outitf.c) */
    /* The names of infodevices=[name ...] on the card: the instances
       whose values the second plot has. A name is that of an instance,
       or a pattern with * and ? (ng_idmatch()). Without a list the plot
       has the values of every instance. */
    int TRANinfoDevCount;   /* the number of names; 0: no list */
    char **TRANinfoDevs;    /* the names; the job owns them and their
                               vector, CKTdelTask() frees them */
    /* What the second plot of the run has, for the line of the run log
       when the analysis returns (runlog_end()): the handle is gone by
       then where the run has ended. Set where the plot is begun
       (info_begin() in frontend/outitf.c), and to nothing where a run
       begins (DCtran()). */
    int TRANinfoVecs;       /* its vectors; 0: the run has made no such
                               plot */
    int TRANinfoInsts;      /* the instances whose values are among them */
    char TRANinfoName[24];  /* the name by which 'setplot' takes the plot;
                               empty where the run writes into a file,
                               and where it has gone on behind a stop
                               without the plot that it had (DCtran()) */
} TRANan;

/* dctran.c: the walk through the updates of a schedule. The run makes it
   with its job. CKTdoJob() makes it ahead of the run with a copy of the
   job, for the temperatures that the run will have: TRANtempStart() puts
   the copy at the first update, and each TRANtempAhead() gives the
   temperature of the next one, in K, until it returns 0. */
extern void TRANtempStart(TRANan *job);
extern int TRANtempAhead(void *walk, double *temp);

enum {
    TRAN_TSTART = 1,
    TRAN_TSTOP,
    TRAN_TSTEP,
    TRAN_TMAX,
    TRAN_UIC,
    TRAN_PARAM_VEC,
    TRAN_PARAM_STEP,
    TRAN_INFOTIMES,
    TRAN_INFODEVICES,
};

#endif
