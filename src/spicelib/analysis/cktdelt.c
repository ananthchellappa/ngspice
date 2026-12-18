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

#include "analysis.h"

extern SPICEanalysis *analInfo[];

/* A job, with what it holds beside itself: a transient analysis has the
 * pairs of its schedule of the temperature and the times of infotimes. */
static void
job_free(JOB *job)
{
    if (analInfo[job->JOBtype]->an_func == DCtran) {
        tfree(((TRANan *) job)->TRANtempVec);
        tfree(((TRANan *) job)->TRANinfoTimes);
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
