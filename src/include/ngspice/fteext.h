/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1986 Wayne A. Christopher, U. C. Berkeley CAD Group
Modified: 1999 Paolo Nenzi - 2000 AlansFixes
**********/

/*
 * Definitions for all external symbols in FTE.
 */

#ifndef ngspice_FTEEXT_H
#define ngspice_FTEEXT_H

#include "ngspice/config.h"

/* needed to find out what the interface structures look like */
#include "ngspice/typedefs.h"
#include "ngspice/ifsim.h"
#include "ngspice/dvec.h"
#include "ngspice/plot.h"
#include "ngspice/cpdefs.h"
#include "ngspice/ftedefs.h"
#include "ngspice/fteinp.h"

/* aspice.c */

extern void ft_checkkids(void);

/* breakp.c */

extern bool ft_bpcheck(struct plot *runplot, int iteration);
extern bool ft_stepcheck(void);
extern void dbfree(struct dbcomm *db);
extern void dbfree1(struct dbcomm *db);


/* breakp2.c */

extern int ft_getSaves(struct save_info **);
extern bool ft_savenone(void);


/* circuits.c */

extern struct circ *ft_curckt;
extern struct circ *ft_circuits;
extern struct subcirc *ft_subcircuits;
extern void ft_newcirc(struct circ *ci);

/* clip.c */

extern bool clip_line(int *pX1, int *pY1, int *pX2, int *pY2, int l, int b, int r, int t);
extern bool clip_to_circle(int *x1, int *y1, int *x2, int *y2, int cx, int cy, int rad);

/* cmath1.c */

extern bool cx_degrees;
extern void *cx_mag(void *, short int , int , int *, short int *);
extern void *cx_ph(void *, short int , int , int *, short int *);
extern void *cx_cph(void *, short int , int , int *, short int *);
extern void *cx_unwrap(void *, short int , int , int *, short int *);
extern void *cx_j(void *, short int , int , int *, short int *);
extern void *cx_real(void *, short int , int , int *, short int *);
extern void *cx_imag(void *, short int , int , int *, short int *);
extern void *cx_conj(void *, short int , int , int *, short int *);
extern void *cx_pos(void *, short int , int , int *, short int *);
extern void *cx_db(void *, short int , int , int *, short int *);
extern void *cx_log10(void *, short int , int , int *, short int *);
extern void *cx_log(void *, short int , int , int *, short int *);
extern void *cx_exp(void *, short int , int , int *, short int *);
extern void *cx_sqrt(void *, short int , int , int *, short int *);
extern void *cx_sin(void *, short int , int , int *, short int *);
extern void *cx_sinh(void *, short int , int , int *, short int *);
extern void *cx_cos(void *, short int , int , int *, short int *);
extern void *cx_cosh(void *, short int , int , int *, short int *);
extern void *cx_tan(void *, short int , int , int *, short int *);
extern void *cx_tanh(void *, short int , int , int *, short int *);
extern void *cx_atan(void *, short int , int , int *, short int *);
extern void *cx_atanh(void*, short int, int, int*, short int*);
extern void *cx_floor(void *, short int , int , int *, short int *);
extern void *cx_ceil(void *, short int , int , int *, short int *);
extern void *cx_nint(void *, short int , int , int *, short int *);
extern void *cx_sortorder(void *, short int , int , int *, short int *);

/* cmath2.c */

extern void *cx_norm(void *, short int , int , int *, short int *);
extern void *cx_uminus(void *, short int , int , int *, short int *);
extern void *cx_rnd(void *, short int , int , int *, short int *);
extern void *cx_sunif(void *, short int , int , int *, short int *);
extern void *cx_sgauss(void *, short int , int , int *, short int *);
extern void *cx_poisson(void *, short int , int , int *, short int *);
extern void *cx_exponential(void *, short int , int , int *, short int *);
extern void *cx_mean(void *, short int , int , int *, short int *);
extern void *cx_stddev(void *, short int , int , int *, short int *);
extern void *cx_length(void *, short int , int , int *, short int *);
extern void *cx_vector(void *, short int , int , int *, short int *);
extern void *cx_cvector(void *, short int , int , int *, short int *);
extern void *cx_unitvec(void *, short int , int , int *, short int *);
extern void *cx_plus(void *, void *, short int , short int , int );
extern void *cx_minus(void *, void *, short int , short int , int );
extern void *cx_times(void *, void *, short int , short int , int );
extern void *cx_mod(void *, void *, short int , short int , int );
extern void *cx_max(void *, short int , int , int *, short int *);
extern void *cx_min(void *, short int , int , int *, short int *);
extern void *cx_d(void *, short int , int , int *, short int *);
extern void *cx_avg(void *, short int , int , int *, short int *);
extern void *cx_m3avg(void *, short int , int , int *, short int *);

