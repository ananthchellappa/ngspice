/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
**********/

/* CKTmkVolt
 *  make the given name a 'node' of type voltage in the 
 * specified circuit
 */

#include "ngspice/ngspice.h"
#include "ngspice/ifsim.h"
#include "ngspice/sperror.h"
#include "ngspice/cktdefs.h"



/* ARGSUSED */
int
CKTmkVolt(CKTcircuit *ckt, CKTnode **node, IFuid basename, char *suffix)
{
    IFuid uid;
    int error;
    CKTnode *mynode;
    CKTnode *checknode;

    error = CKTmkNode(ckt,&mynode);
    if(error) return(error);
    checknode = mynode;
    error = SPfrontEnd->IFnewUid (ckt, &uid, basename, suffix, UID_SIGNAL, &checknode);
    if(error) {
        FREE(mynode);
        if(node) *node = checknode;
        return(error);
    }
    if(checknode != mynode && checknode->refOnly) {
        /* A card or a command has named this net before the instance made
         * it, and the parser, which found no node of that name, made one.
         * The net is that node: a second node of the name would leave the
         * first with nothing connected to it, and what named the net would
         * work on that one. It is a node of the netlist, which stays when
         * the circuit is taken down (CKTdltNNum()) and is found here again
         * at the next set-up. */
        FREE(mynode);
        checknode->type = SP_VOLTAGE;
        checknode->instNet = 1;
        if(node) *node = checknode;
        return(OK);
    }
    mynode->name = uid;
    mynode->type = SP_VOLTAGE;
    if(node) *node = mynode;
    error = CKTlinkEq(ckt,mynode);
    return(error);
}
