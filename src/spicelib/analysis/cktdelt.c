/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
**********/

#include "ngspice/ngspice.h"
#include "ngspice/tskdefs.h"
#include "ngspice/jobdefs.h"
#include "ngspice/ifsim.h"
#include "ngspice/iferrmsg.h"
#include "ngspice/cktdefs.h"
#include "ngspice/trandefs.h"
#include "ngspice/fteext.h"         /* OUTinfoFree() */

#include "analysis.h"

extern SPICEanalysis *analInfo[];

/* A job, with what it holds beside itself: a transient analysis has the
 * pairs of its schedule of the temperature, the times of infotimes, the
 * names of infodevices, and the handle of the second plot of a run that
 * was not ended (a run that was stopped and never gone on with). */
static void
job_free(JOB *job)
{
    if (analInfo[job->JOBtype]->an_func == DCtran) {
        TRANan *tran = (TRANan *) job;
        int i;

        tfree(tran->TRANtempVec);
        tfree(tran->TRANinfoTimes);
        for (i = 0; i < tran->TRANinfoDevCount; i++)
            tfree(tran->TRANinfoDevs[i]);
        tfree(tran->TRANinfoDevs);
        OUTinfoFree(&tran->TRANinfoPlot);
    }
    FREE(job);
}

/* ARGSUSED */
int
CKTdelTask(CKTcircuit *ckt, TSKtask *task)
{
    JOB *job;
    JOB *old=NULL;

    NG_IGNORE(ckt);

    for(job = task->jobs; job; job=job->JOBnextJob){
        if(old) job_free(old);
        old=job;
    }
    if(old) job_free(old);
    FREE(task);
    return(OK);
}