/* cmath3.c */

extern void *cx_divide(void *, void *, short int , short int , int);
extern void *cx_comma(void *, void *, short int , short int , int);
extern void *cx_power(void *, void *, short int , short int , int);
extern void *cx_eq(void *, void *, short int , short int , int);
extern void *cx_gt(void *, void *, short int , short int , int);
extern void *cx_lt(void *, void *, short int , short int , int);
extern void *cx_ge(void *, void *, short int , short int , int);
extern void *cx_le(void *, void *, short int , short int , int);
extern void *cx_ne(void *, void *, short int , short int , int);

/* cmath4.c */

extern void *cx_and(void *, void *, short int , short int , int);
extern void *cx_or(void *, void *, short int , short int , int);
extern void *cx_not(void *, short int , int , int *, short int *);

extern void *cx_interpolate(void *, short int , int , int *, short int *, struct plot *, struct plot *, int );
extern void *cx_deriv(void *, short int , int , int *, short int *, struct plot *, struct plot *, int );
extern void *cx_integ(void *, short int , int , int *, short int *, struct plot *, struct plot *, int );
extern void *cx_group_delay(void *, short int , int , int *, short int *, struct plot *, struct plot *, int );
extern void *cx_fft(void *, short int , int , int *, short int *, struct plot *, struct plot *, int );
extern void *cx_ifft(void *, short int , int , int *, short int *, struct plot *, struct plot *, int );
extern void *cx_mtimeavg(void *, short int , int , int *, short int *, struct plot *, struct plot *, int );

/* define.c */

extern struct pnode *ft_substdef(const char *name, struct pnode *args);
extern void ft_pnode(struct pnode *pn);

/* DEVHELP*/
extern void com_devhelp(wordlist *wl);
extern void com_inventory(wordlist *wl);

/* dotcards.c */

extern bool ft_acctprint;
extern bool ft_noacctprint;
extern bool ft_noinitprint;
extern bool ft_norefprint;
extern bool ft_listprint;
extern bool ft_nopage;
extern bool ft_nomod;
extern bool ft_nodesprint;
extern bool ft_optsprint;
extern int ft_cktcoms(bool terse);
extern void ft_dotsaves(void);
extern int ft_savedotargs(void);

/* error.c */

extern void fperror(char *mess, int code);
extern void ft_sperror(int code, char *mess);
extern char ErrorMessage[];
extern void internalerror(char *);
extern void externalerror(char *);
extern bool ft_pipemode;
extern bool ft_pipeserver;   /* --pipe-server, main.c */
extern bool ft_trap_fatal;   /* a fatal error abandons the command, error.c */



/* evaluate.c */

extern struct dvec *ft_evaluate(struct pnode *node);

/* ftesopt.c */
extern struct variable *ft_getstat(struct circ *, char *);


/* graf.c */

extern bool gr_gmode;
extern bool gr_hmode;
extern double gr_xrange[2];
extern double gr_yrange[2];
extern int gr_xmargin;
extern int gr_ymargin;
extern int gr_xcenter;
extern int gr_ycenter;
extern int gr_radius;
extern bool gr_circular;

/* inp.c */

int inp_dodeck(struct card *deck, char *tt, wordlist *end, bool reuse,
                struct card *options, char *filename);
extern void inp_source(const char *file);
int inp_spsource(FILE *fp, bool comfile, char *filename, bool intfile);
extern void inp_casefix(char *string);
extern void inp_list(FILE *file, struct card *deck, struct card *extras, int type);
struct card *inp_readall(FILE *fp, const char *dir_name, const char* file_name,
        bool comfile, bool intfile, bool *expr_w_temper_p);
