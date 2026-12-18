/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
**********/

#include "ngspice/ngspice.h"
#include "ngspice/ifsim.h"
#include "ngspice/iferrmsg.h"
#include "ngspice/trandefs.h"
#include "ngspice/cktdefs.h"

#include "analysis.h"

/* ARGSUSED */
int 
TRANsetParm(CKTcircuit *ckt, JOB *anal, int which, IFvalue *value)
{
    TRANan *job = (TRANan *) anal;

    NG_IGNORE(ckt);

    switch(which) {

    case TRAN_TSTOP:
        if (value->rValue <= 0.0) {
	        errMsg = copy("TSTOP is invalid, must be greater than zero.");
                job->TRANfinalTime = 1.0;
	        return(E_PARMVAL);
	    }
        job->TRANfinalTime = value->rValue;
        break;
    case TRAN_TSTEP:
          if (value->rValue <= 0.0) {
           errMsg = copy( "TSTEP is invalid, must be greater than zero." );
           job->TRANstep = 1.0;
	       return(E_PARMVAL);
	    }
        job->TRANstep = value->rValue;
        break;
    case TRAN_TSTART:
        if (value->rValue >= job->TRANfinalTime) {
	        errMsg = copy("TSTART is invalid, must be less than TSTOP.");
                job->TRANinitTime = 0.0;
	        return(E_PARMVAL);
	    }
        job->TRANinitTime = value->rValue;
        break;
    case TRAN_TMAX:
        job->TRANmaxStep = value->rValue;
        break;
    case TRAN_UIC:
        if(value->iValue) {
            job->TRANmode |= MODEUIC;
        }
        break;
    case TRAN_PARAM_VEC:
        /* The pairs of a schedule of the temperature, which the reader of
           the card has checked (dot_tran()). The job keeps the vector. */
        tfree(job->TRANtempVec);
        job->TRANtempVec = value->v.vec.rVec;
        job->TRANtempPairs = value->v.numValue / 2;
        break;
    case TRAN_PARAM_STEP:
        job->TRANtempStep = value->rValue;
        break;
    case TRAN_INFOTIMES:
        /* The times of infotimes=[...], which the reader of the card has
           checked and from which it has taken those that the run does not
           reach (dot_tran()). The job keeps the vector. */
        tfree(job->TRANinfoTimes);
        job->TRANinfoTimes = value->v.vec.rVec;
        job->TRANinfoCount = value->v.numValue;
        break;
    case TRAN_INFODEVICES: {
        /* The names of infodevices=[...], as the reader of the card has
           read them (dot_tran()). The job keeps them and their vector. */
        int i;

        for (i = 0; i < job->TRANinfoDevCount; i++)
            tfree(job->TRANinfoDevs[i]);
        tfree(job->TRANinfoDevs);
        job->TRANinfoDevs = value->v.vec.sVec;
        job->TRANinfoDevCount = value->v.numValue;
        break;
    }

    default:
        return(E_BADPARM);
    }
    return(OK);
}


static IFparm TRANparms[] = {
    { "tstart",     TRAN_TSTART,    IF_SET|IF_REAL, "starting time" },
    { "tstop",      TRAN_TSTOP,     IF_SET|IF_REAL, "ending time" },
    { "tstep",      TRAN_TSTEP,     IF_SET|IF_REAL, "time step" },
    { "tmax",       TRAN_TMAX,      IF_SET|IF_REAL, "maximum time step" },
    { "uic",        TRAN_UIC,       IF_SET|IF_FLAG, "use initial conditions" },
    { "param_vec",  TRAN_PARAM_VEC, IF_SET|IF_REALVEC,
      "schedule of the temperature: pairs of a time and a temperature" },
    { "param_step", TRAN_PARAM_STEP, IF_SET|IF_REAL,
      "step of a schedule that follows the line between its pairs" },
    { "infotimes",  TRAN_INFOTIMES, IF_SET|IF_REALVEC,
      "times at which the values of the devices are kept" },
    { "infodevices", TRAN_INFODEVICES, IF_SET|IF_STRINGVEC,
      "names of the devices whose values are kept at these times" },
};

SPICEanalysis TRANinfo  = {
    { 
        "TRAN",
        "Transient analysis",

        NUMELEMS(TRANparms),
        TRANparms
    },
    sizeof(TRANan),
    TIMEDOMAIN,
    1,
    TRANsetParm,
    TRANaskQuest,
    TRANinit,
    DCtran
};
