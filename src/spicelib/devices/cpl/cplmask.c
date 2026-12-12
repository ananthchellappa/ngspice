/**********
Copyright 1992 Regents of the University of California.  All rights
reserved.
Author: 2004 Paolo Nenzi
**********/


#include "ngspice/ngspice.h"
#include "ngspice/const.h"
#include "ngspice/ifsim.h"
#include "ngspice/cktdefs.h"
#include "ngspice/devdefs.h"
#include "cpldefs.h"
#include "ngspice/sperror.h"
#include "ngspice/suffix.h"

/* An array of the model for the one who asks: a vector of its own, which
 * the one who asked frees (parmtolist() in spiceif.c, free_if_vec() in
 * device.c). The array itself is the model's. */
static void
ask_vector(IFvalue *value, const double *vec, int n)
{
    if (!vec || n < 0)
        n = 0;
    value->v.numValue = n;
    value->v.vec.rVec = n ? TMALLOC(double, n) : NULL;
    if (n)
        memcpy(value->v.vec.rVec, vec, (size_t) n * sizeof(double));
}

/*ARGSUSED*/
int
CPLmAsk(CKTcircuit *ckt, GENmodel *inModel, int which, IFvalue *value)
{
    CPLmodel *model = (CPLmodel *)inModel;

    NG_IGNORE(ckt);

    switch(which) {
        case CPL_R:
            ask_vector(value, model->Rm, model->Rm_counter);
            return(OK);
        case CPL_L:
            ask_vector(value, model->Lm, model->Lm_counter);
            return(OK);
        case CPL_G:
            ask_vector(value, model->Gm, model->Gm_counter);
            return(OK);
        case CPL_C:
            ask_vector(value, model->Cm, model->Cm_counter);
            return(OK);
        case CPL_length:
            value->rValue = model->length;
            return(OK);
	case CPL_MOD_R:
            /* No op */
	    return(OK);
        default:
            return(E_BADPARM);
    }
     /* NOTREACHED */ 
}