/* is a file being turned into cards right now?  A plot's environment does
   not answer a variable read taken inside that window, because the reads
   the reader makes are policy for the file in hand; doc/codex/issues/0061 */
extern bool inp_reading_netlist(void);
/* forget a read in progress, for the paths that leave inp_readall() by a
   longjmp rather than by returning */
extern void inp_netlist_read_reset(void);
extern FILE *inp_pathopen(const char *name, const char *mode);
extern char *search_identifier(char *str, const char *identifier, char *str_begin);
extern char *find_assignment(const char *s);
extern char *find_back_assignment(const char *s, const char *start);

/* Identifier case policy, selected by the 'casemode' control variable and
   read once per netlist read in inp_readall(). NG_CASE_FOLD is the historical
   behaviour: the reader lowercases every ordinary card in place. */
enum {
    NG_CASE_FOLD = 0,     /* R1 == r1, spelling lowercased (default) */
    NG_CASE_PRESERVE,     /* R1 == r1, spelling as first typed */
    NG_CASE_DISTINGUISH   /* R1 != r1, spelling as typed; experimental */
};
extern int inp_case_mode(void);
/* the mode in force, spelled 'fold', 'preserve' or 'distinguish'; this is what
   the read-only 'curcasemode' control variable answers. doc/codex/issues/0060 */
extern const char *inp_case_mode_name(void);
/* is the reader lowercasing the card? ask this about a language keyword */
extern bool inp_case_folding(void);
/* should two identifiers be compared byte for byte? ask this about a name the
   user chose. Not the same question as inp_case_folding() once there are
   three modes; doc/claude/decisions/0001-distinguish.md decision 3 */
extern bool inp_case_exact_ids(void);
extern bool ng_ideq(const char *a, const char *b);
/* ng_ideq() for an identifier against a pattern with * (any run of
   characters) and ? (one character) */
extern bool ng_idmatch(const char *pattern, const char *id);
/* forget the case-mode outcome the last read established, so that a
   simulator reset re-announces it; doc/codex/issues/0058 and
   doc/claude/decisions/0016-case-mode-announcement-latch.md */
extern void inp_case_announce_reset(void);

extern struct card *line_nconc(struct card *head, struct card *rest);
extern struct card *line_reverse(struct card *head);
extern void inp_mc_free(void);
extern int inp_reset(void);
extern void inp_load_recover(void);
extern void inp_load_reset(void);
struct deck_origin;
extern void inp_origin_free(struct deck_origin *origin);
extern void inp_remove_recent(void);

extern char **circarray;
extern void rem_tlist(struct pt_temper *p);

/* inpc_stb.c */

extern int inp_stb_lookup(CKTcircuit *ckt, const char *probe,
                          const char **vname, const char **reason);

/* nutinp.c */

void inp_nutsource(FILE *fp, bool comfile, char *filename);
void nutinp_dodeck(struct card *deck, char *tt, wordlist *end, bool reuse,
                   struct card *options, char *filename);
extern void nutcom_source(wordlist *wl);

/* interpolate.c */

extern bool ft_interpolate(double *data, double *ndata, double *oscale, int olen, double *nscale, int nlen, int degree);
extern bool ft_polyfit(double *xdata, double *ydata, double *result, int degree, double *scratch);
extern double ft_peval(double x, double *coeffs, int degree);
extern void ft_polyderiv(double *coeffs, int degree);

/* numparse.c */

extern bool ft_strictnumparse;
int ft_numparse(char **s, bool whole, double *p_val);

/* options.c */

extern bool ft_simdb;
extern bool ft_parsedb;
extern bool ft_evdb;
extern bool ft_vecdb;
extern bool ft_grdb;
extern bool ft_controldb;
extern bool ft_asyncdb;
extern char *ft_setkwords[];
extern struct card *inp_getopts(struct card *deck);
extern struct card *inp_getoptsc(char *line, struct card *options);
extern bool ft_ngdebug;
extern bool ft_nginfo;
extern bool ft_stricterror;
extern bool ft_spiniterror;
extern char *ft_codemodelerror;
extern bool ft_osdierror;
extern bool ft_shvecsearch;

