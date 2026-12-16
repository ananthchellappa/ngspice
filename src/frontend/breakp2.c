/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Wayne A. Christopher, U. C. Berkeley CAD Group
**********/

/*
 * Code to deal with breakpoints and tracing.
 */

#include "ngspice/ngspice.h"
#include "ngspice/cpdefs.h"
#include "ngspice/ftedefs.h"
#include "ngspice/dvec.h"
#include "ngspice/ftedebug.h"
#include "breakp2.h"


/* global linked list to store .save data and breakpoint data */
struct dbcomm *dbs = NULL;      /* export for iplot */

/* used in breakp.c and breakp2.c */
int debugnumber = 1;

static char *copynode(char* s);


/* Analyse the data given by the .save card or 'save' command.
   Store the data in the global dbs struct.
*/

/* Save a vector. */

void
com_save(wordlist *wl)
{
    settrace(wl, VF_ACCUM, NULL);
}


/* Save a vector with the analysis type given (name). */
void
com_save2(wordlist *wl, char *name)
{
    settrace(wl, VF_ACCUM, name);
}


void
settrace(wordlist *wl, int what, char *name)
{
    struct dbcomm *d, *last, *dbcheck, **dpp;


    if (!ft_curckt) {
        fprintf(cp_err, "Error: no circuit loaded\n");
        return;
    }

    /* Find last entry for list extension. */

    last = NULL;
    if (what == VF_ACCUM) {
        /* Also remove any remaining "save none". */

        for (dpp = &dbs; *dpp; ) {
            dbcheck = *dpp;
            if (dbcheck->db_type == DB_SAVENONE) {
                *dpp = dbcheck->db_next;
                ft_curckt->ci_dbs = dbs;
                dbfree1(dbcheck);
            } else {
                last = dbcheck;
                dpp = &dbcheck->db_next;
            }
        }
    } else if (dbs) {
        for (last = dbs; last->db_next; last = last->db_next)
            ;
    }

    for (; wl; wl = wl->wl_next) {
        char *s = cp_unquote(wl->wl_word);
        char *db_nodename1 = NULL;
        char  db_type = 0;
        /* Only the bare word is the keyword: v(none) names a node. */
        bool  keyword_none = what == VF_ACCUM && eqc(s, "none");

        if (eqc(s, "all") || eqc(s, "nosub")) {
            switch (what) {
            case VF_PRINT:
                db_type = DB_TRACEALL;
                tfree(s);
                break;
            case VF_ACCUM:
                db_nodename1 = s;
                db_type = DB_SAVE;
                break;
            }
        } else {
            switch (what) {
            case VF_PRINT:
                db_type = DB_TRACENODE;
                break;
            case VF_ACCUM:
                db_type = DB_SAVE;
                break;
            }

            /* v(2) --> 2, i(vds) --> vds#branch */

            if (s) {
                db_nodename1 = copynode(s);
                if (db_nodename1 != s)
                    tfree(s);
            }
            if (!db_nodename1)  /* skip on error */
                continue;
        }

        if (db_type == DB_SAVE) {
            if (keyword_none) {
                /* "save none" purges the list of saves. */

                last = NULL;
                for (dpp = &dbs; *dpp; ) {
                    dbcheck = *dpp;
                    if (dbcheck->db_type == DB_SAVE) {
                        *dpp = dbcheck->db_next;
                        dbfree1(dbcheck);
                        continue;
                    } else {
                        last = dbcheck;
                        dpp = &dbcheck->db_next;
                    }
                }
                ft_curckt->ci_dbs = dbs;
                if (wl->wl_next) {
                    // More to come, forget this.

                    tfree(db_nodename1);
                    continue;
                }
                db_type = DB_SAVENONE;
            } else {
                /* Ignore duplicates, except for the token "all": each
                 * analysis of a deck may ask for its own (.print pz all). */

                for (dbcheck = dbs; dbcheck; dbcheck = dbcheck->db_next) {
                    if (dbcheck->db_type == DB_SAVE &&
                        eq(dbcheck->db_nodename1, db_nodename1) &&
                        !eqc("all", db_nodename1)) {
                        tfree(db_nodename1);
                        break;
                    }
                }
                if (dbcheck)
                    continue;
            }
        }

        d = TMALLOC(struct dbcomm, 1);
        d->db_analysis = name;
        d->db_type = db_type;
        d->db_nodename1 = db_nodename1;
        d->db_number = debugnumber++;

        if (last)
            last->db_next = d;
        else
            ft_curckt->ci_dbs = dbs = d;
        last = d;
    }
}


