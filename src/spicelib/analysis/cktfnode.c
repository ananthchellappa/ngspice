/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
**********/
/*
 */

    /* CKTfndNode
     *  find the given node given its name and return the node pointer
     */

#include "ngspice/ngspice.h"
#include "ngspice/ifsim.h"
#include "ngspice/iferrmsg.h"
#include "ngspice/sperror.h"
#include "ngspice/cktdefs.h"



/* ARGSUSED */
int
CKTfndNode(CKTcircuit *ckt, CKTnode **node, IFuid name)
{
    CKTnode *here;

    for (here = ckt->CKTnodes; here; here = here->next)  {
        if(here->name == name) {
            if(node) *node = here;
            return(OK);
        }
    }
    return(E_NOTFOUND);
}


/* CKTnamedNode
 *  An analysis was given 'node' by name, on its card or on its command,
 *  and asks, when the circuit is set up, whether there is such a node.
 *  The parser makes a node for a name that it does not find: that may be
 *  the name of a net inside an instance, which the instance has taken for
 *  its net by now (CKTmkVolt()), or the name of nothing, a node that has
 *  no connection and stays at 0. An analysis of that one has no result:
 *  it ends here, with a message that names it and the node.
 */

int
CKTnamedNode(CKTnode *node, const char *analysis)
{
    if (node && node->refOnly && !node->instNet) {
        errMsg = tprintf("%s: no node named '%s': no card connects "
                         "anything to it, and no instance has a net of "
                         "that name", analysis, node->name);
        return(E_NOTFOUND);
    }
    return(OK);
}