/* parse.c */

extern struct func ft_funcs[];
extern struct func func_not;
extern struct func func_uminus;
extern struct pnode *ft_getpnames(const wordlist *wl, bool check);
/* ft_getpnames() for a caller that has another meaning for some of the
 * identifiers it is about to parse -- a formal parameter, a separator keyword.
 * probes is a NULL terminated array of those spellings; their lookup is a
 * probe, so a miss is the answer the caller asked for and is not reported as a
 * case near miss.  Every other identifier in the same expression is still a
 * resolution and still reports.  doc/codex/issues/0045,
 * doc/claude/decisions/0010-probe-category.md. */
extern struct pnode *ft_getpnames_probe(const wordlist *wl, bool check,
                                        const char * const *probes);
struct pnode *ft_getpnames_from_string(const char *sz, bool check);
extern struct pnode *alloc_pnode(void);
#define free_pnode(ptr)                         \
    do {                                        \
        free_pnode_x(ptr);                      \
        ptr = NULL;                             \
    } while(0)
extern void free_pnode_x(struct pnode *t);
extern struct pnode* ft_getpnames_quotes(wordlist* wl, bool check);
/* ft_getpnames_quotes() with ft_getpnames_probe()'s probe list. */
extern struct pnode* ft_getpnames_quotes_probe(wordlist* wl, bool check,
                                               const char * const *probes);

/* plotcurve.c */

extern int ft_findpoint(double pt, double *lims, int maxp, int minp, bool islog);
extern double *ft_minmax(struct dvec *v, bool real);
extern void ft_graf(struct dvec *v, struct dvec *xs, bool nostart);

/* rawfile.c */
extern int raw_prec;
extern void raw_write(char *name, struct plot *pl, bool app, bool binary);
extern void spar_write(char *name, struct plot *pl, double val);
extern struct plot *raw_read(char *name);

/* meas.c */
extern bool do_measure(char *what, bool chk_only);
extern bool check_autostop(char *what);

/* com_measure2.c*/
extern int measure_precision;

/* resource.c */

extern void ft_ckspace(void);

/* runlog.c: the lines "Run: ..." on the standard output,
   doc/claude/specs/run-log.md */

/* set by the variables runlog and norunlog (options.c) */
extern bool ft_runlog;
extern bool ft_norunlog;
/* main(): the command line as it was given; then, in batch mode, the
   start of the log */
extern void runlog_command_line(int argc, char **argv);
extern void runlog_batch(void);
/* server mode: no log, the standard output is the rawfile */
extern void runlog_server(void);
/* a circuit is loaded: the start of the log in the modes that print it
   only when the variable runlog is set */
extern void runlog_start(void);
/* CKTdoJob(): before and behind the function of an analysis */
extern void runlog_begin(CKTcircuit *ckt, const char *analysis, bool tran);
extern void runlog_end(CKTcircuit *ckt, int error);
/* the message of an analysis that failed has been printed: its end line,
   which runlog_end() has held back, follows */
extern void runlog_release(void);
/* a rawfile has been written and closed */
extern void runlog_rawfile(const char *name);
/* the end of the log: when the process ends, and in the 'quit' of the
   shared library, which does not end the process */
extern void runlog_finish(void);

/* outitf.c: the second plot of a transient analysis whose line has
   infotimes, see there */

extern void OUTinfoBegin(runDesc **infop, int restart);
extern void OUTinfoRow(runDesc **infop, CKTcircuit *ckt, runDesc *tran, int left);
extern void OUTinfoFree(runDesc **infop);
extern void OUTinfoGone(const struct plot *pl);

/* runcoms.c */

extern int ft_dorun(char *file);

extern bool ft_getOutReq(FILE **, struct plot **, bool *, char *, char *);

/* spice.c & nutmeg.c */

extern const bool ft_nutmeg;
extern IFsimulator *ft_sim;
extern char *ft_rawfile;
extern int main(int argc, char **argv);

/* spiceif.c & nutmegif.c */