/* retrieve the save nodes from dbs into an array */
int
ft_getSaves(struct save_info **savesp)
/* global variable: dbs */
{
    struct dbcomm *d;
    int count = 0, i = 0;
    struct save_info *array;

    for (d = dbs; d; d = d->db_next)
        if (d->db_type == DB_SAVE)
            count++;

    if (!count)
        return (0);

    *savesp = array = TMALLOC(struct save_info, count);

    for (d = dbs; d; d = d->db_next)
        if (d->db_type == DB_SAVE) {
            if (d->db_analysis)
                array[i].analysis = copy(d->db_analysis);
            else
                array[i].analysis = NULL;
            array[i++].name = copy(d->db_nodename1);
        }

    return (count);
}


/* Was the last word on the list of saves the keyword "none"? */
bool
ft_savenone(void)
/* global variable: dbs */
{
    struct dbcomm *d;

    for (d = dbs; d; d = d->db_next)
        if (d->db_type == DB_SAVENONE)
            return TRUE;

    return FALSE;
}


/* The name of an unknown that has parentheses of its own, in a word of a
 * save. The current of a branch of a Verilog-A module is such an unknown:
 * n1#flow(br), or n1#flow(a,b) for a branch without a name. What tells the
 * name from a function around a name, as v(out), i(vdd) or vdb(out) are, is
 * the '#' before its parenthesis: no function has one. The functions that
 * may stand around the name are taken off, v(n1#flow(br)) being how a raw
 * file writes it. Returns a copy of the name, or NULL if the word holds no
 * such name or does not close its parenthesis.
 */

char *
save_name_with_parens(const char *word)
{
    const char *seg = word; /* the text before the next '(' begins here */
    const char *p, *e;
    int depth;

    for (p = word; *p; p++) {
        if (*p == '(') {
            if (memchr(seg, '#', (size_t) (p - seg))) {
                depth = 0;
                for (e = p; *e; e++) {
                    if (*e == '(')
                        depth++;
                    else if (*e == ')' && --depth == 0)
                        return copy_substring(seg, e + 1);
                }
                return NULL;
            }
            seg = p + 1;
        }
        else if (*p == ',' || *p == ')') {
            seg = p + 1;
        }
    }

    return NULL;
}


/* v(2) --> 2, i(vds) --> vds#branch, 3 --> 3, @mn1[vth0] --> @mn1[vth0],
 * n1#flow(br) --> n1#flow(br), v(n1#flow(br)) --> n1#flow(br)
 *   derived from wordlist *gettoks(char *s)
 */

static char*
copynode(char *s)
{
    char *l, *r;
    char *ret = NULL;

    l = strrchr(s, '(');
    if (!l)
        return s;
    if (!strchr(l, ')')) {
        fprintf(cp_err, "Warning: Missing ')' in %s\n  Not saved!\n", s);
        return NULL;
    }
    s = stripWhiteSpacesInsideParens(s);
    ret = save_name_with_parens(s);
    if (ret) {
        free(s);    // Not the original!
        return ret;
    }
    l = strrchr(s, '(');
    r = strchr(s, ')');

    *r = '\0';
    if (*(l - 1) == 'i' || *(l - 1) == 'I')
        ret = tprintf("%s#branch", l + 1);
    else
        ret = copy(l + 1);
    free(s);    // Not the original!
    return ret;
}