extern bool if_tranparams(struct circ *ci, double *start, double *stop, double *step);
extern char *if_errstring(int code);
extern int if_sens_run(CKTcircuit *t, wordlist *args, INPtables *tab);
extern struct variable *(*if_getparam)(CKTcircuit *ckt, char **name, char *param, int ind, int do_model);
extern struct variable *nutif_getparam(CKTcircuit *ckt, char **name, char *param, int ind, int do_model);
extern struct variable *spif_getparam(CKTcircuit *ckt, char **name, char *param, int ind, int do_model);
extern struct variable *spif_getparam_special(CKTcircuit *ckt, char **name, char *param, int ind, int do_model);
extern void if_setndnames(char *line);
extern int if_setparam_model(CKTcircuit *ckt, char **name, char *val );
extern bool if_hasparam(CKTcircuit *ckt, char **name, char *param);
extern void if_setparam(CKTcircuit *ckt, char **name, char *param, struct dvec *val, int do_model);
extern struct variable *if_getstat(CKTcircuit *ckt, char *name);
extern int ft_find_analysis(char *name);
extern IFparm *ft_find_analysis_parm(int which, char *name);

/* typesdef.c */

extern char *ft_typabbrev(int);
extern char *ft_typenames(int);
extern char *ft_plotabbrev(char *);
extern int ft_typnum(char *);

/* vectors.c */

extern bool vec_iszero(const struct dvec *v);
extern bool vec_eq(struct dvec *v1, struct dvec *v2);
/* TRUE if any of these vectors was read from a file, so that a plot derived
 * from them can say so too.  doc/codex/issues/0070. */
extern bool vec_fromfile(struct dvec *v, int n);
/* The frontend's one answer to "are these two vector names the same name?":
 * cieq() under fold and preserve, exact under distinguish.  It is findvec()'s
 * rule, and every name matcher outside the lookup table shares it.
 * doc/codex/issues/0032, doc/claude/decisions/0001-distinguish.md decision 3. */
extern bool vec_name_eq(const char *v_name, const char *typed);
/* TRUE when a word is one of the wildcards findvec() intercepts before it
 * looks a name up at all: all, allv, alli, ally, alle.  Asked by
 * ft_evaluate(), which must not copy such a word over the name of the one
 * vector it matched.  doc/codex/issues/0064. */
extern bool vec_is_all_wildcard(const char *word);
extern int plot_num;
extern struct dvec *vec_fromplot(char *word, struct plot *plot);
extern struct dvec *vec_copy(struct dvec *v);
extern struct dvec *vec_get(const char *word);
/* vec_get() for a caller whose lookup is allowed to miss -- it is defining the
 * name rather than resolving it, or it is probing to find out what kind of
 * token the word is -- so the case near-miss report is suppressed and nothing
 * else is.  doc/codex/issues/0034, doc/codex/issues/0044,
 * doc/codex/issues/0045, doc/claude/decisions/0001-distinguish.md decision 2
 * and doc/claude/decisions/0010-probe-category.md. */
extern struct dvec *vec_get_quiet(const char *word);
extern struct dvec *vec_mkfamily(struct dvec *v);
extern struct plot *plot_cur;
extern struct plot *plot_alloc(char *name);
extern struct plot *plot_list;
extern int plotl_changed;
extern void plot_add(struct plot *pl);
#define vec_free(ptr)                           \
    do {                                        \
        vec_free_x(ptr);                        \
        ptr = NULL;                             \
    } while(0)
extern void vec_free_x(struct dvec *v);
extern void vec_gc(void);
extern void ft_loadfile(char *file);
extern void vec_new(struct dvec *d);
extern void plot_docoms(wordlist *wl);
extern void vec_remove(const char *name, bool report_case_miss);
extern void plot_setcur(const char *name);
extern struct plot *get_plot(const char *name);
extern void plot_new(struct plot *pl);
extern char *vec_basename(struct dvec *v);
extern void vec_transpose(struct dvec *v);
extern struct dvec* copycut(struct dvec* ov, struct dvec* newscalevec, int istart, int istop);

/* main.c */
extern bool ft_intrpt;
extern bool ft_setflag;


#endif
