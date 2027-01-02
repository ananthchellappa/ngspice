/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Wayne A. Christopher
**********/

/*
  For dealing with spice input decks and command scripts

  Central function is inp_readall()
*/

/* Note: Must include shlwapi.h before ngspice header defining bool due
 * to conflict */
#include <stdio.h>

#ifdef _WIN32
#include <shlwapi.h> /* for definition of PathIsRelativeA() */
#pragma comment(lib, "Shlwapi.lib")
#endif

#include "ngspice/ngspice.h"

#include "ngspice/compatmode.h"
#include "ngspice/cpdefs.h"
#include "ngspice/dstring.h"
#include "ngspice/dvec.h"
#include "ngspice/ftedefs.h"
#include "ngspice/fteext.h"
#include "ngspice/fteinp.h"
#include "numparam/general.h"
#include "numparam/numparam.h"  /* MARKER */

#include "com_set.h"
#include "encodedet.h"

#include <limits.h>
#include <stdlib.h>

#include <sys/stat.h>
#include <sys/types.h>

#if !defined(__MINGW32__) && !defined(_MSC_VER)
#include <unistd.h>
#endif

#include "../misc/util.h" /* ngdirname() */
#include "inpcom.h"
#include "ngspice/stringskip.h"
#include "ngspice/stringutil.h"
#include "ngspice/wordlist.h"
#include "subckt.h"
#include "variable.h"

#include "inpcompat.h"

#ifdef XSPICE
/* gtri - add - 12/12/90 - wbk - include new stuff */
#include "ngspice/enh.h"
#include "ngspice/ipctiein.h"
/* gtri - end - 12/12/90 */
#endif

/* SJB - Uncomment this line for debug tracing */
/*#define TRACE*/

/* globals -- wanted to avoid complicating inp_readall interface */
#define N_LIBRARIES       1000
#define N_PARAMS          1000
#define N_SUBCKT_W_PARAMS 4000

#define NPARAMS 10000
#define FCN_PARAMS 1000

#define DEPENDSON 200

#define VALIDCHARS "!$%_#?@.[]&"

static struct library {
    char *realpath;
    char *habitat;
    char *section;
    struct card *deck;
} libraries[N_LIBRARIES];

static int num_libraries;

struct names {
    char *names[N_SUBCKT_W_PARAMS];
    int num_names;
};

struct function_env
{
    struct function_env *up;

    struct function {
        struct function *next;
        char *name;
        char *body;
        char *params[N_PARAMS];
        int num_parameters;
        const char *accept;
    } *functions;
};

struct func_temper
{
    char *funcname;
    int subckt_depth;
    int subckt_count;
    struct func_temper *next;
};

extern void line_free_x(struct card *deck, bool recurse);

/* Collect information for dynamic allocation of numparam arrays */
/* number of lines in input deck */
int dynmaxline; /* inpcom.c 1529 */
/* number of lines in deck after expansion */
int dynMaxckt = 0; /* subckt.c 307 */
/* number of parameter substitutions */
long dynsubst; /* spicenum.c 221 */

wordlist* sourceinfo = NULL;

static bool has_if = FALSE; /* if we have an .if ... .endif pair */

static char *readline(FILE *fd, FileEncoding encoding);
int get_number_terminals(char *c);
static void inp_stripcomments_deck(struct card *deck, bool cs);
static void inp_stripcomments_line(char *s, bool cs, bool inc);
static void inp_fix_for_numparam(
        struct names *subckt_w_params, struct card *deck);
static void inp_remove_excess_ws(struct card *deck);
static void expand_section_references(struct card *deck,
        const char *dir_name);
static void inp_grab_func(struct function_env *, struct card *deck);
static void inp_fix_inst_calls_for_numparam(
        struct names *subckt_w_params, struct card *deck);
static void inp_expand_macros_in_func(struct function_env *);
static struct card *inp_expand_macros_in_deck(
        struct function_env *, struct card *deck);
static void inp_fix_param_values(struct card *deck);
static void inp_reorder_params(
        struct names *subckt_w_params, struct card *list_head);
static int inp_split_multi_param_lines(struct card *deck, int line_number);
static void inp_sort_params(struct card *param_cards,
        struct card *card_bf_start, struct card *s_c, struct card *e_c);
static void inp_compat(struct card *deck);
static void inp_bsource_compat(struct card *deck);
static bool inp_temper_compat(struct card *card);
static void inp_meas_current(struct card *card);
static void inp_meas_control(struct card *card);
static void inp_dot_if(struct card *deck);
static char *inp_modify_exp(char *expression);
static struct func_temper *inp_new_func(char *funcname, char *funcbody,
        struct card *card, int *sub_count, int subckt_depth);
static void inp_delete_funcs(struct func_temper *funcs);

static bool chk_for_line_continuation(char *line);
void comment_out_unused_subckt_models(struct card *start_card);
static char inp_get_elem_ident(char *type);
static void rem_mfg_from_models(struct card *start_card);
static void inp_fix_macro_param_func_paren_io(struct card *begin_card);
static void inp_fix_gnd_name(struct card *deck);
static void inp_chk_for_e_source_to_xspice(struct card *deck, int *line_number);
static void inp_add_control_section(struct card *deck, int *line_number);
static char *get_quoted_token(char *string, char **token);
static void replace_token(char *string, char *token, int where, int total);
static void inp_add_series_resistor(struct card *deck);
static void subckt_params_to_param(struct card *deck);
static void inp_fix_temper_in_param(struct card *deck);
static void inp_fix_agauss_in_param(struct card *deck, char *fcn);
static int inp_vdmos_model(struct card *deck);
static void inp_check_syntax(struct card *deck);

static char *inp_spawn_brace(char *s);

static char *inp_pathresolve_at(const char *name, const char *dir);

struct nscope *inp_add_levels(struct card *deck);
static struct card_assoc *find_subckt(struct nscope *scope, const char *name);
void inp_rem_levels(struct nscope *root);
void inp_rem_unused_models(struct nscope *root, struct card *deck);
static struct modellist *inp_find_model(
        struct nscope *scope, const char *name);
static int inp_collect_models(struct card *deck);
static void inp_chk_model_type(struct card *card, char *model_type);
void inp_chk_model_types(struct card *deck);
static void inp_free_models(struct nscope *level);
static bool behav_r_models_wanted(struct card *deck);
static char *behav_r_model_token(const char *rest, const char *line);
static char *behav_r_model_args(struct card *card, const char *rname,
        const char *mname, const char *rest, char *equation,
        char **noise_args);

void tprint(struct card *deck);
static char* libprint(struct card* t, const char *dir);

static void inp_repair_dc_ps(struct card* oldcard);
static void inp_get_w_l_x(struct card* oldcard);

static char* eval_m(char* line, char* tline);
static char* eval_tc(char* line, char* tline);
static char* eval_mvalue(char* line, char* tline);

extern void inp_probe(struct card* card);
#ifndef EXT_ASC
static void utf8_syntax_check(struct card *deck);
#endif

int add_to_sourcepath(const char* filepath, const char* path);

#if defined(_WIN32)
static char* get_windows_canonical_path(const char* input_path);
#endif

struct inp_read_t {
    struct card *cc;
    int line_number;
};

static struct inp_read_t inp_read( FILE *fp, int call_depth, const char *dir_name,
    const char* file_name, const char *lib_section, bool comfile, bool intfile,
    FileEncoding enc);


#ifdef XSPICE
static int inp_poly_2g6_compat(struct card* deck);
#else
static void inp_poly_err(struct card *deck);
#endif

#if defined(CIDER) || defined(XSPICE)
static char *keep_case_of_cider_param(char *buffer)
{
    int numq = 0, keep_case = 0;
    char *s = 0;
    /* Retain the case of strings enclosed in double quotes for
       output rootfile and doping infile params within Cider .model
       statements. Also for the ic.file filename param in an element
       instantiation statement.
       No nested double quotes.
    */
    for (s = buffer; *s && (*s != '\n'); s++) {
        if (*s == '\"') {
            numq++; 
        }
    }
    if (numq == 2) {
        /* One pair of double quotes */
        for (s = buffer; *s && (*s != '\n'); s++) {
            if (*s == '\"') {
                keep_case = (keep_case == 0 ? 1 : 0); 
            }
            if (!keep_case) {
                *s = tolower_c(*s);
            }
        }
    } else {
        for (s = buffer; *s && (*s != '\n'); s++) {
            *s = tolower_c(*s);
        }
    }
    return s;
}

static char* make_lower_case_copy(char* inbuf)
{
    char* s = NULL;
    char* rets = NULL;
    size_t lenb = 0;

    if (!inbuf) {
        return NULL;
    }
    lenb = strlen(inbuf);
    if (lenb < 1) {
        return NULL;
    }
    rets = dup_string(inbuf, lenb);
    if (!rets) {
        return NULL;
    }
    for (s = rets; *s; s++) {
        *s = tolower_c(*s);
    }
    return rets;
}
#endif

#ifdef CIDER
static int is_comment_or_blank(char *buffer)
{
    /* Assume line buffers have initial whitespace removed */
    switch (buffer[0]) {
        case '*':
        case '$':
        case '#':
        case '\n':
        case '\0':
            return 1;
        default:
            return 0;
    }
}

static int turn_off_case_retention(char *buffer)
{
    if (!buffer) {
        return 1;
    }
    if (buffer[0] == '.') {
        if (ciprefix(".model", buffer)) {
            return 0;
        } else {
            return 1;
        }
    } else if (is_comment_or_blank(buffer)) {
        return 0;
    } else if (buffer[0] == '+') {
        return 0;
    } else {
        return 1;
    }
}

static int ignore_line(char *buf)
{
    /* Can the line in buf be ignored for ic.file checking?
       Expect to examine only diode, mos, bipolar instance lines.
       If the ic.file param is on a continuation line, it will be missed.
       This should be rare.
    */
    if (!buf) {
        return 1;
    }
    if (buf[0] == '.') {
        return 1;
    }
    if (is_comment_or_blank(buf)) {
        return 1;
    }
    /* Interpreter d.., q.., m.. */
    switch (buf[0]) {
        case 'D':
        case 'd':
            if (ciprefix("dc", buf)
             || ciprefix("dowhile", buf) || ciprefix("define", buf)
             || ciprefix("deftype", buf) || ciprefix("delete", buf)
             || ciprefix("destroy", buf) || ciprefix("devhelp", buf)
             || ciprefix("diff", buf)    || ciprefix("display", buf)
            ) {
                return 1;
            } else {
                return 0;
            }
            break;
        case 'M':
        case 'm':
            if (ciprefix("mc_source", buf)  || ciprefix("meas", buf)
             || ciprefix("mdump", buf)      || ciprefix("mrdump", buf)
            ) {
                return 1;
            } else {
                return 0;
            }
            break;
        case 'Q':
        case 'q':
            if (ciprefix("quit", buf)) {
                return 1;
            } else {
                return 0;
            }
            break;
        default:
            break;
    }
    return 1;
}

static int line_contains_icfile(char *buf)
{
    /* Find "ic.file" in a lower cased copy of buf. */
    char str[] = "ic.file";
    char *s = NULL;

    if (ignore_line(buf)) {
        return 0;
    }
    /* make_lower_case_copy checks its input string */
    s = make_lower_case_copy(buf);
    if (!s) {
        return 0;
    }
    if (cistrstr(s, str)) {
        tfree(s);
        return 1;
    } else {
        tfree(s);
        return 0;
    }
}

static int is_cider_model(char *buf)
{
    /* Expect numos, numd, nbjt to be on the same line as the .model.
       Otherwise it will be missed if on a continuation line.
       This should be rare.
    */
    char *s;
    if (!ciprefix(".model", buf)) {
        return 0;
    }
    s = make_lower_case_copy(buf);
    if (!s) return 0;
    if (cistrstr(s, "numos") || cistrstr(s, "numd") || cistrstr(s, "nbjt")) {
        tfree(s);
        return 1;
    } else {
        tfree(s);
        return 0;
    }
}
#endif
#ifdef XSPICE
static int is_xspice_model(char* buf)
{
    /* Expect filesource, table2d, table3d, d_state, d_source, d_process, d_cosim
       to be on the same line as the .model.
       Otherwise it will be missed if on a continuation line.
       This should be rare.
    */
    char* s;
    if (!ciprefix(".model", buf)) {
        return 0;
    }
    s = make_lower_case_copy(buf);
    if (!s) return 0;
    if (cistrstr(s, "filesource") || cistrstr(s, "table2d") || cistrstr(s, "table3d") || 
        cistrstr(s, "d_state") || cistrstr(s, "d_source") || cistrstr(s, "d_process") || cistrstr(s, "d_cosim")) {
        tfree(s);
        return 1;
    }
    else {
        tfree(s);
        return 0;
    }
}
#endif

/* Insert a new card, just behind the given card.
 * The new card takes ownership of the memory pointed to by "line".
 */

struct card *insert_new_line(
        struct card *card, char *line, int linenum, int linenum_orig, char *lineinfo)
{
    struct card *x = TMALLOC(struct card, 1);

    x->nextcard = card ? card->nextcard : NULL;
    x->error = NULL;
    x->actualLine = NULL;
    x->line = line;
    x->linenum = linenum;
    x->linenum_orig = linenum_orig;
    x->level = card ? card->level : NULL;
    x->linesource = lineinfo;
    x->line_case = NULL;
    x->compmod = 0;

    if (card)
        card->nextcard = x;

    return x;
}


/* insert new_card, just behind the given card */
static struct card *insert_deck(struct card *card, struct card *new_card)
{
    if (card) {
        new_card->nextcard = card->nextcard;
        card->nextcard = new_card;
    }
    else {
        new_card->nextcard = NULL;
    }
    return new_card;
}


static struct library *new_lib(void)
{
    if (num_libraries >= N_LIBRARIES) {
        fprintf(stderr, "ERROR, number of libraries > %d, N_LIBRARIES overflow\n", N_LIBRARIES);
        controlled_exit(EXIT_FAILURE);
    }

    return &libraries[num_libraries++];
}


static void delete_libs(void)
{
    int i;

    for (i = 0; i < num_libraries; i++) {
        tfree(libraries[i].realpath);
        tfree(libraries[i].habitat);
        tfree(libraries[i].section);
        line_free_x(libraries[i].deck, TRUE);
    }
}


static struct library *find_lib(char *name, const char *section)
{
    int i;

    for (i = 0; i < num_libraries; i++)
        if (cieq(libraries[i].realpath, name) &&
                /* case-lint: neither - a section name folds in every case mode, see is_section_definition() */
                cieq(libraries[i].section, section))
            return &libraries[i];

    return NULL;
}


/* TRUE if line is a library section definition `.lib <section-name>',
   with any section name if name is NULL */
static bool is_section_definition(char *line, const char *name)
{
    char *s, *t, *y;
    char keep_char;
    bool found;

    if (!ciprefix(".lib", line))
        return FALSE;

    s = skip_non_ws(line);
    while (isspace_c(*s) || isquote(*s))
        s++;
    for (t = s; *t && !isspace_c(*t) && !isquote(*t); t++)
        ;
    y = t;
    while (isspace_c(*y) || isquote(*y))
        y++;

    if (*y)
        return FALSE;
    if (!name)
        return TRUE;

    keep_char = *t;
    *t = '\0';
    found = (strcasecmp(name, s) == 0);
    *t = keep_char;

    return found;
}


static struct card *find_section_definition(struct card *c, char *name)
{
    for (; c; c = c->nextcard)
        if (is_section_definition(c->line, name))
            return c;

    return NULL;
}

/* The option card that is being read, for a deck that is not lower cased
   (casemode preserve and distinguish).  One deck is one stream of lines,
   also where a file includes another one, so the nested reads share it. */
enum { OPT_CARD_NONE, OPT_CARD_FULL, OPT_CARD_SHORT };

static struct {
    int kind;       /* FULL: .option, .options; SHORT: .opt, .opti, .optio */
    int depth;      /* braces that are open */
    char quote;     /* the quote that is open, or '\0' */
    bool value;     /* SHORT: behind a `=', in or in front of the value */
    bool started;   /* SHORT: the value has begun */
    char close;     /* SHORT: the value began with [ or <, and ends at this */
    int parens;     /* SHORT: parentheses that are open in the value */
} opt_card;


/* Is this line part of an option card?  A line that starts with `.opt'
   opens an option card.  A `+' line, or a line behind a line that ended
   in `\\', continues the card that is open.  A comment line or an empty
   line leaves it open, any other line ends it.  *text is where the text
   of the card begins on the line. */
static bool opt_card_line(char *line, bool continued, char **text)
{
    char *s = skip_ws(line);

    *text = s;

    if (continued)
        return opt_card.kind != OPT_CARD_NONE;

    if (ciprefix(".opt", s)) {
        /* inp_fix_param_values() leaves the values of `.option' alone
           and puts braces around those of a shorter form, which makes
           them expressions */
        opt_card.kind = ciprefix(".option", s) ? OPT_CARD_FULL : OPT_CARD_SHORT;
        opt_card.depth = 0;
        opt_card.quote = '\0';
        opt_card.value = opt_card.started = FALSE;
        opt_card.close = '\0';
        opt_card.parens = 0;
        return TRUE;
    }

    if (*s == '+') {
        *text = s + 1;
        return opt_card.kind != OPT_CARD_NONE;
    }

    if (*s == '*' || *s == '#' || *s == '$' || *s == ';' || *s == '\0' ||
            (s[0] == '/' && s[1] == '/'))
        return FALSE;

    opt_card.kind = OPT_CARD_NONE;
    return FALSE;
}


/* Lower case a line of the option card that is open, except what stands
   between quotes and between braces: a file name, and an expression with
   the deck's own names.  An expression, in braces or in single quotes,
   may go on over the end of a line.  On a card of the short form a value
   is an expression as well, with or without braces, and only the names of
   the options are lower cased; a value ends where inp_fix_param_values()
   will end it: at the bracket that closes one that began with [ or <,
   else at a blank outside parentheses.  An end-of-line comment is no part
   of the card: the test is that of inp_stripcomments_line(), which takes
   it off later. */
static void fold_option_line(char *s)
{
    char *start = s;

    /* a value that nothing holds open does not go on behind the end of a
       line, nor does a string */
    if (opt_card.value && opt_card.started && !opt_card.close &&
            opt_card.parens <= 0)
        opt_card.value = FALSE;
    if (opt_card.quote == '"')
        opt_card.quote = '\0';

    for (; *s && *s != '\n'; s++) {
        if (opt_card.quote) {
            if (*s == opt_card.quote)
                opt_card.quote = '\0';
            continue;
        }
        if (*s == '"' || *s == '\'') {
            opt_card.quote = *s;
            opt_card.started = TRUE;
            continue;
        }
        if (*s == ';' || (s[0] == '/' && s[1] == '/') ||
                (*s == '$' && !newcompat.ps && s > start &&
                 (s[-1] == ' ' || s[-1] == ',' || s[-1] == '\t')))
            break;
        if (*s == '{') {
            opt_card.depth++;
            opt_card.started = TRUE;
            continue;
        }
        if (*s == '}') {
            if (opt_card.depth > 0)
                opt_card.depth--;
            continue;
        }
        if (opt_card.depth > 0)
            continue;
        if (opt_card.kind == OPT_CARD_SHORT) {
            if (!opt_card.value) {
                if (*s == '=') {
                    opt_card.value = TRUE;
                    opt_card.started = FALSE;
                    opt_card.close = '\0';
                    opt_card.parens = 0;
                    continue;
                }
            }
            else {
                if (!opt_card.started) {
                    if (isspace_c(*s))
                        continue;
                    opt_card.started = TRUE;
                    if (*s == '[')
                        opt_card.close = ']';
                    else if (*s == '<')
                        opt_card.close = '>';
                }
                if (opt_card.close) {
                    if (*s == opt_card.close)
                        opt_card.value = FALSE;
                }
                else if (*s == '(')
                    opt_card.parens++;
                else if (*s == ')')
                    opt_card.parens--;
                else if (isspace_c(*s) && opt_card.parens <= 0)
                    opt_card.value = FALSE;
                continue;
            }
        }
        *s = tolower_c(*s);
    }
}


/* inp_read() takes the end-of-line comments off what it has read from the
   second card on: the first card is the title in the file ngspice was
   given.  The first line of a library is a line like any other, and the
   library is searched for its sections before the strip of the file that
   refers to it gets to its cards.  So take the comment off here, or
   `.lib <name> $ comment' on the first line of a library opens no
   section. */
static void strip_first_card_of_lib(struct card *deck)
{
    if (deck)
        inp_stripcomments_line(deck->line, FALSE, FALSE);
}


static struct library *read_a_lib(const char *y, const char *section, const char *dir_name)
{
    char *yy, *y_resolved;

    struct library *lib;

    y_resolved = inp_pathresolve_at(y, dir_name);

    if (!y_resolved) {
        fprintf(cp_err, "Error: Could not find library file %s\n", y);
        return NULL;
    }

#if defined(_WIN32)
    yy = _fullpath(NULL, y_resolved, 0);
#else
    yy = realpath(y_resolved, NULL);
#endif

    if (!yy) {
        fprintf(cp_err, "Error: Could not `realpath' library file %s\n", y);
        controlled_exit(EXIT_FAILURE);
    }

    lib = find_lib(yy, section);

    if (!lib) {

        FILE *newfp = fopen(y_resolved, "r");

        if (!newfp) {
            fprintf(cp_err, "Error: Could not open library file %s\n", y);
            perror("    Cause: ");
            return NULL;
        }

        /* lib points to a new entry in global lib array
         * libraries[N_LIBRARIES] */
        lib = new_lib();

        lib->realpath = copy(yy);
        lib->habitat = ngdirname(yy);
        lib->section = copy(section);

        opt_card.kind = OPT_CARD_NONE;
        lib->deck =
            inp_read(newfp, 1 /*dummy*/, lib->habitat, lib->realpath, lib->section, FALSE, FALSE, ENCODING_UNKNOWN).cc;
        strip_first_card_of_lib(lib->deck);

        /* the section may be defined in a file that the library includes */
        if (!find_section_definition(lib->deck, lib->section)) {
            line_free_x(lib->deck, TRUE);
            rewind(newfp);
            opt_card.kind = OPT_CARD_NONE;
            lib->deck =
                inp_read(newfp, 1 /*dummy*/, lib->habitat, lib->realpath, NULL, FALSE, FALSE, ENCODING_UNKNOWN).cc;
            strip_first_card_of_lib(lib->deck);
            if (find_section_definition(lib->deck, lib->section))
                fprintf(cp_err,
                        "Warning: section %s is defined in a file that library %s includes;\n"
                        "    .LIB (manual chapt. 2.10) expects it in the library file itself\n",
                        section, y);
        }

        struct card* tmpdeck;
        int cnumber = 1;
        for (tmpdeck = lib->deck; tmpdeck; tmpdeck = tmpdeck->nextcard)
            tmpdeck->linenum_orig = cnumber++;

        fclose(newfp);
    }

    txfree(yy);
    txfree(y_resolved);

    return lib;
} /* end of function read_a_lib */



static struct names *new_names(void)
{
    struct names *p = TMALLOC(struct names, 1);
    p->num_names = 0;

    return p;
}


static void delete_names(struct names *p)
{
    int i;
    for (i = 0; i < p->num_names; i++)
        tfree(p->names[i]);
    tfree(p);
}

#ifndef _MSC_VER
#ifdef CIDER
/* concatenate 2 strings, with space if spa == TRUE,
   return malloced string (replacement for tprintf,
   which is not efficient enough when reading PDKs
   under Linux) */
static char *cat2strings(char *s1, char *s2, bool spa)
{
   if (s2 == NULL || *s2 == '\0') {
        return copy(s1);
    }
    else if (s1 == NULL || *s1 == '\0') {
        return copy(s2);
    }
    size_t l1 = strlen(s1);
    size_t l2 = strlen(s2);
    char *strsum = TMALLOC(char, l1 + l2 + 2);
    if (spa) {
        memcpy(strsum, s1, l1);
        memcpy(strsum + l1 + 1, s2, l2);
        strsum[l1] = ' ';
        strsum[l1 + l2 + 1] = '\0';
    }
    else {
        memcpy(strsum, s1, l1);
        memcpy(strsum + l1, s2, l2);
        strsum[l1 + l2] = '\0';
    }
    return strsum;
}
#endif
#endif


/* line1
   + line2
   ---->
   line1 line2
   Proccedure: store regular card in prev, skip comment lines (*..) and some
   others, add tokens from + lines to prev using dstring.
   */
/* The pre-fold text of a continuation line, positioned at its '+' so that the
   stitched copy is built exactly as the folded one is.  NULL when this card
   has no pre-fold text, which makes the whole stitched card's text unknown
   rather than half known: a spelling recovered from half a card would be a
   spelling for the wrong token.  doc/codex/issues/0068 */

static char *case_continuation(struct card *c)
{
    char *s;

    if (!c->line_case)
        return NULL;
    for (s = c->line_case; *s && *s <= ' '; s++)
        ;
    return (*s == '+') ? s : NULL;
}


static void inp_stitch_continuation_lines(struct card* working)
{
    struct card* prev = NULL;
    bool firsttime = TRUE;
    /* Cleared as soon as one card of a stitched run has no pre-fold text. */
    bool case_ok = TRUE;

    DS_CREATE(newline, 200);
    DS_CREATE(newline_case, 200);

    while (working) {
        char* s, c;

        for (s = working->line; (c = *s) != '\0' && c <= ' '; s++)
            ;

#ifdef TRACE
        /* SDB debug statement */
        printf("In inp_read, processing linked list element line = %d, s = "
            "%s . . . \n",
            working->linenum, s);
#endif

        switch (c) {
        case '#':
        case '$':
        case '*':
        case '\0':
            /* skip these cards, and keep prev as the last regular card */
            working = working->nextcard; /* for these chars, go to next
                                            card */
            break;

        case '+': /* handle continuation */
            if (!prev) {
                working->error =
                    copy("Illegal continuation line: ignored.");
                working = working->nextcard;
                break;
            }

            /* We now may have lept over some comment lines, which are
            located among the continuation lines. We have to delete them
            here to prevent a memory leak */
            while (prev->nextcard != working) {
                struct card* tmpl = prev->nextcard->nextcard;
                line_free_x(prev->nextcard, FALSE);
                prev->nextcard = tmpl;
            }

            if (firsttime) {
                sadd(&newline, prev->line);
                case_ok = (prev->line_case != NULL);
                if (case_ok)
                    sadd(&newline_case, prev->line_case);
                firsttime = FALSE;
            }
            else {
                char *sc = case_continuation(working);
                /* replace '+' by space */
                *s = ' ';
                sadd(&newline, s);
                /* mark for later removal */
                *s = '*';
                if (case_ok && sc) {
                    /* The lines of the card stay apart in its pre-fold
                       text, by the newline that a line read from a file
                       ends in: inp_osdi_strings() tells the comments of
                       the card line by line.  A line that the caller sent
                       (circbyline) has none. */
                    size_t n = ds_get_length(&newline_case);

                    if (n > 0 && ds_get_buf(&newline_case)[n - 1] != '\n')
                        cadd(&newline_case, '\n');
                    *sc = ' ';
                    sadd(&newline_case, sc);
                    *sc = '+';
                }
                else {
                    case_ok = FALSE;
                }
            }

            break;

        default: /* regular one-line card */
            if (!firsttime) {
                tfree(prev->line);
                prev->line = copy(ds_get_buf(&newline));
                ds_clear(&newline);
                tfree(prev->line_case);
                prev->line_case = case_ok ? copy(ds_get_buf(&newline_case)) : NULL;
                ds_clear(&newline_case);
                case_ok = TRUE;
                firsttime = TRUE;
                /* remove final used '+' line, if regular line is following */
                struct card* tmpl = prev->nextcard->nextcard;
                line_free_x(prev->nextcard, FALSE);
                prev->nextcard = tmpl;
            }
            prev = working;
            working = working->nextcard;
            break;
        }
    }
    /* remove final used '+' line when no regular line is following */
    if (!firsttime) {
        tfree(prev->line);
        prev->line = copy(ds_get_buf(&newline));
        tfree(prev->line_case);
        prev->line_case = case_ok ? copy(ds_get_buf(&newline_case)) : NULL;
    }
    ds_free(&newline);
    ds_free(&newline_case);
}

#ifdef CIDER
/* Only if we have a CIDER .model line with regular structure
'.model modname modtype level',
with modtype being one of numos, numd, nbjt:
Concatenate lines
line1
   + line2
   ---->
   line1 line 2
Store the original lines in card->actualLine, to be used for
CIDER model parameter parsing in INPparseNumMod() of inpgmod.c
   */
static void inp_cider_models(struct card* working)
{
    struct card* prev = NULL;
    bool iscmod = FALSE;

    while (working) {
        char *s, c, *buffer;

        for (s = working->line; (c = *s) != '\0' && c <= ' '; s++)
            ;

        if(!iscmod)
            iscmod = is_cider_model(s);

#ifdef TRACE
        /* SDB debug statement */
        printf("In inp_read, processing linked list element line = %d, s = "
            "%s . . . \n",
            working->linenum, s);
#endif

        if (iscmod) {
            switch (c) {
            case '#':
            case '$':
            case '*':
            case '\0':
                /* skip these cards, and keep prev as the last regular card */
                working = working->nextcard; /* for these chars, go to next
                                                card */
                break;

            case '+': /* handle continuation */
                if (!prev) {
                    working->error =
                        copy("Illegal continuation line: ignored.");
                    working = working->nextcard;
                    break;
                }

                /* We now may have lept over some comment lines, which are
                located among the continuation lines. We have to delete them
                here to prevent a memory leak */
                while (prev->nextcard != working) {
                    struct card* tmpl = prev->nextcard->nextcard;
                    line_free_x(prev->nextcard, FALSE);
                    prev->nextcard = tmpl;
                }

                /* create buffer and write last and current line into it.
                   When reading a PDK, the following may be called more than 1e6 times. */
#if defined (_MSC_VER)
                   /* vsnprintf (used by tprintf) in Windows is efficient, VS2019 arb. referencevalue 7,
                      cat2strings() yields ref. speed value 12 only, CYGWIN is 12 in both cases,
                      MINGW is 36. */
                buffer = tprintf("%s %s", prev->line, s + 1);
#else
                   /* vsnprintf in Linux is very inefficient, ref. value 24
                      cat2strings() is efficient with  ref. speed value 6,
                      MINGW is 12 */
                buffer = cat2strings(prev->line, s + 1, TRUE);
#endif
                /* replace prev->line by buffer */
                s = prev->line;
                prev->line = buffer;
                prev->nextcard = working->nextcard;
                working->nextcard = NULL;
                /* add original line to prev->actualLine */
                if (prev->actualLine) {
                    struct card* end;
                    for (end = prev->actualLine; end->nextcard;
                        end = end->nextcard)
                        ;
                    end->nextcard = working;
                    tfree(s);
                }
                else {
                    prev->actualLine =
                        insert_new_line(NULL, s, prev->linenum, prev->linenum_orig, prev->linesource);
                    prev->actualLine->level = prev->level;
                    prev->actualLine->nextcard = working;
                }
                working = prev->nextcard;
                break;

            default: /* regular one-line card */
                prev = working;
                working = working->nextcard;
                iscmod = is_cider_model(s);
                break;
            }
        }
        else
            working = working->nextcard;
    }
}
#endif

/*
 * search for `=' assignment operator
 *   take care of `!=' `<=' `==' and `>='
 */

char *find_assignment(const char *str)
{
    const char *p = str;

    while ((p = strchr(p, '=')) != NULL) {

        // check for equality '=='
        if (p[1] == '=') {
            p += 2;
            continue;
        }

        // check for '!=', '<=', '>='
        if (p > str)
            if (p[-1] == '!' || p[-1] == '<' || p[-1] == '>') {
                p += 1;
                continue;
            }

        return (char *) p;
    }

    return NULL;
}


/*
 * backward search for an assignment
 *   fixme, doesn't honour neither " nor ' quotes
 */

char *find_back_assignment(const char *p, const char *start)
{
    while (--p >= start) {
        if (*p != '=')
            continue;
        // check for '!=', '<=', '>=', '=='
        if (p <= start || !strchr("!<=>", p[-1]))
            return (char *) p;
        p--;
    }

    return NULL;
}


/* Leading device letter of a card, case folded for dispatch only.

   inp_read() lowercases every ordinary card, so the preprocessing passes
   below have always been able to compare *line against a lower case
   literal.  With 'casemode=preserve' that fold is gated off and the card
   arrives spelled as the user wrote it, so the comparison has to fold the
   character it tests.  Fold a copy and leave the card alone, the way
   src/spicelib/parser/inppas2.c:92-94 does it.  In fold mode this is the
   identity. */
char elem_letter(const char *line)
{
    return line ? tolower_c(*line) : '\0';
}


/* We check x lines for nf=, w= and l= and fill in their values.
   To be used when expanding subcircuits with binned model cards. 
   
   In subckt.c, function doit(), the unused models are filtered out.
   'nf' given on an x line (subcircuit invocation) is acknowledged there,
   unless wnflag is 0 (set wnflag=0, .option wnflag=0, or wnflag on a
   MOS line of the subcircuit).

   In inp.c, function rem_unused_mos_models, another trial to removing
   unused MOS models is given, this time on the expanded m lines and
   its models.*/
void inp_get_w_l_x(struct card* card) {
    for (; card; card = card->nextcard) {
        char* curr_line = card->line;
        int skip_control = 0;
        char* w = NULL, * l = NULL, * nf = NULL;

        card->w = card->l = 0;
        card->nf = 1.;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }
        /* only subcircuit invocations */
        if (elem_letter(curr_line) != 'x' || (!newcompat.hs && !newcompat.spe) || card->compmod > 0) {
            continue;
        }

        w = cistrstr(curr_line, " w=");
        if (w) {
            int err;
            w = w + 3;
            card->w = INPevaluate(&w, &err, 0);
            if(err) { 
                card->w = 0;
                continue;
            }
        }
        else {
            card->w = card->l = 0;
            continue;
        }

        l = cistrstr(curr_line, " l=");
        if (l) {
            int err;
            l = l + 3;
            card->l = INPevaluate(&l, &err, 0);
            if(err) { 
                card->l = 0;
                continue;
            }
        }
        else {
            card->w = card->l = 0;
            continue;
        }
        nf = cistrstr(curr_line, " nf=");
        if (nf) {
            int err;
            nf = nf + 4;
            card->nf = INPevaluate(&nf, &err, 0);
            if (err) {
                card->w = card->l = 0;
                card->nf = 1.;
                continue;
            }
        }
        else {
            continue;
        }
    }
}


/* Identifier case policy. The historical behaviour, NG_CASE_FOLD, is to
   lowercase every ordinary card in place while it is read, which is the only
   reason ngspice appears case insensitive: every identifier table below the
   reader compares with strcmp. The mode is a control variable rather than an
   .option, because .option lines are extracted from an already read and
   already folded deck. */

static int ng_case_mode = NG_CASE_FOLD;

int inp_case_mode(void)
{
    return ng_case_mode;
}

/* The name of the mode in force, in the spelling set_case_mode() accepts and
   the diagnostics print, so the three spellings live in one file and cannot
   drift apart. This is the read side of the 'casemode' control variable, and
   the two are deliberately separate objects: 'casemode' holds what was asked
   for and has to stay writable because it is the only selector and a
   libngspice caller has no argv, while what is in force is the static above,
   which moves only at a netlist read. The user reaches this through the
   read-only 'curcasemode' variable in cp_enqvar() (src/frontend/options.c),
   which calls it on every read rather than caching the answer: any subsequent
   inp_readall() re-latches, and a 'source' is one of those where an '.include'
   is not, so no cache could be invalidated on the right event without
   duplicating that distinction. doc/codex/issues/0060, and 0058 for the
   distinction. */

const char *inp_case_mode_name(void)
{
    switch (ng_case_mode) {
    case NG_CASE_PRESERVE:
        return "preserve";
    case NG_CASE_DISTINGUISH:
        return "distinguish";
    default:
        return "fold";
    }
}

bool inp_case_folding(void)
{
    return ng_case_mode == NG_CASE_FOLD;
}

/* Should two identifiers be compared byte for byte?  Preserve is the only
   mode in which they should not: it is the one mode that leaves the deck's
   spelling alone and still calls two spellings one identifier.  Fold gets the
   exact comparison because the reader has already lowercased both sides, and
   distinguish gets it because that is what distinguish means, so the default
   mode compares exactly the bytes it always did.

   This is deliberately a different question from inp_case_folding(), and the
   two are not interchangeable now that there are three modes. Ask this one
   about the identity of a name the user chose; ask inp_case_folding() about
   whether the reader lowercased the card, which is what a language keyword
   search needs to know. doc/claude/decisions/0001-distinguish.md decision 3
   classifies every call site in the tree. */

bool inp_case_exact_ids(void)
{
    return ng_case_mode != NG_CASE_PRESERVE;
}

/* Identity of two identifiers under the current case policy. Under fold the
   reader has already lowercased both sides, so strcmp is retained to keep the
   default byte identical for the names ngspice constructs with upper case of
   its own, such as q1#collCX. Under preserve two spellings of one identifier
   are still one identifier; under distinguish they are two.
   src/spicelib/parser/inpsymt.c:31 is the same test for the parser's own
   interning tables; this one is for the name spaces that never get interned:
   .model, .subckt and .global. */

bool ng_ideq(const char *a, const char *b)
{
    return inp_case_exact_ids() ? (strcmp(a, b) == 0) : (cieq(a, b) != 0);
}

/* ng_ideq() for an identifier against a pattern: '*' in the pattern stands
   for any run of characters, also none, and '?' for one character. Every
   other character of the pattern is held against the identifier as
   ng_ideq() holds two identifiers against each other, so a pattern
   without '*' and '?' is an identifier and this is ng_ideq(). */

bool ng_idmatch(const char *pattern, const char *id)
{
    bool exact = inp_case_exact_ids();
    const char *star = NULL;    /* the last '*' of the pattern that was met */
    const char *from = NULL;    /* where in id what stands behind it is tried */

    while (*id) {
        if (*pattern == '*') {
            star = pattern++;
            from = id;
        } else if (*pattern == '?' ||
                (exact ? *pattern == *id :
                         tolower_c(*pattern) == tolower_c(*id))) {
            pattern++;
            id++;
        } else if (star) {
            /* the '*' takes one character more */
            pattern = star + 1;
            id = ++from;
        } else {
            return FALSE;
        }
    }

    while (*pattern == '*')
        pattern++;
    return *pattern == '\0';
}

/* The outcome of the last set_case_mode() call: the mode it established,
   together with the unrecognised casemode value when the value was one. The
   two announcements below are made when the outcome differs from this pair
   and not otherwise, which is what makes them once per run rather than once
   per input file read.

   Establishing the mode has to happen on every read - inp_read() asks
   inp_case_folding() whether to lowercase each card, and that runs for a
   command file too, so whether a spinit card is folded really does follow the
   mode - but announcing it does not, and inp_readall() reads every input
   file: the system spinit, a .spiceinit, the deck, every 'source', every
   'altermod <model> file', and the deck the XSPICE auto-bridge writes itself.
   Before this latch the same deck under the same flag announced 1, 2 or 3
   times depending on which init files the invoking user happened to have.

   The key is the whole outcome and not the mode, and neither half is
   negotiable. It cannot be "say it once", because one process can hold two
   modes in turn - a deck read under one, a .control block that sets another
   and sources a second deck - and the read that changes into 'distinguish'
   owes the banner. It cannot be keyed on the mode alone either, because an
   unrecognised value establishes NG_CASE_FOLD: under a misspelling the mode
   is byte identical to a plain fold run, and that warning must still be
   printed. The initial value is the outcome ng_case_mode's own initialiser
   above describes, so a plain fold run stays silent.

   set_compat_mode() / print_compat_mode() (src/frontend/inpcompat.c) is the
   same split one line away in inp_readall(); it gates on comfile, which is
   once per deck rather than once per run. doc/codex/issues/0058. */

static int ng_case_last_outcome = NG_CASE_FOLD;
static char *ng_case_last_unknown = NULL;

/* Clear the latch, so that a host program which resets the simulator and
   re-loads a 'distinguish' circuit is told the mode's warranty again rather
   than once per process lifetime. Called from totalreset()
   (src/sharedspice.c); ng_case_mode itself needs no reset because every
   inp_readall() rewrites it from cp_getvar(). */

void inp_case_announce_reset(void)
{
    ng_case_last_outcome = NG_CASE_FOLD;
    tfree(ng_case_last_unknown);
}

/* Is this outcome different from the one the previous read established?
   Latches it either way, announcing or not, so that the comparison is always
   against the previous read and never against the last thing printed. The two
   readings differ on one shape only - a run that leaves 'distinguish' for a
   silent mode and returns to it - and
   doc/claude/decisions/0016-case-mode-announcement-latch.md decision 1 is why
   this is the one; tests/regression/casedist/casemode-announce-report.cir
   cases VIA and RETURN are where it is asserted.

   The two unrecognised values are compared byte for byte because they are
   casemode values - words the control language defines, matched with cieq()
   below - and not names a deck wrote, and because the question being asked is
   whether the warning would print the same text: 'bogus' and 'Bogus' are two
   different messages and each is owed once. */

static bool case_outcome_is_new(int mode, const char *unknown)
{
    bool is_new;

    if (mode != ng_case_last_outcome)
        is_new = TRUE;
    else if ((unknown == NULL) != (ng_case_last_unknown == NULL))
        is_new = TRUE;
    else if (unknown == NULL)
        is_new = FALSE;
    else /* case-lint: keyword - two casemode values, see above */
        is_new = (strcmp(unknown, ng_case_last_unknown) != 0);

    ng_case_last_outcome = mode;
    tfree(ng_case_last_unknown);
    ng_case_last_unknown = copy(unknown);

    return is_new;
}

/* Establish the case mode for one netlist read. Called from inp_readall()
   next to set_compat_mode(), so the last writer before the deck is read wins:
   .spiceinit is sourced after the -D getopt loop and therefore overrides it,
   and libngspice callers use ngSpice_Command("set casemode=...") because they
   have no argv. */

static void set_case_mode(void)
{
    char mode[64];
    const char *unknown = NULL;

    ng_case_mode = NG_CASE_FOLD;

    if (cp_getvar("casemode", CP_STRING, mode, sizeof(mode) - 1)) {
        if (cieq(mode, "fold"))
            ng_case_mode = NG_CASE_FOLD;
        else if (cieq(mode, "preserve"))
            ng_case_mode = NG_CASE_PRESERVE;
        else if (cieq(mode, "distinguish"))
            ng_case_mode = NG_CASE_DISTINGUISH;
        else
            unknown = mode;
    }

    if (!case_outcome_is_new(ng_case_mode, unknown))
        return;

    if (unknown)
        fprintf(cp_err,
                "Warning: unknown casemode '%s', using 'fold'\n", unknown);
    else if (ng_case_mode == NG_CASE_DISTINGUISH) {
        /* The clause has always named a silence, and it names a narrower one
           since doc/codex/issues/0068.  It used to say that a deck spelling
           one net two ways became two nets and nothing said so, because both
           spellings were definitions; that is now reported, in every mode,
           by INPtermCaseCheck() (src/spicelib/parser/inpsymt.c).  What is
           still silent is every other namespace: a .model, .subckt, .global
           or .param name written two ways is two names here and no diagnostic
           has anything to say about it.  0068 states why that scope was not
           widened with it - those names are not interned by term_insert() and
           have no single place where both spellings meet - and it is the
           honest subject for this clause now.

           This is the fourth subject the clause has had.  Before 0068 it was
           the mode's own migration hazard; before that, 0029, 0027 and 0032
           in turn, each a defect that then closed.  doc/codex/issues/0034 was
           rejected as a subject and stays rejected: it is a false positive
           rather than a silence, and naming it would tell a user their output
           may be wrong at the one moment it is right.
           doc/claude/decisions/0005-scale-vector-identity.md decision 5 has
           that argument and the reasons the word 'experimental' does not rest
           on this clause alone; 0004 decision 6 is where those started. */
        fprintf(cp_err,
                "Warning: casemode 'distinguish' is experimental. Identifier "
                "identity is case sensitive. A vector, a B source V() "
                "reference or an XSPICE node whose resolution misses by case "
                "is reported, and so is a node name the deck spells two ways, "
                "but a .model, .subckt, .global or .param name spelled two "
                "ways is two names and nothing says so.\n");
    }
}


/* Is a file being turned into cards right now?

   A plot's environment is the one variable namespace a data file can write
   into: the 'Option:' line of a raw header is parsed straight into
   plot_cur->pl_env (src/frontend/rawfile.c) and nothing else in the tree
   puts anything there.  cp_getvar() (src/frontend/variable.c) answers from
   that environment for any name at all, which is right for a question about
   the session and wrong for a question about a file being read: what the
   reader asks for is policy -- which case mode this deck is parsed under,
   which compatibility dialect, where an .include comes from -- and the
   subject of those questions is the file in hand, not a plot somebody
   loaded an hour ago.  So a plot's environment does not answer a read taken
   while a netlist read is in progress, and this is the flag that says when
   that is.  doc/codex/issues/0061.

   The window is the whole of inp_readall() rather than a list of variable
   names, and that is the point.  set_case_mode() and set_compat_mode() are
   the two policy reads the reader makes today; both are covered without
   being named, as are the reads made further down (no_auto_gnd,
   addcontrol, sourcepath) and the next one somebody adds.  A predicate that
   knew the name 'casemode' would have to learn 'ngbehavior' next, and then
   the one after that.

   A count rather than a flag, so that a nested read cannot lower the guard
   on its way out.  There is no nesting today, and all three callers were
   traced to be sure of it: inp_spsource() (src/frontend/inp.c:532),
   com_alter_mod() loading a model file (src/frontend/device.c:1598), and the
   XSPICE auto-bridge (src/xspice/evt/evtcheck_nodes.c:232).  None of the
   three runs inside another's window.  The auto-bridge looks like the one
   that might, because it reads a deck ngspice writes itself, but it does not:
   Evtcheck_nodes() is called from if_inpdeck() (src/frontend/spiceif.c:185)
   under inp_dodeck(), which inp_spsource() reaches at inp.c:1095, long after
   the inp_readall() at inp.c:532 has returned.  Nor does anything a user
   types at the prompt land inside the window -- an .include is read by
   inp_read() below rather than by a second inp_readall(), and a .control
   block is executed by inp_spsource() after this function has returned.  So
   the count buys nothing that a flag would not buy today; it costs an int,
   and it is the shape that is still correct on the day a nested caller does
   appear. */

static int inp_netlist_read_depth = 0;

bool inp_reading_netlist(void)
{
    return inp_netlist_read_depth > 0;
}

/* Forget any read in progress.  For the paths that leave inp_readall()
   without returning through it, of which there are three:

   - the interrupt longjmp in the standalone binary, which lands in
     ft_sigintr_cleanup() (src/frontend/signal_handler.c);
   - a read that ends fatally in a shared build, where controlled_exit()
     (src/frontend/error.c) calls shared_exit() (src/sharedspice.c) and that
     never returns -- the count is cleared there rather than at either of the
     two setjmp()s it can jump to, because a background thread leaves through
     a pthread_exit() that lands at neither, doc/codex/issues/0066;
   - and a host that resets the simulator, which lands in totalreset()
     (src/sharedspice.c).

   All three are places where nothing of ours is running.  In the standalone
   binary only the first exists: controlled_exit() there calls exit() and the
   process is gone, so no state of ours outlives a fatal read. */

/* The scope tree whose .model lists inp_readall_cards() has built for the
   R->B rewrite and not yet freed, or NULL.  A fatal error inside inp_compat()
   (or in collecting the lists) leaves through one of the paths above, which
   all come here, so this is where those lists are freed. */
static struct nscope *behav_r_models_root = NULL;

void inp_netlist_read_reset(void)
{
    inp_netlist_read_depth = 0;
    if (behav_r_models_root) {
        inp_free_models(behav_r_models_root);
        behav_r_models_root = NULL;
    }
}

static struct card *inp_readall_cards(FILE *fp, const char *dir_name,
        const char* file_name, bool comfile, bool intfile,
        bool *expr_w_temper_p);


/* The files that the read of a deck opens (inpcom.h).  The list is begun
   again by every read; inp_take_read_files() hands it to the caller. */
static struct deck_file *read_files = NULL;
static bool read_files_complete = TRUE;

void inp_free_read_files(struct deck_file *list)
{
    while (list) {
        struct deck_file *next = list->next;
        tfree(list->path);
        tfree(list);
        list = next;
    }
}


struct deck_file *inp_take_read_files(bool *complete)
{
    struct deck_file *list = read_files;

    if (complete)
        *complete = read_files_complete;
    read_files = NULL;
    read_files_complete = TRUE;

    return list;
}


bool inp_stat_file(const char *path, struct deck_file *f)
{
    struct stat st;

    if (!path || stat(path, &st) != 0)
        return FALSE;

    f->size = (long long) st.st_size;
    f->mtime_s = (long long) st.st_mtime;
#if defined(__linux__) || defined(__CYGWIN__)
    f->mtime_ns = (long) st.st_mtim.tv_nsec;
#elif defined(__APPLE__)
    f->mtime_ns = (long) st.st_mtimespec.tv_nsec;
#else
    f->mtime_ns = 0;
#endif
    return TRUE;
}


/* inp_read() is about to read this file */
static void note_read_file(const char *name)
{
    char *resolved, *full, *path;
    struct deck_file f, *nf, **tail;

    resolved = name ? inp_pathresolve(name) : NULL;
#if defined(_WIN32)
    full = resolved ? _fullpath(NULL, resolved, 0) : NULL;
#else
    full = resolved ? realpath(resolved, NULL) : NULL;
#endif
    tfree(resolved);

    if (!full) {
        read_files_complete = FALSE;
        return;
    }
    path = copy(full);
    free(full);     /* not from tmalloc() */

    if (!inp_stat_file(path, &f)) {
        read_files_complete = FALSE;
        tfree(path);
        return;
    }

    for (tail = &read_files; *tail; tail = &(*tail)->next)
        /* case-lint: neither - two paths of the file system */
        if (strcmp((*tail)->path, path) == 0) {
            tfree(path);
            return;
        }

    nf = TMALLOC(struct deck_file, 1);
    *nf = f;
    nf->path = path;
    nf->next = NULL;
    *tail = nf;
}


void inp_set_modes(void)
{
    set_compat_mode();
    set_case_mode();
}


struct card *inp_readall(FILE *fp, const char *dir_name, const char* file_name,
        bool comfile, bool intfile, bool *expr_w_temper_p)
{
    struct card *cc;

    inp_netlist_read_depth++;
    cc = inp_readall_cards(fp, dir_name, file_name, comfile, intfile,
            expr_w_temper_p);
    inp_netlist_read_depth--;

    return cc;
}


/*-------------------------------------------------------------------------
  Read the entire input file and return  a pointer to the first line of
  the linked list of 'card' records in data.  The pointer is stored in
  *data.
  Called from fcn inp_spsource() in inp.c to load circuit or command files.
  Called from fcn com_alter_mod() in device.c to load model files.
  Called from here to load .library or .include files.
  Entered through inp_readall() above, which raises the netlist-read guard
  for the whole of this function.

  Procedure:
  read in all lines & put them in the struct cc
  read next line
  process .TITLE line
  store contents in string new_title
  process .lib lines
  read file and library name, open file using fcn inp_pathopen()
  read file contents and put into struct libraries[].deck, one entry per .lib line
  process .inc lines
  read file and library name, open file using fcn inp_pathopen()
  read file contents and add lines to cc
  make line entry lower case
  allow for shell end of line continuation (\\)
  add '+' to beginning of next line
  add line entry to list cc
  add '.global gnd'
  add libraries
  find library section
  add lines
  add .end card
  strip end-of-line comments
  make continuation lines a single line
  *** end of processing for command files ***
  start preparation of input deck for numparam
  ...
  debug printout to debug-out.txt
  remove the 'level' entries from each card
  *-------------------------------------------------------------------------*/

static struct card *inp_readall_cards(FILE *fp, const char *dir_name,
        const char* file_name, bool comfile, bool intfile,
        bool *expr_w_temper_p)
{
    struct card *cc;
    struct inp_read_t rv;

    num_libraries = 0;
    /* the list of the files of this read begins */
    inp_free_read_files(inp_take_read_files(NULL));
    /* set the members of the compatibility structure */
    set_compat_mode();
    /* set the identifier case policy for this deck */
    set_case_mode();

    /* Parsing the circuit 3.
       This is the next major step:
       Reading the netlist line by line, handle .include and .lib,
       line continuation and upper/lower casing */
    rv = inp_read(fp, 0, dir_name, file_name, NULL, comfile, intfile, ENCODING_UNKNOWN);
    cc = rv.cc;

    /* skip all pre-processing for expanded input files created by 'listing r',
    but evaluate number of lines in input deck */
    if (cc && ciprefix("* expanded deck of", cc->line)) {
        struct card* dd;
        dynmaxline = 0;
        for (dd = cc; dd; dd = dd->nextcard)
            dynmaxline++;
        return cc;
    }

    /* files starting with *ng_script are user supplied command files */
    if (cc && ciprefix("*ng_script", cc->line))
        comfile = TRUE;

    /* The following processing of an input file is not required for command
       files like spinit or .spiceinit, so return command files here. */

    if (!comfile && cc) {

        unsigned int no_braces; /* number of '{' */
        size_t max_line_length; /* max. line length in input deck */
        struct card *tmp_ptr1;
        struct names *subckt_w_params = new_names();

        /* skip title line */
        struct card *working = cc->nextcard;

        print_compat_mode();

        delete_libs();

#ifndef EXT_ASC
        utf8_syntax_check(working);
#endif		

        /* some syntax checks, excluding title line */
        inp_check_syntax(working);

        if (newcompat.lt && newcompat.a)
            ltspice_compat_a(working);
        if (newcompat.ps && newcompat.a)
            pspice_compat_a(working);

        /* another warning that codemodels or osdi libs have not been loaded successfully */
        if (ft_osdierror) {
            fprintf(stderr, "Warning: OSDI libs have not been loaded successfully.\n");
            fprintf(stderr, "    Any of the following steps may fail, if Verilog A models are involved!.\n\n");
        }
        if (ft_codemodelerror) {
            fprintf(stderr, "Warning: code models like %s have not been loaded successfully.\n", ft_codemodelerror);
            fprintf(stderr, "    Any of the following steps may fail, if code models are involved!.\n\n");
            tfree(ft_codemodelerror);
        }

        struct nscope *root = inp_add_levels(working);

        inp_probe(working);

        inp_fix_for_numparam(subckt_w_params, working);

        inp_remove_excess_ws(working);

        if(inp_vdmos_model(working)) {
            line_free_x(cc, TRUE);
            inp_rem_levels(root);
            return NULL;
        }

        /* don't remove unused model if we have an .if clause, because we
           cannot yet decide here which model we finally will need.
           There is another trial using these functions in inpc,
           when the netlist is expanded and flattened.*/
        if (!has_if) {
            comment_out_unused_subckt_models(working);
            inp_rem_unused_models(root, working);
        }

        if (newcompat.lt || newcompat.ps)
            rem_mfg_from_models(working);

        subckt_params_to_param(working);

        rv.line_number = inp_split_multi_param_lines(working, rv.line_number);

        inp_fix_macro_param_func_paren_io(working);

        static char *statfcn[] = {
                "agauss", "gauss", "aunif", "unif", "limit"};
        int ii;
        for (ii = 0; ii < 5; ii++)
            inp_fix_agauss_in_param(working, statfcn[ii]);

        inp_fix_temper_in_param(working);
//        tprint(working);
        inp_expand_macros_in_deck(NULL, working);
        inp_fix_param_values(working);

        inp_reorder_params(subckt_w_params, cc);

        /* Special handling for large PDKs: We need to know W and L of
           transistor subcircuits by checking their x invocation */
        inp_get_w_l_x(working);

        inp_fix_inst_calls_for_numparam(subckt_w_params, working);

        delete_names(subckt_w_params);
        subckt_w_params = NULL;
        if (!cp_getvar("no_auto_gnd", CP_BOOL, NULL, 0))
            inp_fix_gnd_name(working);
        inp_chk_for_e_source_to_xspice(working, &rv.line_number);

        /* "addcontrol" variable is set if "ngspice -a file" was used. */

        if (cp_getvar("addcontrol", CP_BOOL, NULL, 0)) {
            inp_add_control_section(working, &rv.line_number);
            cp_remvar("addcontrol"); // Use only for initial netlist
        }
#ifdef XSPICE
        if (inp_poly_2g6_compat(working)) {
            inp_rem_levels(root);
            line_free_x(cc, TRUE);
            if (ft_stricterror)
                controlled_exit(EXIT_BAD);
            return NULL;
        }
#else
        inp_poly_err(working);
#endif
        /* a preliminary fix: if ps is enabled, .dc TEMP -15 75 5 will
        have been modified to .dc (TEMPER) -15 75 5. So we repair it here. */
        if (newcompat.ps) {
            inp_repair_dc_ps(working);
        }
        bool expr_w_temper = FALSE;

        if (!newcompat.s3) {
            /* Do all the compatibility stuff here */
            working = cc->nextcard;
            inp_meas_current(working);
            /* E, G, L, R, C compatibility transformations.  An R card that
               becomes a B source and names a .model needs that model's
               tc1/tc2/tnom, so the .model lists are rebuilt for the rewrite
               (they were freed above, or never built in a deck with .if) */
            bool r_models = behav_r_models_wanted(working);
            if (r_models) {
                behav_r_models_root = root;
                inp_collect_models(working);
            }
            inp_compat(working);
            if (r_models) {
                behav_r_models_root = NULL;
                inp_free_models(root);
            }
            working = cc->nextcard;
            /* B source numparam compatibility transformation */
            inp_bsource_compat(working);
            inp_dot_if(working);
            expr_w_temper = inp_temper_compat(working);
            /* check for expressions in meas command */
            inp_meas_control(working);
        }
        if (expr_w_temper_p)
            *expr_w_temper_p = expr_w_temper;

        inp_add_series_resistor(working);

        /* get max. line length and number of lines in input deck,
           and renumber the lines,
           count the number of '{' per line as an upper estimate of the number
           of parameter substitutions in a line */
        dynmaxline = 0;
        max_line_length = 0;
        no_braces = 0;
        for (tmp_ptr1 = cc; tmp_ptr1; tmp_ptr1 = tmp_ptr1->nextcard) {
            char *s;
            unsigned int braces_per_line = 0;
            /* count number of lines */
            dynmaxline++;
            /* renumber the lines of the processed input deck */
            tmp_ptr1->linenum = dynmaxline;
            if (max_line_length < strlen(tmp_ptr1->line))
                max_line_length = strlen(tmp_ptr1->line);
            /* count '{' */
            for (s = tmp_ptr1->line; *s; s++)
                if (*s == '{')
                    braces_per_line++;
            if (no_braces < braces_per_line)
                no_braces = braces_per_line;
        }

        if (ft_ngdebug) {
            FILE *fd = fopen("debug-out.txt", "w");
            if (fd) {
                /*debug: print into file*/
                struct card *t;
                fprintf(fd,
                        "\n\n**************** uncommented deck without source file info "
                        "**************\n\n");
                /* always print first line */
                fprintf(fd, "%6d  %s\n", cc->linenum,
                        cc->line);
                /* here without out-commented lines */
                for (t = cc->nextcard; t; t = t->nextcard) {
                    if (*(t->line) == '*')
                        continue;
                    /* Only truncated .model lines */
                    if (ciprefix(".model", t->line)) {
                        fprintf(fd, "%6d  %.100s ",
                            t->linenum, t->line);
                        if (strlen(t->line) > 100)
                            fprintf(fd, " ... (truncated)");
                        fprintf(fd, "\n");
                    }
                    else {
                        fprintf(fd, "%6d  %s\n",
                            t->linenum, t->line);
                    }
                }
                if (!cp_getvar("debug-out-short", CP_BOOL, NULL, 0)) {
                    fprintf(fd,
                        "\n\n**************** uncommented deck "
                        "**************\n\n");
                    /* always print first line */
                    fprintf(fd, "%6s  %6d  %6d  %s\n", cc->linesource, cc->linenum_orig, cc->linenum,
                        cc->line);
                    /* here without out-commented lines */
                    for (t = cc->nextcard; t; t = t->nextcard) {
                        if (*(t->line) == '*')
                            continue;
                        fprintf(fd, "%6s  %6d  %6d  %s\n",
                            t->linesource, t->linenum_orig, t->linenum, t->line);
                    }
                    fprintf(fd,
                        "\n\n****************** complete deck "
                        "***************\n\n");
                    /* now completely */
                    for (t = cc; t; t = t->nextcard)
                        fprintf(fd, "%6s  %6d  %6d  %s\n",
                            t->linesource, t->linenum_orig, t->linenum, t->line);
                }
                fclose(fd);

                fprintf(stdout,
                    "max line length %d, max subst. per line %d, number "
                    "of lines %d\n",
                    (int)max_line_length, no_braces, dynmaxline);

            }
            else
                fprintf(stderr,
                        "Warning: Cannot open file debug-out.txt for saving "
                        "debug info\n");
        }
        inp_rem_levels(root);
    }

    return cc;
}

/* 'circbyline .include file' and 'circbyline .lib file section', in a
   .control section or in a command file: the card that the command sends
   names a file, and a .include or .lib card of a deck keeps its case. */
static bool circbyline_names_file(const char *s)
{
    if (!ciprefix("circbyline", s))
        return FALSE;
    s = skip_ws(s + strlen("circbyline"));
    return ciprefix(".inc", s) || ciprefix(".lib", s);
}


/* The end of the word that begins at s on a control line, as cp_lexer()
   splits it: a blank, a comma, a redirection sign or a ';' ends it, text in
   quotes belongs to it. */
static const char *control_word_end(const char *s)
{
    while (*s && *s != '\n' && !isspace_c(*s) && !strchr(",;<>", *s)) {
        if (*s == '"' || *s == '\'' || *s == '`') {
            const char *q = strpbrk(s + 1, *s == '"' ? "\"\n" :
                                    *s == '`' ? "`\n" : "'\n");
            if (q && *q != '\n')
                s = q;
        }
        s++;
    }
    return s;
}


/* Is the word of n characters at s one of the list, without regard to case? */
static bool control_word_in(const char *s, size_t n, const char * const *list)
{
    for (; *list; list++)
        /* case-lint: keyword - both are names of commands */
        if (strlen(*list) == n && cieqn(s, *list, n))
            return TRUE;
    return FALSE;
}


/* The reader has lower cased 'line', a line of a .control section or of a
   command file; 'typed' is the same line as it was written. Give the names
   of files on it their capitals back: the word behind a redirection sign,
   whatever the command, and the argument of a command that takes a file.
   The lines of 'write', 'echo', 'source' and the like do not come here, they
   are not lower cased at all. '*redirects' says whether the command of the
   line before takes a redirection, for a continuation line, and is set for
   the line behind this one. doc/codex/issues/0145 */
static void keep_file_names(char *line, const char *typed, bool *redirects)
{
    /* '>' and '<' compare: noredirect[] in control.c and the words of the
       control structures, which never get as far as a redirection */
    static const char * const compares[] = {
        "if", "else", "elseif", "while", "dowhile", "repeat", "foreach",
        "let", "stop", "define", "circbyline", NULL };
    /* the first argument is a file */
    static const char * const first[] = {
        "run", "edit", "hardcopy", "gnuplot", "pyplot", "savedeck",
        "snsave", "wrs2p", "wrnodev", "mdump", "mrdump", "sndparam",
        "rspice", NULL };
    /* the second one is */
    static const char * const second[] = { "fopen", NULL };
    /* all of them are */
    static const char * const all[] = { "snload", "aspice", "use", NULL };
    static const char * const altermod[] = { "altermod", NULL };

    const char *s = typed;
    const char *cmd = NULL;     /* the command, NULL before it */
    size_t ncmd = 0;
    int arg = 0;                /* number of the argument */
    bool target = FALSE;        /* the next word is that of a redirection */

    if (*s == '*' && s[1] == '#')
        s += 2;
    s = skip_ws((char *) s);
    if (*s == '+') {
        cmd = s++;              /* no name of a command */
        ncmd = 1;
    }
    else {
        *redirects = TRUE;
        if (ciprefix("pre_", s))
            s += 4;
    }

    while (*s && *s != '\n') {
        const char *end;
        bool keep = FALSE;

        if (isspace_c(*s) || *s == ',') {
            s++;
            continue;
        }
        if (*s == ';')          /* a comment, which the reader takes off */
            break;
        if (*s == '<' || *s == '>') {
            /* '>=' is a word of its own; '>>' and '>&' redirect */
            target = *redirects && s[1] != '=';
            s++;
            if (target && *s == '&')
                s++;
            continue;
        }

        end = control_word_end(s);

        if (!cmd) {
            cmd = s;
            ncmd = (size_t) (end - s);
            *redirects = !control_word_in(cmd, ncmd, compares);
        }
        else if (target) {
            keep = TRUE;
            target = FALSE;
        }
        else {
            arg++;
            if (control_word_in(cmd, ncmd, altermod) && ciprefix("file", s)) {
                /* 'file = name', 'file=name' or 'file name', to the end
                   of the command */
                const char *stop = s + strcspn(s, ";\n");
                const char *eq = memchr(s, '=', (size_t) (stop - s));
                s = eq ? eq + 1 : s + 4;
                end = stop;
                keep = TRUE;
            }
            else {
                keep = (arg == 1 && control_word_in(cmd, ncmd, first)) ||
                    (arg == 2 && control_word_in(cmd, ncmd, second)) ||
                    control_word_in(cmd, ncmd, all);
                /* 'pyplot v(Out)' has no file */
                if (keep && cieqn(cmd, "pyplot", 6) &&
                        memchr(s, '(', (size_t) (end - s)))
                    keep = FALSE;
            }
        }

        if (keep)
            memcpy(line + (s - typed), s, (size_t) (end - s));
        s = end;
    }
}


static char *skip_token(char *s)
{
    s = skip_ws(s);      /* Advance past space chars. */
    s = skip_non_ws(s);  /* Skip over token. */
    return skip_ws(s);
}


static struct inp_read_t inp_read(FILE* fp, int call_depth, const char* dir_name,
    const char* file_name, const char *lib_section, bool comfile, bool intfile,
    FileEncoding encoding)
    /* fp: in, pointer to file to be read,
       call_depth: in, nested call to fcn
       dir_name: in, name of directory of file to be read
       lib_section: in, if not NULL, read .include files only in this
           library section
       comfile: in, TRUE if command file (e.g. spinit, .spiceinit)
       intfile: in, TRUE if deck is generated from internal circarray
    */
{
    struct inp_read_t rv;
    struct card* end = NULL, * cc = NULL, *tmpcard=NULL;
    char* buffer = NULL, *sourcelineinfo=NULL, *precase = NULL;
    /* segfault fix */
#ifdef XSPICE
    char big_buff[5000];
    int line_count = 0;
#endif
    char* new_title = NULL;
    int line_number = 1;
    /* sjb - renamed to avoid confusion with struct card */
    int line_number_orig = 1;
    int cirlinecount = 0; /* length of circarray */
    static int is_control = 0; /* We are reading from a .control section */
    bool redirects = TRUE;     /* see keep_file_names() */

    bool found_end = FALSE, shell_eol_continuation = FALSE;
    static bool biaswarn = FALSE;
    static bool hdlwarn = FALSE;
    bool first = TRUE;
    bool in_lib_section = FALSE;
#ifdef CIDER
    static int in_cider_model = 0;
#endif

    if (call_depth == 0)
        opt_card.kind = OPT_CARD_NONE;

    if (intfile)
        sourcelineinfo = copy("circbyline");
    else {
        sourcelineinfo = copy(file_name);
        add_to_sourcepath(sourcelineinfo, NULL);
        /* a file of a deck; a command file is none (spinit, a script) */
        if (!comfile)
            note_read_file(file_name);
    }

    wl_append_word(&sourceinfo, &sourceinfo, sourcelineinfo);

    /* First read in all lines & put them in the struct cc */
    for (;;) {
        /* derive lines from circarray */
        if (intfile) {
            buffer = circarray[cirlinecount++];
            if (!buffer) {
                tfree(circarray);
                break;
            }
        }
        /* read lines from file fp */
        else {

#ifdef XSPICE

            if (call_depth == 0 && line_count == 0) {
                line_count++;
                if (fgets(big_buff, 5000, fp))
                    buffer = copy(big_buff);
            }
            else {
                buffer = readline(fp, encoding);
                if (!buffer)
                    break;
            }

#else

            buffer = readline(fp, encoding);
            if (!buffer) {
                break;
            }

#endif
        }

#ifdef TRACE
        /* SDB debug statement */
        printf("in inp_read, just read   %s", buffer);
#endif

        if (!buffer) {
            continue;
        }

        /* after reading the first line */
        if (first) {
            /* Files starting *ng_script are user supplied command files. */
            if (ciprefix("*ng_script", buffer))
                comfile = TRUE;
            /* Strip a UTF-8 or UTF-16 byte order mark at the start
               of a file, e.g.  written by a Windows editor.  A BOM is never
               legal SPICE syntax; left in place it glues to the first token
               (fatal ".subckt/.ends mismatch" class errors in included libs). */
            if (!intfile && (encoding == ENCODING_UTF8_WITH_BOM))
                memmove(buffer, buffer + 3, strlen(buffer + 3) + 1);
            else if (!intfile && (encoding == ENCODING_UTF16LE_WITH_BOM))
                memmove(buffer, buffer + 2, strlen(buffer + 2) + 1);
            first = FALSE;
        }
        /* OK -- now we have loaded the next line into 'buffer'.  Process it.
         *
        /* If input line is blank, ignore it & continue looping.  */
        if ((strcmp(buffer, "\n") == 0) || (strcmp(buffer, "\r\n") == 0))
            if (call_depth != 0 || (call_depth == 0 && cc != NULL)) {
                line_number_orig++;
                tfree(buffer); /* was allocated by readline() */
                continue;
            }

        if (*buffer == '@') {
            tfree(buffer); /* was allocated by readline() */
            break;
        }

        /* now check if we are in a .control section */
        if (ciprefix(".control", buffer))
            is_control++;
        else if (ciprefix(".endc", buffer))
            is_control--;

        /* now handle .title statement */
        if (ciprefix(".title", buffer)) {
            char* s;

            s = skip_token(buffer);

            /* only the last title line remains valid */
            tfree(new_title);
            new_title = copy(s);
            if ((s = strchr(new_title, '\n')) != NULL)
                *s = '\0';
            if ((s = strchr(new_title, '\r')) != NULL)
                *s = '\0';
            *buffer = '*'; /* change .TITLE line to comment line */
        }

        /* now handle old style .lib entries */
        /* new style .lib entries handling is in expand_section_references()
         */
        if (ciprefix(".lib", buffer))
            if (newcompat.lt || newcompat.ps) {
                /* In lt or ps there is no library section definition defined,
                 * so .lib is interpreted as old style .lib <file name> (no lib
                 * name given, .lib replaced by .include).
                 */
                char* s = skip_non_ws(buffer); /* skip over .lib */
                fprintf(cp_err, "  File included as:   .inc %s\n", s);
                memcpy(buffer, ".inc", 4);
            }

        if (lib_section) {
            if (ciprefix(".lib", buffer)) {
                /* The line still has its end-of-line comment here, and
                   find_section_definition() will see it without: test
                   what it will see, or a section `.lib <name> $ comment'
                   is found later and has lost its .include lines. */
                char *bare = copy(buffer);
                inp_stripcomments_line(bare, is_control > 0, FALSE);
                if (is_section_definition(bare, NULL))
                    in_lib_section = is_section_definition(bare, lib_section);
                tfree(bare);
            }
            else if (ciprefix(".endl", buffer))
                in_lib_section = FALSE;
        }

        if (ciprefix(".hdl", buffer)) {
            if (!hdlwarn) {
                fprintf(cp_err, "Warning: Dot command .hdl is not supported, ingnored\n");
                fprintf(cp_err, "    line no. %d, %s", line_number, buffer);
                fprintf(cp_err, "    file %s\n", file_name);
                fprintf(cp_err, "    This message will be posted only once!\n\n");
                hdlwarn = TRUE;
            }
            tfree(buffer);
            continue;
        }
        if (ciprefix(".biaschk", buffer)) {
            if (!biaswarn) {
                fprintf(cp_err, "Warning: Dot command .biaschk is not supported, ingnored\n");
                fprintf(cp_err, "    This message will be posted only once!\n\n");
                biaswarn = TRUE;
            }
            tfree(buffer);
            continue;
        }
        /* now handle .include statements */
        if ((ciprefix(".include", buffer) || ciprefix(".inc", buffer)) &&
                (!lib_section || in_lib_section)) {

            char* y = NULL;
            char* s;

            struct card* newcard;

            struct compat tmpcomp;
            memset(&tmpcomp, 0, sizeof(tmpcomp));
            bool compset = FALSE;

            /* special treatment of special .inc commands */
            if (ciprefix(".incpslt", buffer)) {
                compset = TRUE;
                /* save the current compatibility status */
                tmpcomp.isset = newcompat.isset; /* at least one mode is set */
                tmpcomp.hs = newcompat.hs; /* HSPICE */
                tmpcomp.s3 = newcompat.s3; /* spice3 */
                tmpcomp.ll = newcompat.ll; /* all */
                tmpcomp.ps = newcompat.ps; /* PSPICE */
                tmpcomp.lt = newcompat.lt; /* LTSPICE */
                tmpcomp.ki = newcompat.ki; /* KiCad */
                tmpcomp.a = newcompat.a; /* whole netlist */
                tmpcomp.spe = newcompat.spe; /* spectre */
                tmpcomp.eg = newcompat.eg; /* EAGLE */
                tmpcomp.mc = newcompat.mc; /* to be set for 'make check' */
                tmpcomp.xs = newcompat.xs; /* XSPICE */
                /* save the new comptmode */
                newcompat.isset = TRUE; /* at least one mode is set */
                if (ciprefix(".incpslt", buffer)) {
                    newcompat.hs = FALSE;
                    newcompat.ps = TRUE;
                    newcompat.lt = TRUE;
                }
                else {
                    newcompat.hs = TRUE;
                    newcompat.ps = FALSE;
                    newcompat.lt = FALSE;
                }
                newcompat.s3 = FALSE;
                newcompat.ll = FALSE;
                newcompat.ki = FALSE;
                newcompat.a = FALSE;
                newcompat.spe = FALSE;
                newcompat.eg = FALSE;
                newcompat.mc = FALSE;
                newcompat.xs = FALSE;
            }

            inp_stripcomments_line(buffer, FALSE, TRUE);

            s = skip_non_ws(buffer); /* advance past non-space chars */

            s = get_quoted_token(s, &y);

            if (!y) {
                fprintf(cp_err, "Error: .include filename missing\n");
                if (sourcelineinfo) {
                    if (intfile)
                        fprintf(cp_err, "    While reading the netlist sent by the calling program\n");
                    else
                        fprintf(cp_err, "    While reading %s\n", sourcelineinfo);
                }
                tfree(buffer); /* was allocated by readline() */
                controlled_exit(EXIT_FAILURE);
            }

            {
                char* y_resolved = inp_pathresolve_at(y, dir_name);
                char* y_dir_name;
                FILE* newfp;
                static char oldpath[512];

                if (!y_resolved) {
                    /* try again with most recent .include path */
                    y_resolved = inp_pathresolve_at(y, oldpath);
                    if (!y_resolved) {
                        fprintf(cp_err, "Error: Could not find include file %s\n", y);
                        if (sourcelineinfo) {
                            if (intfile)
                                fprintf(cp_err, "    While reading the netlist sent by the calling program\n");
                            else
                                fprintf(cp_err, "    While reading %s\n", sourcelineinfo);
                        }
                        controlled_exit(EXIT_FAILURE);
                    }
                }

                /* test input file for its encoding */
                encoding = ENCODING_UNKNOWN;
                FILE* enfile = fopen(y_resolved, "rb");
                if (enfile) {
                    encoding = detect_file_encoding(enfile);
                    switch (encoding) {
                    case ENCODING_UTF8_WITH_BOM:
                    case ENCODING_UTF16LE_WITH_BOM:
                    case ENCODING_UTF16LE_NO_BOM:
                        fprintf(stdout, "Note: .include file '%s' encoding: %s\n", y, encoding_to_string(encoding));
                        break;
                    case ENCODING_BINARY:
                        fprintf(stderr, "Warning: Binary .inlude file '%s' is not supported, skipped!\n", y);
                        fclose(enfile);
                        continue;
                    default: /* do nothing */;
                    }
                    fclose(enfile);
                }

                newfp = fopen(y_resolved, "r");

                if (!newfp) {
                    fprintf(cp_err, "Error: .include statement failed.\n"
                                    "Could not open file\n%s\n", y_resolved);
                    if (y_resolved) {
                        if (intfile)
                            fprintf(cp_err, "    While reading the netlist sent by the calling program\n");
                        else
                            fprintf(cp_err, "    While reading %s\n", y_resolved);
                    }
                    perror("    Cause: ");
                    tfree(buffer); /* allocated by readline() above */
                    controlled_exit(EXIT_FAILURE);
                }

                y_dir_name = ngdirname(y_resolved);

                newcard = inp_read(
                    newfp, call_depth + 1, y_dir_name, y_resolved, NULL, FALSE, FALSE, encoding)
                    .cc; /* read stuff in include file into
                            netlist */

                strncpy(oldpath, y_dir_name, 511);

                /* if we don't have dir_name, e.g. when the netlist is loaded via
                circbyline, then set dir_name to first .include path found. */
                if (dir_name)
                    tfree(y_dir_name);
                else
                    dir_name = y_dir_name;
                tfree(y_resolved);

                (void)fclose(newfp);
            }

            /* Make the .include a comment */
            *buffer = '*';

            /* append `buffer' to the (cc, end) chain of decks */
            {
                if (end)
                    end = insert_new_line(
                            end, copy(buffer), line_number, end->linenum_orig, end->linesource);
                else
                    end = insert_new_line(
                            end, copy(buffer), line_number, 1, (char *)file_name);

                if (!cc)
                    cc = end;

                line_number++;
            }

            char* tmpstr = copy(nexttok(buffer));
            wl_append_word(&sourceinfo, &sourceinfo, tmpstr);

            /*  Set the compatibility mode flag to 1, if pslt is read. */
            for (tmpcard = newcard; tmpcard; tmpcard = tmpcard->nextcard) {
                if (compset)
                    tmpcard->compmod = 1;
                else
                    tmpcard->compmod = 0;
            }

            if (newcard) {
                if (newcompat.lt && !newcompat.a)
                    newcard = ltspice_compat(newcard);
                if (newcompat.ps && !newcompat.a)
                    newcard = pspice_compat(newcard);

                int line_number_inc = 1;
                end->nextcard = newcard;
                /* Renumber the lines */
                for (end = newcard; end && end->nextcard;
                    end = end->nextcard) {
                    end->linenum = line_number++;
                }
                end->linenum = line_number++; /* SJB - renumber last line */
                end->linenum_orig = line_number_inc++;
                /* renumber the last line */
            }

            /* Fix the buffer up a bit. */
            (void)memcpy(buffer + 1, "end of: ", 8);

            if (compset) {
                /* restore the previous compatibility status */
                newcompat.isset = tmpcomp.isset; /* at least one mode is set */
                newcompat.hs = tmpcomp.hs; /* HSPICE */
                newcompat.s3 = tmpcomp.s3; /* spice3 */
                newcompat.ll = tmpcomp.ll; /* all */
                newcompat.ps = tmpcomp.ps; /* PSPICE */
                newcompat.lt = tmpcomp.lt; /* LTSPICE */
                newcompat.ki = tmpcomp.ki; /* KiCad */
                newcompat.a = tmpcomp.a; /* whole netlist */
                newcompat.spe = tmpcomp.spe; /* spectre */
                newcompat.eg = tmpcomp.eg; /* EAGLE */
                newcompat.mc = tmpcomp.mc; /* to be set for 'make check' */
                newcompat.xs = tmpcomp.xs; /* XSPICE */
            }

        } /*  end of .include handling  */

        /* loop through 'buffer' until end is reached. Make all letters lower
         * case except for the commands given below. Special treatment for
         * commands 'hardcopy' and 'plot', where all letters are made lower
         * case except for the tokens following xlabel, ylabel and title.
         * These tokens may contain spaces, if they are enclosed in single or
         * double quotes. Single quotes are later on swallowed and disappear,
         * double quotes are printed. */
        /* The card as the deck wrote it, taken one statement before the
           reader lower cases it in place.  It is the only copy of the second
           spelling that a fold run ever has: everything downstream -- comment
           stripping, continuation stitching, .include, numparam, subcircuit
           expansion -- works on the folded text.  It is handed to the card
           below and read back by term_insert() through the card being parsed,
           so that a node interned from this card can be reported under the
           spelling that produced it.  doc/codex/issues/0068
           inp_osdi_strings() reads it too: the text in double quotes on a
           card of a Verilog-A module gets its capitals back from it, so a
           card that loses it on its way into the deck hands the module a
           lower cased string. */
        tfree(precase);
        precase = inp_case_folding() ? copy(buffer) : NULL;
        {
            char* s;
            /* A control command may be hidden behind the '*#' prefix, both
               inside a .control section and in an ordinary deck. Test the
               command whitelist below against the command itself, not
               against the prefix. */
            bool starhash = (buffer[0] == '*' && buffer[1] == '#');
            char* cbuf = starhash ? skip_ws(buffer + 2) : buffer;
            /* 'pre_' in front of a command says when it is run */
            if (ciprefix("pre_", cbuf))
                cbuf += 4;
            if (inp_case_folding()) {
#ifdef CIDER
                if (ciprefix(".model", buffer)) {
                    in_cider_model = is_cider_model(buffer);
#ifdef TRACE
                    printf("Found .model Cider model is %s\n",
                        (in_cider_model ? "ON" : "OFF"));
#endif
            }
                if (in_cider_model && turn_off_case_retention(buffer)) {
                    in_cider_model = 0;
#ifdef TRACE
                    printf("Cider model is OFF\n");
#endif
        }
#endif
                if (ciprefix("plot", buffer) || ciprefix("gnuplot", buffer) ||
                    ciprefix("hardcopy", buffer)) {
                    /* lower case excluded for tokens following title, xlabel,
                     * ylabel. tokens may contain spaces, then they have to be
                     * enclosed in quotes. keywords and tokens have to be
                     * separated by spaces. */
                    int j;
                    char t = ' ';
                    for (s = buffer; *s && (*s != '\n'); s++) {
                        *s = tolower_c(*s);
                        if (ciprefix("title", s)) {
                            /* jump beyond title */
                            for (j = 0; j < 5; j++) {
                                s++;
                                *s = tolower_c(*s);
                            }
                            while (*s == ' ')
                                s++;
                            if (!s || (*s == '\n'))
                                break;
                            /* check if single quote is at start of token */
                            else if (*s == '\'') {
                                s++;
                                t = '\'';
                            }
                            /* check if double quote is at start of token */
                            else if (*s == '\"') {
                                s++;
                                t = '\"';
                            }
                            else
                                t = ' ';
                            /* jump beyond token without lower casing */
                            while ((*s != '\n') && (*s != t))
                                s++;
                        }
                        else if (ciprefix("xlabel", s) || ciprefix("ylabel", s)) {
                            /* jump beyond xlabel, ylabel */
                            for (j = 0; j < 6; j++) {
                                s++;
                                *s = tolower_c(*s);
                            }
                            while (*s == ' ')
                                s++;
                            if (!s || (*s == '\n'))
                                break;
                            /* check if single quote is at start of token */
                            else if (*s == '\'') {
                                s++;
                                t = '\'';
                            }
                            /* check if double quote is at start of token */
                            else if (*s == '\"') {
                                s++;
                                t = '\"';
                            }
                            else
                                t = ' ';
                            /* jump beyond token without lower casing */
                            while ((*s != '\n') && (*s != t))
                                s++;
                        }
                    }
                }
                else if (ciprefix("print", buffer) ||
                    ciprefix("eprint", buffer) ||
                    ciprefix("eprvcd", buffer) ||
                    ciprefix("asciiplot", buffer)) {
                    /* lower case excluded for tokens following output redirection
                     * '>' */
                    bool redir = FALSE;
                    for (s = buffer; *s && (*s != '\n'); s++) {
                        if (*s == '>')
                            redir = TRUE; /* do not lower, but move to end of
                                             string */
                        if (!redir)
                            *s = tolower_c(*s);
                    }
                }
#ifdef CIDER
                else if (in_cider_model && !is_comment_or_blank(buffer) &&
                    (ciprefix(".model", buffer) || buffer[0] == '+')) {
                    s = keep_case_of_cider_param(buffer);
                }
                else if (line_contains_icfile(buffer)) {
                    s = keep_case_of_cider_param(buffer);
                }
#endif
#ifdef XSPICE
                /* lower case excluded for text in quotes for .model of code models
                   filesource, rable2d, table3d, d_state, d_source, d_process, d_cosim */
                else if (is_xspice_model(buffer)) {
                    s = keep_case_of_cider_param(buffer);
                }
#endif
                /* no lower case letters for lines beginning with: */
                else if (!(ciprefix(".lib", buffer) || ciprefix(".inc", buffer) ||
                    ((comfile || is_control || starhash) && (
                        ciprefix("write", cbuf) ||
                        ciprefix("wrdata", cbuf) ||
                        ciprefix("codemodel", cbuf) ||
                        ciprefix("osdi", cbuf) ||
                        ciprefix("echo", cbuf) || ciprefix("shell", cbuf) ||
                        ciprefix("endreply", cbuf) ||
                        ciprefix("source", cbuf) || ciprefix("cd", cbuf) ||
                        ciprefix("load", cbuf) || ciprefix("setcs", cbuf) ||
                        ciprefix("strcmp", cbuf) ||
                        ciprefix("strstr", cbuf) ||
                        circbyline_names_file(cbuf))))) {
                    /* lower case for all other lines */
                    for (s = buffer; *s && (*s != '\n'); s++)
                        *s = tolower_c(*s);
                }
                else {
                    /* s points to end of buffer for all cases not treated so far
                     */
                    for (s = buffer; *s && (*s != '\n'); s++)
                        ;
                }
                if (comfile || is_control || starhash)
                    keep_file_names(buffer, precase, &redirects);
            }
            else {
                /* Not folding.  An option card is lower cased all the
                   same, with its continuation lines.  The name of an
                   option and a keyword that an option takes as its value
                   are words of the language, read without regard to case
                   in every case mode, and what reads them was written for
                   the text that fold hands it: the pre-reads of inp.c,
                   inp_getopts() and the variables it makes,
                   cp_getvar("scale"), the strcmp() on the value of
                   method.  Without this `.OPTION SCALE=1u' is no scale
                   for the binning and `.OPTION METHOD=GEAR' is refused. */
                if (comfile || is_control)
                    opt_card.kind = OPT_CARD_NONE;
                else if (call_depth != 0 || cc != NULL) {
                    /* not the title */
                    char *text;
                    if (opt_card_line(buffer, shell_eol_continuation, &text))
                        fold_option_line(text);
                }
                /* s must still point to the end of the
                   buffer, exactly as the terminal else of the chain
                   above leaves it, so that the newline zapping and the
                   continuation logic below still work. */
                for (s = buffer; *s && (*s != '\n'); s++)
                    ;
            }
            if (is_control) {
                /* $variables and $vectors on an 'echo' line are left alone.
                   The whitelist above has already spared the rest of the
                   line, and folding the reference makes a variable created
                   by the equally spared 'setcs', 'strcmp' or 'strstr'
                   unreachable. A *ng_script file has always behaved this
                   way; a .control section now matches it. */
                /* add Inp_Path to buffer while keeping the sourcepath variable contents */
                if (ciprefix("set", buffer)) {
                    char* p;

                    p = skip_ws(buffer + 3); // Next word
                    if (cieqn(p, "sourcepath", 10) &&
                        skip_non_ws(p) == p + 10) {
                        p = strchr(buffer, ')');
                        if (p) {
                            *p = 0; // clear ) and insert Inp_Path in between
                            p = tprintf("%s %s ) %s", buffer,
                                Inp_Path ? Inp_Path : "", p + 1);
                            tfree(buffer);
                            buffer = p;
                            /* s points to end of buffer */
                            for (s = buffer; *s && (*s != '\n'); s++)
                                ;
                        }
                        else {
                            fprintf(stderr, "Warning: no closing parens found in 'set sourcepath' statement\n");
                        }
                    }
                }
            }

            if (!*s) {
                // fprintf(cp_err, "Warning: premature EOF\n");
            }
            *s = '\0'; /* Zap the newline. */

            if ((s - 1) >= buffer && s[- 1] == '\r') {
                /* Zap the carriage return under windows */
                s[- 1] = '\0';
            }
        }

        /* find the true .end command out of .endc, .ends, .endl, .end
         * (comments may follow) */
        if (ciprefix(".end", buffer))
            if ((buffer[4] == '\0') || isspace_c(buffer[4])) {
                found_end = TRUE;
                *buffer = '*';
            }

        if (shell_eol_continuation) {
            char *new_buffer = tprintf("+%s", buffer);

            tfree(buffer);
            buffer = new_buffer;
            /* The pre-fold text gets the '+' too: case_continuation()
               takes it up there, and the card that is stitched from this
               line would have no pre-fold text without it. */
            if (precase) {
                char *new_precase = tprintf("+%s", precase);

                tfree(precase);
                precase = new_precase;
            }
        }

        /* If \\ at end of line is found, next line in loop will get + (see
         * code above) */
        shell_eol_continuation = chk_for_line_continuation(buffer);
        /* and the pre-fold text loses its \\ as the card has */
        if (shell_eol_continuation && precase)
            (void) chk_for_line_continuation(precase);

        {
            end = insert_new_line(
                    end, copy(buffer), line_number++, line_number_orig++, sourcelineinfo);
            end->line_case = precase;
            precase = NULL;
            if (!cc)
                cc = end;
        }

        tfree(buffer);
    } /* end while ((buffer = readline(fp)) != NULL) */

    tfree(precase);

    if (!cc) /* No stuff here */
    {
        rv.line_number = line_number;
        rv.cc = cc;
        return rv;
    }

    /* files starting with *ng_script are user supplied command files */
    if (call_depth == 0 && ciprefix("*ng_script", cc->line))
        comfile = TRUE;

    if (call_depth == 0 && !comfile) {
        if (!cp_getvar("no_auto_gnd", CP_BOOL, NULL, 0) && !newcompat.ps)
            insert_new_line(cc, copy(".global gnd"), 1, 0, "internal");
        else {
            insert_new_line(
                cc, copy("* gnd is not set to 0 automatically "), 1, 0, "internal");
            fprintf(stdout, "Note: gnd in a subcircuit is not set to 0 automatically\n");
        }

        if (!newcompat.lt && !newcompat.ps && !newcompat.s3) {
            /* process all library section references */
            expand_section_references(cc, dir_name);
        }
    }

    /*
      add a terminal ".end" card
    */

    if (call_depth == 0 && !comfile)
        if (found_end == TRUE)
            end = insert_new_line(
                    end, copy(".end"), line_number++, line_number_orig++, end->linesource);

    /* Replace first line with the new title, if available */
    if (call_depth == 0 && !comfile && new_title) {
        tfree(cc->line);
        cc->line = new_title;
    }

    /* Strip or convert end-of-line comments.
       Afterwards stitch the continuation lines.
       If the line only contains an end-of-line comment then it is converted
       into a normal comment with a '*' at the start.  Some special handling
       if this is a command file or called from within a .control section. */
    inp_stripcomments_deck(cc->nextcard, comfile || is_control);

#ifdef CIDER
    inp_cider_models(cc->nextcard);
#endif

    inp_stitch_continuation_lines(cc->nextcard);

    rv.line_number = line_number;
    rv.cc = cc;
    return rv;
}



/* Returns true if path is an absolute path and false if it is a
 * relative path. No check is done for the existance of the path. */
inline static bool is_absolute_pathname(const char *path)
{
#ifdef _WIN32
    return !PathIsRelativeA(path);
#else
    return path[0] == DIR_TERM;
#endif
} /* end of funciton is_absolute_pathname */



#if 0

static bool
is_plain_filename(const char *p)
{
#if defined(_WIN32)
    return
        !strchr(p, DIR_TERM) &&
        !strchr(p, DIR_TERM_LINUX);
#else
    return
        !strchr(p, DIR_TERM);
#endif
}

#endif


FILE *inp_pathopen(const char *name, const char *mode)
{
    char * const path = inp_pathresolve(name);

    if (path) {
        FILE *fp = fopen(path, mode);
        txfree(path);
        return fp;
    }

    return (FILE *) NULL;
} /* end of function inp_pathopen */


/* for MultiByteToWideChar */
#if defined(__MINGW32__) || defined(_MSC_VER)
#ifndef EXT_ASC
#include <windows.h>
#endif
#endif

/*-------------------------------------------------------------------------*
  Look up the variable sourcepath and try everything in the list in order
  if the file isn't in . and it isn't an abs path name.
  *-------------------------------------------------------------------------*/

char *inp_pathresolve(const char *cname)
{
    struct variable *v;
    struct stat st;
    char* name;

#if defined(_WIN32)

    /* If variable 'mingwpath' is set: convert mingw /d/... to d:/... */
    if (cp_getvar("mingwpath", CP_BOOL, NULL, 0) &&
            cname[0] == DIR_TERM_LINUX && isalpha_c(cname[1]) &&
            cname[2] == DIR_TERM_LINUX) {
        DS_CREATE(ds, 100);
        if (ds_cat_str(&ds, cname) != 0) {
            fprintf(stderr, "Error: Unable to copy string while resolving path");
            controlled_exit(EXIT_FAILURE);
        }
        char *const buf = ds_get_buf(&ds);
        buf[0] = buf[1];
        buf[1] = ':';
        char * const resolved_path = inp_pathresolve(buf);
        ds_free(&ds);
        return resolved_path;
    }

    /* Try to overcome MAX_PATH path length limit by removing '/..' */
    name = get_windows_canonical_path(cname);
#else
    name = copy(cname);
#endif

    /* just try it */
    if (stat(name, &st) == 0)
        return name;

#if !defined(EXT_ASC) && (defined(__MINGW32__) || defined(_MSC_VER))
    wchar_t wname[BSIZE_SP];
    if (MultiByteToWideChar(CP_UTF8, 0, name, -1, wname, 2 * (int)strlen(name) + 1) == 0) {
        fprintf(stderr, "UTF-8 to UTF-16 conversion failed with 0x%x\n", GetLastError());
        fprintf(stderr, "%s could not be converted\n", name);
        tfree(name);
        return NULL;
    }
    if (_waccess(wname, 0) == 0)
        return name;
#endif

    /* fail if this was an absolute filename or if there is no sourcepath var
     */
    if (is_absolute_pathname(name) ||
            !cp_getvar("sourcepath", CP_LIST, &v, 0)) {
        tfree(name);
        return (char *) NULL;
    }

    {
        DS_CREATE(ds, 100);
        for (; v; v = v->va_next) {
            int rc_ds;
            ds_clear(&ds); /* empty buffer */

            switch (v->va_type) {
                case CP_STRING:
                    rc_ds = ds_cat_printf(&ds, "%s%s%s",
                            v->va_string, DIR_PATHSEP, name);
                    break;
                case CP_NUM:
                    rc_ds = ds_cat_printf(&ds, "%d%s%s",
                            v->va_num, DIR_PATHSEP, name);
                    break;
                case CP_REAL: /* This is foolish */
                    rc_ds = ds_cat_printf(&ds, "%g%s%s",
                            v->va_real, DIR_PATHSEP, name);
                    break;
                default:
                    fprintf(stderr,
                            "ERROR: enumeration value `CP_BOOL' or `CP_LIST' "
                            "not handled in inp_pathresolve\nAborting...\n");
                    tfree(name);
                    controlled_exit(EXIT_FAILURE);
            }

            if (rc_ds != 0) { /* unable to build string */
                (void) fprintf(cp_err,
                        "Error: Unable to build path name in inp_pathresolve");
                tfree(name);
                controlled_exit(EXIT_FAILURE);
            }

            /* Test if the file is found */
            {
                const char * const buf = ds_get_buf(&ds);
                if (stat(buf, &st) == 0) {
                    char * const buf_cpy = dup_string(
                            buf, ds_get_length(&ds));
                    ds_free(&ds);
                    tfree(name);
                    return buf_cpy;
                }
                /* Else contiue with next attempt */
            }
        } /* end of loop over linked variables */
        ds_free(&ds);
    } /* end of block trying to find a valid name */
    tfree(name);
    return (char *) NULL;
} /* end of function inp_pathresolve */


/* Figure out if name starts with: environmental variables (replace them),
   absolute path name, ~/ (expand the tilde), all others and return the
   path, if file exists. */
static char *inp_pathresolve_at(const char *name, const char *dir)
{
    /* the string might contain one or two environmental variables at its front:
    .lib $ENV1/filename
    .lib $ENV1\$ENV2\dirs\filename
    .lib $ENV1
    .lib $ENV1/$ENV2
    */
    if (name[0] == '$') {
        char* s, * s1 = NULL, * tmpnam, * tmpcurr, * tmpcurr2 = NULL;
        char* envvar, * envvar2 = NULL;
        bool secenv = FALSE;
        tmpcurr = tmpnam = copy(name);
        while (*tmpcurr != '\0') {
            if (*tmpcurr == '\\')
                *tmpcurr = '/';
            tmpcurr++;
        }
        tmpcurr = tmpnam;
        /* extract env variable, add rest of token to its contents */
        /* MS Windows directory separators */
        envvar = gettok_char(&tmpcurr, '/', FALSE, FALSE);
        if (envvar && ciprefix("/$", tmpcurr)) {
            tmpcurr2 = tmpcurr + 1;
            envvar2 = gettok_char(&tmpcurr2, '/', FALSE, FALSE);
            secenv = TRUE;
        }
        if (envvar && !secenv) {
            s = getenv(envvar + 1);
            if (s) {
                cp_vset(s, CP_STRING, envvar + 1);
                char* newname = tprintf("%s%s", s, tmpcurr);
                char* const r = inp_pathresolve(newname);
                tfree(newname);
                tfree(envvar);
                return r;
            }
            fprintf(stderr, "Error: Cannot read environmental variable %s\n", envvar + 1);
            controlled_exit(EXIT_BAD);
        }
        else if (envvar && envvar2) {
            s = getenv(envvar + 1);
            s1 = getenv(envvar2 + 1);
            if (s && s1) {
                char* newname = tprintf("%s/%s%s", s, s1, tmpcurr2);
                char* const r = inp_pathresolve(newname);
                tfree(newname);
                tfree(envvar);
                tfree(envvar2);
                return r;
            }
            if (!s)
                fprintf(stderr, "Error: Cannot read environmental variable %s\n", envvar + 1);
            if (!s1)
                fprintf(stderr, "Error: Cannot read environmental variable %s\n", envvar2 + 1);
            controlled_exit(EXIT_BAD);
        }
        else if (envvar && !envvar2 && secenv) {
            s = getenv(envvar + 1);/* skip "$" */
            envvar2 = copy(tmpcurr);
            s1 = getenv(envvar2 + 2);/* skip "$/" */
            if (s && s1) {
                char* newname = tprintf("%s/%s", s, s1);
                char* const r = inp_pathresolve(newname);
                tfree(newname);
                tfree(envvar);
                tfree(envvar2);
                return r;
            }
            if (!s)
                fprintf(stderr, "Error: Cannot read environmental variable %s\n", envvar + 1);
            if (!s1)
                fprintf(stderr, "Error: Cannot read environmental variable %s\n", envvar2 + 1);
            controlled_exit(EXIT_BAD);
        }

        /* no directory separator found, just use the env entry (must include file name) */
        envvar = tmpnam;
        s = getenv(envvar + 1);/* skip '$' */
        if (s) {
            cp_vset(s, CP_STRING, envvar + 1);
            char* const r = inp_pathresolve(s);
            tfree(envvar);
            return r;
        }
        fprintf(stderr, "Error: Cannot read environmental variable %s\n", envvar + 1);
        tfree(envvar);
        controlled_exit(EXIT_BAD);
    }

    /* if name is an absolute path name,
     *   or if we haven't anything to prepend anyway
     */
    if (is_absolute_pathname(name) || !dir || !dir[0]) {
        return inp_pathresolve(name);
    }

    /* expand "~/" */
    if (name[0] == '~' && name[1] == '/') {
        char * const y = cp_tildexpand(name);
        if (y) {
            char * const r = inp_pathresolve(y);
            txfree(y);
            return r;
        }
    }

    /*
     * Try in current dir and then in the actual dir the file was read.
     * Current dir . is needed to correctly support absolute paths in
     * sourcepath
     */

    {
        DS_CREATE(ds, 100);
        if (ds_cat_printf(&ds, ".%c%s", DIR_TERM, name) != 0) {
            (void) fprintf(cp_err,
                    "Error: Unable to build \".\" path name in inp_pathresolve_at");
            controlled_exit(EXIT_FAILURE);
        }
        char * const r = inp_pathresolve(ds_get_buf(&ds));
        ds_free(&ds);
        if (r != (char *) NULL) {
            return r;
        }
    }

    {
        DS_CREATE(ds, 100);
        int rc_ds = 0;
        rc_ds |= ds_cat_str(&ds, dir); /* copy the dir name */
        const size_t n = ds_get_length(&ds); /* end of copied dir name */

        /* Append a directory separator if not present already */
        const char ch_last = n > 0 ? dir[n - 1] : '\0';
        if (ch_last != DIR_TERM
#ifdef _WIN32
                && ch_last != DIR_TERM_LINUX
#endif
                ) {
            rc_ds |= ds_cat_char(&ds, DIR_TERM);
        }
        rc_ds |= ds_cat_str(&ds, name); /* append the file name */

        if (rc_ds != 0) {
            (void) fprintf(cp_err, "Error: Unable to build \"dir\" path name "
                    "in inp_pathresolve_at");
            controlled_exit(EXIT_FAILURE);
        }

        char * const r = inp_pathresolve(ds_get_buf(&ds));
        ds_free(&ds);
        return r;
    }
} /* end of function inp_pathresolve_at */



/*-------------------------------------------------------------------------*
 *  This routine reads a line (of arbitrary length), up to a '\n' or 'EOF' *
 *  and returns a pointer to the resulting null terminated string.         *
 *  The '\n' if found, is included in the returned string.                 *
 *  From: jason@ucbopal.BERKELEY.EDU (Jason Venner)                        *
 *  Newsgroups: net.sources                                                *
 *-------------------------------------------------------------------------*/

#define STRGROW 256

static char *readline(FILE *fd, FileEncoding encoding)
{
    int c;
    int memlen;
    char *strptr;
    int strlen;

    strlen = 0;
    memlen = STRGROW;
    strptr = TMALLOC(char, memlen);
    memlen -= 1; /* Save constant -1's in while loop */

    while ((c = getc(fd)) != EOF) {

        if (strlen == 0 && (c == '\t' || c == ' ')) /* Leading spaces away */
            continue;

        if (c == '\r')
            continue;

        if (encoding == ENCODING_UTF16LE_WITH_BOM || encoding == ENCODING_UTF16LE_NO_BOM)
            if (c == 0)
                continue;

        strptr[strlen++] = (char) c;

        if (strlen >= memlen) {
            memlen += STRGROW;
            if ((strptr = TREALLOC(char, strptr, memlen + 1)) == NULL)
                return (NULL);
        }

        if (c == '\n')
            break;
    }

    if (!strlen) {
        tfree(strptr);
        return (NULL);
    }

    // strptr[strlen] = '\0';
    /* Trim the string */
    strptr = TREALLOC(char, strptr, strlen + 1);
    strptr[strlen] = '\0';

    return (strptr);
}


/* Next occurrence of 'what' in 'str' that is not inside a single or double
   quoted span, case insensitively if 'ci'.  A quoted run is a file name or
   a message, never a node name; inp_stripcomments_line() skips quoted runs
   the same way at inpcom.c:3720-3735.  A caller that resumes the scan past
   a hit starts with a fresh quote state, which is correct because a hit is
   never returned from inside a quoted run. */

static char *unquoted_hit(char *str, const char *what, bool ci)
{
    char quote = '\0';
    size_t len = strlen(what);

    for (; *str; str++) {
        if (quote) {
            if (*str == quote)
                quote = '\0';
            continue;
        }
        if (*str == '"' || *str == '\'') {
            quote = *str;
            continue;
        }
        if (ci ? ciprefix(what, str) : (strncmp(str, what, len) == 0))
            return str;
    }

    return NULL;
}


/* Replace "gnd" by " 0 "
   Delimiters of gnd may be ' ' or ',' or '(' or ')',
   may be disabled by setting variable no_auto_gnd.
   If called by KiCad, replace /gnd and /0 by 0 */

static void inp_fix_gnd_name(struct card *c)
{
    bool found_subckt = FALSE;
    int skip_control = 0;
    for (; c; c = c->nextcard) {
        char *gnd = c->line;
        bool replaced = FALSE;

        // if there is a comment, go to next line
        if (*gnd == '*')
            continue;

        /* Command text is not netlist text.  This pass runs before
           inp_spsource() cuts the control section out of the deck, so a
           'gnd' in an echo, shell, write or file name argument would be
           rewritten as if it were a node.  Track .control nesting the way
           inp_rem_unused_models() does.  The reader's case-preserving
           whitelist (inpcom.c:1912-1923) fires only inside .control, on a
           '*#' command or in a command file: '*#' is covered by the '*'
           test above and a command file never reaches this function, so
           skipping the control section covers the whole whitelist. */
        if (ciprefix(".control", gnd)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", gnd)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0)
            continue;

        /* a library or include reference is a path, not a node list */
        if (ciprefix(".lib", gnd) || ciprefix(".inc", gnd))
            continue;

        /* if inside of a subcircuit, and compatmode is ps,
           and node gnd is on the .subckt line, don't replace gnd */
        if (newcompat.ps) {
           if (ciprefix(".subckt", c->line) && search_plain_identifier(c->line, "gnd"))
                found_subckt = TRUE;
            if (ciprefix(".ends", c->line))
                found_subckt = FALSE;
        }

        // if there is a subcircuit or no gnd, go to next line
        if (found_subckt || (!cistrstr(gnd, "gnd") && !strstr(gnd, "/0")))
            continue;

        // a gnd node will not occur in the first token of the line
        gnd = nexttok(gnd);

        // replace "?gnd?" by "? 0 ?", ? being a ' '  ','  '('  ')'.
        while ((gnd = unquoted_hit(gnd, "gnd", TRUE)) != NULL) {
            if ((isspace_c(gnd[-1]) || gnd[-1] == '(' || gnd[-1] == ',') &&
                    (isspace_c(gnd[3]) || gnd[3] == ')' || gnd[3] == ',')) {
                memcpy(gnd, " 0 ", 3);
                replaced = TRUE;
            }
            gnd += 3;
        }

        // Special treatment for KiCad: replace local /gnd and /0 by 0
        if (newcompat.ki) {
            /* replace local "/gnd" by "  0 " */
            gnd = c->line;
            // a gnd node will not occur in the first token of the line
            gnd = nexttok(gnd);
            while ((gnd = unquoted_hit(gnd, "/gnd", TRUE)) != NULL) {
                if ((isspace_c(gnd[-1]) || gnd[-1] == '(' || gnd[-1] == ',') &&
                        (isspace_c(gnd[4]) || gnd[4] == ')' || gnd[4] == ',')) {
                    memcpy(gnd, "  0 ", 4);
                    replaced = TRUE;
                }
                gnd += 4;
            }
            // replace " /0 " by "  0 "
            gnd = c->line;
            // a gnd node will not occur in the first token of the line
            gnd = nexttok(gnd);
            while ((gnd = unquoted_hit(gnd, "/0", FALSE)) != NULL) {
                if ((isspace_c(gnd[-1]) || gnd[-1] == '(' || gnd[-1] == ',') &&
                    (isspace_c(gnd[2]) || gnd[2] == ')' || gnd[2] == ',')) {
                    gnd[0] = ' ';
                    replaced = TRUE;
                }
                gnd += 2;
            }
        }

        // now remove the extra white spaces around 0
        if (replaced)
            c->line = inp_remove_ws(c->line);
    }
}


/* The card that if_run() makes of a command which takes a node, tf
   v(out,gnd) vin: gnd on it is ground under the rule above, as on the
   card of a deck, and with no_auto_gnd it is a name as any other.  Takes
   the line, a string of its own, and returns it or the string that has
   taken its place, which is not longer. */

char *inp_fix_gnd_command(char *line)
{
    struct card c;

    if (cp_getvar("no_auto_gnd", CP_BOOL, NULL, 0))
        return line;

    memset(&c, 0, sizeof(c));
    c.line = line;
    inp_fix_gnd_name(&c);

    return c.line;
}

/*
 * transform a VCVS "gate" instance into a XSPICE instance
 *
 *   Exx  out+ out-  <VCVS>  {nand|nor|and|or}(n)
 *   +  in[1]+ in[1]- ... in[n]+ in[n]-
 *   +  x1,y1 x2,y2
 * ==>
 *   Axx  %vd[ in[1]+ in[1]- ... in[n]+ in[n]- ]
 *   +    %vd( out+ out- )  Exx
 *   .model Exx multi_input_pwd ( x = [x1 x2] x = [y1 y2] model =
 * {nand|nor|and|or} )
 *
 * fixme,
 *   `n' is not checked
 *   the x,y list is fixed to length 2
 */

static int inp_chk_for_multi_in_vcvs(struct card *c, int *line_number)
{
    char *fcn_b, *line;

    line = c->line;
    if (((fcn_b = cistrstr(line, "nand(")) != NULL ||
         (fcn_b = cistrstr(line, "and(")) != NULL ||
         (fcn_b = cistrstr(line, "nor(")) != NULL ||
         (fcn_b = cistrstr(line, "or(")) != NULL) &&
        isspace_c(fcn_b[-1])) {
#ifndef XSPICE
        fprintf(stderr,
                "\n"
                "Error: XSPICE is required to run the 'multi-input "
                "pwl' option in line %d\n"
                "  %s\n"
                "\n"
                "See manual chapt. 31 for installation "
                "instructions\n",
                *line_number, line);
        controlled_exit(EXIT_BAD);
#else
        char keep, *comma_ptr, *xy_values1[5], *xy_values2[5];
        char *out_str, *ctrl_nodes_str,
             *xy_values1_b = NULL, *ref_str, *fcn_name,
             *fcn_e = NULL, *out_b, *out_e, *ref_e;
        char *m_instance, *m_model;
        char *xy_values2_b = NULL, *xy_values1_e = NULL,
             *ctrl_nodes_b = NULL, *ctrl_nodes_e = NULL;
        int xy_count1, xy_count2;
        bool ok = FALSE;

        do {
            ref_e = skip_non_ws(line);

            out_b = skip_ws(ref_e);

            out_e = skip_back_ws(fcn_b, out_b);
            if (out_e <= out_b)
                break;

            fcn_e = strchr(fcn_b, '(');

            ctrl_nodes_b = strchr(fcn_e, ')');
            if (!ctrl_nodes_b)
                break;
            ctrl_nodes_b = skip_ws(ctrl_nodes_b + 1);

            comma_ptr = strchr(ctrl_nodes_b, ',');
            if (!comma_ptr)
                break;

            xy_values1_b = skip_back_ws(comma_ptr, ctrl_nodes_b);
            if (xy_values1_b[-1] == '}') {
                while (--xy_values1_b >= ctrl_nodes_b)
                    if (*xy_values1_b == '{')
                        break;
            } else {
                xy_values1_b = skip_back_non_ws(xy_values1_b, ctrl_nodes_b);
            }
            if (xy_values1_b <= ctrl_nodes_b)
                break;

            ctrl_nodes_e = skip_back_ws(xy_values1_b, ctrl_nodes_b);
            if (ctrl_nodes_e <= ctrl_nodes_b)
                break;

            xy_values1_e = skip_ws(comma_ptr + 1);
            if (*xy_values1_e == '{') {
                xy_values1_e = inp_spawn_brace(xy_values1_e);
            } else {
                xy_values1_e = skip_non_ws(xy_values1_e);
            }
            if (!xy_values1_e)
                break;

            xy_values2_b = skip_ws(xy_values1_e);

            ok = TRUE;
        } while (0);

        if (!ok) {
            fprintf(stderr, "ERROR: malformed line: %s\n", line);
            fprintf(stderr, "    line no. %d of file %s\n", c->linenum_orig, c->linesource);
            controlled_exit(EXIT_FAILURE);
        }

        ref_str = copy_substring(line, ref_e);
        out_str = copy_substring(out_b, out_e);
        fcn_name = copy_substring(fcn_b, fcn_e);
        ctrl_nodes_str = copy_substring(ctrl_nodes_b, ctrl_nodes_e);

        keep = *xy_values1_e;
        *xy_values1_e = '\0';
        xy_count1 =
            get_comma_separated_values(xy_values1, xy_values1_b);
        *xy_values1_e = keep;

        xy_count2 = get_comma_separated_values(xy_values2, xy_values2_b);

        // place restrictions on only having 2 point values; this can
        // change later
        if (xy_count1 != 2 && xy_count2 != 2)
            fprintf(stderr,
                    "ERROR: only expecting 2 pair values for "
                    "multi-input vcvs!\n");

        m_instance = tprintf("%s %%vd[ %s ] %%vd( %s ) %s", ref_str,
                             ctrl_nodes_str, out_str, ref_str);
        m_instance[0] = 'a';

        m_model = tprintf(".model %s multi_input_pwl ( x = [%s %s] y "
                          "= [%s %s] model = \"%s\" )",
                          ref_str, xy_values1[0], xy_values2[0], xy_values1[1],
                          xy_values2[1], fcn_name);

        tfree(ref_str);
        tfree(out_str);
        tfree(fcn_name);
        tfree(ctrl_nodes_str);
        tfree(xy_values1[0]);
        tfree(xy_values1[1]);
        tfree(xy_values2[0]);
        tfree(xy_values2[1]);

        *c->line = '*';
        c = insert_new_line(c, m_instance, (*line_number)++, c->linenum_orig, c->linesource);
        c = insert_new_line(c, m_model, (*line_number)++, c->linenum_orig, c->linesource);
#endif
        return 1;
    } else {
        return 0;       // No keyword match. */
    }
}

/* replace the E and G source FREQ function by an XSPICE xfer instance
 * (used by Touchstone to netlist converter programs).
 * E1 n1 n2 FREQ {expression} = DB values ...
 * will become
 * B1_gen 1_gen 0 v = expression
 * A1_gen 1_gen %d(n1 n2) 1_gen
 * .model 1_gen xfer db=true table=[ values ]
 */

static void replace_freq(struct card *c, int *line_number)
{
#ifdef XSPICE
    char *line, *e, *e_e, *n1, *n1_e, *n2, *n2_e=NULL, *freq;
    char *expr, *expr_e, *in, *in_e=NULL, *keywd, *cp, *list, *list_e;
    int   db, ri, rad, got_key, diff;
    char  pt, key[4];

    line = c->line;

    /* First token is a node name. */

    e = line + 1;
    e_e = skip_non_ws(e);
    n1 = skip_ws(e_e);
    n1_e = skip_non_ws(n1);
    freq = cistrstr(n1_e, "freq");
    if (!freq || !isspace_c(freq[-1]) || !isspace_c(freq[4]))
        return;
    n2 = skip_ws(n1_e);
    if (n2 == freq) {
        n2 = NULL;
    } else {
        n2_e = skip_non_ws(n2);
        if (freq != skip_ws(n2_e)) // Three nodes or another keyword.
            return;
    }

    /* Isolate the input expression. */

    expr = skip_ws(freq + 4);
    if (*expr != '{')
        return;
    expr = skip_ws(expr + 1);
    expr_e = strchr(expr, '}');
    if (!expr_e)
        return;
    skip_back_ws(expr_e, expr);

    /* Is the expression just a node name, or v(node) or v(node1, node2)? */

    in = NULL;
    diff = 0;
    if (*expr < '0' || *expr > '9') {
        for (in_e = expr; in_e < expr_e; ++in_e) {
            if ((*in_e < '0' || *in_e > '9') &&
                (tolower_c(*in_e) < 'a' || tolower_c(*in_e) > 'z') &&
                *in_e != '_')
            break;
        }
        if (in_e == expr_e) {
            /* A simple identifier. */

            in = expr;
        }
    }
    if (tolower_c(expr[0]) == 'v' && expr[1] == '(' && expr_e[-1] == ')') {
        in = expr + 2;
        in_e = expr_e - 1;
        cp = strchr(in, ',');
        diff =  (cp && cp < in_e); // Assume v(n1, n2)
    }

    /* Look for a keyword.  Previous processing may put braces around it. */

    keywd = skip_ws(expr_e + 1);
    if (*keywd == '=')
        keywd = skip_ws(keywd + 1);

    db = 1;
    rad = 0;
    ri = 0;
    do {
        if (!keywd)
            return;
        list = keywd; // Perhaps not keyword
        if (*keywd == '{')
            ++keywd;
        cp = key;
        while (*keywd && !isspace_c(*keywd) && *keywd != '}' &&
               cp - key < (long)(sizeof key - 1)) {
            *cp++ = *keywd++;
        }
        *cp = 0;
        if (*keywd == '}')
            ++keywd;
        if (!isspace_c(*keywd))
            return;

        /* Parse the format keyword, if any. */

        got_key = 0;
        if (cieq(key, "mag")) {
            db = 0;
            got_key = 1;
        } else if (cieq(key, "db")) {
            db = 1;
            got_key = 1;
        } else if (cieq(key, "rad")) {
            rad = 1;
            got_key = 1;
        } else if (cieq(key, "deg")) {
            rad = 0;
            got_key = 1;
        } else if (cieq(key, "r_i")) {
            ri = 1;
            got_key = 1;
        }

        /* Get the list of values. */

        if (got_key)
            list = skip_ws(keywd);
        if (!list)
            return;
        keywd = list;
    } while(got_key);

    list_e = list + strlen(list) - 1;
    skip_back_ws(list_e, list);
    if (list >= list_e)
        return;

    /* All good, rewrite the line.
     * Macro BSTR is used to pass counted string arguments to tprintf().
     */

#define BSTR(s) (int)(s##_e - s), s

    pt = (elem_letter(line) == 'e') ? 'v' : 'i';
    *line = '*';    // Make a comment
    if (in) {
        /* Connect input nodes directly. */

        if (diff) {
            /* Differential input. */

            if (n2) {
                line = tprintf("a_gen_%.*s %%vd(%.*s) %%%cd(%.*s %.*s) "
                           "gen_model_%.*s",
                           BSTR(e), BSTR(in), pt, BSTR(n1), BSTR(n2), BSTR(e));
            } else {
                line = tprintf("a_gen_%.*s %%vd(%.*s) %%%c(%.*s) "
                               "gen_model_%.*s",
                               BSTR(e), BSTR(in), pt, BSTR(n1), BSTR(e));
            }
        } else {
            /* Single node input. */

            if (n2) {
                line = tprintf("a_gen_%.*s %.*s  %%%cd(%.*s %.*s) "
                               "gen_model_%.*s",
                               BSTR(e), BSTR(in), pt, BSTR(n1), BSTR(n2),
                               BSTR(e));
            } else {
                line = tprintf("a_gen_%.*s %.*s %%%c(%.*s) gen_model_%.*s",
                               BSTR(e), BSTR(in), pt, BSTR(n1), BSTR(e));
            }
        }
    } else {
        /* Use a B-source for input. */

        line = tprintf("b_gen_%.*s gen_node_%.*s 0 v=%.*s",
                       BSTR(e), BSTR(e), BSTR(expr));
        c = insert_new_line(c, line, (*line_number)++, c->linenum_orig, c->linesource);
        if (n2) {
            line = tprintf("a_gen_%.*s gen_node_%.*s  %%%cd(%.*s %.*s) "
                           "gen_model_%.*s",
                           BSTR(e), BSTR(e), pt, BSTR(n1), BSTR(n2), BSTR(e));
        } else {
            line = tprintf("a_gen_%.*s gen_node_%.*s %%%c(%.*s) "
                           "gen_model_%.*s",
                           BSTR(e), BSTR(e), pt, BSTR(n1), BSTR(e));
        }
    }
    c = insert_new_line(c, line, (*line_number)++, c->linenum_orig, c->linesource);

    line = tprintf(".model gen_model_%.*s xfer %s table = [%.*s]",
                   BSTR(e),
                   ri ? "r_i=true" : rad ? "rad=true" : !db ? "db=false" : "",
                   BSTR(list));
     c = insert_new_line(c, line, (*line_number)++, c->linenum_orig, c->linesource);
#endif
}

/* Convert some E and G-source variants to XSPICE code models. */

static void inp_chk_for_e_source_to_xspice(struct card *c, int *line_number)
{
    int skip_control = 0;

    for (; c; c = c->nextcard) {

        char *line = c->line;

        /* there is no e source inside .control ... .endc */
        if (ciprefix(".control", line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (elem_letter(line) == 'e' && inp_chk_for_multi_in_vcvs(c, line_number))
            continue;
        if (elem_letter(line) != 'e' && elem_letter(line) != 'g')
            continue;

        /* Is it the FREQ form with S-parameter table? */

        replace_freq(c, line_number);
    }
}

/* If ngspice is started with option -a, then variable 'autorun'
 * will be set and a control section is inserted to try and ensure
 * some analysis is done;
 *
 *   .control
 *   strcmp __flag $curplot const
 *   if $__flag eq 0
 *     run
 *   end
 *   write rawfile   ; if rawfile given
 *   .endc
 *
 * The effect is that "run" is executed if there was no previous
 * analysis.
 */
static void inp_add_control_section(struct card *deck, int *line_number)
{
    static const char * const cards[] =
        {".control", "strcmp __flag $curplot const", "if $__flag eq 0",
         "  run", "end", NULL};
    const char   * const *lp;
    struct card   *c, *prev_card = NULL, *last_end = NULL;
    char           rawfile[1000], *line;

    for (c = deck; c; c = c->nextcard) {
        if (ciprefix(".end", c->line))
            last_end = prev_card;
        prev_card = c;
    }

    if (last_end)
        prev_card = last_end;
    for (lp = cards; *lp; ++lp)
        prev_card = insert_new_line(prev_card, copy(*lp), (*line_number)++, 0, "internal");
    if (cp_getvar("rawfile", CP_STRING, rawfile, sizeof(rawfile))) {
        line = tprintf("write %s", rawfile);
        prev_card = insert_new_line(prev_card, line, (*line_number)++, 0, "internal");
    }
    insert_new_line(prev_card, copy(".endc"), (*line_number)++, 0, "internal");
}


/* overwrite shell-style end-of-line continuation '\\' with spaces,
 *   and return TRUE when found */
static bool chk_for_line_continuation(char *line)
{
    if (*line != '*' && *line != '$') {

        char *ptr = skip_back_ws(strchr(line, '\0'), line);

        if ((ptr - 2 >= line) && (ptr[-1] == '\\') && (ptr[-2] == '\\')) {
            ptr[-1] = ' ';
            ptr[-2] = ' ';
            return TRUE;
        }
    }

    return FALSE;
}


//
// change .macro --> .subckt
//        .eom   --> .ends
//        .subckt name 1 2 3 params: w=9u l=180n -->
//                               .subckt name 1 2 3 w=9u l=180n
//        .subckt name (1 2 3) --> .subckt name 1 2 3
//        x1 (1 2 3)      --> x1 1 2 3
//        .param func1(x,y) = {x*y} --> .func func1(x,y) {x*y}

static void inp_fix_macro_param_func_paren_io(struct card *card)
{
    char *str_ptr, *new_str;

    for (; card; card = card->nextcard) {

        if (*card->line == '*')
            continue;

        if (ciprefix(".macro", card->line) || ciprefix(".eom", card->line)) {
            str_ptr = skip_non_ws(card->line);

            if (ciprefix(".macro", card->line)) {
                new_str = tprintf(".subckt%s", str_ptr);
            }
            else {
                new_str = tprintf(".ends%s", str_ptr);
            }

            tfree(card->line);
            card->line = new_str;
        }

        if (ciprefix(".subckt", card->line) || ciprefix("x", card->line)) {
            /* remove () */

            str_ptr = skip_token(card->line);     // Skip over .subckt.
            if (ciprefix(".subckt", card->line))
                str_ptr = skip_token(str_ptr);    // Skip over subckt name.

            if (*str_ptr == '(') {
                *str_ptr = ' ';
                while (*str_ptr != '\0') {
                    if (*str_ptr == ')') {
                        *str_ptr = ' ';
                        break;
                    }
                    str_ptr++;
                }

                /* Remove the extra white spaces just introduced */
                card->line = inp_remove_ws(card->line);
            }
        }

        if (ciprefix(".para", card->line)) {
            bool is_func = FALSE;

            str_ptr = skip_token(card->line); // skip over .param
            while (!isspace_c(*str_ptr) && *str_ptr != '=') {
                if (*str_ptr == '(')
                    is_func = TRUE;
                str_ptr++;
            }

            if (is_func) {
                str_ptr = strchr(card->line, '=');
                if (str_ptr)
                    *str_ptr = ' ';
                str_ptr = card->line + 1;
                str_ptr[0] = 'f';
                str_ptr[1] = 'u';
                str_ptr[2] = 'n';
                str_ptr[3] = 'c';
                str_ptr[4] = ' ';
            }
//            fprintf(stdout, "%s\n", card->line);
        }
    }
}


static char *get_instance_subckt(char *line)
{
    char *end_ptr, *inst_name_ptr;
    char *equal_ptr = strchr(line, '=');

    // see if instance has parameters
    if (equal_ptr) {
        end_ptr = skip_back_ws(equal_ptr, line);
        end_ptr = skip_back_non_ws(end_ptr, line);
    }
    else {
        end_ptr = strchr(line, '\0');
    }

    end_ptr = skip_back_ws(end_ptr, line);

    inst_name_ptr = skip_back_non_ws(end_ptr, line);

    return copy_substring(inst_name_ptr, end_ptr);
}


static char *get_subckt_model_name(char *line)
{
    char *name, *end_ptr;

    name = skip_token(line); // Eat .subckt or .model
    end_ptr = skip_non_ws(name);
    return copy_substring(name, end_ptr);
}


static char *get_model_name(char *line, int num_terminals)
{
    char *beg_ptr, *end_ptr;
    int i = 0;

    beg_ptr = skip_token(line); // Eat device name.
    for (i = 0; i < num_terminals; i++)
        beg_ptr = skip_token(beg_ptr); // Eat terminal.

    if (elem_letter(line) == 'r') { /* special dealing for r models */
        if ((*beg_ptr == '+') || (*beg_ptr == '-') ||
                isdigit_c(*beg_ptr)) { /* looking for a value before model */
            beg_ptr = skip_token(beg_ptr); /* Skip the value, */
        }
        else if (*beg_ptr == '{') { /* or an expression, which may hold blanks */
            char *v = beg_ptr;
            char *e = gettok_char(&v, '}', TRUE, TRUE);
            if (e) {
                tfree(e);
                beg_ptr = v;
            }
        }
    }
    end_ptr = skip_non_ws(beg_ptr);
    return copy_substring(beg_ptr, end_ptr);
}


static char *get_model_type(char *line)
{
    char *beg_ptr;

    if (!ciprefix(".model", line))
        return NULL;

    beg_ptr = skip_token(line);    /* Eat .model */
    beg_ptr = skip_token(beg_ptr); /* Eat model name. */
    return gettok_noparens(&beg_ptr);
}


static char *get_adevice_model_name(char *line)
{
    char *ptr_end, *ptr_beg;

    ptr_end = skip_back_ws(strchr(line, '\0'), line);
    ptr_beg = skip_back_non_ws(ptr_end, line);

    return copy_substring(ptr_beg, ptr_end);
}


/*
 *   To distinguish modelname tokens from other tokens
 *   by checking if token is not a valid ngspice number
 */
static int is_a_modelname(char *s, const char* line)
{
    char *st;
    double testval;
        int error = 0;
        char* evalrc;

    /*token contains a '=' */
    if (strchr(s, '='))
        return FALSE;
    /* first characters not allowed in model name (including '\0')*/
    if (strchr("{*^@\\\'", s[0]))
        return FALSE;

    /* RKM: r100 4k7 are  valid numbers for resistors,
       so not valid model names. */
    if (newcompat.lt && elem_letter(line) == 'r') {
        evalrc = s;
        INPevaluateRKM_R(&evalrc, &error, 0);
        if (*evalrc == '\0' && !error)
            return FALSE;
    }
    if (newcompat.lt && elem_letter(line) == 'c') {
        evalrc = s;
        INPevaluateRKM_C(&evalrc, &error, 0);
        if (*evalrc == '\0' && !error)
            return FALSE;
    }
    if (newcompat.lt && elem_letter(line) == 'l') {
        evalrc = s;
        INPevaluateRKM_L(&evalrc, &error, 0);
        if (*evalrc == '\0' && !error)
            return FALSE;
    }
    /* first character of model name is character from alphabet */
    if (isalpha_c(s[0]))
        return TRUE;

    /* not beeing a valid number */
    testval = strtod(s, &st);
    /* conversion failed, so no number */
    if (eq(s, st)) {
        return TRUE;
    }

    /* test if we have a true number */
    if (*st == '\0' || isspace_c(*st)) {
        return FALSE;
    }

    /* look for the scale factor (alphabetic) and skip it.
     * INPevaluate will not do it because is does not swallow
     * the scale factor from the string.
     */
    switch (*st) {
        case 't':
        case 'T':
        case 'g':
        case 'G':
        case 'k':
        case 'K':
        case 'u':
        case 'U':
        case 'n':
        case 'N':
        case 'p':
        case 'P':
        case 'f':
        case 'F':
        case 'a':
        case 'A':
            st = st + 1;
            break;
        case 'm':
        case 'M':
            if (((st[1] == 'E') || (st[1] == 'e')) &&
                    ((st[2] == 'G') || (st[2] == 'g'))) {
                st = st + 3; /* Meg */
            }
            else if (((st[1] == 'I') || (st[1] == 'i')) &&
                    ((st[2] == 'L') || (st[2] == 'l'))) {
                st = st + 3; /* Mil */
            }
            else {
                st = st + 1; /* m, milli */
            }
            break;
        default:
            break;
    }
    /* test if we have a true scale factor */
    if (*st == '\0' || isspace_c(*st))
        return FALSE;

    /* test if people use Ohms, F, H for RLC, like pF or uOhms */
    if (ciprefix("ohms", st))
        st = st + 4;
    else if (ciprefix("farad", st))
        st = st + 5;
    else if (ciprefix("henry", st))
        st = st + 5;
    else if ((*st == 'f') || (*st == 'F') || (*st == 'h') || (*st == 'H'))
        st = st + 1;
    if (*st == '\0' || isspace_c(*st)) {
        return FALSE;
    }

    /* token starts with non alphanum character */
    return TRUE;
}


struct nlist {
    char **names;
    int num_names;
    int size;
};


static const char *nlist_find(const struct nlist *nlist, const char *name)
{
    int i;
    for (i = 0; i < nlist->num_names; i++)
        if (ng_ideq(nlist->names[i], name))
            return nlist->names[i];
    return NULL;
}

#if 0 /* see line 2452 */
static const char *nlist_model_find(
        const struct nlist *nlist, const char *name)
{
    int i;
    for (i = 0; i < nlist->num_names; i++)
        if (model_name_match(nlist->names[i], name, !inp_case_folding()))
            return nlist->names[i];
    return NULL;
}
#endif

static void nlist_adjoin(struct nlist *nlist, char *name)
{
    if (nlist_find(nlist, name)) {
        tfree(name);
        return;
    }

    if (nlist->num_names >= nlist->size)
        nlist->names = TREALLOC(char *, nlist->names, nlist->size *= 2);

    nlist->names[nlist->num_names++] = name;
}


static struct nlist *nlist_allocate(int size)
{
    struct nlist *t = TMALLOC(struct nlist, 1);

    t->names = TMALLOC(char *, size);
    t->size = size;

    return t;
}


static void nlist_destroy(struct nlist *nlist)
{
    int i;
    for (i = 0; i < nlist->num_names; i++)
        tfree(nlist->names[i]);

    tfree(nlist->names);
    tfree(nlist);
}


static void get_subckts_for_subckt(struct card *start_card, char *subckt_name,
        struct nlist *used_subckts, struct nlist *used_models,
        bool has_models)
{
    struct card *card;
    int first_new_subckt = used_subckts->num_names;

    bool found_subckt = FALSE;
    int i, fence;

    for (card = start_card; card; card = card->nextcard) {

        char *line = card->line;

        /* no models embedded in these lines */
        if (strchr("*vibefghkt", elem_letter(line)))
            continue;

        if ((ciprefix(".ends", line) || ciprefix(".eom", line)) &&
                found_subckt)
            break;

        if (ciprefix(".subckt", line) || ciprefix(".macro", line)) {
            char *curr_subckt_name = get_subckt_model_name(line);

            if (ng_ideq(curr_subckt_name, subckt_name))
                found_subckt = TRUE;

            tfree(curr_subckt_name);
        }

        if (found_subckt) {
            if (elem_letter(line) == 'x') {
                char *inst_subckt_name = get_instance_subckt(line);
                nlist_adjoin(used_subckts, inst_subckt_name);
            }
            else if (elem_letter(line) == 'a') {
                char *model_name = get_adevice_model_name(line);
                nlist_adjoin(used_models, model_name);
            }
            else if (has_models) {
                int num_terminals = get_number_terminals(line);
                if (num_terminals != 0) {
                    char *model_name = get_model_name(line, num_terminals);
                    if (is_a_modelname(model_name, line))
                        nlist_adjoin(used_models, model_name);
                    else
                        tfree(model_name);
                }
            }
        }
    }

    // now make recursive call on instances just found above
    fence = used_subckts->num_names;
    for (i = first_new_subckt; i < fence; i++)
        get_subckts_for_subckt(start_card, used_subckts->names[i],
                used_subckts, used_models, has_models);
}


/*
  iterate through the deck and comment out unused subckts, models
  (don't want to waste time processing everything)
  also comment out .param lines with no parameters defined
*/

void comment_out_unused_subckt_models(struct card *start_card)
{
    struct card *card;
    struct nlist *used_subckts, *used_models;
    int i = 0, fence;
    bool processing_subckt = FALSE, remove_subckt = FALSE, has_models = FALSE;
    int skip_control = 0, nested_subckt = 0;

    used_subckts = nlist_allocate(100);
    used_models = nlist_allocate(100);

    for (card = start_card; card; card = card->nextcard) {
        if (ciprefix(".model", card->line))
            has_models = TRUE;
        if (ciprefix(".cmodel", card->line))
            has_models = TRUE;
        if (ciprefix(".para", card->line) && !strchr(card->line, '='))
            *card->line = '*';
    }

    for (card = start_card; card; card = card->nextcard) {

        char *line = card->line;

        /* no models embedded in these lines */
        if (strchr("*vibefghkt", elem_letter(line)))
            continue;

        /* there is no .subckt, .model or .param inside .control ... .endc */
        if (ciprefix(".control", line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (ciprefix(".subckt", line) || ciprefix(".macro", line))
            processing_subckt = TRUE;
        if (ciprefix(".ends", line) || ciprefix(".eom", line))
            processing_subckt = FALSE;

        /* no models embedded in these lines */
        if (*line == '.')
            continue;

        if (!processing_subckt) {
            if (elem_letter(line) == 'x') {
                char *subckt_name = get_instance_subckt(line);
                nlist_adjoin(used_subckts, subckt_name);
            }
            else if (elem_letter(line) == 'a') {
                char *model_name = get_adevice_model_name(line);
                nlist_adjoin(used_models, model_name);
            }
            else if (has_models) {
                /* This is a preliminary version, until we have found a
                   reliable method to detect the model name out of the input
                   line (Many options have to be taken into account.). */
                int num_terminals = get_number_terminals(line);
                if (num_terminals != 0) {
                    char *model_name = get_model_name(line, num_terminals);
                    if (is_a_modelname(model_name, line))
                        nlist_adjoin(used_models, model_name);
                    else
                        tfree(model_name);
                }
            } /* if (has_models)  */
        } /* if (!processing_subckt) */
    } /* for loop through all cards */

    fence = used_subckts->num_names;
    for (i = 0; i < fence; i++)
        get_subckts_for_subckt(start_card, used_subckts->names[i],
                used_subckts, used_models, has_models);

    /* comment out any unused subckts, currently only at top level */
    for (card = start_card; card; card = card->nextcard) {

        char *line = card->line;

        if (*line == '*')
            continue;

        if (ciprefix(".subckt", line) || ciprefix(".macro", line)) {
            char *subckt_name = get_subckt_model_name(line);
            /* check if unused, only at top level */
            if (nested_subckt++ == 0)
                remove_subckt = !nlist_find(used_subckts, subckt_name);
            tfree(subckt_name);
        }

        if (ciprefix(".ends", line) || ciprefix(".eom", line)) {
            if (remove_subckt)
                *line = '*';
            if (--nested_subckt == 0)
                remove_subckt = FALSE;
        }

        if (remove_subckt)
            *line = '*'; /* make line a comment */
    }
#if 0
    /* comment out any unused models */
    for (card = start_card; card; card = card->nextcard) {

        char* line = card->line;

        if (*line == '*')
            continue;

        if (has_models &&
            (ciprefix(".model", line) || ciprefix(".cmodel", line))) {
            char* model_type = get_model_type(line);
            char* model_name = get_subckt_model_name(line);

            /* keep R, L, C models because in addition to no. of terminals the
               value may be given, as in RE1 1 2 800 newres dtemp=5, so model
               name may be token no. 4 or 5, and, if 5, will not be detected
               by get_subckt_model_name()*/
            if (!cieq(model_type, "c") && !cieq(model_type, "l") &&
                !cieq(model_type, "r") &&
                !nlist_model_find(used_models, model_name)) {
                *line = '*';
            }

            tfree(model_type);
            tfree(model_name);
        }
    }
#endif
    nlist_destroy(used_subckts);
    nlist_destroy(used_models);
}


#if 0
// find closing paren
static char *
inp_search_closing_paren(char *s)
{
    int count = 0;
    // assert(*s == '(')
    while (*s) {
        if (*s == '(')
            count++;
        if (*s == ')')
            count--;
        if (count == 0)
            return s + 1;
        s++;
    }

    return NULL;
}
#endif


#if 0
/* search backwards for opening paren */
static char *
inp_search_opening_paren(char *s, char *start)
{
    int count = 0;
    // assert(*s == ')')
    while (s >= start) {
        if (*s == '(')
            count--;
        if (*s == ')')
            count++;
        if (count == 0)
            return s;
        s--;
    }

    return NULL;
}
#endif


/* search forward for closing brace */
static char *inp_spawn_brace(char *s)
{
    int count = 0;
    // assert(*s == '{')
    while (*s) {
        if (*s == '{')
            count++;
        if (*s == '}')
            count--;
        if (count == 0)
            return s + 1;
        s++;
    }

    return NULL;
}


#ifdef OSDI
/* Is this a card of a Verilog-A module: an N card, or a .model card whose
   type is the name of a module that an OSDI library has brought?  A string
   parameter of a module takes the text between double quotes as the deck
   wrote it, so on such a card the quotes stay (inp_casefix()) and the text
   between them gets its capitals back (inp_osdi_strings()).  For a model
   card the answer is good only once the pre_osdi commands of the deck have
   run: before that the library may not be loaded. */

static bool inp_osdi_card(const char *line)
{
    const char *s, *e;
    char *type;
    int dev;

    if (*line == 'n' || *line == 'N')
        return TRUE;
    if (!ciprefix(".model", line))
        return FALSE;

    /* .model <name> <type> */
    s = skip_ws(skip_non_ws(skip_ws(skip_non_ws(line))));
    for (e = s; *e && !isspace_c(*e) && *e != '('; e++)
        ;
    type = copy_substring(s, e);
    dev = INPtypelook(type);
    tfree(type);

    return dev >= 0 && ft_sim->devices[dev]->registry_entry != NULL;
}


/* Do two texts have the same letters, case aside?  What is no letter is
   not compared: in an expression in braces the reader has made one blank
   of several by now. */

static bool same_letters(const char *a, const char *a_e,
        const char *b, const char *b_e)
{
    for (;;) {
        while (a < a_e && !isalpha_c(*a))
            a++;
        while (b < b_e && !isalpha_c(*b))
            b++;
        if (a == a_e || b == b_e)
            return a == a_e && b == b_e;
        if (tolower_c(*a) != tolower_c(*b))
            return FALSE;
        a++;
        b++;
    }
}


/* A copy of the pre-fold text of a card (struct card's line_case) with
   blanks where its comments are.  That text is the card line by line as
   the deck wrote it, each line with its end-of-line comment; the lines of
   the card itself lost theirs before they were stitched
   (inp_stripcomments_deck(), by inp_stripcomments_line()), and
   inp_stripcomments_line() says here where the comment of a line begins,
   by its rule for a line outside a .control section.  It gets the line as
   it got it then: a line that continues the card with its '+', of which
   the stitch has made a blank.  Of a line that is nothing but a comment
   it makes a comment line, by a '*' in its first place. */

static char *raw_without_comments(const char *raw)
{
    char *bare = copy(raw);
    char *s, *e, *t;

    for (s = bare; *s; s = e) {
        bool continues = (s > bare && *s == ' ');
        char end;

        e = s + strcspn(s, "\n");
        end = *e;
        *e = '\0';
        if (continues)
            *s = '+';
        inp_stripcomments_line(s, FALSE, FALSE);
        for (t = (*s == '*') ? s : strchr(s, '\0'); t < e; t++)
            *t = ' ';
        if (continues)
            *s = ' ';
        if (end)
            *e++ = ' ';
    }

    return bare;
}


/* Give each text between double quotes in `line' the capitals it has in
   `raw', which is the same card as the deck wrote it, without its comments
   (raw_without_comments()): a comment may quote the words of a text in
   other letters, and is not the text.  A text of line is looked for in raw
   behind the one before it, letter for letter.  A text that is not found
   stays as it is.  So does what stands in braces inside the quotes: that
   is an expression, which numparam evaluates there as anywhere, with the
   names of the folded deck. */

static void restore_quoted_case(char *line, const char *raw)
{
    char *s, *e;

    for (s = strchr(line, '"'); s; s = strchr(e + 1, '"')) {
        const char *r, *r_e;

        e = strchr(++s, '"');
        if (!e)
            break;
        for (r = strchr(raw, '"'); r; r = strchr(r + 1, '"')) {
            r_e = strchr(++r, '"');
            if (!r_e)
                break;
            if (same_letters(s, e, r, r_e)) {
                int braces = 0;
                for (; s < e; s++) {
                    if (*s == '{')
                        braces++;
                    else if (*s == '}')
                        braces--;
                    if (!isalpha_c(*s))
                        continue;
                    while (!isalpha_c(*r))
                        r++;
                    if (braces <= 0)
                        *s = *r;
                    r++;
                }
                raw = r_e + 1;
                break;
            }
        }
    }
}


/* Take the quotes from an expression: a text between double quotes that is
   one expression in braces and no more, "{...}".  That is a value which
   numparam works out, and every stage behind this one reads it without
   quotes, as it does on the card of any other device.  An expression with
   the word temper has lost its braces and its quotes by now
   (inp_temper_compat()), so a text that has the word is a text, and
   keeps its quotes. */

static void unquote_expressions(char *line)
{
    char *s, *e;

    for (s = strchr(line, '"'); s; s = strchr(e + 1, '"')) {
        const char *p;
        int depth = 0;

        e = strchr(s + 1, '"');
        if (!e)
            break;
        p = skip_ws(s + 1);
        if (*p == '{')
            do {
                if (*p == '{')
                    depth++;
                else if (*p == '}')
                    depth--;
                p++;
            } while (depth > 0 && p < e);
        else
            depth = 1;
        if (depth == 0 && skip_ws(p) == e)
            *s = *e = ' ';
    }
}


/* Called once per deck when its pre_ commands have run, which is when the
   OSDI libraries it names are loaded, for the deck and for the copy of it
   that a 'reset' parses.

   A model card has not been through inp_casefix() yet, because whether its
   quotes stay hangs on its type: it goes through now (`casefix'; the copy
   never does).

   On a card of a Verilog-A module the text between double quotes gets back
   the capitals that inp_read() took from it in the default case mode: a
   module is given the string that the deck wrote.  Only the reader of that
   mode leaves a line_case, and only for a card it has read itself; a card
   that is parsed again from the copy has none and needs none, its text is
   the restored one. */

void inp_osdi_strings(struct card *deck, bool casefix)
{
    struct card *c;

    for (c = deck; c; c = c->nextcard) {
        bool model = ciprefix(".model", c->line);

        if (c->line_case && strchr(c->line, '"') && inp_osdi_card(c->line)) {
            char *raw = raw_without_comments(c->line_case);

            restore_quoted_case(c->line, raw);
            tfree(raw);
        }
        if (casefix && model)
            inp_casefix(c->line);
    }
}
#endif


/*-------------------------------------------------------------------------*
  removes  " " quotes, returns lower case letters,
  replaces non-printable characters with '_', however if
  non-printable character is the only character in a line,
  replace it by '*'. Leave quotes in .param, .subckt and x
  (subcircuit instance) cards to allow string-valued parameters.
  Text between double quotes always keeps its case, so that a
  string valued parameter or a file path survives verbatim.
  If there is a XSPICE code model .model line with file input,
  keep quotes and case for the file path.
  Leave quotes in the cards of a Verilog-A module, N and .model,
  for its string parameters.
  *-------------------------------------------------------------------------*/

void inp_casefix(char *string)
{
#ifdef HAVE_CTYPE_H
    /* single non-printable character */
    if (string && !isspace_c(*string) && !isprint_c(*string) &&
            (string[1] == '\0' || isspace_c(string[1]))) {
        *string = '*';
        return;
    }
    if (string) {
        bool keepquotes;
        bool in_quotes = FALSE;

#ifdef XSPICE
        char* tmpstr = NULL;

        /* Special treatment of code model file input. */

        if (ciprefix(".model", string))
            tmpstr = cistrstr(string, "file=\"");

#endif
        /* Allow string params */
        keepquotes = ciprefix(".param", string);
        /* Allow string param in .subckt lines */
        keepquotes = keepquotes || (ciprefix(".subckt", string) && (strstr(string, "=\"")));
        /* Keep quoted strings in X lines */
        keepquotes = keepquotes ||
                ((*string == 'x' || *string == 'X') && strchr(string, '\"'));
#ifdef OSDI
        /* Keep the text of a string parameter of a Verilog-A module whole */
        if (!keepquotes && strchr(string, '\"') && inp_osdi_card(string)) {
            unquote_expressions(string);
            keepquotes = TRUE;
        }
#endif

        while (*string) {
#ifdef XSPICE
            /* exclude file name inside of quotes from getting lower case,
               keep quotes to enable spaces in file path */
            if (string == tmpstr) {
                string = string + 6; // past first quote
                while (*string && *string != '"')
                    string++;
                if (*string)
                    string++; // past second quote
                if (*string == '\0')
                    break;
            }
#endif
            if (*string == '"') {
                /* text between quotes keeps its case, the quotes themselves
                   are dropped unless they delimit a string valued parameter */
                in_quotes = !in_quotes;
                if (!keepquotes)
                    *string = ' ';
            }
            if (*string && !isspace_c(*string) && !isprint_c(*string))
                *string = '_';
            if (inp_case_folding() && !in_quotes && isupper_c(*string))
                *string = tolower_c(*string);
            string++;
        }
    }
#endif
}


/* Strip all end-of-line comments from a deck
   For cf == TRUE (script files, command files like spinit, .spiceinit)
   and for .control sections only '$ ' is accepted as end-of-line comment,
   to avoid conflict with $variable definition, otherwise we accept '$'. */
static void inp_stripcomments_deck(struct card *c, bool cf)
{
    bool found_control = FALSE;
    for (; c; c = c->nextcard) {
        /* exclude lines between .control and .endc from removing white spaces
         */
        if (ciprefix(".control", c->line))
            found_control = TRUE;
        if (ciprefix(".endc", c->line))
            found_control = FALSE;
        inp_stripcomments_line(c->line, found_control || cf, FALSE);
    }
}


/*
 * Support for end-of-line comments that begin with any of the following:
 *   ';'
 *   '$' (only outside of a .control section)
 *   '$ '
 *   '//' (like in c++ and as per the numparam code)
 * Any following text to the end of the line is ignored.
 * Note requirement for $ to be followed by a space, if we are inside of a
 * .control section or in a command file. This is to avoid conflict
 * with use of $ in front of a variable.
 * Comments on a continuation line (i.e. line begining with '+') are allowed
 * and are removed before lines are stitched.
 * Lines that contain only an end-of-line comment with or without leading
 * white space are also allowed.

 If there is only white space before the end-of-line comment the
 the whole line is converted to a normal comment line (i.e. one that
 begins with a '*').

 If the comaptibility mode is PS, LTPS or LTPSA, '$' is treated as a valid
 character, not as end-of-line comment delimiter, except for that it is
 located at the beginning of a line. If inside of a control section,
 still '$ ' is read a an end-of-line comment delimiter.*/
static void inp_stripcomments_line(char *s, bool cs, bool inc)
{
    char c = ' '; /* anything other than a comment character */
    char *d = s;
    if (*s == '\0')
        return; /* empty line */
    if (*s == '*')
        return; /* line is already a comment */
    if (*s == '#') {
        *s = '*'; // Convert to widely-recognised form.
        return;
    }

    if (inc) {
        d = nexttok(d);
        if (*d == '$')
            d = nexttok(d);
    }

    /* Look for comments in body of line. */
    while ((c = *d) != '\0') {
        d++;

        /* Skip over single or double-quoted strings. */

        if (c == '"') {
            while ((c = *d) && (c != '"' || d[-1] == '\\'))
                ++d;
            if (c)
                ++d;
            continue;
        }
        if (c == '\'') {
            while ((c = *d) && (c != '\'' || d[-1] == '\\'))
                ++d;
            if (c)
                ++d;
            continue;
        }

        if (*d == ';') {
            break;
        }
        /* outside of .control section, and not in PS mode */
        else if (!cs && (c == '$') && !newcompat.ps) {
            /* The character before '&' has to be ',' or ' ' or tab.
               A valid numerical expression directly before '$' is not yet
               supported. */
            if ((d - 2 >= s) &&
                    ((d[-2] == ' ') || (d[-2] == ',') || (d[-2] == '\t'))) {
                d--;
                break;
            }
        }
        else if (cs && (c == '$') &&
                (*d == ' ')) { /* inside of .control section or command file
                                */
            d--; /* move d back to first comment character */
            break;
        }
        else if ((c == '/') && (*d == '/')) {
            d--; /* move d back to first comment character */
            break;
        }
    }
    /* d now points to the first comment character or the null at the string
     * end */

    /* check for special case of comment at start of line */
    if (d == s) {
        *s = '*'; /* turn into normal comment */
        return;
    }

    if (d > s) {
        d--;
        /* d now points to character just before comment */

        /* eat white space at new end of line */
        while (d >= s) {
            if ((*d != ' ') && (*d != '\t'))
                break;
            d--;
        }
        d++;
        /* d now points to the first white space character before the
           end-of-line or end-of-line comment, or it points to the first
           end-of-line comment character, or to the begining of the line */
    }

    /* Check for special case of comment at start of line
       with or without preceeding white space */
    if (d <= s) {
        *s = '*'; /* turn the whole line into normal comment */
        return;
    }

    *d = '\0'; /* terminate line in new location */
}


static void inp_change_quotes(char *s)
{
    bool first_quote = FALSE;

    for (; *s; s++)
        if (*s == '\'') {
            if (first_quote == FALSE) {
                *s = '{';
                first_quote = TRUE;
            }
            else {
                *s = '}';
                first_quote = FALSE;
            }
        }
}


static void add_name(struct names *p, char *name)
{
    if (p->num_names >= N_SUBCKT_W_PARAMS) {
        fprintf(stderr, "ERROR: N_SUBCKT_W_PARMS overflow, more than %d subcircuits\n", N_SUBCKT_W_PARAMS);
        controlled_exit(EXIT_FAILURE);
    }

    p->names[p->num_names++] = name;
}


static char **find_name(struct names *p, char *name)
{
    int i;

    for (i = 0; i < p->num_names; i++)
        if (ng_ideq(p->names[i], name))
            return &p->names[i];

    return NULL;
}


static char *inp_fix_subckt(struct names *subckt_w_params, char *s)
{
    struct card *head, *first_param_card, *c;
    char *equal, *beg, *buffer, *ptr1, *ptr2, *new_str;

    equal = strchr(s, '=');
    if (equal) {
        char* paramstr = cistrstr(s, "params:");
        if (!paramstr || !isspace_c(paramstr[-1])) {

            /* get subckt name (ptr1 will point to name) */
            ptr1 = skip_token(s);
            for (ptr2 = ptr1; *ptr2 && !isspace_c(*ptr2) && !isquote(*ptr2);
                ptr2++)
                ;

            add_name(subckt_w_params, copy_substring(ptr1, ptr2));

            /* go to beginning of first parameter word  */
            /* s    will contain only subckt definition */
            /* beg  will point to start of param list   */
            beg = skip_back_ws(equal, s);
            beg = skip_back_non_ws(beg, s);
            beg[-1] = '\0'; /* fixme can be < s */

            head = insert_new_line(NULL, NULL, 0, 0, "internal");
            /* create list of parameters that need to get sorted */
            first_param_card = c = NULL;
            while ((ptr1 = strchr(beg, '=')) != NULL) {
                ptr2 = skip_ws(ptr1 + 1);
                ptr1 = skip_back_ws(ptr1, beg);
                ptr1 = skip_back_non_ws(ptr1, beg);
                /* ptr1 points to beginning of parameter */

                if (*ptr2 == '{')
                    ptr2 = inp_spawn_brace(ptr2);
                else
                    ptr2 = skip_non_ws(ptr2);

                if (!ptr2) {
                    fprintf(stderr, "Error: Missing } in line %s\n", s);
                    controlled_exit(EXIT_FAILURE);
                }

                beg = ptr2;

                c = insert_new_line(c, copy_substring(ptr1, ptr2), 0, 0, "internal");

                if (!first_param_card)
                    first_param_card = c;
            }
            /* now sort parameters in order of dependencies */
            inp_sort_params(first_param_card, head, NULL, NULL);

            /* create new ordered parameter string for subckt call */
            new_str = NULL;
            for (c = head->nextcard; c; c = c->nextcard)
                if (new_str == NULL) {
                    new_str = copy(c->line);
                }
                else {
                    char* x = tprintf("%s %s", new_str, c->line);
                    tfree(new_str);
                    new_str = x;
                }

            line_free_x(head, TRUE);

            /* create buffer and insert params: */
            buffer = tprintf("%s params: %s", s, new_str);

            tfree(s);
            tfree(new_str);

            s = buffer;
        }
    }

    return s;
}


/*
 * this function shall:
 *   reduce sequences of whitespace to one space
 *   and to drop even that if it seems to be at a `safe' place to do so
 * safe place means:
 *   before or behind a '='
 *   before or behind an operator within a {} expression
 *     whereby `operator' is classified by `is_arith_char()'
 * fixme:
 *   thats odd and very naive business
 *
 * With keep_quoted a text between two double quotes is copied as it is,
 * as far as it stands outside braces: every blank and tab of it is part
 * of the text.  What stands in braces is an expression, in quotes or not.
 */

static char *remove_ws(char *s, bool keep_quoted)
{
    char *x = s;
    char *d = s;

    int brace_level = 0;
    bool in_quotes = FALSE;

    /* preserve at least one whitespace at beginning of line
     * fixme,
     *   is this really necessary ?
     *   or is this an artefact of original inp_remove_ws() implementation ?
     */
    if (isspace_c(*s))
        *d++ = *s++;

    while (*s != '\0') {
        if (*s == '{')
            brace_level++;
        if (*s == '}')
            brace_level--;

        /* a quote that is never closed opens nothing */
        if (keep_quoted && *s == '"')
            in_quotes = !in_quotes && strchr(s + 1, '"') != NULL;
        if (in_quotes && brace_level <= 0) {
            *d++ = *s++;
            continue;
        }

        if (isspace_c(*s)) {
            s = skip_ws(s);
            if (!(*s == '\0' || *s == '=' ||
                        ((brace_level > 0) &&
                                (is_arith_char(*s) || *s == ','))))
                *d++ = ' ';
            continue;
        }

        if (*s == '=' ||
                ((brace_level > 0) && (is_arith_char(*s) || *s == ','))) {
            *d++ = *s++;
            s = skip_ws(s);
            continue;
        }

        *d++ = *s++;
    }

    *d = '\0';

    if (d == s)
        return x;

    s = copy(x);
    tfree(x);

    return s;
}


/* On an N card and on a .model card the text between double quotes keeps
   its white space: it may be the text of a string parameter of a Verilog-A
   module, which gets it as the deck wrote it.  Whether a .model card is
   one of a module is not known while the deck is read (inp_osdi_card()),
   so every .model card keeps it.  On the card of another model
   inp_casefix() makes blanks of the quotes, and the words between them
   are read as they were; the file name of a code model, which keeps its
   quotes there, is the name with the white space it was written with. */

char *inp_remove_ws(char *s)
{
#ifdef OSDI
    return remove_ws(s, elem_letter(s) == 'n' || ciprefix(".model", s));
#else
    return remove_ws(s, FALSE);
#endif
}


/*
  change quotes from '' to {}
  .subckt name 1 2 3 params: l=1 w=2 --> .subckt name 1 2 3 l=1 w=2
  x1 1 2 3 params: l=1 w=2 --> x1 1 2 3 l=1 w=2
  modify .subckt lines by calling inp_fix_subckt()
  No changes to lines in .control section !
*/

static void inp_fix_for_numparam(
        struct names *subckt_w_params, struct card *c)
{
    bool found_control = FALSE;

    for (; c; c = c->nextcard) {

        if (*(c->line) == '*' || ciprefix(".lib", c->line))
            continue;

        /* exclude lines between .control and .endc from getting quotes
         * changed */
        if (ciprefix(".control", c->line))
            found_control = TRUE;
        if (ciprefix(".endc", c->line))
            found_control = FALSE;

        if (found_control)
            continue;

        inp_change_quotes(c->line);

        if ((!newcompat.hs && !newcompat.s3) || c->compmod > 0)
            if (ciprefix(".subckt", c->line) || ciprefix("x", c->line)) {
                /* remove params: */
                char *str_ptr = cistrstr(c->line, "params:");
                if (str_ptr && isspace_c(str_ptr[-1]))
                    memcpy(str_ptr, "       ", 7);
            }

        if (ciprefix(".subckt", c->line))
            c->line = inp_fix_subckt(subckt_w_params, c->line);
    }
}


static void inp_remove_excess_ws(struct card *c)
{
    bool found_control = FALSE;

    for (; c; c = c->nextcard) {

        if (*c->line == '*')
            continue;

        /* exclude echo lines between .control and .endc from removing white
         * spaces */
        if (ciprefix(".control", c->line))
            found_control = TRUE;
        if (ciprefix(".endc", c->line))
            found_control = FALSE;

        if (found_control && ciprefix("echo", c->line))
            continue;

        /* a line of a .control section is a command, also where it
           begins with the letter of an N card */
        if (found_control)
            c->line = remove_ws(c->line, FALSE); /* freed in fcn */
        else
            c->line = inp_remove_ws(c->line); /* freed in fcn */
    }
}


static struct card *expand_section_ref(struct card *c, const char *dir_name)
{
    char *line = c->line;

    char *s, *s_e, *y;

    s = skip_non_ws(line);
    while (isspace_c(*s))
        s++;
    if (isquote(*s)) {
        for (s_e = ++s; *s_e && !isquote(*s_e); s_e++);
        if (!*s_e) {
            fprintf(stderr, "\nError: Missing second quote in line \n      %s", line);
            controlled_exit(EXIT_FAILURE);
        }
    }
    else
        for (s_e = s; *s_e && !isspace_c(*s_e) && !isquote(*s_e); s_e++) ;
    y = s_e;
    if (y && isquote(*y))
        ++y;
    while (isspace_c(*y))
        y++;

    if (*y) {
        /* library section reference: `.lib <library-file> <section-name>' */

        struct card *section_def;
        char keep_char1, keep_char2;
        char *y_e;
        struct library *lib;

        if (isquote(*y))
            for (y_e = ++y; *y_e && !isquote(*y_e); y_e++) ;
        else
            for (y_e = y; *y_e && !isspace_c(*y_e) && !isquote(*y_e); y_e++) ;
        keep_char1 = *s_e;
        keep_char2 = *y_e;
        *s_e = '\0';
        *y_e = '\0';

        lib = read_a_lib(s, y, dir_name);

        if (!lib) {
            fprintf(stderr, "ERROR, library file %s not found\n", s);
            controlled_exit(EXIT_FAILURE);
        }

        section_def = find_section_definition(lib->deck, y);

        if (!section_def) {
            fprintf(stderr,
                    "ERROR, library file %s, section definition %s not "
                    "found\n",
                    s, y);
            controlled_exit(EXIT_FAILURE);
        }

        /* recursively expand the refered section itself */
        {
            struct card *t = section_def;
            for (; t; t = t->nextcard) {
                if (ciprefix(".endl", t->line))
                    break;
                if (ciprefix(".lib", t->line))
                    t = expand_section_ref(t, lib->habitat);
            }
            if (!t) {
                fprintf(stderr, "ERROR, .endl not found\n");
                controlled_exit(EXIT_FAILURE);
            }
        }

        /* insert the library section definition into `c' */
        {
            struct card *t = section_def;
            for (; t; t = t->nextcard) {
                c = insert_new_line(
                        c, copy(t->line), t->linenum, t->linenum_orig, t->linesource);
                /* A card with a text in quotes takes its pre-fold text
                   along, as it does into the stored deck
                   (inp_deckcopy_oc()): inp_osdi_strings() gives a string
                   value of a Verilog-A module its capitals back from it,
                   and without it the text of a library card stays lower
                   cased in the default case mode. */
                if (t->line_case && strchr(t->line, '"'))
                    c->line_case = copy(t->line_case);
                if (t == section_def) {
                    c->line[0] = '*';
                    c->line[1] = '<';
                }
                if (ciprefix(".endl", t->line)) {
                    c->line[0] = '*';
                    c->line[1] = '>';
                    break;
                }
            }
            if (!t) {
                fprintf(stderr, "ERROR, .endl not found\n");
                controlled_exit(EXIT_FAILURE);
            }
        }

        *line = '*'; /* comment out .lib line */
        *s_e = keep_char1;
        *y_e = keep_char2;
    }

    return c;
}


/*
 * recursively expand library section references,
 * either
 *    every library section reference (when the given section_name_ === NULL)
 * or
 *    just those references occuring in the given library section definition
 *
 * Command .libsave saves the loaded and parsed lib, to be read by .include
 */

static void expand_section_references(struct card *c, const char *dir_name)
{
    for (; c; c = c->nextcard) {
        struct card* p = c;
        if (ciprefix(".libsave", c->line)) {
            c = expand_section_ref(c, dir_name);
            char *filename = libprint(p, dir_name);
            fprintf(stdout, "\nLibrary\n%s\nsaved to %s\n", p->line + 9, filename);
            tfree(filename);
        }
        else if (ciprefix(".lib", c->line)) {
            /* add SOA check info direcly after inserting the library.
               SWSOA is used in the Open PDK from IHP to enable SOA checks. */
            if (cp_getvar("soacheck", CP_BOOL, NULL, 0))
                insert_new_line(c, copy(".param SWSOA=1"), c->linenum + 1, 0, "internal");
            c = expand_section_ref(c, dir_name);
        }
    }
}


static char *inp_get_subckt_name(char *s)
{
    char *subckt_name, *end_ptr = strchr(s, '=');

    if (end_ptr) {
        end_ptr = skip_back_ws(end_ptr, s);
        end_ptr = skip_back_non_ws(end_ptr, s);
    }
    else {
        end_ptr = strchr(s, '\0');
    }

    end_ptr = skip_back_ws(end_ptr, s);
    subckt_name = skip_back_non_ws(end_ptr, s);

    return copy_substring(subckt_name, end_ptr);
}


static int inp_get_params(
        char *line, char *param_names[], char *param_values[])
{
    char *equal_ptr;
    char *end, *name, *value;
    int num_params = 0;
    char keep;

    while ((equal_ptr = find_assignment(line)) != NULL) {

        /* get parameter name */
        end = skip_back_ws(equal_ptr, line);
        name = skip_back_non_ws(end, line);

        if (num_params == NPARAMS) {
            fprintf(stderr, "Error: to many params in a line, max is %d\n",
                    NPARAMS);
            controlled_exit(EXIT_FAILURE);
        }

        param_names[num_params++] = copy_substring(name, end);

        /* get parameter value */
        value = skip_ws(equal_ptr + 1);

        if (*value == '{')
            end = inp_spawn_brace(value);
        else
            end = skip_non_ws(value);

        if (!end) {
            fprintf(stderr, "Error: Missing } in %s\n", line);
            controlled_exit(EXIT_FAILURE);
        }

        keep = *end;
        *end = '\0';

        if (*value == '{' || isdigit_c(*value) ||
                (*value == '.' && isdigit_c(value[1])) ||
                (*value == '\"')) {
            value = copy(value);
        }
        else {
            value = tprintf("{%s}", value);
        }

        param_values[num_params - 1] = value;
        *end = keep;

        line = end;
    }

    return num_params;
}


/* Identity of two names the user chose - a subcircuit formal parameter name
   against the instance parameter name that overrides it, a .func call against
   its definition. Under preserve two spellings of one such name are still one
   name, the way numparam resolves the same symbol (doc/codex/issues/0015). In
   fold mode the reader has already lowercased both cards, so strcmp is
   retained and the default mode compares the same bytes as before, and under
   distinguish the same strcmp makes the two spellings two names. */

static bool user_ident_eq(const char *a, const char *b)
{
    return inp_case_exact_ids() ? (strcmp(a, b) == 0) : cieq(a, b);
}


static char *inp_fix_inst_line(char *inst_line, int num_subckt_params,
        char *subckt_param_names[], char *subckt_param_values[],
        int num_inst_params, char *inst_param_names[],
        char *inst_param_values[])
{
    char *end, *inst_name, *inst_name_end;
    char *curr_line = inst_line, *new_line = NULL;
    int i, j;

    inst_name_end = skip_non_ws(inst_line);
    inst_name = copy_substring(inst_line, inst_name_end);

    end = strchr(inst_line, '=');
    if (end) {
        end = skip_back_ws(end, inst_line);
        end = skip_back_non_ws(end, inst_line);
        end[-1] = '\0'; /* fixme can be < inst_line */
    }

    for (i = 0; i < num_subckt_params; i++)
        for (j = 0; j < num_inst_params; j++)
            if (user_ident_eq(subckt_param_names[i], inst_param_names[j])) {
                tfree(subckt_param_values[i]);
                subckt_param_values[i] = copy(inst_param_values[j]);
            }

    for (i = 0; i < num_subckt_params; i++) {
        new_line = tprintf("%s %s", curr_line, subckt_param_values[i]);

        tfree(curr_line);
        tfree(subckt_param_names[i]);
        tfree(subckt_param_values[i]);

        curr_line = new_line;
    }

    for (i = 0; i < num_inst_params; i++) {
        tfree(inst_param_names[i]);
        tfree(inst_param_values[i]);
    }

    tfree(inst_name);

    return curr_line;
}


/* If multiplier parameter 'm' is found on a X line, flag is set
   to TRUE.
   Function is called from inp_fix_inst_calls_for_numparam() */

static bool found_mult_param(int num_params, char *param_names[])
{
    int i;

    for (i = 0; i < num_params; i++)
        if (cieq(param_names[i], "m"))
            return TRUE;

    return FALSE;
}


/* TRUE if the line, a .subckt line or a subcircuit call, has the
   multiplier parameter 'm'.
   param_names and param_values are arrays of NPARAMS elements of the
   caller, which hold the parameters of the line while this function runs
   and nothing when it returns.
   Function is called from inp_fix_inst_calls_for_numparam() and from
   inp_fix_subckt_multiplier() */

static bool line_has_mult_param(char *line,
        char *param_names[], char *param_values[])
{
    int num_params = inp_get_params(line, param_names, param_values);
    bool found = found_mult_param(num_params, param_names);
    int i;

    for (i = 0; i < num_params; i++) {
        tfree(param_names[i]);
        tfree(param_values[i]);
    }

    return found;
}


/* If a subcircuit invocation (X-line) is found, which contains the
   multiplier parameter 'm', m is added to all lines inside
   the corresponding subcircuit except of some excluded in the code below.
   The lines inside are those of its own body, up to its own .ends: a
   subcircuit that is defined inside it is passed over, it is another
   subcircuit and gets its 'm' when a call of it has one.
   A call of another subcircuit among these lines has an 'm' from here on,
   so the subcircuit it calls needs the parameter as well. Where the call
   had none before, that subcircuit is given it at once, and so on down
   the calls: the loop of inp_fix_inst_calls_for_numparam() goes through
   the deck one time, and it has passed such a call without looking at it
   if the call stands above the one it is at. A call that had an 'm' of
   its own is left to that loop, which looks at every one of them.
   param_names and param_values are the arrays of the caller for
   line_has_mult_param(); a function that calls itself cannot have
   two arrays of NPARAMS elements on the stack at every level.
   Function is called from inp_fix_inst_calls_for_numparam() */

static void inp_fix_subckt_multiplier(struct names *subckt_w_params,
        struct card *subckt_card, char *param_names[], char *param_values[])
{
    struct card *card;
    char *new_str, *s;
    int nesting = 0;

    s = cistrstr(subckt_card->line, "params:");
    if (!s || !isspace_c(s[-1])) {
        new_str = tprintf("%s params: m=1", subckt_card->line);
        add_name(subckt_w_params, get_subckt_model_name(subckt_card->line));
    }
    else {
        new_str = tprintf("%s m=1", subckt_card->line);
    }

    tfree(subckt_card->line);
    subckt_card->line = new_str;

    for (card = subckt_card->nextcard; card; card = card->nextcard) {
        char *curr_line = card->line;
        bool call_without_m;
        /* the lines of a subcircuit defined inside this one, with its
           .subckt and .ends lines, are not lines of this body */
        if (ciprefix(".subckt", curr_line)) {
            nesting++;
            continue;
        }
        if (ciprefix(".ends", curr_line)) {
            if (nesting == 0)
                break;
            nesting--;
            continue;
        }
        if (nesting > 0)
            continue;
        /* no 'm' for comment line, V, E, H and some others that are not
           using 'm' in their model description.
           B source will get 'm' only when it is a current source. */
        if (strchr("*vehaknopstuwy", elem_letter(curr_line)))
            continue;
        /* no 'm' for dot cards: a .model, .ic, .nodeset, .options or .if
           card is no device, and a .ic, a .nodeset or a .options card
           that ends with 'm={m}' is refused */
        if (*curr_line == '.')
            continue;
        /* Special treatment for B source:
           Skip voltage source */
        if (elem_letter(curr_line) == 'b') {
            char* tmpstr = curr_line;
            /* Skip Bxxx, node1, node2 */
            tmpstr = nexttok(tmpstr);
            tmpstr = nexttok(tmpstr);
            tmpstr = nexttok(tmpstr);
            if (ciprefix("v=", tmpstr))
                continue;
        }
        call_without_m = elem_letter(curr_line) == 'x' &&
            !line_has_mult_param(curr_line, param_names, param_values);
        if (newcompat.hs && card->compmod == 0) {
            /* if there is already an m=xx in the instance line, multiply it with the new m */
            char* mult = cistrstr(curr_line, " m=");
            if (mult) {
                char* beg = copy_substring(curr_line, mult);
                mult = mult + 3;
                char* multval = gettok(&mult);
                /* replace { } or ' ' by ( ) to avoid double braces */
                if (*multval == '{' || *multval == '\'') {
                    *multval = '(';
                }
                char* tmpstr = strchr(multval, '}');
                if (tmpstr) {
                    *tmpstr = ')';
                }
                tmpstr = strchr(multval, '\'');
                if (tmpstr) {
                    *tmpstr = ')';
                }
                new_str = tprintf("%s m={m*%s} %s", beg, multval, mult);
                tfree(beg);
                tfree(multval);
            }
            else {
                new_str = tprintf("%s m={m}", curr_line);
            }
        }
        else {
            new_str = tprintf("%s m={m}", curr_line);
        }

        tfree(card->line);
        card->line = new_str;

        /* the subcircuit that this line calls, as its scope has it */
        if (call_without_m) {
            char *subckt_name = inp_get_subckt_name(new_str);
            struct card_assoc *a = find_subckt(card->level, subckt_name);

            if (a && !line_has_mult_param(a->line->line,
                        param_names, param_values))
                inp_fix_subckt_multiplier(subckt_w_params, a->line,
                        param_names, param_values);

            tfree(subckt_name);
        }
    }
}


static void inp_fix_inst_calls_for_numparam(
        struct names *subckt_w_params, struct card *deck)
{
    struct card *c;
    char *subckt_param_names[NPARAMS];
    char *subckt_param_values[NPARAMS];
    char *inst_param_names[NPARAMS];
    char *inst_param_values[NPARAMS];
    int i;

    // first iterate through instances and find occurences where 'm'
    // multiplier needs to be added to the subcircuit -- subsequent instances
    // will then need this parameter as well
    for (c = deck; c; c = c->nextcard) {
        char *inst_line = c->line;

        if (*inst_line == '*')
            continue;

        if (ciprefix("x", inst_line)) {
            int num_inst_params = inp_get_params(
                    inst_line, inst_param_names, inst_param_values);
            char *subckt_name = inp_get_subckt_name(inst_line);

            if (found_mult_param(num_inst_params, inst_param_names)) {
                struct card_assoc *a = find_subckt(c->level, subckt_name);
                if (a && !line_has_mult_param(a->line->line,
                            subckt_param_names, subckt_param_values))
                    inp_fix_subckt_multiplier(subckt_w_params, a->line,
                            subckt_param_names, subckt_param_values);
            }

            tfree(subckt_name);
            for (i = 0; i < num_inst_params; i++) {
                tfree(inst_param_names[i]);
                tfree(inst_param_values[i]);
            }
        }
    }

    for (c = deck; c; c = c->nextcard) {
        char *inst_line = c->line;

        if (*inst_line == '*')
            continue;

        if (ciprefix("x", inst_line)) {

            char *subckt_name = inp_get_subckt_name(inst_line);

            if (find_name(subckt_w_params, subckt_name)) {
                struct card *d;
                struct card_assoc* ca = find_subckt(c->level, subckt_name);
                if (ca)
                    d = ca->line;
                else
                    continue;
                if (d) {
                    char *subckt_line = d->line;

                    subckt_line = skip_token(subckt_line);

                    int num_subckt_params = inp_get_params(subckt_line,
                            subckt_param_names, subckt_param_values);
                    int num_inst_params = inp_get_params(
                            inst_line, inst_param_names, inst_param_values);

                    c->line = inp_fix_inst_line(inst_line, num_subckt_params,
                            subckt_param_names, subckt_param_values,
                            num_inst_params, inst_param_names,
                            inst_param_values);
                    for (i = 0; i < num_subckt_params; i++) {
                        tfree(subckt_param_names[i]);
                        tfree(subckt_param_values[i]);
                    }

                    for (i = 0; i < num_inst_params; i++) {
                        tfree(inst_param_names[i]);
                        tfree(inst_param_values[i]);
                    }
                }
            }

            tfree(subckt_name);
        }
    }
}


static struct function *new_function(struct function_env *env, char *name)
{
    struct function *f = TMALLOC(struct function, 1);

    f->name = name;
    f->num_parameters = 0;

    f->next = env->functions;
    env->functions = f;

    return f;
}


static struct function *find_function(struct function_env *env, char *name)
{
    struct function *f;

    for (; env; env = env->up)
        for (f = env->functions; f; f = f->next)
            if (user_ident_eq(f->name, name))
                return f;

    return NULL;
}


static void free_function(struct function *fcn)
{
    int i;

    tfree(fcn->name);
    tfree(fcn->body);
    tfree(fcn->accept);

    for (i = 0; i < fcn->num_parameters; i++)
        tfree(fcn->params[i]);
}


static void new_function_parameter(struct function *fcn, char *parameter)
{
    if (fcn->num_parameters >= N_PARAMS) {
        fprintf(stderr, "ERROR, N_PARAMS overflow, more than %d parameters\n", N_PARAMS);
        controlled_exit(EXIT_FAILURE);
    }

    fcn->params[fcn->num_parameters++] = parameter;
}


static bool inp_strip_braces(char *s)
{
    int nesting = 0;
    char *d = s;

    for (; *s; s++)
        if (*s == '{') {
            nesting++;
        }
        else if (*s == '}') {
            if (--nesting < 0)
                return FALSE;
        }
        else if (!isspace_c(*s)) {
            *d++ = *s;
        }

    *d++ = '\0';

    return TRUE;
}


static void inp_get_func_from_line(struct function_env *env, char *line)
{
    char *end, *orig_line = line;
    struct function *function;

    /* skip `.func' */
    line = skip_token(line);

    /* get function name */
    end = line;
    while (*end && !isspace_c(*end) && *end != '(')
        end++;

    function = new_function(env, copy_substring(line, end));

    end = skip_ws(end);

    if (*end != '(')
        goto Lerror;

    end = skip_ws(end + 1);

    /* get function parameters */
    for (;;) {
        char *beg = end;
        while (*end && !isspace_c(*end) && *end != ',' && *end != ')')
            end++;
        if (end == beg)
            break;
        new_function_parameter(function, copy_substring(beg, end));
        end = skip_ws(end);
        if (*end != ',')
            break;
        end = skip_ws(end + 1);
        if (*end == ')')
            goto Lerror;
    }

    if (*end != ')')
        goto Lerror;

    end = skip_ws(end + 1);

    // skip an unwanted and non advertised optional '='
    if (*end == '=')
        end = skip_ws(end + 1);

    function->body = copy(end);

    if (inp_strip_braces(function->body)) {
        int i;

        /* search_func_arg() uses this as the candidate filter for a formal
           parameter in the body. A formal is a name the user chose, so under
           preserve the body may spell its first character the other way and
           both cases have to be admitted; in fold mode the reader has already
           lowercased both, and under distinguish the two spellings are two
           formals, so in both of those the filter keeps exactly the
           characters it kept before. */
        char *accept = TMALLOC(char, 2 * function->num_parameters + 1);
        int n_accept = 0;
        for (i = 0; i < function->num_parameters; i++) {
            char c = function->params[i][0];
            accept[n_accept++] = c;
            if (!inp_case_exact_ids() && isalpha_c(c))
                accept[n_accept++] =
                        islower_c(c) ? toupper_c(c) : tolower_c(c);
        }
        accept[n_accept] = '\0';

        function->accept = accept;
        return;
    }

    tfree(function->body);

Lerror:
    // fixme, free()
    fprintf(stderr, "ERROR: failed to parse .func in: %s\n", orig_line);
    controlled_exit(EXIT_FAILURE);
}


/*
 * grab functions at the current .subckt nesting level
 */

static void inp_grab_func(struct function_env *env, struct card *c)
{
    int nesting = 0;

    for (; c; c = c->nextcard) {

        if (*c->line == '*')
            continue;

        if (ciprefix(".subckt", c->line))
            nesting++;
        if (ciprefix(".ends", c->line))
            nesting--;

        if (nesting < 0)
            break;

        if (nesting > 0)
            continue;

        if (ciprefix(".func", c->line)) {
            inp_get_func_from_line(env, c->line);
            *c->line = '*';
        }
    }
}


static char *search_func_arg(
        char *str, struct function *fcn, int *which, char *str_begin)
{
    for (; (str = strpbrk(str, fcn->accept)) != NULL; str++) {
        char before;

        if (str > str_begin)
            before = str[-1];
        else
            before = '\0';

        if (is_arith_char(before) || isspace_c(before) ||
                strchr(",=", before)) {
            int i;
            for (i = 0; i < fcn->num_parameters; i++) {
                size_t len = strlen(fcn->params[i]);
                /* the formal is a name the user chose: same identity rule as
                   user_ident_eq(), on a fixed length */
                if (inp_case_exact_ids()
                                ? strncmp(str, fcn->params[i], len) == 0
                                : cieqn(str, fcn->params[i], len)) {
                    char after = str[len];
                    if (is_arith_char(after) || isspace_c(after) ||
                            strchr(",=", after)) {
                        *which = i;
                        return str;
                    }
                }
            }
        }
    }

    return NULL;
}


static char *inp_do_macro_param_replace(struct function *fcn, char *params[])
{
    char *str = copy(fcn->body);
    int i;

    char *collect_ptr = NULL;
    char *arg_ptr = str;
    char *rest = str;

    while ((arg_ptr = search_func_arg(arg_ptr, fcn, &i, str)) != NULL) {
        char *p;
        int is_vi = 0;

        /* exclude v(nn, parameter), v(parameter, nn), v(parameter),
           and i(parameter) if here 'parameter' is also a node name */

        /* go backwards from 'parameter' and find '(' */
        for (p = arg_ptr; --p > str;)
            if (*p == '(' || *p == ')') {
                if ((*p == '(') && strchr("vi", tolower_c(p[-1])) &&
                        (p - 2 < str || is_arith_char(p[-2]) ||
                                isspace_c(p[-2]) || strchr(",=", p[-2])))
                    is_vi = 1;
                break;
            }

        /* if we have a true v( or i( */
        if (is_vi) {
            /* go forward and find closing ')' */
            for (p = arg_ptr + 1; *p; p++)
                if (*p == '(' || *p == ')')
                    break;
            /* We have a true v(...) or i(...),
               so skip it, and continue searching for new 'parameter' */
            if (*p == ')') {
                arg_ptr = p;
                continue;
            }
        }

        {
            size_t collect_ptr_len = collect_ptr ? strlen(collect_ptr) : 0;
            size_t len = strlen(rest) + strlen(params[i]) + 1;
            int prefix_len = (int) (arg_ptr - rest);
            if (str_has_arith_char(params[i])) {
                collect_ptr = TREALLOC(
                        char, collect_ptr, collect_ptr_len + len + 2);
                sprintf(collect_ptr + collect_ptr_len, "%.*s(%s)", prefix_len,
                        rest, params[i]);
            }
            else {
                collect_ptr =
                        TREALLOC(char, collect_ptr, collect_ptr_len + len);
                sprintf(collect_ptr + collect_ptr_len, "%.*s%s", prefix_len,
                        rest, params[i]);
            }
        }

        arg_ptr += strlen(fcn->params[i]);
        rest = arg_ptr;
    }

    if (collect_ptr) {
        char *new_str = tprintf("%s%s", collect_ptr, rest);
        tfree(collect_ptr);
        tfree(str);
        str = new_str;
    }

    return str;
}


static char *inp_expand_macro_in_str(struct function_env *env, char *str)
{
    struct function *function;
    char *open_paren_ptr, *close_paren_ptr, *fcn_name, *params[FCN_PARAMS];
    char *curr_ptr, *macro_str, *curr_str = NULL;
    int num_params, i;
    char *orig_ptr = str, *search_ptr = str, *orig_str = copy(str);
    char keep;

    /* If we have '.model mymod mdname(params)', don't treat this as a function,
    but skip '.model mymod mdname' and only then start searching for functions. */
    if (ciprefix(".model", search_ptr)){
        /* The card may stop short of the type, or of the name: skip_token()
           never returns NULL, and the type gets its own pointer, because
           findtok_noparen() sets it to NULL when there is no type.  A card
           without a type is reported by inp_chk_model_type(). */
        search_ptr = skip_token(search_ptr); /* .model */
        search_ptr = skip_token(search_ptr); /* model name */
        char *type, *end;
        findtok_noparen(&search_ptr, &type, &end);
    }
    // printf("%s: enter(\"%s\")\n", __FUNCTION__, str);
    while ((open_paren_ptr = strchr(search_ptr, '(')) != NULL) {

        fcn_name = open_paren_ptr;
        while (--fcn_name >= search_ptr)
            /* function name consists of numbers, letters and special
             * characters (VALIDCHARS) */
            if (!isalnum_c(*fcn_name) && !strchr(VALIDCHARS, *fcn_name))
                break;
        fcn_name++;

        search_ptr = open_paren_ptr + 1;
        if (open_paren_ptr == fcn_name)
            continue;

        *open_paren_ptr = '\0';

        function = find_function(env, fcn_name);

        *open_paren_ptr = '(';

        if (!function)
            continue;

        /* find the closing paren */
        {
            int num_parens = 1;
            char *c = open_paren_ptr + 1;

            for (; *c; c++) {
                if (*c == '(')
                    num_parens++;
                if (*c == ')' && --num_parens == 0)
                    break;
            }

            if (num_parens) {
                fprintf(stderr,
                        "ERROR: did not find closing parenthesis for "
                        "function call in string %s\n",
                        orig_str);
                controlled_exit(EXIT_FAILURE);
            }

            close_paren_ptr = c;
        }

        /*
         * if (ciprefix("v(", curr_ptr)) {
         *     // look for any commas and change to ' '
         *     char *str_ptr = curr_ptr;
         *     while (*str_ptr != '\0' && *str_ptr != ')') {
         *         if (*str_ptr == ',' || *str_ptr == '(')
         *             *str_ptr = ' '; str_ptr++; }
         *     if (*str_ptr == ')')
         *         *str_ptr = ' ';
         * }
         */

        /* get the parameters */
        curr_ptr = open_paren_ptr + 1;

        for (num_params = 0; curr_ptr < close_paren_ptr; curr_ptr++) {
            char *beg_parameter;
            int num_parens;
            if (isspace_c(*curr_ptr))
                continue;
            beg_parameter = curr_ptr;
            num_parens = 0;
            for (; curr_ptr < close_paren_ptr; curr_ptr++) {
                if (*curr_ptr == '(')
                    num_parens++;
                if (*curr_ptr == ')')
                    num_parens--;
                if (*curr_ptr == ',' && num_parens == 0)
                    break;
            }
            if (num_params == FCN_PARAMS) {
                fprintf(stderr, "Error: Too many params in fcn, max is %d\n",
                        FCN_PARAMS);
                controlled_exit(EXIT_FAILURE);
            }
            params[num_params++] = inp_expand_macro_in_str(
                    env, copy_substring(beg_parameter, curr_ptr));
        }

        if (function->num_parameters != num_params) {
            fprintf(stderr,
                    "ERROR: parameter mismatch for function call in string "
                    "%s\n",
                    orig_str);
            controlled_exit(EXIT_FAILURE);
        }

        macro_str = inp_do_macro_param_replace(function, params);
        macro_str = inp_expand_macro_in_str(env, macro_str);
        keep = *fcn_name;
        *fcn_name = '\0';
        {
            size_t curr_str_len = curr_str ? strlen(curr_str) : 0;
            size_t len = strlen(str) + strlen(macro_str) + 3;
            curr_str = TREALLOC(char, curr_str, curr_str_len + len);
            sprintf(curr_str + curr_str_len, "%s(%s)", str, macro_str);
        }
        *fcn_name = keep;
        tfree(macro_str);

        search_ptr = str = close_paren_ptr + 1;

        for (i = 0; i < num_params; i++)
            tfree(params[i]);
    }

    if (curr_str == NULL) {
        curr_str = orig_ptr;
    }
    else {
        if (str != NULL) {
            size_t curr_str_len = strlen(curr_str);
            size_t len = strlen(str) + 1;
            curr_str = TREALLOC(char, curr_str, curr_str_len + len);
            sprintf(curr_str + curr_str_len, "%s", str);
        }
        tfree(orig_ptr);
    }

    tfree(orig_str);
    // printf("%s: --> \"%s\"\n", __FUNCTION__, curr_str);

    return curr_str;
}


static void inp_expand_macros_in_func(struct function_env *env)
{
    struct function *f;

    for (f = env->functions; f; f = f->next)
        f->body = inp_expand_macro_in_str(env, f->body);
}


static struct function_env *new_function_env(struct function_env *up)
{
    struct function_env *env = TMALLOC(struct function_env, 1);

    env->up = up;
    env->functions = NULL;

    return env;
}


static struct function_env *delete_function_env(struct function_env *env)
{
    struct function_env *up = env->up;
    struct function *f;

    for (f = env->functions; f;) {
        struct function *here = f;
        f = f->next;
        free_function(here);
        tfree(here);
    }

    tfree(env);

    return up;
}


static struct card *inp_expand_macros_in_deck(
        struct function_env *env, struct card *c)
{
    env = new_function_env(env);

    inp_grab_func(env, c);

    inp_expand_macros_in_func(env);

    for (; c; c = c->nextcard) {

        if (*c->line == '*')
            continue;

        if (ciprefix(".subckt", c->line)) {
            struct card *subckt = c;
            c = inp_expand_macros_in_deck(env, c->nextcard);
            if (c)
                continue;

            fprintf(stderr, "Error: missing .ends for line %s,\n"
                "    line no. %d from file %s\n",
                subckt->line, subckt->linenum_orig, subckt->linesource);
            controlled_exit(EXIT_BAD);
        }

        if (ciprefix(".ends", c->line))
            break;

        c->line = inp_expand_macro_in_str(env, c->line);
    }

    env = delete_function_env(env);

    return c;
}


/* Put {} around tokens for handling in numparam.
   Searches for the next '=' in the line to become active.
   Several exceptions (eg. no 'set' or 'b' lines, no .cmodel lines,
   no lines between .control and .endc, no .option lines).
   Special handling of vectors with [] and complex values with < >

   h_vogt 20 April 2008
   * For xspice and num_pram compatibility .cmodel added
   * .cmodel will be replaced by .model in inp_fix_param_values()
   * and then the entire line is skipped (will not be changed by this
   function).
   * Usage of numparam requires {} around the parameters in the .cmodel line.
   * May be obsolete?
   */

static void inp_fix_param_values(struct card *c)
{
    char *beg_of_str, *end_of_str, *old_str, *equal_ptr, *new_str;
    char *vec_str, *tmp_str, *natok, *buffer, *newvec, *whereisgt;
    bool control_section = FALSE;
    wordlist *nwl;
    int parens;

    for (; c; c = c->nextcard) {
        char *line = c->line;
        /* the double quotes of the card are counted up to
           c->line[counted]; in_text says that their number is odd */
        size_t counted = 0;
        bool in_text = FALSE;

        if (*line == '*' || (ciprefix(".para", line) && strchr(line, '{')))
            continue;

        if (ciprefix(".control", line)) {
            control_section = TRUE;
            continue;
        }

        if (ciprefix(".endc", line)) {
            control_section = FALSE;
            continue;
        }

        /* no handling of params in "option" lines */
        if (control_section || ciprefix(".option", line))
            continue;

        /* no handling of params in "set" lines */
        if (ciprefix("set", line))
            continue;

        /* no handling of params in .stb lines: an argument written
         * name=node names a node */
        if (ciprefix(".stb", line) && (line[4] == '\0' || isspace_c(line[4])))
            continue;

        /* no handling of params in B source lines */
        if (elem_letter(line) == 'b')
            continue;

        /* for xspice .cmodel: replace .cmodel with .model and skip entire
         * line) */
        if (ciprefix(".cmodel", line)) {
            *(++line) = 'm';
            *(++line) = 'o';
            *(++line) = 'd';
            *(++line) = 'e';
            *(++line) = 'l';
            *(++line) = ' ';
            continue;
        }

        /* exclude CIDER models */
        if (ciprefix(".model", line) &&
                (cistrstr(line, "numos") || cistrstr(line, "numd") ||
                        cistrstr(line, "nbjt") || cistrstr(line, "nbjt2") ||
                        cistrstr(line, "numd2"))) {
            continue;
        }

        /* exclude CIDER devices with ic.file parameter */
        if (cistrstr(line, "ic.file"))
            continue;

        while ((equal_ptr = find_assignment(line)) != NULL) {

            /* An '=' inside a text in double quotes assigns nothing. A
               text ends at the next double quote: that is where the
               readers of the card take it to end (INPgetStr(),
               create_model() in inpgmod.c, the code models'
               MIFgetValue()), and none of them knows an escaped quote.
               A text may stand behind an '=', behind the name of a
               parameter that a model card gives without one
               (label "a=b"), or as an element of a vector in brackets,
               so it is the double quotes of the card that are counted:
               where their number in front of the '=' is odd and one
               more follows, the '=' is inside a text, and the search
               goes on behind the quote that closes it. Taken for an
               assignment, a word behind such an '=' would get braces
               and be computed as an expression: the deck is refused
               ("Undefined parameter"), or the text is changed where the
               word is the name of a .param. A quote that is never
               closed opens no text, and the '=' behind it is treated
               as every other. The count goes on from where it stopped
               at the last '=': a branch below that writes the card anew
               leaves it as it is up to that '='. */
            for (; c->line + counted < equal_ptr; counted++)
                if (c->line[counted] == '"')
                    in_text = !in_text;
            if (in_text) {
                char *closing = strchr(equal_ptr, '"');
                if (closing) {
                    line = closing + 1;
                    continue;
                }
            }

            // special case: .MEASURE {DC|AC|TRAN} result FIND out_variable
            // WHEN out_variable2=out_variable3 no braces around
            // out_variable3. out_variable3 may be v(...) or i(...)
            if (ciprefix(".meas", line))
                if (((tolower_c(equal_ptr[1]) == 'v') ||
                            (tolower_c(equal_ptr[1]) == 'i')) &&
                        (equal_ptr[2] == '(')) {
                    // find closing ')' and skip token v(...) or i(...)
                    while (*equal_ptr != ')' && equal_ptr[1] != '\0')
                        equal_ptr++;
                    line = equal_ptr + 1;
                    continue;
                }

            beg_of_str = skip_ws(equal_ptr + 1);
            /* The word behind param= on a .tran card names what the
               schedule of the card changes (param=temp param_vec=[...],
               dot_tran()): it is no expression, and numparam would look
               for a parameter of its name. */
            if (ciprefix(".tran", c->line) && isspace_c(c->line[5])) {
                char *name_end = skip_back_ws(equal_ptr, c->line);
                char *name = skip_back_non_ws(name_end, c->line);
                char *next = find_assignment(beg_of_str);
                char *p;
                /* the name begins behind the '=' of a word without a
                   value, where it stands right behind one */
                for (p = name_end; p > name; p--)
                    if (p[-1] == '=') {
                        name = p;
                        break;
                    }
                if (name_end - name == 5 && ciprefix("param", name)) {
                    line = equal_ptr + 1;
                    continue;
                }
                /* So are the names behind infodevices=: they name devices
                   of the circuit, with or without brackets, and are no
                   expressions either. */
                if (name_end - name == 11 && ciprefix("infodevices", name)) {
                    line = equal_ptr + 1;
                    continue;
                }
                /* A word of that card with its '=' and no value: the card
                   ends there, or what stands behind it is the name of the
                   next assignment. It is left as it is, and dot_tran()
                   says which word has no value; in braces it would be an
                   expression that numparam cannot compute. */
                if (*beg_of_str == '\0' ||
                        (next && skip_back_non_ws(
                                skip_back_ws(next, beg_of_str),
                                beg_of_str) == beg_of_str)) {
                    line = equal_ptr + 1;
                    continue;
                }
                /* So is a word of the card that takes a value or a list,
                   with uic behind its '=': uic is a word of the card, at
                   which a list ends, and no value. In braces numparam
                   would look for a parameter of that name. */
                if (((name_end - name == 9 &&
                                (ciprefix("infotimes", name) ||
                                 ciprefix("param_vec", name))) ||
                        (name_end - name == 10 &&
                                ciprefix("param_step", name))) &&
                        ciprefix("uic", beg_of_str) &&
                        (beg_of_str[3] == '\0' ||
                                isspace_c(beg_of_str[3]))) {
                    line = equal_ptr + 1;
                    continue;
                }
            }
            /* all cases where no {} have to be put around selected token */
            if (isdigit_c(*beg_of_str) || *beg_of_str == '{' ||
                    *beg_of_str == '.' || *beg_of_str == '"' ||
                    ((*beg_of_str == '-' || *beg_of_str == '+') &&
                            isdigit_c(beg_of_str[1])) ||
                    ((*beg_of_str == '-' || *beg_of_str == '+') &&
                            beg_of_str[1] == '.' &&
                            isdigit_c(beg_of_str[2])) ||
                    ciprefix("true", beg_of_str) ||
                    ciprefix("false", beg_of_str)) {
                line = equal_ptr + 1;
            }
            else if (*beg_of_str == '[') {
                /* A vector following the '=' token: code to put curly
                   brackets around all params
                   inside a pair of square brackets */
                end_of_str = beg_of_str;
                while (*end_of_str != ']' && *end_of_str != '\0')
                    end_of_str++;
                /* string xx yyy from vector [xx yyy] */
                tmp_str = vec_str =
                        copy_substring(beg_of_str + 1, end_of_str);

                /* work on vector elements inside [] */
                nwl = NULL;
                for (;;) {
                    natok = gettok(&vec_str);
                    if (!natok)
                        break;

                    buffer = TMALLOC(char, strlen(natok) + 4);
                    if (isdigit_c(*natok) || *natok == '{' || *natok == '.' ||
                            *natok == '"' ||
                            (*natok == '-' && isdigit_c(natok[1])) ||
                            ciprefix("true", natok) ||
                            ciprefix("false", natok) || eq(natok, "<") ||
                            eq(natok, ">")) {
                        (void) sprintf(buffer, "%s", natok);
                        /* A complex value found inside a vector [< x1 y1> <x2
                         * y2>] */
                        /* < xx and yy > have been dealt with before */
                        /* <xx */
                    }
                    else if (*natok == '<') {
                        if (isdigit_c(natok[1]) ||
                                (natok[1] == '-' && isdigit_c(natok[2]))) {
                            (void) sprintf(buffer, "%s", natok);
                        }
                        else {
                            *natok = '{';
                            (void) sprintf(buffer, "<%s}", natok);
                        }
                        /* yy> */
                    }
                    else if (strchr(natok, '>')) {
                        if (isdigit_c(*natok) ||
                                (*natok == '-' && isdigit_c(natok[1]))) {
                            (void) sprintf(buffer, "%s", natok);
                        }
                        else {
                            whereisgt = strchr(natok, '>');
                            *whereisgt = '}';
                            (void) sprintf(buffer, "{%s>", natok);
                        }
                        /* all other tokens */
                    }
                    else {
                        (void) sprintf(buffer, "{%s}", natok);
                    }
                    tfree(natok);
                    nwl = wl_cons(copy(buffer), nwl);
                    tfree(buffer);
                }
                tfree(tmp_str);
                nwl = wl_reverse(nwl);
                /* new vector elements */
                newvec = wl_flatten(nwl);
                wl_free(nwl);
                /* insert new vector into actual line; a bracket that is
                   not closed ends with the card, and nothing is behind it */
                *equal_ptr = '\0';
                new_str = tprintf(
                        "%s=[%s] %s", c->line, newvec,
                        *end_of_str ? end_of_str + 1 : end_of_str);
                tfree(newvec);

                old_str = c->line;
                c->line = new_str;
                line = new_str + strlen(old_str) + 1;
                tfree(old_str);
            }
            else if (*beg_of_str == '<') {
                /* A complex value following the '=' token: code to put curly
                   brackets around all params inside a pair < > */
                end_of_str = beg_of_str;
                while (*end_of_str != '>' && *end_of_str != '\0')
                    end_of_str++;
                /* string xx yyy from vector [xx yyy] */
                vec_str = copy_substring(beg_of_str + 1, end_of_str);

                /* work on tokens inside <> */
                nwl = NULL;
                for (;;) {
                    natok = gettok(&vec_str);
                    if (!natok)
                        break;

                    buffer = TMALLOC(char, strlen(natok) + 4);
                    if (isdigit_c(*natok) || *natok == '{' || *natok == '.' ||
                            *natok == '"' ||
                            (*natok == '-' && isdigit_c(natok[1])) ||
                            ciprefix("true", natok) ||
                            ciprefix("false", natok)) {
                        (void) sprintf(buffer, "%s", natok);
                    }
                    else {
                        (void) sprintf(buffer, "{%s}", natok);
                    }
                    tfree(natok);
                    nwl = wl_cons(copy(buffer), nwl);
                    tfree(buffer);
                }
                nwl = wl_reverse(nwl);
                /* new elements of complex variable */
                newvec = wl_flatten(nwl);
                wl_free(nwl);
                /* insert new complex value into actual line; as above
                   for a '<' that is not closed */
                *equal_ptr = '\0';
                new_str = tprintf(
                        "%s=<%s> %s", c->line, newvec,
                        *end_of_str ? end_of_str + 1 : end_of_str);
                tfree(newvec);

                old_str = c->line;
                c->line = new_str;
                line = new_str + strlen(old_str) + 1;
                tfree(old_str);
            }
            else {
                /* put {} around token to be accepted as numparam */
                end_of_str = beg_of_str;
                parens = 0;
                while (*end_of_str != '\0' &&
                        (!isspace_c(*end_of_str) || (parens > 0))) {
                    if (*end_of_str == '(')
                        parens++;
                    if (*end_of_str == ')')
                        parens--;
                    end_of_str++;
                }

                *equal_ptr = '\0';

                if (*end_of_str == '\0') {
                    new_str = tprintf("%s={%s}", c->line, beg_of_str);
                }
                else {
                    *end_of_str = '\0';
                    new_str = tprintf("%s={%s} %s", c->line, beg_of_str,
                            end_of_str + 1);
                }
                old_str = c->line;
                c->line = new_str;

                line = new_str + strlen(old_str) + 1;
                tfree(old_str);
            }
        }
    }
}


static char *get_param_name(char *line)
{
    char *beg;
    char *equal_ptr = strchr(line, '=');

    if (!equal_ptr) {
        fprintf(stderr, "ERROR: could not find '=' on parameter line '%s'!\n",
                line);
        controlled_exit(EXIT_FAILURE);
    }

    equal_ptr = skip_back_ws(equal_ptr, line);

    beg = skip_back_non_ws(equal_ptr, line);

    return copy_substring(beg, equal_ptr);
}


static char *get_param_str(char *line)
{
    char *equal_ptr = strchr(line, '=');

    if (equal_ptr)
        return skip_ws(equal_ptr + 1);
    else
        return line;
}


struct dependency {
    int level;
    int skip;
    char *param_name;
    char *param_str;
    char *depends_on[DEPENDSON];
    struct card *card;
};


static int inp_get_param_level(
        int param_num, struct dependency *deps, int num_params)
{
    int i, k, l, level = 0;
    static int recounter = 0;
    recounter++;

    if (recounter > 1000) { /* magic number 1000: if larger, stack overflow occurs */
        fprintf(stderr,
            "ERROR: A level depth greater 1000 for dependent parameters is not supported!\n");
        fprintf(stderr,
            "    You probably do have a circular parameter dependency at line\n");
        fprintf(stderr,
            "    %s\n", deps[param_num].card->line);
        fprintf(stderr,
            "    line no. %d from file %s\n", deps[param_num].card->linenum_orig, deps[param_num].card->linesource);
        recounter = 0;
        controlled_exit(EXIT_FAILURE);
    }

    if (deps[param_num].level != -1) {
        recounter = 0;
        return deps[param_num].level;
    }

    for (i = 0; deps[param_num].depends_on[i]; i++) {

        for (k = 0; k < num_params; k++)
            if (deps[param_num].depends_on[i] == deps[k].param_name)
                break;

        if (k >= num_params) {
            fprintf(stderr,
                    "ERROR: unable to find dependency parameter for %s!\n",
                    deps[param_num].param_name);
            fprintf(stderr,
                    "    line no. %d from file %s\n", deps[param_num].card->linenum_orig, deps[param_num].card->linesource);
            recounter = 0;
            controlled_exit(EXIT_FAILURE);
        }

        l = inp_get_param_level(k, deps, num_params) + 1;

        if (level < l)
            level = l;
    }

    deps[param_num].level = level;
    recounter = 0;

    return level;
}

/* Return the number of terminals for a given device, characterized by
   the first letter of its instance line. Returns 0 upon error. */
/* Is token a value: a number like 2, 1.5e-12, 3u, an expression {...}
   or '...', or the placeholder of an expression inserted by numparam?
   Model and node names are not values. */
static bool is_value_token(const char *token)
{
    char *s = (char *) token;
    double val;
    if (*token == '{' || *token == '\'' || prefix(MARKER, token))
        return TRUE;
    return ft_numparse(&s, TRUE, &val) >= 0;
}


int get_number_terminals(char *c)
{
    int   i, j, k;
    char *inst;
    bool  area_found = FALSE;

    if (!c)
        return 0;

    switch (elem_letter(c)) {
        case 'r':
        case 'c':
        case 'l':
        case 'k':
        case 'f':
        case 'h':
        case 'b':
        case 'v':
        case 'i':
            return 2;
            break;
        case 'd':
            /* PS:  D<name> <(+) node> <(-) node> <model name> [area value],
               but still allow self heating diode with ngspice syntax. */
            if (newcompat.ps && !search_plain_identifier(c, "thermal"))
                return 2;

            /* D<name> <node> ... <node> <model> [<area>] ...
               The nodes and the model end before the first token from the
               fifth on that is "off", "thermal", contains "=", or is the
               unlabeled area: a value (number or {expression}) after a
               token that is not a value, the model name. A value after a
               value is a numeric node name (OSDI diode with more nodes). */
            {
                bool prev_is_value = FALSE;
                for (i = 0; (i < 10) && (*c != '\0'); ++i) {
                    inst = gettok_instance(&c);
                    bool inst_is_value = is_value_token(inst);
                    if (i > 3 && (search_plain_identifier(inst, "off") ||
                                  search_plain_identifier(inst, "thermal") ||
                                  strchr(inst, '=') ||
                                  (inst_is_value && !prev_is_value))) {
                        txfree(inst);
                        break;
                    }
                    prev_is_value = inst_is_value;
                    txfree(inst);
                }
            }
            return i - 2;
            break;
        case 'x':
            /* find the first token with "params:" or "=" in the line*/

            for (i = 0; (i < 100) && (*c != '\0'); ++i) {
                inst = gettok_instance(&c);
                if (search_plain_identifier(inst, "params:") ||
                    strchr(inst, '=')) {
                    txfree(inst);
                    break;
                }
                txfree(inst);
            }
            return i - 2;
            break;
        case 'u':
        case 'j':
        case 'w':
        case 'z':
            return 3;
            break;
        case 't':
        case 'o':
        case 'g':
        case 'e':
        case 's':
        case 'y':
            return 4;
            break;
        case 'm': /* recognition of 4, 5, 6, or 7 nodes for SOI devices needed
                   */
        {
            char* cc, * ccfree;

            cc = copy(c);
            /* required to make m= 1 a single token m=1 */
            ccfree = cc = inp_remove_ws(cc);
            /* find the first token with "off", "tnodeout", "thermal" or "=" in the line*/
            for (i = 0; (i < 20) && (*cc != '\0'); ++i) {
                inst = gettok_instance(&cc);
                if ( i > 4 &&
                     (search_plain_identifier(inst, "off") ||
                      strchr(inst, '=') ||
                      search_plain_identifier(inst, "tnodeout") ||
                      search_plain_identifier(inst, "thermal"))) {
                    txfree(inst);
                    break;
                }
                txfree(inst);
            }
            tfree(ccfree);
            return i - 2;
            break;
        }
        case 'p': /* Recognition of up to 100 cpl nodes */
            for (i = j = 0; (i < 100) && (*c != '\0'); ++i) {
                inst = gettok_instance(&c);
                if (strchr(inst, '='))
                    j++;
                tfree(inst);
            }
            if (i == 100)
                return 0;
            return i - j - 2;
            break;
        case 'q': /* recognition of 3, 4 or 5 terminal bjt's needed */
            /* QXXXXXXX NC NB NE <NS> <NT> MNAME <AREA> <OFF> <IC=VBE, VCE>
             * <TEMP=T> */
            /* 12 tokens maximum */
        {
            char *name[12];
            char* cc, * ccfree;

            (void) memset(name, 0, sizeof(name));
            cc = copy(c);
            /* required to make m= 1 a single token m=1 */
            ccfree = cc = inp_remove_ws(cc);
            for (i = j = 0; (i < 12) && (*cc != '\0'); ++i) {

                name[i] = gettok_instance(&cc);
                if (!name[i] || name[i][0] == '\0') {
                    continue;
                }
                if (search_plain_identifier(name[i], "off")) {
                    j++;
                }
#ifdef CIDER
                if (search_plain_identifier(name[i], "save")) {
                    j++;
                } else if (search_plain_identifier(name[i], "print")) {
                    j++;
                }
#endif
                if (strchr(name[i], '=')) {
                    break;
                }
                /* an expression for area {...}, (without area={...})*/
                if (*name[i] == '{') {
                    break;
                }
            }
            i--;
            tfree(ccfree);
            area_found = FALSE;
            for (k = i; k > i - j - 1; k--) {
                bool only_digits = TRUE;
                char* nametmp = name[k];

                /* MNAME has to contain at least one alpha character. AREA may
                   be assumed if we have a token with only digits, and where
                   the previous token does not end with a ',' */
                while (*nametmp) {
                    if (isalpha_c(*nametmp) || (*nametmp == ','))
                        only_digits = FALSE;
                    nametmp++;
                }
                if (only_digits && (strchr(name[k - 1], ',') == NULL))
                    area_found = TRUE;
            }
            for (k = 0; k < 12; k++) {
                if (name[k]) {
                    tfree(name[k]);
                }
            }
            if (area_found) {
                return i - j - 2;
            }
            else {
                return i - j - 1;
            }
            break;
        }
#ifdef OSDI
        case 'n':
            /* Find the last non-parameter token in the line. */

            for (i = 0; *c != '\0' && *c != '='; ++i) {
                inst = gettok_instance(&c);
                if (strchr(inst, '=')) {
                    tfree(inst);
                    break;
                }
                tfree(inst);
                /* gettok_instance() ends a token at a parenthesis and
                   stays there. A parenthesis separates two tokens as a
                   blank does: step over it. */
                while (*c == '(' || *c == ')')
                    c = skip_ws(c + 1);
            }
            if (*c == '=')
                --i;    // Counted a parameter name.
            return i - 2;
            break;
#endif
        default:
            return 0;
            break;
    }
}


static char *ya_search_identifier(
        char *str, const char *identifier, char *str_begin);


static void inp_quote_params(struct card *s_c, struct card *e_c,
        struct dependency *deps, int num_params);

/* sort parameters based on parameter dependencies */

static void inp_sort_params(struct card *param_cards,
        struct card *card_bf_start, struct card *s_c, struct card *e_c)
{
    int i, j, num_params, ind = 0, max_level;

    struct card *c;
    int skipped;
    int arr_size;

    struct dependency *deps;

    if (param_cards == NULL)
        return;

    /* determine the number of lines with .param */

    arr_size = 0;
    for (c = param_cards; c; c = c->nextcard)
        if (strchr(c->line, '='))
            arr_size++;

    deps = TMALLOC(struct dependency, arr_size);

    num_params = 0;
    for (c = param_cards; c; c = c->nextcard)
        // ignore .param lines without '='
        if (strchr(c->line, '=')) {
            deps[num_params].depends_on[0] = NULL;
            deps[num_params].level = -1;
            deps[num_params].skip = 0;
            deps[num_params].param_name =
                    get_param_name(c->line); /* copy in fcn */
            deps[num_params].param_str = copy(get_param_str(c->line));
            deps[num_params].card = c;
            num_params++;
        }

    // look for duplicately defined parameters and mark earlier one to skip
    // param list is ordered as defined in netlist

    skipped = 0;
    for (i = 0; i < num_params; i++) {
        for (j = i + 1; j < num_params; j++)
            /* two spellings of one .param name are one .param */
            if (user_ident_eq(deps[i].param_name, deps[j].param_name))
                break;
        if (j < num_params) {
            deps[i].skip = 1;
            skipped++;
        }
    }

    for (i = 0; i < num_params; i++)
        if (!deps[i].skip) {
            char *param = deps[i].param_name;
            for (j = 0; j < num_params; j++)
                if (j != i &&
                        search_plain_identifier(
                                deps[j].param_str, param)) {
                    for (ind = 0; deps[j].depends_on[ind]; ind++)
                        ;
                    deps[j].depends_on[ind++] = param;
                    if (ind == DEPENDSON) {
                        fprintf(stderr, "Error in netlist: Too many parameter dependencies (> %d)\n", ind);
                        fprintf(stderr, "    Please check your netlist.\n");
                        controlled_exit(EXIT_BAD);
                    }
                    deps[j].depends_on[ind] = NULL;
                }
        }

    max_level = 0;
    for (i = 0; i < num_params; i++) {
        deps[i].level = inp_get_param_level(i, deps, num_params);
        if (max_level < deps[i].level)
            max_level = deps[i].level;
    }

    c = card_bf_start;

    ind = 0;
    for (i = 0; i <= max_level; i++)
        for (j = 0; j < num_params; j++)
            if (!deps[j].skip && deps[j].level == i) {
                c = insert_deck(c, deps[j].card);
                ind++;
            }
            else if (deps[j].skip) {
                line_free_x(deps[j].card, FALSE);
                deps[j].card = NULL;
            }

    num_params -= skipped;
    if (ind != num_params) {
        fprintf(stderr,
                "ERROR: found wrong number of parameters during levelization "
                "( %d instead of %d parameter s)!\n",
                ind, num_params);
        controlled_exit(EXIT_FAILURE);
    }

    inp_quote_params(s_c, e_c, deps, num_params);

    // clean up memory
    for (i = 0; i < arr_size; i++) {
        tfree(deps[i].param_name);
        tfree(deps[i].param_str);
    }

    tfree(deps);
}


static void inp_add_params_to_subckt(
        struct names *subckt_w_params, struct card *subckt_card)
{
    struct card *card = subckt_card->nextcard;
    char *subckt_line = subckt_card->line;
    char *new_line, *param_ptr, *subckt_name, *end_ptr;

    for (; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (!ciprefix(".para", curr_line))
            break;

        param_ptr = strchr(curr_line, ' ');
        param_ptr = skip_ws(param_ptr);

        if (!cistrstr(subckt_line, "params:")) {
            new_line = tprintf("%s params: %s", subckt_line, param_ptr);

            subckt_name = skip_token(subckt_line);
            end_ptr = skip_non_ws(subckt_name);
            add_name(subckt_w_params, copy_substring(subckt_name, end_ptr));
        }
        else {
            new_line = tprintf("%s %s", subckt_line, param_ptr);
        }

        tfree(subckt_line);
        subckt_line = new_line;

        *curr_line = '*';
    }

    subckt_card->line = subckt_line;
}


/*
 * process a sequence of decks
 *   starting from a         `.suckt' deck
 *   upto the corresponding  `.ends'  deck
 * return a pointer to the terminating `.ends' deck
 *
 * recursivly descend
 *   when another `.subckt' is found
 *
 * parameters are removed from the main list
 *   and collected into a local list `first_param_card'
 * then processed and reinserted into the main list
 *
 */

static struct card *inp_reorder_params_subckt(
        struct names *subckt_w_params, struct card *subckt_card)
{
    struct card *first_param_card = NULL;
    struct card *last_param_card = NULL;

    struct card *prev_card = subckt_card;
    struct card *c = subckt_card->nextcard;

    /* move .param lines to beginning of deck */
    while (c != NULL) {

        char *curr_line = c->line;

        if (*curr_line == '*') {
            prev_card = c;
            c = c->nextcard;
            continue;
        }

        if (ciprefix(".subckt", curr_line)) {
            prev_card = inp_reorder_params_subckt(subckt_w_params, c);
            c = prev_card->nextcard;
            continue;
        }

        if (ciprefix(".ends", curr_line)) {
            if (first_param_card) {
                inp_sort_params(first_param_card, subckt_card,
                        subckt_card->nextcard, c);
                inp_add_params_to_subckt(subckt_w_params, subckt_card);
            }
            return c;
        }

        if (ciprefix(".para", curr_line)) {
            prev_card->nextcard = c->nextcard;

            last_param_card = insert_deck(last_param_card, c);

            if (!first_param_card)
                first_param_card = last_param_card;

            c = prev_card->nextcard;
            continue;
        }

        prev_card = c;
        c = c->nextcard;
    }

    /* the terminating `.ends' deck wasn't found */
    fprintf(stderr, "Error: Missing .ends statement\n"
        "    for line no. %d from file %s\n",
        subckt_card->linenum_orig, subckt_card->linesource);
    controlled_exit(EXIT_FAILURE);
}


static void inp_reorder_params(
        struct names *subckt_w_params, struct card *list_head)
{
    struct card *first_param_card = NULL;
    struct card *last_param_card = NULL;

    struct card *prev_card = list_head;
    struct card *c = prev_card->nextcard;

    /* move .param lines to beginning of deck */
    while (c != NULL) {

        char *curr_line = c->line;

        if (*curr_line == '*') {
            prev_card = c;
            c = c->nextcard;
            continue;
        }

        if (ciprefix(".subckt", curr_line)) {
            prev_card = inp_reorder_params_subckt(subckt_w_params, c);
            c = prev_card->nextcard;
            continue;
        }

        /* check for an unexpected extra `.ends' deck */
        if (ciprefix(".ends", curr_line)) {
            fprintf(stderr, "Error: Unexpected extra .ends\n"
                "    in line no. %d from file %s.\n",
                    c->linenum_orig, c->linesource);
            controlled_exit(EXIT_FAILURE);
        }

        if (ciprefix(".para", curr_line)) {
            prev_card->nextcard = c->nextcard;

            last_param_card = insert_deck(last_param_card, c);

            if (!first_param_card)
                first_param_card = last_param_card;

            c = prev_card->nextcard;
            continue;
        }

        prev_card = c;
        c = c->nextcard;
    }

    inp_sort_params(first_param_card, list_head, list_head->nextcard, NULL);
}


/* Iterate through deck and find lines with more than one parameter defined
   Split line up into multiple lines and place those new lines immediately
   after the current multi-param line in the deck */
static int inp_split_multi_param_lines(struct card *card, int line_num)
{
    for (; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (*curr_line == '*')
            continue;

        if (ciprefix(".para", curr_line)) {

            char *equal_ptr, **array;
            int i, counter = 0;

            while ((equal_ptr = find_assignment(curr_line)) != NULL) {
                counter++;
                curr_line = equal_ptr + 1;
            }

            if (counter <= 1)
                continue;

            array = TMALLOC(char *, counter);

            // need to split multi param line
            curr_line = card->line;
            counter = 0;
            while ((equal_ptr = find_assignment(curr_line)) != NULL) {

                char *beg_param, *end_param;

                int expression_depth = 0;
                int paren_depth = 0;

                beg_param = skip_back_ws(equal_ptr, curr_line);
                /* Special treatment if .param is a .func:
                   move back to opening '(' */
                if (*(beg_param - 1) == ')') {
                    while (beg_param > curr_line && *beg_param != '(')
                        beg_param--;
                }
                beg_param = skip_back_non_ws(beg_param, curr_line);
                end_param = skip_ws(equal_ptr + 1);
                while (*end_param && !isspace_c(*end_param)) {
                    /* Advance over numeric or string expression. */

                    if (*end_param == '"') {
                        /* RHS is quoted string. */

                        end_param++;
                        while (*end_param != '\0' && *end_param != '"')
                            end_param++;
                        if (*end_param == '"')
                            end_param++;
                    } else if (*end_param == ',' && paren_depth == 0) {
                        break;
                    } else {
                        while (*end_param != '\0' && *end_param != '"' &&
                               (!isspace_c(*end_param) ||
                                expression_depth || paren_depth)) {
                            if (*end_param == ',' && paren_depth == 0)
                                break;
                            if (*end_param == '{')
                                ++expression_depth;
                            else if (*end_param == '(')
                                ++paren_depth;
                            else if (*end_param == '}' && expression_depth > 0)
                                --expression_depth;
                            else if (*end_param == ')' && paren_depth > 0)
                                --paren_depth;
                            end_param++;
                        }
                    }
                }

                if (end_param[-1] == ',')
                    end_param--;

                array[counter++] = tprintf(".param %.*s",
                        (int) (end_param - beg_param), beg_param);

                curr_line = end_param;
            }

            // comment out current multi-param line
            *(card->line) = '*';
            // insert new param lines immediately after current line
            for (i = 0; i < counter; i++)
                card = insert_new_line(card, array[i], line_num++, card->linenum_orig, card->linesource);

            tfree(array);
        }
    }

    return line_num;
}


static int identifier_char(char c)
{
    return (c == '_') || isalnum_c(c);
}


static bool b_transformation_wanted(const char *p)
{
    const char *start = p;

    for (p = start; (p = strpbrk(p, "vithVITH")) != NULL; p++) {
        if (p > start && identifier_char(p[-1]))
            continue;
        if (cieqn(p, "v(", 2) || cieqn(p, "i(", 2))
            return TRUE;
        if (cieqn(p, "temper", 6) && !identifier_char(p[6]))
            return TRUE;
        if (cieqn(p, "hertz", 5) && !identifier_char(p[5]))
            return TRUE;
        if (cieqn(p, "time", 4) && !identifier_char(p[4]))
            return TRUE;
    }

    return FALSE;
}


/* Whole-token hit for the three searches below. A language keyword is the
   same keyword whatever the deck spells it, so under a non-folding case mode
   the hit ignores case; in fold mode the reader has already lowercased the
   card, so strstr is retained and the default mode is provably the same
   predicate on the same bytes. Note that the caller decides which gate to
   pass: a keyword search passes !inp_case_folding() and stays case
   insensitive in every mode, while ya_search_identifier() below passes
   !inp_case_exact_ids() because the name it looks for is the user's.
   cistrstr() rather than strcasestr():
   configure.ac does not check for the latter and there is no compatibility
   implementation. The delimiter tests around the hit need nothing: they are
   is_arith_char(), isspace_c() and identifier_char(), none of which
   distinguishes a letter from its other case. */

static char *token_hit(char *str, const char *identifier, bool ci)
{
    return ci ? cistrstr(str, identifier) : strstr(str, identifier);
}


static char *search_identifier_1(
        char *str, const char *identifier, char *str_begin, bool ci)
{
    if (str && identifier) {
        while ((str = token_hit(str, identifier, ci)) != NULL) {
            char before;

            if (str > str_begin)
                before = str[-1];
            else
                before = '\0';

            if (is_arith_char(before) || isspace_c(before) ||
                    strchr("=,{", before)) {
                char after = str[strlen(identifier)];
                if (is_arith_char(after) || isspace_c(after) ||
                        strchr(",}", after))
                    return str;
            }

            str++;
        }
    }
    return NULL;
}


/* 'identifier' is a language keyword: fold it. */

char *search_identifier(char *str, const char *identifier, char *str_begin)
{
    return search_identifier_1(str, identifier, str_begin,
            !inp_case_folding());
}


/* The three searches whose 'identifier' is a name the user chose rather than a
   keyword - inp_sort_params()'s dependency edge, inp_functionalise_identifier()
   and inp_quote_params() - were pinned byte-exact in every mode until numparam
   resolved such a name case insensitively, because a case insensitive quoter
   would otherwise have handed numparam a spelling numparam could not resolve.
   doc/codex/issues/0015 closed that gap, so they now take the identity gate,
   inp_case_exact_ids(), and not the keyword gate the searches above use: the
   name they look for is the user's, so distinguish makes it exact while the
   keyword searches stay case insensitive in every mode. In fold mode the
   reader has lowercased the card and the search is the same strstr on the
   same bytes as before. */

char *ya_search_identifier(char *str, const char *identifier, char *str_begin)
{
    const bool ci = !inp_case_exact_ids();

    if (str && identifier) {
        while ((str = token_hit(str, identifier, ci)) != NULL) {
            char before;

            if (str > str_begin)
                before = str[-1];
            else
                before = '\0';

            if (is_arith_char(before) || isspace_c(before) ||
                    before == ',' || (str <= str_begin)) {
                char after = str[strlen(identifier)];
                if (is_arith_char(after) || isspace_c(after) ||
                            after == '\0' || after == ',')
                    break;
            }

            str++;
        }
    }
    return str;
}

/* Check for 'identifier' being in string str, surrounded by chars
   not being a member of alphanumeric or '_' characters. */
static char *search_plain_identifier_1(
        char *str, const char *identifier, bool ci)
{
    if (str && identifier && *identifier != '\0') {
        char *str_begin = str;
        while ((str = token_hit(str, identifier, ci)) != NULL) {
            char before;

            if (str > str_begin)
                before = str[-1];
            else
                before = '\0';

            if (!before || !identifier_char(before)) {
                char after = str[strlen(identifier)];
                if (!after || !identifier_char(after))
                    return str;
            }

            str += strlen(identifier);
        }
    }
    return NULL;
}


/* 'identifier' is a language keyword: fold it. */

char *search_plain_identifier(char *str, const char *identifier)
{
    return search_plain_identifier_1(str, identifier, !inp_case_folding());
}


/* return a string that consists of tc1 and tc2 evaluated
   or having a rhs for numparam expansion {...}.
   The retun string has to be freed by the caller after its usage. */
static char* eval_tc(char* line, char *tline) {
    double tc1, tc2;
    char *str_ptr, *tc1_ptr, *tc2_ptr, *tc1_str = NULL, *tc2_str = NULL;
    char* cut_line = line;
    str_ptr = cistrstr(cut_line, "tc1=");
    if (str_ptr) {
        /* We need to have 'tc1=something */
        if (str_ptr[4]) {
            tc1_ptr = str_ptr + 4;
            int error = 0;
            tc1 = INPevaluate(&tc1_ptr, &error, 1);
            /*We have a value and create the tc1 string */
            if (error == 0) {
                tc1_str = tprintf("tc1=%15.8e", tc1);
            }
            else if (error == 1 && *tc1_ptr == '{' && *(tc1_ptr + 1) != '}') {
                char* bra = gettok_char(&tc1_ptr, '}', TRUE, TRUE);
                if (bra) {
                    tc1_str = tprintf("tc1=%s", bra);
                    tfree(bra);
                }
                else {
                    fprintf(stderr, "Warning: Cannot copy tc1 in line\n   %s\n   ignored\n", tline);
                    tc1_str = copy(" ");
                }
            }
            else {
                fprintf(stderr, "Warning: Cannot copy tc1 in line\n   %s\n   ignored\n", tline);
                tc1_str = copy(" ");
            }
        }
    }
    else {
        tc1_str = copy(" ");
    }
    cut_line = line;
    str_ptr = cistrstr(cut_line, "tc2=");
    if (str_ptr) {
        /* We need to have 'tc2=something */
        if (str_ptr[4]) {
            tc2_ptr = str_ptr + 4;
            int error = 0;
            tc2 = INPevaluate(&tc2_ptr, &error, 1);
            /*We have a value and create the tc2 string */
            if (error == 0) {
                tc2_str = tprintf("tc2=%15.8e", tc2);
            }
            else if (error == 1 && *tc2_ptr == '{' && *(tc2_ptr + 1) != '}') {
                char* bra = gettok_char(&tc2_ptr, '}', TRUE, TRUE);
                if (bra) {
                    tc2_str = tprintf("tc2=%s", bra);
                    tfree(bra);
                }
                else {
                    fprintf(stderr, "Warning: Cannot copy tc2 in line\n   %s\n   ignored\n", tline);
                    tc2_str = copy(" ");
                }
            }
            else {
                fprintf(stderr, "Warning: Cannot copy tc2 in line\n   %s\n   ignored\n", tline);
                tc2_str = copy(" ");
            }
        }
    }
    else {
        tc2_str = copy(" ");
    }
    char* ret_str = tprintf("%s %s", tc1_str, tc2_str);
    tfree(tc1_str);
    tfree(tc2_str);

    return ret_str;
}

/* return a string that consists of m evaluated (like m=5)
   or having a rhs for numparam expansion m={...}.
   The return string has to be freed by the caller after its usage. */
static char* eval_m(char* line, char* tline) {
    double m;
    char* str_ptr, * m_ptr, * m_str = NULL;
    char* cut_line = line;
    str_ptr = cistrstr(cut_line, " m=");
    if (str_ptr) {
        /* We need to have 'm=something */
        if (str_ptr[3]) {
            m_ptr = str_ptr + 3;
            int error = 0;
            m = INPevaluate(&m_ptr, &error, 1);
            /*We have a value and create the m string */
            if (error == 0) {
                m_str = tprintf("m=%15.8e", m);
            }
            else if (error == 1 && *m_ptr == '{' && *(m_ptr + 1) != '\0' && *(m_ptr + 1) != '}') {
                char* bra = gettok_char(&m_ptr, '}', TRUE, TRUE);
                if (bra) {
                    m_str = tprintf("m=%s", bra);
                    tfree(bra);
                }
                else {
                    fprintf(stderr, "Warning: Cannot copy m in line\n   %s\n   ignored\n", tline);
                    m_str = copy(" ");
                }
            }
            else {
                fprintf(stderr, "Warning: Cannot copy m in line\n   %s\n   ignored\n", tline);
                m_str = copy(" ");
            }
        }
    }
    else {
        m_str = copy(" ");
    }

    return m_str;
}

/* return a string that consists of the m value only.
   If m is not given, return string "1".
   The return string has to be freed by the caller after its usage. */
static char* eval_mvalue(char* line, char* tline) {
    double m;
    char* str_ptr, * m_ptr, * m_str = NULL;
    char* cut_line = line;
    str_ptr = cistrstr(cut_line, " m=");
    if (str_ptr) {
        /* We need to have 'm=something */
        if (str_ptr[3]) {
            m_ptr = str_ptr + 3;
            int error = 0;
            m = INPevaluate(&m_ptr, &error, 1);
            /*We have a value and create the m string */
            if (error == 0) {
                m_str = tprintf("%15.8e", m);
            }
            else if (error == 1 && *m_ptr == '{' && *(m_ptr + 1) != '\0' && *(m_ptr + 1) != '}') {
                char* bra = gettok_char(&m_ptr, '}', TRUE, TRUE);
                if (bra) {
                    m_str = tprintf("%s", bra);
                    tfree(bra);
                }
                else {
                    fprintf(stderr, "Warning: Cannot copy m in line\n   %s\n   ignored\n", tline);
                    m_str = copy(" ");
                }
            }
            else {
                fprintf(stderr, "Warning: Cannot copy m in line\n   %s\n   ignored\n", tline);
                m_str = copy(" ");
            }
        }
    }
    else {
        m_str = copy("1");
    }

    return m_str;
}


/* The gain of an F or H line and what follows it: what stands behind the
   first four words, which are the name of the source, its two nets and
   the name of the controlling source.  NULL where the line ends in front
   of it.  A net may be named temper, and such a name is no gain. */

static char *gain_of_fh_line(char *line)
{
    int i;

    for (i = 0; line && i < 4; i++)
        line = nexttok(line);

    return line;
}


/* ps compatibility:
   Exxx n1 n2 TABLE {0.45*v(1)} = (-1, -0.5) (-0.5, 0) (0, 2) (0.5, 2) (1, 1)
   -->
   exxx n1 n2 exxx_int1 0 1
   bexxx exxx_int2 0 v=   4.5000000000e-01 * v(1)
   aexxx %v(exxx_int2) %v(exxx_int1) xfer_exxx
   .model xfer_exxx pwl(x_array=[-1 -0.5 0 0.5 1 ] y_array=[-0.5 0 2 2 1 ]
         input_domain=0.1 fraction=TRUE)

   gd16 16 1 table {v(16,1)} ((-100,-100e-15)(0,0)(1m,1u)(2m,1m))
    -->
   gd16 16 1 gd16_int1 0 1
   bgd16 gd16_int2 0 v= v(16,1)
   agd16 %v(gd16_int2) %v(gd16_int1) xfer_gd16
   .model xfer_gd16 pwl(x_array=[-100 0 1m 2m ] y_array=[-100e-15 0 1u 1m ]
       input_domain=0.1 fraction=TRUE)
*/

/* hs compatibility:
   Exxx n1 n2 VCVS n3 n4 gain --> Exxx n1 n2 n3 n4 gain
   Gxxx n1 n2 VCCS n3 n4 tr --> Gxxx n1 n2 n3 n4 tr

   Two step approach to keep the original names for reuse,
   i.e. for current measurements like i(Exxx):
   Exxx n1 n2 VOL = {equation}
   -->
   Exxx n1 n2 int1 0 1
   BExxx int1 0 V = {equation}

   Gxxx n1 n2 CUR = {equation}
   -->
   Gxxx n1 n2 int1 0 1
   BGxxx int1 0 V = {equation}

   Do the following transformations only if {equation} contains
   simulation output like v(node), v(node1, node2), i(branch).
   Otherwise let do numparam the substitutions (R=const is handled
   in inp2r.c).

   Rxxx n1 n2 R = {equation} or Rxxx n1 n2 {equation}
   -->
   BRxxx n1 n2 I = V(n1,n2)/{equation}

   Unfortunately the capability for ac noise calculation of
   resistance may be lost.

   Cxxx n1 n2 C = {equation} or Cxxx n1 n2 {equation}
   -->
   Exxx  n-aux 0  n2 n1  1
   Cxxx  n-aux 0         1
   Bxxx  n1 n2  I = i(Exxx) * equation

   Lxxx n1 n2 L = {equation} or Lxxx n1 n2 {equation}
   -->
   Fxxx n-aux 0  Bxxx -1
   Lxxx n-aux 0      1
   Bxxx n1 n2 V = v(n-aux) * 1e-16

*/

static void inp_compat(struct card *card)
{
    char *str_ptr, *cut_line, *title_tok, *node1, *node2;
    char *out_ptr, *exp_ptr, *beg_ptr, *end_ptr, *copy_ptr, *del_ptr;
    char *xline, *x2line = NULL, *x3line = NULL, *x4line = NULL;
    size_t xlen, i, pai = 0, paui = 0, ii;
    char *ckt_array[100];

    int skip_control = 0;

    char *equation;

    for (; card; card = card->nextcard) {

        char *curr_line = card->line;
        int currlinenumber = card->linenum_orig;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (*curr_line == '*')
            continue;

        if (elem_letter(curr_line) == 'e') {
            /*    Exxx n1 n2 VCVS n3 n4 gain --> Exxx n1 n2 n3 n4 gain
                  remove vcvs */
            replace_token(curr_line, "vcvs", 4, 7);

            /* Exxx n1 n2 value={equation}
               -->
               Exxx n1 n2   vol={equation} */
            if ((str_ptr = search_plain_identifier(curr_line, "value")) !=
                    NULL) {
                if (str_ptr[5] == '=')
                    *str_ptr++ = ' ';
                memcpy(str_ptr, " vol=", 5);
            }
            /* Exxx n1 n2 TABLE {expression} = (x0, y0) (x1, y1) (x2, y2)
               -->
             Exxx n1 n2 Exxx_int1 0 1
             BExxx Exxx_int2 0 v = expression
             aExxx %v(Exxx_int2) %v(Exxx_int1) xfer_Exxx
             .model xfer_Exxx pwl(x_array=[x0 x1 x2]
                   y_array=[y0 y1 y2]
                   input_domain=0.1 fraction=TRUE)
            */
            /* Exxx n1 n2 nc1 nc2 TABLE = (x0, y0, x1, y1, x2, y2)
               -->
             Exxx n1 n2 Exxx_int1 0 1
             aExxx %vd(nc1 nc2) %v(Exxx_int1) xfer_Exxx
             .model xfer_Exxx pwl(x_array=[x0 x1 x2]
                   y_array=[y0 y1 y2]
                   input_domain=0.001 fraction=TRUE)
            */
            if ((str_ptr = search_plain_identifier(curr_line, "table")) != NULL) {
                char *expression, *firstno, *secondno;
                DS_CREATE(dxar, 200);
                DS_CREATE(dyar, 200);
                cut_line = curr_line;
                /* title and nodes */
                title_tok = gettok(&cut_line);
                node1 = gettok(&cut_line);
                node2 = gettok(&cut_line);

                // Exxx  n1 n2 int1 0 1
                ckt_array[0] = tprintf("%s %s %s %s_int1 0 1", title_tok,
                        node1, node2, title_tok);
                // skip "table"
                cut_line = skip_ws(cut_line);
                if (ciprefix("table", cut_line)) {
                    /* a regular TABLE line */
                    cut_line += 5;
                    // compatibility, allow table = {expr} {pairs}
                    if (*cut_line == '=')
                        *cut_line++ = ' ';
                    // get the expression
                    str_ptr = gettok_char(&cut_line, '{', FALSE, FALSE);
                    expression = gettok_char(
                            &cut_line, '}', TRUE, TRUE); /* expression */
                    if (!expression || !str_ptr) {
                        fprintf(stderr,
                                "Error: bad syntax in line %s\n"
                                "    line no. %d from file %s\n",
                                card->line, card->linenum_orig, card->linesource);
                        controlled_exit(EXIT_BAD);
                    }
                    tfree(str_ptr);
                    /* remove '{' and '}' from expression */
                    if ((str_ptr = strchr(expression, '{')) != NULL)
                        *str_ptr = ' ';
                    if ((str_ptr = strchr(expression, '}')) != NULL)
                        *str_ptr = ' ';
                    /* cut_line may now have a '=', if yes, it will have '{'
                       and '}' (braces around token after '=') */
                    if ((str_ptr = strchr(cut_line, '=')) != NULL)
                        *str_ptr = ' ';
                    if ((str_ptr = strchr(cut_line, '{')) != NULL)
                        *str_ptr = ' ';
                    if ((str_ptr = strchr(cut_line, '}')) != NULL)
                        *str_ptr = ' ';

                    /* E51 50 51 E51_int1 0 1
                       BE51 e51_int2 0 v = V(40,41)
                       ae51 %v(e51_int2) %v(e51_int1) xfer_e51
                       .model xfer_e51 pwl(x_array=[-10 0 1m 2m 3m]
                       + y_array=[-1n 0 1m 1 100]
                       + input_domain=0.1 fraction=TRUE)
                     */
                    ckt_array[1] = tprintf("b%s %s_int2 0 v = %s", title_tok,
                            title_tok, expression);
                    ckt_array[2] = tprintf(
                            "a%s %%v(%s_int2) %%v(%s_int1) xfer_%s",
                            title_tok, title_tok, title_tok, title_tok);
                    /* (x0, y0) (x1, y1) (x2, y2) to x0 x1 x2, y0 y1 y2 */
                    int ipairs = 0;
                    char* pair_line = cut_line;
                    while (*cut_line != '\0') {
                        firstno = gettok_node(&cut_line);
                        secondno = gettok_node(&cut_line);
                        if ((!firstno && secondno) ||
                                (firstno && !secondno)) {
                            fprintf(stderr,
                                "Error: Missing token in line %s\n"
                                "    line no. %d from file %s\n",
                                curr_line, card->linenum_orig, card->linesource);
                            if (ft_stricterror)
                                controlled_exit(EXIT_FAILURE);
                            break;
                        }
                        else if (!firstno && !secondno)
                            continue;
                        sadd(&dxar, firstno);
                        cadd(&dxar, ' ');
                        sadd(&dyar, secondno);
                        cadd(&dyar, ' ');
                        tfree(firstno);
                        tfree(secondno);
                        ipairs++;
                    }

                    /* There is a strange usage of the TABLE function:
                       A single pair (x0, y0) will return a constant voltage y0 */
                    if (ipairs == 1) {
                        tfree(ckt_array[1]);
                        tfree(ckt_array[2]);
                        firstno = gettok_node(&pair_line);
                        tfree(firstno);
                        secondno = gettok_node(&pair_line);
                        ckt_array[1] = tprintf("v%s %s_int1 0 %s", title_tok,
                            title_tok, secondno);
                        tfree(secondno);
                        // comment out current variable e line
                        *(card->line) = '*';
                        // insert new lines immediately after current line
                        for (i = 0; i < 2; i++) {
                            card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                        }
                    }
                    else {
                        ckt_array[3] = tprintf(
                            ".model xfer_%s pwl(x_array=[%s] y_array=[%s] "
                            "input_domain=0.1 fraction=TRUE limit=TRUE)",
                            title_tok, ds_get_buf(&dxar), ds_get_buf(&dyar));
                        // comment out current variable e line
                        *(card->line) = '*';
                        // insert new lines immediately after current line
                        for (i = 0; i < 4; i++) {
                            card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                        }
                    }
                    tfree(expression);
                    tfree(title_tok);
                    tfree(node1);
                    tfree(node2);
                    ds_free(&dxar);
                    ds_free(&dyar);
                }
                else {
                    /* LTSPICE table line 
                    Exxx n+ n- nc+ nc- table=(-5m, 1, 0, 3, 5m, 5) */
                    char* node3, * node4;
                    node3 = gettok(&cut_line);
                    node4 = gettok(&cut_line);
                    cut_line = skip_ws(cut_line);
                    if (ciprefix("table", cut_line)) {
                        /* a LTSPICE TABLE line */
                        cut_line += 6;
                        ckt_array[1] = tprintf(
                            "a%s %%vd(%s %s) %%v(%s_int1) xfer_%s",
                            title_tok, node3, node4, title_tok, title_tok);
                        /* (x0, y0) (x1, y1) (x2, y2) to x0 x1 x2, y0 y1 y2 */
                        int ipairs = 0;
                        char* pair_line = cut_line;
                        while (*cut_line != '\0') {
                            firstno = gettok_node_br(&cut_line);
                            secondno = gettok_node_br(&cut_line);
                            if ((!firstno && secondno) ||
                                (firstno && !secondno)) {
                                fprintf(stderr,
                                    "Error: Missing token in line %s\n"
                                    "    line no. %d from file %s\n",
                                    curr_line, card->linenum_orig, card->linesource);
                                if (ft_stricterror)
                                    controlled_exit(EXIT_FAILURE);
                                break;
                            }
                            else if (!firstno && !secondno)
                                continue;
                            sadd(&dxar, firstno);
                            cadd(&dxar, ' ');
                            sadd(&dyar, secondno);
                            cadd(&dyar, ' ');
                            tfree(firstno);
                            tfree(secondno);
                            ipairs++;
                        }
                        /* There is a strange usage of the TABLE function:
                           A single pair (x0, y0) will return a constant voltage y0 */
                        if (ipairs == 1) {
                            tfree(ckt_array[1]);
                            tfree(ckt_array[2]);
                            firstno = gettok_node_br(&pair_line);
                            tfree(firstno);
                            secondno = gettok_node_br(&pair_line);
                            ckt_array[1] = tprintf("v%s %s_int1 0 %s", title_tok,
                                title_tok, secondno);
                            tfree(secondno);
                            // comment out current variable e line
                            *(card->line) = '*';
                            // insert new lines immediately after current line
                            for (i = 0; i < 2; i++) {
                                card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                            }
                        }
                        else {
                            ckt_array[2] = tprintf(
                                ".model xfer_%s pwl(x_array=[%s] y_array=[%s] "
                                "input_domain=0.001 fraction=TRUE limit=TRUE)",
                                title_tok, ds_get_buf(&dxar), ds_get_buf(&dyar));
                            // comment out current variable e line
                            *(card->line) = '*';
                            // insert new lines immediately after current line
                            for (i = 0; i < 3; i++) {
                                card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                            }
                        }
                        tfree(title_tok);
                        tfree(node1);
                        tfree(node2);
                        tfree(node3);
                        tfree(node4);
                        ds_free(&dxar);
                        ds_free(&dyar);
                    }
                    else {
                        fprintf(stderr, "ERROR: mal formed E source instance: %s\n", curr_line);
                        fprintf(stderr, "    in line no. %d of file %s\n", card->linenum_orig, card->linesource);
                        controlled_exit(EXIT_FAILURE);
                    }
                }
             }

            /* Exxx n1 n2 VOL = {equation}
               -->
               Exxx n1 n2 int1 0 1
               BExxx int1 0 V = {equation}
            */
            /* search for ' vol=' or ' vol =' */
            if (((str_ptr = strchr(curr_line, '=')) != NULL) &&
                    ciprefix("vol",
                            skip_back_non_ws(skip_back_ws(str_ptr, curr_line),
                                    curr_line))) {
                cut_line = curr_line;
                /* title and nodes */
                title_tok = gettok(&cut_line);
                node1 = gettok(&cut_line);
                node2 = gettok(&cut_line);
                /* Find equation, starts with '{', till end of line */
                str_ptr = strchr(cut_line, '{');
                if (str_ptr == NULL) {
                    fprintf(stderr, "ERROR: mal formed E source instance: %s\n", curr_line);
                    fprintf(stderr, "    in line no. %d of file %s\n", card->linenum_orig, card->linesource);
                    controlled_exit(EXIT_FAILURE);
                }

                // Exxx  n1 n2 int1 0 1
                ckt_array[0] = tprintf("%s %s %s %s_int1 0 1",
                        title_tok, node1, node2, title_tok);
                // BExxx int1 0 V = {equation}
                ckt_array[1] = tprintf("b%s %s_int1 0 v = %s",
                        title_tok, title_tok, str_ptr);

                // comment out current variable e line
                *(card->line) = '*';
                // insert new B source line immediately after current line
                for (i = 0; i < 2; i++) {
                    card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                }
                tfree(title_tok);
                tfree(node1);
                tfree(node2);
            }
        }
        else if (elem_letter(curr_line) == 'g') {
            /* Gxxx n1 n2 VCCS n3 n4 tr --> Gxxx n1 n2 n3 n4 tr
               remove vccs */
            replace_token(curr_line, "vccs", 4, 7);

            /* Gxxx n1 n2 value={equation}
               -->
               Gxxx n1 n2   cur={equation} */
            if ((str_ptr = search_plain_identifier(curr_line, "value")) !=
                    NULL) {
                if (str_ptr[5] == '=')
                    *str_ptr++ = ' ';
                memcpy(str_ptr, " cur=", 5);
            }

            /* Gxxx n1 n2 TABLE {expression} = (x0, y0) (x1, y1) (x2, y2)
               -->
             Gxxx n1 n2 Gxxx_int1 0 1
             BGxxx Gxxx_int2 0 v = expression
             aGxxx %v(Gxxx_int2) %v(Gxxx_int1) xfer_Gxxx
             .model xfer_Gxxx pwl(x_array=[x0 x1 x2]
                   y_array=[y0 y1 y2]
                   input_domain=0.1 fraction=TRUE)
            */
            /* FIXME: to be done
             Gxxx n1 n2 nc1 nc2 TABLE = (x0, y0, x1, y1, x2, y2) m=1
               -->
             Gxxx n1 n2 Gxxx_int1 0 1 m=1
             aGxxx %vd(nc1 nc2) %v(Gxxx_int1) xfer_Gxxx
             .model xfer_Gxxx pwl(x_array=[x0 x1 x2]
                   y_array=[y0 y1 y2]
                   input_domain=0.001 fraction=TRUE)
            */
            if ((str_ptr = search_plain_identifier(curr_line, "table")) != NULL) {
                char *expression, *firstno, *secondno;
                char *m_ptr, *m_token;
                DS_CREATE(dxar, 200);
                DS_CREATE(dyar, 200);
                cut_line = curr_line;
                /* title and nodes */
                title_tok = gettok(&cut_line);
                /* the title in the a instance should not contain %, [, nor ]
                   replace it by '_' */
                char* stok = copy(title_tok);
                char* ntok = stok;
                while (*ntok != '\0') {
                    if (*ntok == '[' || *ntok == ']' || *ntok == '%')
                        *ntok = '_';
                    ntok++;
                }
                node1 = gettok(&cut_line);
                node2 = gettok(&cut_line);
                // Gxxx  n1 n2 int1 0 1
                // or
                // Gxxx  n1 n2 int1 0 m='expr'
                /* find multiplier m at end of line */
                m_ptr = cistrstr(cut_line, "m=");
                if (m_ptr) {
                    m_token = copy(m_ptr + 2); // get only the expression
                    *m_ptr = '\0';
                }
                else
                    m_token = copy("1");
                ckt_array[0] = tprintf("%s %s %s %s_int1 0 %s",
                        title_tok, node1, node2, stok, m_token);
                // skip "table"
                cut_line = skip_ws(cut_line);
                if (!ciprefix("table", cut_line)) {
                    fprintf(stderr,
                        "Error: bad syntax in line %d\n  %s\n"
                        "from file\n"
                        "  %s\n",
                        card->linenum_orig, card->line, card->linesource);
                    controlled_exit(EXIT_BAD);
                }
                cut_line += 5;
                // compatibility, allow table = {expr} {pairs}
                if (*cut_line == '=')
                    *cut_line++ = ' ';
                // get the expression
                str_ptr =  gettok_char(&cut_line, '{', FALSE, FALSE);
                expression = gettok_char(&cut_line, '}', TRUE, TRUE);
                if (!expression || !str_ptr) {
                    fprintf(stderr,
                        "Error: bad syntax in line %d\n  %s\n"
                        "from file\n"
                        "  %s\n",
                        card->linenum_orig, card->line, card->linesource);
                    controlled_exit(EXIT_BAD);
                }
                tfree(str_ptr);
                /* remove '{' and '}' from expression */
                if ((str_ptr = strchr(expression, '{')) != NULL)
                    *str_ptr = ' ';
                if ((str_ptr = strchr(expression, '}')) != NULL)
                    *str_ptr = ' ';
                /* cut_line may now have a '=', if yes, it will have '{' and
                   '}' (braces around token after '=') */
                if ((str_ptr = strchr(cut_line, '=')) != NULL)
                    *str_ptr = ' ';
                /* FIXME: To enable adding expressions in {} as pwl parameters, we need an intelligent
                   removal of {}, not just brute force as following now. */
                if ((str_ptr = strchr(cut_line, '{')) != NULL)
                    *str_ptr = ' ';
                if ((str_ptr = strchr(cut_line, '}')) != NULL)
                    *str_ptr = ' ';

                /* GD51 50 51 gd51_int1 0 1
                   BGD51 gd51_int2 0 v = V(50,51)
                   agd51 %v(gd51_int2) %v(gd51_int1) xfer_gd51
                   .model xfer_gd51 pwl(x_array=[-10 0 1m 2m 3m]
                   + y_array=[-1n 0 1m 1 100]
                   + input_domain=0.1 fraction=TRUE)
                 */
                ckt_array[1] = tprintf("b%s %s_int2 0 v = %s", title_tok,
                        stok, expression);
                ckt_array[2] = tprintf("a%s %%v(%s_int2) %%v(%s_int1) xfer_%s",
                        stok, stok, stok, stok);
                /* (x0, y0) (x1, y1) (x2, y2) to x0 x1 x2, y0 y1 y2 */
                int ipairs = 0;
                char* pair_line = cut_line;
                while (*cut_line != '\0') {
                    /* If we have expressions in {}, we copy the complete expression,
                       otherwise only the next token. */
                    if (*cut_line == '{')
                        firstno = gettok_char(&cut_line, '}', TRUE, TRUE);
                    else
                        firstno = gettok_node(&cut_line);
                    if (*cut_line == '{')
                        secondno = gettok_char(&cut_line, '}', TRUE, TRUE);
                    else
                        secondno = gettok_node(&cut_line);
                    if ((!firstno && secondno) || (firstno && !secondno)) {
                        fprintf(stderr, "Error: Missing token in %s\n",
                                curr_line);
                        if (ft_stricterror)
                            controlled_exit(EXIT_BAD);
                        break;
                    }
                    else if (!firstno && !secondno)
                        continue;
                    sadd(&dxar, firstno);
                    cadd(&dxar, ' ');
                    sadd(&dyar, secondno);
                    cadd(&dyar, ' ');
                    tfree(firstno);
                    tfree(secondno);
                    ipairs++;
                }

                /* There is a strange usage of the TABLE function:
                   A single pair (x0, y0) will return a constant current y0 */
                if (ipairs == 1) {
                    tfree(ckt_array[1]);
                    tfree(ckt_array[2]);
                    firstno = gettok_node(&pair_line);
                    tfree(firstno);
                    secondno = gettok_node(&pair_line);
                    ckt_array[1] = tprintf("v%s %s_int1 0 %s", title_tok,
                        stok, secondno);
                    tfree(secondno);
                    // comment out current variable e line
                    *(card->line) = '*';
                    // insert new lines immediately after current line
                    for (i = 0; i < 2; i++) {
                        card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                    }
                }
                else {
                    ckt_array[3] = tprintf(".model xfer_%s pwl(x_array=[%s] y_array=[%s] "
                        "input_domain=0.1 fraction=TRUE limit=TRUE)", stok, ds_get_buf(&dxar), ds_get_buf(&dyar));
                    // comment out current variable g line
                    *(card->line) = '*';
                    // insert new lines immediately after current line
                    for (i = 0; i < 4; i++) {
                        card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                    }
                }

                tfree(expression);
                tfree(title_tok);
                tfree(stok);
                tfree(node1);
                tfree(node2);
                tfree(m_token);
                ds_free(&dxar);
                ds_free(&dyar);
            }
            /*
              Gxxx n1 n2 CUR = {equation}
              -->
              Gxxx n1 n2 int1 0 1
              BGxxx int1 0 V = {equation}
            */
            /* search for ' cur=' or ' cur =' */
            if (((str_ptr = strchr(curr_line, '=')) != NULL) &&
                    ciprefix("cur",
                            skip_back_non_ws(skip_back_ws(str_ptr, curr_line),
                                    curr_line))) {
                char *m_ptr, *m_token;
                cut_line = curr_line;
                /* title and nodes */
                title_tok = gettok(&cut_line);
                node1 = gettok(&cut_line);
                node2 = gettok(&cut_line);
                /* Find equation, starts with '{', till end of line */
                str_ptr = strchr(cut_line, '{');
                if (str_ptr == NULL) {
                    fprintf(stderr, "ERROR: mal formed G source instance: %s\n", curr_line);
                    fprintf(stderr, "    in line no. %d of file %s\n", card->linenum_orig, card->linesource);
                    controlled_exit(EXIT_FAILURE);
                }
                /* find multiplier m at end of line */
                m_ptr = cistrstr(cut_line, "m=");
                if (m_ptr) {
                    m_token = copy(m_ptr + 2); // get only the expression
                    *m_ptr = '\0';
                }
                else
                    m_token = copy("1");
                // Gxxx  n1 n2 int1 0 1
                // or
                // Gxxx  n1 n2 int1 0 m='expr'
                ckt_array[0] = tprintf("%s %s %s %s_int1 0 %s",
                        title_tok, node1, node2, title_tok, m_token);
                // BGxxx int1 0 V = {equation}
                ckt_array[1] = tprintf("b%s %s_int1 0 v = %s",
                        title_tok, title_tok, str_ptr);

                // comment out current variable g line
                *(card->line) = '*';
                // insert new B source line immediately after current line
                for (i = 0; i < 2; i++) {
                    card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                }

                tfree(title_tok);
                tfree(m_token);
                tfree(node1);
                tfree(node2);
            }
        }

        /* F element compatibility */
        else if (elem_letter(curr_line) == 'f') {
            char *equastr, *vnamstr;
            /* Fxxx n1 n2 CCCS vnam gain --> Fxxx n1 n2 vnam gain
               remove cccs */
            replace_token(curr_line, "cccs", 4, 6);

            /* Deal with
               Fxxx n1 n2 vnam {equation}
               if equation contains the 'temper' token.  The word is
               looked for behind vnam only: in front of it, it is the
               name of a net, and the line stays as it is. */
            if (search_identifier(gain_of_fh_line(curr_line), "temper",
                        curr_line)) {
                cut_line = curr_line;
                title_tok = gettok(&cut_line);
                node1 = gettok(&cut_line);
                node2 = gettok(&cut_line);
                vnamstr = gettok(&cut_line);
                equastr = gettok(&cut_line);
                /*
                Fxxx n1 n2 vnam {equation}
                -->
                Fxxx n1 n2 vbFxxx -1
                bFxxx int1 0 i = i(vnam)*{equation}
                vbFxxx int1 0 0
                */
                // Fxxx n1 n2 VBFxxx -1
                ckt_array[0] = tprintf("%s %s %s vb%s -1",
                        title_tok, node1, node2, title_tok);
                // BFxxx BFxxx_int1 0 I = I(vnam)*{equation}
                ckt_array[1] = tprintf("b%s %s_int1 0 i = i(%s) * (%s)",
                        title_tok, title_tok, vnamstr, equastr);
                // VBFxxx int1 0 0
                ckt_array[2] = tprintf("vb%s %s_int1 0 dc 0",
                        title_tok, title_tok);
                // comment out current variable f line
                *(card->line) = '*';
                // insert new three lines immediately after current line
                for (i = 0; i < 3; i++) {
                    card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                }

                tfree(title_tok);
                tfree(vnamstr);
                tfree(equastr);
                tfree(node1);
                tfree(node2);
            }
        }
        /* H element compatibility */
        else if (elem_letter(curr_line) == 'h') {
            char *equastr, *vnamstr;
            /* Hxxx n1 n2 CCVS vnam transres --> Hxxx n1 n2 vnam transres
               remove cccs */
            replace_token(curr_line, "ccvs", 4, 6);

            /* Deal with
               Hxxx n1 n2 vnam {equation}
               if equation contains the 'temper' token.  The word is
               looked for behind vnam only, as on an F line. */
            if (search_identifier(gain_of_fh_line(curr_line), "temper",
                        curr_line)) {
                cut_line = curr_line;
                title_tok = gettok(&cut_line);
                node1 = gettok(&cut_line);
                node2 = gettok(&cut_line);
                vnamstr = gettok(&cut_line);
                equastr = gettok(&cut_line);
                /*
                Hxxx n1 n2 vnam {equation}
                -->
                Hxxx n1 n2 vbHxxx -1
                bHxxx int1 0 i = i(vnam)*{equation}
                vbHxxx int1 0 0
                */
                // Hxxx n1 n2 VBHxxx -1
                ckt_array[0] = tprintf("%s %s %s vb%s -1",
                        title_tok, node1, node2, title_tok);
                // BHxxx BHxxx_int1 0 I = I(vnam)*{equation}
                ckt_array[1] = tprintf("b%s %s_int1 0 i = i(%s) * (%s)",
                        title_tok, title_tok, vnamstr, equastr);
                // VBHxxx int1 0 0
                ckt_array[2] =
                        tprintf("vb%s %s_int1 0 dc 0", title_tok, title_tok);
                // comment out current variable h line
                *(card->line) = '*';
                // insert new three lines immediately after current line
                for (i = 0; i < 3; i++) {
                    card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                }

                tfree(title_tok);
                tfree(vnamstr);
                tfree(equastr);
                tfree(node1);
                tfree(node2);
            }
        }

        /* Rxxx n1 n2 R = {equation} or Rxxx n1 n2 {equation}
           -->
           BRxxx pos neg I = V(pos, neg)/{equation}
        */
        else if (elem_letter(curr_line) == 'r') {
            cut_line = curr_line;
            /* make BRxxx pos neg I = V(pos, neg)/{equation}*/
            title_tok = gettok(&cut_line);
            node1 = gettok(&cut_line);
            node2 = gettok(&cut_line);
            /* check only after skipping Rname and nodes, either may contain
             * time (e.g. Rtime)*/
            if (!b_transformation_wanted(cut_line)) {
                tfree(title_tok);
                tfree(node1);
                tfree(node2);
                continue;
            }

            /* Find equation, starts with '{', till end of line */
            str_ptr = strchr(cut_line, '{');
            if (str_ptr == NULL) {
                fprintf(stderr, "ERROR: mal formed resistor instance R: %s\n", curr_line);
                fprintf(stderr, "    in line no. %d of file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "    {...} or '...' around equation's right hand side are missing!\n");
                controlled_exit(EXIT_FAILURE);
            }
            else
                equation = gettok_char(&str_ptr, '}', TRUE, TRUE);

            /* evauate tc1 and tc2 */
            char* tcrstr = eval_tc(cut_line, card->line);

            /* evaluate m */
            char* mstr = eval_m(cut_line, card->line);

            /* white noise model by x2line, x3line, x4line */
            /* if variable enable_noisy_r is set */
            bool rnoise = cp_getvar("enable_noisy_r", CP_BOOL, NULL, 0);
            /* if instance parameter noisy=1 (or noise=1) is set */
            if (cistrstr(cut_line, "noisy=1") || cistrstr(cut_line, "noise=1"))
                rnoise = TRUE;
            else if (cistrstr(cut_line, "noisy=0") || cistrstr(cut_line, "noise=0"))
                rnoise = FALSE;

            /* A card naming a .model carries the model's tc1/tc2/tnom,
               overridden by the instance's, plus the instance dtemp/temp.
               Unresolved: nothing is carried, and the line is today's. */
            char *margs = NULL, *nargs = NULL;
            char *rmodel = behav_r_model_token(cut_line, card->line);
            if (rmodel)
                margs = behav_r_model_args(card, title_tok, rmodel,
                        cut_line, equation, &nargs);

            /* tc1, tc2, and m are enabled */
            xline = tprintf("b%s %s %s i = v(%s, %s)/(%s) %s %s reciproctc=1 reciprocm=0",
                    title_tok, node1, node2, node1, node2, equation,
                    margs ? margs : tcrstr, mstr);
            if (rnoise) {
                x2line = tprintf("b%s_1 %s %s i = i(v%s_3)/sqrt(%s)",
                        title_tok, node1, node2, title_tok, equation);
                /* with a model, the real resistor applies the TC, the tnom
                   and the noise temperature itself */
                x3line = tprintf("r%s_2 %s_3 0 1.0 %s",
                        title_tok, title_tok, nargs ? nargs : tcrstr);
                x4line = tprintf("v%s_3 %s_3 0 0", title_tok, title_tok);
            }

            tfree(rmodel);
            tfree(margs);
            tfree(nargs);
            tfree(tcrstr);
            tfree(mstr);

            // comment out current old R line
            *(card->line) = '*';
            // insert new B source line immediately after current line
            card = insert_new_line(card, xline, 1, currlinenumber, card->linesource);
            if (rnoise) {
                card = insert_new_line(card, x2line, 2, currlinenumber, card->linesource);
                card = insert_new_line(card, x3line, 3, currlinenumber, card->linesource);
                card = insert_new_line(card, x4line, 4, currlinenumber, card->linesource);
            }

            tfree(title_tok);
            tfree(node1);
            tfree(node2);
            tfree(equation);
        }
        /* Cxxx n1 n2 C = {equation} or Cxxx n1 n2 {equation}
           -->
           Exxx  n-aux 0  n2 n1  1
           Cxxx  n-aux 0         1
           Bxxx  n1 n2  I = i(Exxx) * equation
           or
           Cxxx n1 n2 Q = {equation}
           -->
           Gxxx  n1 n2 n-aux 0  1
           Lxxx  n-aux 0        1
           Bxxx  0 n-aux I = equation
        */
        else if (elem_letter(curr_line) == 'c') {
            cut_line = curr_line;
            title_tok = gettok(&cut_line);
            node1 = gettok(&cut_line);
            node2 = gettok(&cut_line);
            /* check only after skipping Cname and nodes, either may contain
             * time (e.g. Ctime) - for charge formula transformation in any case */
            if ((!cistrstr(curr_line, "q=")) && (!b_transformation_wanted(cut_line))) {
                tfree(title_tok);
                tfree(node1);
                tfree(node2);
                continue;
            }
            /* Find equation, starts with '{', till end of line */
            str_ptr = strchr(cut_line, '{');
            if (str_ptr == NULL) {
                fprintf(stderr, "ERROR: mal formed capacitor instance C: %s\n", curr_line);
                fprintf(stderr, "    in line no. %d of file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "    {...} or '...' around equation's right hand side are missing!\n");
                controlled_exit(EXIT_FAILURE);
            }
            else
                equation = gettok_char(&str_ptr, '}', TRUE, TRUE);

            /* evauate tc1 and tc2 */
            char* tcrstr = eval_tc(cut_line, card->line);

            /* evaluate m */
            char* mstr = eval_mvalue(cut_line, card->line);

            if (cistrstr(curr_line, "q=")) { /* charge formulation */
                // Gxxx  n1 n2 n-aux 0  1
                ckt_array[0] = tprintf("g%s %s %s %s_int1 0 %s",
                    title_tok, node1, node2, title_tok, mstr);
                // Lxxx  n-aux 0 1
                ckt_array[1] = tprintf("l%s %s_int1 0 1", title_tok, title_tok);
                // Bxxx  0 n-aux I = equation
                ckt_array[2] = tprintf("b%s 0 %s_int1 i = (%s) "
                    "%s reciproctc=1",
                    title_tok, title_tok, equation, tcrstr);
                // comment out current variable capacitor line
                *(card->line) = '*';
                for (i = 0; i < 3; i++) {
                    card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                }
            } else {                       /* capacitance formulation */
#if (0)
                // Exxx  n-aux 0  n2 n1  1
                ckt_array[0] = tprintf("e%s %s_int1 0 %s %s %s", title_tok,
                    title_tok, node2, node1, mstr);
                // Cxxx  n-aux 0  1
                ckt_array[1] = tprintf("c%s %s_int1 0 1", title_tok, title_tok);
                // Bxxx  n1 n2  I = i(Exxx) * equation
                ckt_array[2] = tprintf("b%s %s %s i = i(e%s) * (%s) "
                    "%s reciproctc=1",
                    title_tok, node1, node2, title_tok, equation, tcrstr);
                // comment out current variable capacitor line
                *(card->line) = '*';
                for (i = 0; i < 3; i++) {
                    card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                }
#else
                // Gxxx  n-aux 0  n2 n1  1e9
                ckt_array[0] = tprintf("g%s %s_int1 0 %s %s 1e9 m=%s", title_tok,
                    title_tok, node2, node1, mstr);
                // Rxxx  n-aux 0 1e-9 ; generate voltage from injected current by Gxxx
                ckt_array[1] = tprintf("r%s %s_int1 0 1e-9", title_tok,title_tok);
                // Cxxx  n-aux1  n-aux2  1e-6
                ckt_array[2] = tprintf("c%s %s_int1 %s_int2 1e-6", title_tok, title_tok, title_tok);
                // Vxxx n-aux2 0 0 ; measure current in Cxxx
                ckt_array[3] = tprintf("vcurrmeas%s %s_int2 0 0", title_tok, title_tok);
                // Rxxxpar  n2 n1 1e15 ; generally avoid floating nodes
                ckt_array[4] = tprintf("r%spar %s %s 1e15", title_tok, node2, node1);
                // Bxxx  n1 n2  I = 1e6 * i(Vxxx) * equation
                ckt_array[5] = tprintf("b%s %s %s i = 1e6 * i(vcurrmeas%s) * (%s) "
                    "%s reciproctc=1",
                    title_tok, node1, node2, title_tok, equation, tcrstr);
                // comment out current variable capacitor line
                *(card->line) = '*';
                // insert new B source line immediately after current line
                for (i = 0; i < 6; i++) {
                    card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
                }
#endif
            }
            tfree(tcrstr);
            tfree(mstr);

            tfree(title_tok);
            tfree(node1);
            tfree(node2);
            tfree(equation);
        }

        /* Lxxx n1 n2 L = {equation} or Lxxx n1 n2 {equation}
           -->
           Fxxx n-aux 0  Bxxx -1
           Lxxx n-aux 0      1
           Bxxx n1 n2 V = v(n-aux) * equation
        */
        else if (elem_letter(curr_line) == 'l') {
            cut_line = curr_line;
            /* title and nodes */
            title_tok = gettok(&cut_line);
            node1 = gettok(&cut_line);
            node2 = gettok(&cut_line);
            if (!b_transformation_wanted(cut_line)) {
                tfree(title_tok);
                tfree(node1);
                tfree(node2);
                continue;
            }

            /* Find equation, starts with '{', till end of line */
            str_ptr = strchr(cut_line, '{');
            if (str_ptr == NULL) {
                fprintf(stderr, "ERROR: mal formed inductor instance L: %s\n", curr_line);
                fprintf(stderr, "    in line no. %d of file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "    {...} or '...' around equation's right hand side are missing!\n");
                controlled_exit(EXIT_FAILURE);
            }
            else
                equation = gettok_char(&str_ptr, '}', TRUE, TRUE);

            /* evauate tc1 and tc2 */
            char* tcrstr = eval_tc(cut_line, card->line);

            /* evaluate m */
            char* mstr = eval_mvalue(cut_line, card->line);

            // Fxxx  n-aux 0  Bxxx  1
            ckt_array[0] = tprintf("f%s %s_int2 0 b%s -1",
                    title_tok, title_tok, title_tok);
            // Lxxx  n-aux 0  1
            ckt_array[1] = tprintf("l%s %s_int2 0 1", title_tok, title_tok);
            // Bxxx  n1 n2  V = v(n-aux) * equation
            ckt_array[2] = tprintf("b%s %s %s v = v(%s_int2) * (%s) / %s "
                                    "%s reciproctc=0",
                    title_tok, node2, node1, title_tok, equation, mstr, tcrstr);

            tfree(tcrstr);
            tfree(mstr);
            // comment out current variable inductor line
            *(card->line) = '*';
            // insert new B source line immediately after current line
            for (i = 0; i < 3; i++) {
                card = insert_new_line(card, ckt_array[i], (int)i + 1, currlinenumber, card->linesource);
            }

            tfree(title_tok);
            tfree(node1);
            tfree(node2);
            tfree(equation);
        }
        /* K1 L1 L2 L3 1 ->
           K11 L1 L2 1
           K12 L1 L3 1
           K13 L2 L3 1
         */
        else if (elem_letter(curr_line) == 'k') {
            int tokcount = 0, idx1, idx2;
            char* kinst, **ltok, *couple;
            cut_line = curr_line;
            /* get number of tokens */
            while (*cut_line != '\0') {
                cut_line = nexttok(cut_line);
                tokcount++;
            }
            /* number of inductors */
            tokcount -= 2;
            /* replacement of line by two-inductor equivalents */
            if (tokcount > 2) {
                cut_line = curr_line;
                kinst = gettok(&cut_line);
                ltok = TMALLOC(char*, tokcount);
                for (idx1 = 0; idx1 < tokcount; idx1++) {
                    ltok[idx1] = gettok(&cut_line);
                }
                couple = gettok(&cut_line);
                *curr_line = '*';
                for (idx1 = 0; idx1 < tokcount - 1; idx1++)
                    for (idx2 = idx1 + 1; idx2 < tokcount; idx2++) {
                        char* newline = tprintf("%s_%d_%d %s %s %s", kinst, idx1 + 1, idx2 + 1, ltok[idx1], ltok[idx2], couple);
                        card = insert_new_line(card, newline, idx1 + 1, currlinenumber, card->linesource);
                    }
                tfree(kinst);
                tfree(couple);
                for (idx1 = 0; idx1 < tokcount; idx1++) {
                    tfree(ltok[idx1]);
                }
            }
        }
        /* .probe -> .save
           .print, .plot, .save, .four,
           An ouput vector may be replaced by the following:
           myoutput=par('expression')
           .meas
           A vector out_variable may be replaced by
           par('expression')
        */
        else if (*curr_line == '.') {
            // replace .probe by .save
            if ((str_ptr = cistrstr(curr_line, ".probe")) != NULL)
                memcpy(str_ptr, ".save ", 6);

            /* Various formats for measure statement:
             * .MEASURE {DC|AC|TRAN} result WHEN out_variable=val
             * + <TD=td> <FROM=val> <TO=val>
             * + <CROSS=# | CROSS=LAST> <RISE=#|RISE=LAST> <FALL=#|FALL=LAST>
             *
             * .MEASURE {DC|AC|TRAN} result WHEN out_variable=out_variable2
             * + <TD=td> <FROM=val> <TO=val>
             * + <CROSS=# | CROSS=LAST> <RISE=#|RISE=LAST> <FALL=#|FALL=LAST>
             *
             * .MEASURE {DC|AC|TRAN} result FIND out_variable
             * + WHEN out_variable2=val
             * + <TD=td> <FROM=val> <TO=val>
             * + <CROSS=# | CROSS=LAST> <RISE=#|RISE=LAST> <FALL=#|FALL=LAST>
             *
             * .MEASURE {DC|AC|TRAN} result FIND out_variable
             * + WHEN out_variable2=out_variable3
             * + <TD=td>
             * + <CROSS=# | CROSS=LAST> <RISE=#|RISE=LAST> <FALL=#|FALL=LAST>
             *
             * .MEASURE {DC|AC|TRAN} result FIND out_variable AT=val
             * + <FROM=val> <TO=val>
             *
             * .MEASURE {DC|AC|TRAN} result {AVG|MIN|MAX|MIN_AT|MAX_AT|PP|RMS}
             * + out_variable
             * + <TD=td> <FROM=val> <TO=val>
             *
             * .MEASURE {DC|AC|TRAN} result INTEG<RAL> out_variable
             * + <TD=td> <FROM=val> <TO=val>
             *
             * .MEASURE {DC|AC|TRAN} result DERIV<ATIVE> out_variable AT=val
             *
             * .MEASURE {DC|AC|TRAN} result DERIV<ATIVE> out_variable
             * + WHEN out_variable2=val
             * + <TD=td>
             * + <CROSS=# | CROSS=LAST> <RISE=#|RISE=LAST> <FALL=#|FALL=LAST>
             *
             * .MEASURE {DC|AC|TRAN} result DERIV<ATIVE> out_variable
             * + WHEN out_variable2=out_variable3
             * + <TD=td>
             * + <CROSS=# | CROSS=LAST> <RISE=#|RISE=LAST> <FALL=#|FALL=LAST>

             The user may set any out_variable to par(' expr ').
             We have to replace this by v(pa_xx) and generate a B source line.

             * ------------------------------------------------------------ */
            if (ciprefix(".meas", curr_line)) {
                if (cistrstr(curr_line, "par(") == NULL)
                    continue;
                cut_line = curr_line;
                // search for 'par('
                while ((str_ptr = cistrstr(cut_line, "par(")) != NULL) {
                    if (pai > 99) {
                        fprintf(stderr,
                                "ERROR: More than 99 function calls to "
                                "par()\n");
                        fprintf(stderr, "  Limited to 99 per input file\n");
                        controlled_exit(EXIT_FAILURE);
                    }

                    // we have ' par({ ... })', the right delimeter is a ' '
                    // or '='
                    if (ciprefix(" par({", (str_ptr - 1))) {
                        // find expression
                        beg_ptr = end_ptr = str_ptr + 5;
                        while ((*end_ptr != ' ') && (*end_ptr != '=') &&
                                (*end_ptr != '\0')) {
                            end_ptr++;
                        }
                        exp_ptr = copy_substring(beg_ptr, end_ptr - 2);
                        cut_line = str_ptr;
                        // generate node
                        out_ptr = tprintf("pa_%02d", (int) pai);
                        // Bout_ptr  out_ptr 0  V = v(expr_ptr)
                        ckt_array[pai] = tprintf("b%s %s 0 v = %s",
                                out_ptr, out_ptr, exp_ptr);
                        ckt_array[++pai] = NULL;
                        // length of the replacement V(out_ptr)
                        del_ptr = copy_ptr = tprintf("v(%s)", out_ptr);
                        // length of the replacement part in original line
                        xlen = strlen(exp_ptr) + 7;
                        // copy the replacement without trailing '\0'
                        for (ii = 0; ii < xlen; ii++)
                            if (*copy_ptr)
                                *cut_line++ = *copy_ptr++;
                            else
                                *cut_line++ = ' ';

                        tfree(del_ptr);
                        tfree(exp_ptr);
                        tfree(out_ptr);
                    }
                    // or we have '={par({ ... })}', the right delimeter is a
                    // ' '
                    else if (ciprefix("={par({", (str_ptr - 2))) {
                        // find expression
                        beg_ptr = end_ptr = str_ptr + 5;
                        while ((*end_ptr != ' ') && (*end_ptr != '\0'))
                            end_ptr++;
                        exp_ptr = copy_substring(beg_ptr, end_ptr - 3);
                        // generate node
                        out_ptr = tprintf("pa_%02d", (int) pai);
                        // Bout_ptr  out_ptr 0  V = v(expr_ptr)
                        ckt_array[pai] = tprintf("b%s %s 0 v = %s",
                                out_ptr, out_ptr, exp_ptr);
                        ckt_array[++pai] = NULL;
                        // length of the replacement V(out_ptr)
                        del_ptr = copy_ptr = tprintf("v(%s)", out_ptr);
                        // length of the replacement part in original line
                        xlen = strlen(exp_ptr) + 9;
                        // skip '='
                        cut_line++;
                        // copy the replacement without trailing '\0'
                        char* loc_ptr = str_ptr - 1;
                        for (ii = 0; ii < xlen; ii++) {
                            if (*copy_ptr)
                                *loc_ptr++ = *copy_ptr++;
                            else
                                *loc_ptr++ = ' ';
                        }

                        tfree(del_ptr);
                        tfree(exp_ptr);
                        tfree(out_ptr);
                    }
                    else {
                        // nothing to replace
                        cut_line = str_ptr + 1;
                        continue;
                    }

                } // while 'par'
                // no replacement done, go to next line
                if (pai == paui)
                    continue;
                // remove white spaces
                card->line = inp_remove_ws(curr_line);
                // insert new B source line immediately after current line
                for (ii = paui; ii < pai; ii++)
                    card = insert_new_line(card, ckt_array[ii], (int)ii + 1, currlinenumber, card->linesource);

                paui = pai;
            }
            else if ((ciprefix(".save", curr_line)) ||
                    (ciprefix(".four", curr_line)) ||
                    (ciprefix(".print", curr_line)) ||
                    (ciprefix(".plot", curr_line))) {
                if (cistrstr(curr_line, "par(") == NULL)
                    continue;
                cut_line = curr_line;
                // search for 'par('
                while ((str_ptr = cistrstr(cut_line, "par(")) != NULL) {
                    if (pai > 99) {
                        fprintf(stderr,
                                "ERROR: More than 99 function calls to "
                                "par()\n");
                        fprintf(stderr, "  Limited to 99 per input file\n");
                        controlled_exit(EXIT_FAILURE);
                    }

                    // we have ' par({ ... })'
                    if (ciprefix(" par({", (str_ptr - 1))) {

                        // find expression
                        beg_ptr = end_ptr = str_ptr + 5;
                        while ((*end_ptr != ' ') && (*end_ptr != '\0'))
                            end_ptr++;
                        exp_ptr = copy_substring(beg_ptr, end_ptr - 2);
                        cut_line = str_ptr;
                        // generate node
                        out_ptr = tprintf("pa_%02d", (int) pai);
                        // Bout_ptr  out_ptr 0  V = v(expr_ptr)
                        ckt_array[pai] = tprintf("b%s %s 0 v = %s",
                                out_ptr, out_ptr, exp_ptr);
                        ckt_array[++pai] = NULL;
                        // length of the replacement V(out_ptr)
                        del_ptr = copy_ptr = tprintf("%s", out_ptr);
                        // length of the replacement part in original line
                        xlen = strlen(exp_ptr) + 7;
                        // copy the replacement without trailing '\0'
                        for (ii = 0; ii < xlen; ii++)
                            if (*copy_ptr)
                                *cut_line++ = *copy_ptr++;
                            else
                                *cut_line++ = ' ';

                        tfree(del_ptr);
                        tfree(exp_ptr);
                        tfree(out_ptr);
                    }
                    // or we have '={par({ ... })}'
                    else if (ciprefix("={par({", str_ptr - 2)) {

                        // find myoutput
                        beg_ptr = end_ptr = str_ptr - 2;
                        while (*beg_ptr != ' ')
                            beg_ptr--;
                        out_ptr = copy_substring(beg_ptr + 1, end_ptr);
                        cut_line = beg_ptr + 1;
                        // find expression
                        beg_ptr = end_ptr = str_ptr + 5;
                        while ((*end_ptr != ' ') && (*end_ptr != '\0'))
                            end_ptr++;
                        exp_ptr = copy_substring(beg_ptr, end_ptr - 3);
                        // Bout_ptr  out_ptr 0  V = v(expr_ptr)
                        ckt_array[pai] = tprintf("b%s %s 0 v = %s",
                                out_ptr, out_ptr, exp_ptr);
                        ckt_array[++pai] = NULL;
                        // length of the replacement V(out_ptr)
                        del_ptr = copy_ptr = tprintf("%s", out_ptr);
                        // length of the replacement part in original line
                        xlen = strlen(out_ptr) + strlen(exp_ptr) + 10;
                        // copy the replacement without trailing '\0'
                        for (ii = 0; ii < xlen; ii++)
                            if (*copy_ptr)
                                *cut_line++ = *copy_ptr++;
                            else
                                *cut_line++ = ' ';

                        tfree(del_ptr);
                        tfree(exp_ptr);
                        tfree(out_ptr);
                    }
                    // nothing to replace
                    else
                        cut_line = str_ptr + 1;
                } // while 'par('
                // no replacement done, go to next line
                if (pai == paui)
                    continue;
                // remove white spaces
                card->line = inp_remove_ws(curr_line);
                // comment out current variable capacitor line
                // *(ckt_array[0]) = '*';
                // insert new B source line immediately after current line
                for (ii = paui; ii < pai; ii++)
                    card = insert_new_line(card, ckt_array[ii], (int)ii + 1, currlinenumber, card->linesource);

                paui = pai;
                // continue;
            } // if .print etc.
        } // if ('.')
    }
}


/* replace a token (length 4 char) in string by spaces, if it is found
   at the correct position and the total number of tokens is o.k. */

static void replace_token(
        char *string, char *token, int wherereplace, int total)
{
    int count = 0, i;
    char *actstring = string;

    /* token to be replaced not in string */
    if (cistrstr(string, token) == NULL)
        return;

    /* get total number of tokens */
    while (*actstring) {
        actstring = nexttok(actstring);
        count++;
    }
    /* If total number of tokens correct */
    if (count == total) {
        actstring = string;
        for (i = 1; i < wherereplace; i++)
            actstring = nexttok(actstring);
        /* If token to be replaced at right position */
        if (ciprefix(token, actstring)) {
            actstring[0] = ' ';
            actstring[1] = ' ';
            actstring[2] = ' ';
            actstring[3] = ' ';
        }
    }
}


/* lines for B sources (except for pwl lines): no parsing in numparam code,
   just replacement of parameters. pwl lines are still handled in numparam.
   Parsing for all other B source lines are done in the B source parser.
   To achive this, do the following:
   Remove all '{' and '}' --> no parsing of equations in numparam
   Place '{' and '}' directly around all potential parameters,
   but skip function names like exp (search for 'exp(' to detect fcn name),
   functions containing nodes like v(node), v(node1, node2), i(branch)
   and other keywords like TEMPER. --> Only parameter replacement in numparam
*/
static void inp_bsource_compat(struct card *card)
{
    char *equal_ptr, *new_str, *final_str;
    int skip_control = 0;

    for (; card; card = card->nextcard) {

        char *curr_line = card->line;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (elem_letter(curr_line) == 'b') {
            /* remove white spaces of everything inside {}*/
            card->line = inp_remove_ws(card->line);
            curr_line = card->line;
            /* exclude special pwl lines */
            if (cistrstr(curr_line, "=pwl("))
                continue;
            /* store starting point for later parsing, beginning of
             * {expression} */
            equal_ptr = strchr(curr_line, '=');
            /* check for errors */
            if (equal_ptr == NULL) {
                fprintf(stderr, "ERROR: mal formed B source instance: %s\n", curr_line);
                fprintf(stderr, "    in line no. %d of file %s\n", card->linenum_orig, card->linesource);
                controlled_exit(EXIT_FAILURE);
            }
            /* prepare to skip parsing in numparam with expressions */
            new_str = inp_modify_exp(equal_ptr + 1);
            final_str = tprintf("%.*s %s", (int) (equal_ptr + 1 - curr_line),
                    curr_line, new_str);

            // comment out current line (old B source line)
            *(card->line) = '*';
            // insert new B source line immediately after current line
            /* Copy old line numbers into new B source line */
            card = insert_new_line(
                    card, final_str, card->linenum, card->linenum_orig, card->linesource);

            tfree(new_str);
        } /* end of if 'b' */
    } /* end of for loop */
}


/* The '{' of the expression in braces that `word' stands in: the brace
   that is open at the word.  It is looked for from the word back to
   `from', a place of the same card, and no further.  NULL where no brace
   is open there: the word is then no part of an expression.  It is a name
   that the deck gave, of a net, a model or a subcircuit, or a word of a
   text between double quotes. */

static char *open_brace_before(char *word, const char *from)
{
    int closed = 0;

    while (word > from) {
        word--;
        if (*word == '}') {
            closed++;
        }
        else if (*word == '{') {
            if (closed == 0)
                return word;
            closed--;
        }
    }

    return NULL;
}


#ifdef OSDI
/* Which text between double quotes of the card `word' stands in, counted
   from 1, or 0 if it stands in none.  The quotes pair off from the
   beginning of the card, and one that is never closed opens nothing. */

static int quoted_text_number(const char *line, const char *word)
{
    const char *s;
    int quotes = 0;

    for (s = line; s < word; s++)
        if (*s == '"')
            quotes++;

    return (quotes % 2 == 1 && strchr(word, '"')) ? (quotes + 1) / 2 : 0;
}


/* Make blanks of the two double quotes around text number `text'. */

static void unquote_text(char *line, int text)
{
    char *s, *open = NULL;
    int quotes = 0;

    for (s = line; *s; s++)
        if (*s == '"' && ++quotes >= 2 * text - 1) {
            if (open) {
                *open = *s = ' ';
                return;
            }
            open = s;
        }
}
#endif


/* Find all expressions containing the keyword 'temper',
 * except for B lines and some other exclusions. Prepare
 * these expressions by calling inp_modify_exp() and return
 * a modified card->line
 *
 * The word is the temperature only inside an expression in braces.
 * Elsewhere on a card it is a name that the deck gave, or a word of a
 * text between double quotes: it is copied as it stands, and it alone
 * does not make this function report expressions with 'temper'.
 *
 * An expression that stands between double quotes on the card of a
 * Verilog-A module (N) or on a model card loses the quotes here, when the
 * card is put together again: it is a value that the temper code works
 * out, and every stage behind this one reads it without quotes, as it
 * does on the card of any other device.  Only here is it known that the
 * word belongs to an expression.  A text that merely has the word keeps
 * its quotes, and a string parameter gets it as the deck wrote it.
 */

static bool inp_temper_compat(struct card *card)
{
    int skip_control = 0;
    char *beg_str, *end_str, *beg_tstr, *end_tstr, *exp_str;

    bool with_temper = FALSE;
    for (; card; card = card->nextcard) {

        char *new_str = NULL;
        char *curr_line = card->line;
#ifdef OSDI
        /* the quoted texts of the card that hold an expression with
           'temper', by their numbers, in rising order */
        int *texts = NULL;
        int n_texts = 0;
#endif

        if (curr_line == NULL)
            continue;
        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }
        /* exclude some elements */
        if (strchr("*vbiegfhVBIEGFH", curr_line[0]))
            continue;
        /* exclude all dot commands except .model */
        if (curr_line[0] == '.' && !ciprefix(".model", curr_line))
            continue;
        /* exclude lines not containing 'temper' */
        if (!cistrstr(curr_line, "temper"))
            continue;
        /* now start processing of the remaining lines containing 'temper' */
        /* remove white spaces of everything inside {}*/
        card->line = inp_remove_ws(card->line);
        curr_line = card->line;

        beg_str = beg_tstr = curr_line;
        while ((beg_tstr = search_identifier(
                        beg_tstr, "temper", curr_line)) != NULL) {
            char *modified_exp;
            /* find the expression: first go back to the opening '{',
               then find the closing '}'.  The way back ends where the
               last expression ended (beg_str, at first the beginning of
               the card): what stands in front of that is copied already,
               and in front of the card is not the card.  Without an
               open '{' the word is a name or a word of a text, and the
               search goes on behind it. */
            char *brace = open_brace_before(beg_tstr, beg_str);
            if (!brace) {
                beg_tstr++;
                continue;
            }
            /* A brace that is never closed holds no expression.  What
               is left of the card is copied as it stands, and numparam,
               which reads the braces of a card next, names the brace. */
            end_str = end_tstr = brace;
            exp_str = gettok_char(&end_tstr, '}', TRUE, TRUE);
            if (!exp_str)
                break;
#ifdef OSDI
            if (elem_letter(curr_line) == 'n' || ciprefix(".model", curr_line)) {
                int text = quoted_text_number(curr_line, beg_tstr);
                if (text > 0 && (n_texts == 0 || texts[n_texts - 1] != text)) {
                    texts = TREALLOC(int, texts, n_texts + 1);
                    texts[n_texts++] = text;
                }
            }
#endif
            /* set the global variable */
            with_temper = TRUE;
            /* modify the expression string */
            modified_exp = inp_modify_exp(exp_str);
            tfree(exp_str);
            /* add the intermediate string between previous and next
             * expression to the new line */
            new_str =
                    INPstrCat(new_str, ' ', copy_substring(beg_str, end_str));
            /* add the modified expression string to the new line */
            new_str = INPstrCat(new_str, ' ', modified_exp);
            new_str = INPstrCat(new_str, ' ', copy(" "));
            /* move on to the next intermediate string */
            beg_str = beg_tstr = end_tstr;
        }
        if (*beg_str)
            new_str = INPstrCat(new_str, ' ', copy(beg_str));
        tfree(card->line);
        card->line = inp_remove_ws(new_str);
#ifdef OSDI
        /* from the last to the first: the texts in front keep their
           numbers */
        while (n_texts > 0)
            unquote_text(card->line, texts[--n_texts]);
        tfree(texts);
#endif
    }
    return with_temper;
}


/* lines containing expressions with keyword 'temper':
 * no parsing in numparam code, just replacement of parameters.
 * Parsing done with B source parser in function inp_parse_temper
 * in inp.c. Evaluation is the done with fcn inp_evaluate_temper
 * from inp.c, taking the actual temperature into account.
 * To achive this, do the following here:
 * Remove all '{' and '}' --> no parsing of equations in numparam
 * Place '{' and '}' directly around all potential parameters,
 * but skip function names like exp (search for 'exp(' to detect fcn name),
 * functions containing nodes like v(node), v(node1, node2), i(branch)
 * and other keywords like TEMPER. --> Only parameter replacement in numparam
 */

static char *inp_modify_exp(/* NOT CONST */ char *expr)
{
    char *s;
    wordlist *wl = NULL, *wlist = NULL;

    /* Scan the expression and replace all '{' and '}' with ' '.
       As soon as we encounter a tc1=, tc2=, or m=, stop it. */
    for (s = expr; *s && !(ciprefix("tc1=", s) || ciprefix("tc2=", s) || ciprefix("m=", s)) ; s++) {
        if ((*s == '{') || (*s == '}')) {
            *s = ' ';
        }
    }

    /* scan the expression */
    s = expr;
    while (*(s = skip_ws(s))) {

        static bool c_arith_prev = FALSE;
        bool c_arith = FALSE;
        char c_prev = '\0';
        char c = *s;

        wl_append_word(&wlist, &wl, NULL);

        if ((c == ',') || (c == '(') || (c == ')') || (c == '*') ||
                (c == '/') || (c == '^') || (c == '+') || (c == '?') ||
                (c == ':') || (c == '-')) {
            if ((c == '*') && (s[1] == '*')) {
                wl->wl_word = tprintf("**");
                s += 2;
            }
            else if (c == '-' && c_arith_prev && c_prev != ')') {
                /* enter whole number string if '-' is a sign */
                int error1;
                /* allow 100p, 5MEG etc. */
                double dvalue = INPevaluate(&s, &error1, 0);
                if (error1) {
                    wl->wl_word = tprintf("%c", c);
                    s++;
                }
                else {
                    wl->wl_word = tprintf("%18.10e", dvalue);
                    /* skip the `unit', FIXME INPevaluate() should do this */
                    while (isalpha_c(*s))
                        s++;
                }
            }
            else {
                wl->wl_word = tprintf("%c", c);
                s++;
            }
            c_arith = TRUE;
        }
        else if ((c == '>') || (c == '<') || (c == '!') || (c == '=')) {
            /* >=, <=, !=, ==, <>, ... */
            char *beg = s++;
            if ((*s == '=') || (*s == '<') || (*s == '>')) {
                s++;
            }
            wl->wl_word = copy_substring(beg, s);
        }
        else if ((c == '|') || (c == '&')) {
            char *beg = s++;
            if ((*s == '|') || (*s == '&'))
                s++;
            wl->wl_word = copy_substring(beg, s);
        }
        else if (isalpha_c(c) || c == '_') {

            char buf[512];
            int i = 0;

            if (((tolower_c(c) == 'v') || (tolower_c(c) == 'i')) &&
                    (s[1] == '(')) {
                while (*s != ')') {
                    buf[i++] = *s++;
                }
                buf[i++] = *s++;
                buf[i] = '\0';
                wl->wl_word = copy(buf);
            }
            else {
                while (isalnum_c(*s) || (*s == '!') || (*s == '#') ||
                        (*s == '$') || (*s == '%') || (*s == '_') ||
                        (*s == '[') || (*s == ']')) {
                    buf[i++] = *s++;
                }
                buf[i] = '\0';
                /* no parens {} around time, hertz, temper, the constants
                   pi and e which are defined in inpptree.c, around pwl and
                   temp. coeffs */
                if ((*s == '(') || cieq(buf, "hertz") ||
                        cieq(buf, "temper") || cieq(buf, "time") ||
                        cieq(buf, "pi") || cieq(buf, "e") ||
                        cieq(buf, "pwl")) {
                    wl->wl_word = copy(buf);
                }
                /* no parens {} around instance parameters temp and dtemp (on left hand side) */
                else if ((*s == '=') &&
                    (cieq(buf, "dtemp") || cieq(buf, "temp"))) {
                    wl->wl_word = copy(buf);
                }
                /* as soon as we encounter tc1= or tc2= (temp coeffs.) or
                   m= (multiplier), the expression is done */
                else if ((*s == '=') && (cieq(buf, "tc1") || cieq(buf, "tc2") ||
                        cieq(buf, "reciproctc") || cieq(buf, "m") || cieq(buf, "reciprocm"))) {
                    wl->wl_word = tprintf("%s%s", buf, s);
                    break;
                }
                else {
                    /* {} around all other tokens */
                    wl->wl_word = tprintf("({%s})", buf);
                }
            }
        }
        else if (isdigit_c(c) || (c == '.')) { /* allow .5 format too */
            int error1;
            /* allow 100p, 5MEG etc. */
            double dvalue = INPevaluate(&s, &error1, 0);
            wl->wl_word = tprintf("%18.10e", dvalue);
            /* skip the `unit', FIXME INPevaluate() should do this */
            while (isalpha_c(*s)) {
                s++;
            }
        }
        else { /* strange char */
            printf("Preparing expression for numparam\nWhat is this?\n%s\n",
                    s);
            wl->wl_word = tprintf("%c", *s++);
        }
        c_prev = c;
        c_arith_prev = c_arith;
    }

    expr = wl_flatten(wlist);
    wl_free(wlist);

    return expr;
}


/*
 * destructively fetch a token from the input string
 *   token is either quoted, or a plain nonwhitespace sequence
 * function will return the place from where to continue
 */

static char *get_quoted_token(char *string, char **token)
{
    char *s = skip_ws(string);

    if (!*s) /* nothing found */
        return string;

    if (isquote(*s)) {
        /* we may find single ' or double " quotes */
        char thisquote = *s;
        char *t = ++s;

        while (*t && !(*t == thisquote))
            t++;

        if (!*t) { /* teriminator quote not found */
            *token = NULL;
            return string;
        }

        *t++ = '\0';

        *token = s;
        return t;
    }
    else {

        char *t = skip_non_ws(s);

        if (t == s) { /* nothing found */
            *token = NULL;
            return string;
        }

        if (*t)
            *t++ = '\0';

        *token = s;
        return t;
    }
}


/* Option RSERIES=rval
 * Lxxx n1 n2 Lval
 * -->
 * Lxxx n1 n2_intern__ Lval
 * RLxxx_n2_intern__ n2_intern__ n2 rval
 */

static void inp_add_series_resistor(struct card *deck)
{
    int skip_control = 0;
    struct card *card;
    char *rval = NULL;

    for (card = deck; card; card = card->nextcard) {
        char *curr_line = card->line;
        if (*curr_line != '*' && cistrstr(curr_line, "option")) {
            char *t = cistrstr(curr_line, "rseries");
            if (t) {
                tfree(rval);

                t += 7;
                if (*t++ == '=')
                    rval = gettok(&t);

                /* default to "1e-3" if no value given */
                if (!rval)
                    rval = copy("1e-3");
            }
        }
    }

    if (!rval)
        return;

    fprintf(stdout,
            "\nOption rseries given: \n"
            "resistor %s Ohms added in series to each inductor L\n\n",
            rval);

    for (card = deck; card; card = card->nextcard) {
        char *cut_line = card->line;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", cut_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", cut_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (ciprefix("l", cut_line)) {

            int currlinenumber = card->linenum_orig;
            char *title_tok = gettok(&cut_line);
            char *node1 = gettok(&cut_line);
            char *node2 = gettok(&cut_line);

            /* new L line and new R line */
            char *newL = tprintf("%s %s %s_intern__ %s", title_tok, node1,
                    title_tok, cut_line);
            char *newR = tprintf("R%s_intern__ %s_intern__ %s %s", title_tok,
                    title_tok, node2, rval);

            // comment out current L line
            *(card->line) = '*';

            // insert new new L and R lines immediately after current line
            card = insert_new_line(card, newL, 1, currlinenumber, card->linesource);
            card = insert_new_line(card, newR, 2, currlinenumber, card->linesource);

            tfree(title_tok);
            tfree(node1);
            tfree(node2);
        }
    }

    tfree(rval);
}


/*
 * rewrite
 *   .subckt node1 node2 node3 name params: l={x} w={y}
 * to
 *   .subckt node1 node2 node3 name
 *   .param l={x} w={y}
 */

static void subckt_params_to_param(struct card *card)
{
    for (; card; card = card->nextcard) {
        char *curr_line = card->line;
        if (ciprefix(".subckt", curr_line)) {
            char *cut_line, *new_line;
            cut_line = cistrstr(curr_line, "params:");
            if (!cut_line)
                continue;
            /* new_line starts with "params: " */
            new_line = copy(cut_line);
            /* replace "params:" by ".param " */
            memcpy(new_line, ".param ", 7);
            /* card->line ends with subcircuit name */
            cut_line[-1] = '\0';
            /* insert new_line after card->line */
            insert_new_line(card, new_line, card->linenum + 1, card->linenum_orig, card->linesource);
        }
    }
}


/* If XSPICE option is not selected, run this function to alert and exit
   if the 'poly' option is found in e, g, f, or h controlled sources. */

#ifndef XSPICE

static void inp_poly_err(struct card *card)
{
    size_t skip_control = 0;

    for (; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (*curr_line == '*')
            continue;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        /* get the fourth token in a controlled source line and exit,
           if it is 'poly' */
        if ((ciprefix("e", curr_line)) || (ciprefix("g", curr_line)) ||
                (ciprefix("f", curr_line)) || (ciprefix("h", curr_line))) {
            curr_line = nexttok(curr_line);
            curr_line = nexttok(curr_line);
            curr_line = nexttok(curr_line);
            if (ciprefix("poly", curr_line)) {
                fprintf(stderr,
                    "\nError: XSPICE is required to run the 'poly' option in instance %s\n"
                    "line no %d of file %s\n",
                     card->line, card->linenum_orig, card->linesource);
                fprintf(stderr,
                        "\nSee manual chapt. 28 for installation "
                        "instructions\n");
                controlled_exit(EXIT_BAD);
            }
        }
    }
}

#endif

/* Print the parsed library to lib_out?.lib, with ? a growing number
   if multiple libs are saved in a single run. Don't save the .libsave line.*/
static char* libprint(struct card* t, const char *dir_name)
{
    struct card* tmp;
    static int npr = 1;
    char *outfile = tprintf("%s/lib_out%d.lib", dir_name, npr);
    npr++;
    FILE* fd = fopen(outfile, "w");
    if (fd) {
        for (tmp = t; tmp; tmp = tmp->nextcard)
            if (*(tmp->line) != '*' && !ciprefix(".libsave", tmp->line))
                fprintf(fd, "%s\n", tmp->line);
        fclose(fd);
    }
    else {
        fprintf(stderr, "Warning: Can't open file %s \n    command .libsave ignored!\n", outfile);
    }
    return outfile;
}


/* Used for debugging. You may add
 *   tprint(working);
 * somewhere in function inp_readall() of this file to have
 *   a printout of the actual deck written to file "tprint-out.txt" */
void tprint(struct card *t)
{
    struct card *tmp;
    static int npr;
    char outfile[100];
    sprintf(outfile, "tprint-out%d.txt", npr);
    npr++;
    /*debug: print into file*/
    FILE *fd = fopen(outfile, "w");
    if (!fd) {
        fprintf(stderr, "Warning: cannot open debug output file tprint-outxx.txt\n");
        return;
    }
    for (tmp = t; tmp; tmp = tmp->nextcard)
        if (*(tmp->line) != '*')
            fprintf(fd, "%6d  %6d  %s\n", tmp->linenum_orig, tmp->linenum,
                    tmp->line);
    fprintf(fd,
            "\n**************************************************************"
            "*******************\n");
    fprintf(fd,
            "****************************************************************"
            "*****************\n");
    fprintf(fd,
            "****************************************************************"
            "*****************\n\n");
    for (tmp = t; tmp; tmp = tmp->nextcard)
        fprintf(fd, "%6d  %6d  %s\n", tmp->linenum_orig, tmp->linenum,
                tmp->line);
    fprintf(fd,
            "\n**************************************************************"
            "*******************\n");
    fprintf(fd,
            "****************************************************************"
            "*****************\n");
    fprintf(fd,
            "****************************************************************"
            "*****************\n\n");
    for (tmp = t; tmp; tmp = tmp->nextcard)
        if (*(tmp->line) != '*')
            fprintf(fd, "%s\n", tmp->line);
    fclose(fd);
}


/* prepare .if and .elseif for numparam
   .if(expression) --> .if{expression} */

static void inp_dot_if(struct card *card)
{
    for (; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (*curr_line == '*')
            continue;

        if (ciprefix(".if", curr_line) || ciprefix(".elseif", curr_line)) {
            char *firstbr = strchr(curr_line, '(');
            char *lastbr = strrchr(curr_line, ')');
            if ((!firstbr) || (!lastbr)) {
                fprintf(cp_err, "Error: Bad sytax in netlist line %s\n",
                    curr_line);
                fprintf(cp_err, "    line no. %d from file %s\n",
                        card->linenum_orig, card->linesource);
                controlled_exit(EXIT_BAD);
            }
            *firstbr = '{';
            *lastbr = '}';
        }
    }
}


/* Convert .param lines containing keyword 'temper' into .func lines:
 * .param xxx1 = 'temper + 25'  --->  .func xxx1() 'temper + 25'
 * Add info about the functions (name, subcircuit depth, number of
 * subckt) to linked list new_func.
 * Then scan new_func, for each xxx1 scan all lines of deck,
 * find all xxx1 and convert them to a function:
 * xxx1   --->  xxx1()
 * If this happens to be in another .param line, convert it to .func,
 * add info to end of new_func and continue scanning.
 */

static char *inp_functionalise_identifier(char *curr_line, char *identifier);

static void inp_fix_temper_in_param(struct card *deck)
{
    int skip_control = 0, subckt_depth = 0, j, *sub_count;
    char *funcbody, *funcname;
    struct func_temper *f, *funcs = NULL, **funcs_tail_ptr = &funcs;
    struct card *card;

    sub_count = TMALLOC(int, 16);
    for (j = 0; j < 16; j++)
        sub_count[j] = 0;

    /* first pass: determine all .param with temper inside and replace by
     * .func
     * .param xxx1 = 'temper + 25'
     * will become
     * .func xxx1() 'temper + 25'
     */
    card = deck;
    for (; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (*curr_line == '*')
            continue;

        /* determine nested depths of subcircuits */
        if (ciprefix(".subckt", curr_line)) {
            subckt_depth++;
            sub_count[subckt_depth]++;
            continue;
        }
        else if (ciprefix(".ends", curr_line)) {
            subckt_depth--;
            continue;
        }

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (ciprefix(".para", curr_line)) {

            char *p, *temper, *equal_ptr, *lhs_b, *lhs_e;

            temper = search_identifier(curr_line, "temper", curr_line);

            if (!temper)
                continue;

            equal_ptr = find_assignment(curr_line);

            if (!equal_ptr) {
                fprintf(stderr,
                        "ERROR: could not find '=' on parameter line '%s'!\n",
                        curr_line);
                fprintf(stderr, "    line no. %d from file %s\n", 
                        card->linenum_orig, card->linesource);
                controlled_exit(EXIT_FAILURE);
            }

            /* .param lines with `,' separated multiple parameters
             *    must have been split in inp_split_multi_param_lines()
             */

            if (find_assignment(equal_ptr + 1)) {
                fprintf(stderr, "ERROR: internal error on line '%s'!\n",
                        curr_line);
                fprintf(stderr, "    line no. %d from file %s\n", 
                        card->linenum_orig, card->linesource);
                controlled_exit(EXIT_FAILURE);
            }

            lhs_b = skip_token(curr_line); // Eat .param.
            lhs_e = skip_back_ws(equal_ptr, curr_line);

            /* skip if this is a function already */
            p = strpbrk(lhs_b, "(,)");
            if (p && p < lhs_e)
                continue;

            if (temper < equal_ptr) {
                fprintf(stderr,
                        "Error: you cannot assign a value to TEMPER\n"
                        "    Line %s\n"
                        "    Line no. %d from file %s\n",
                        curr_line, card->linenum_orig, card->linesource);
                controlled_exit(EXIT_BAD);
            }

            funcname = copy_substring(lhs_b, lhs_e);
            funcbody = copy(equal_ptr + 1);

            *funcs_tail_ptr = inp_new_func(
                    funcname, funcbody, card, sub_count, subckt_depth);
            funcs_tail_ptr = &(*funcs_tail_ptr)->next;

            tfree(funcbody);
        }
    }

    /* second pass */
    /* for each .func entry in `funcs' start the insertion operation:
       search each line from the deck which has the suitable subcircuit
       nesting data. for tokens xxx equalling the funcname, replace xxx by
       xxx(). if the replacement is done in a .param line then convert it to a
       .func line and append an entry to `funcs'. Continue up to the very end
       of `funcs'.
     */

    for (f = funcs; f; f = f->next) {

        for (j = 0; j < 16; j++)
            sub_count[j] = 0;

        card = deck;
        for (; card; card = card->nextcard) {

            char *new_str = NULL; /* string we assemble here */
            char *curr_line = card->line;
            char *firsttok_str;

            if (*curr_line == '*')
                continue;

            /* determine nested depths of subcircuits */
            if (ciprefix(".subckt", curr_line)) {
                subckt_depth++;
                sub_count[subckt_depth]++;
                continue;
            }
            else if (ciprefix(".ends", curr_line)) {
                subckt_depth--;
                continue;
            }

            /* exclude any command inside .control ... .endc */
            if (ciprefix(".control", curr_line)) {
                skip_control++;
                continue;
            }
            else if (ciprefix(".endc", curr_line)) {
                skip_control--;
                continue;
            }
            else if (skip_control > 0) {
                continue;
            }

            /* exclude lines which do not have the same subcircuit
               nesting depth and number as found in f */
            if (subckt_depth != f->subckt_depth)
                continue;
            if (sub_count[subckt_depth] != f->subckt_count)
                continue;

            /* remove first token, ignore it here, restore it later */
            firsttok_str = gettok(&curr_line);
            if (*curr_line == '\0') {
                tfree(firsttok_str);
                continue;
            }

            new_str = inp_functionalise_identifier(curr_line, f->funcname);

            if (new_str == curr_line) {
                tfree(firsttok_str);
                continue;
            }

            /* restore first part of the line */
            new_str = INPstrCat(firsttok_str, ' ', new_str);
            new_str = inp_remove_ws(new_str);

            /* if we have inserted into a .param line, convert to .func */
            if (ciprefix(".para", new_str)) {
                char *new_tmp_str = new_str;
                new_tmp_str = nexttok(new_tmp_str);
                funcname = gettok_char(&new_tmp_str, '=', FALSE, FALSE);
                funcbody = copy(new_tmp_str + 1);
                *funcs_tail_ptr = inp_new_func(
                        funcname, funcbody, card, sub_count, subckt_depth);
                funcs_tail_ptr = &(*funcs_tail_ptr)->next;
                tfree(new_str);
                tfree(funcbody);
            }
            else {
                /* Or just enter new line into deck */
                insert_new_line(card, new_str, 0, card->linenum_orig, card->linesource);
                *card->line = '*';
            }
        }
    }

    /* final memory clearance */
    tfree(sub_count);
    inp_delete_funcs(funcs);
}


/* Convert .param lines containing function 'agauss' and others
 *  (function name handed over by *fcn),  into .func lines:
 * .param xxx1 = 'aunif()'  --->  .func xxx1() 'aunif()'
 * Add info about the functions (name, subcircuit depth, number of
 * subckt) to linked list new_func.
 * Then scan new_func, for each xxx1 scan all lines of deck,
 * find all xxx1 and convert them to a function:
 * xxx1   --->  xxx1()
 *
 * In a second step, after subcircuits have been expanded, all occurencies
 * of agauss in a b-line are replaced by their suitable value (function
 * eval_agauss() in inp.c).
 */

static void inp_fix_agauss_in_param(struct card *deck, char *fcn)
{
    int skip_control = 0, subckt_depth = 0, j, *sub_count;
    char *funcbody, *funcname;
    struct func_temper *f, *funcs = NULL, **funcs_tail_ptr = &funcs;
    struct card *card;

    sub_count = TMALLOC(int, 16);
    for (j = 0; j < 16; j++)
        sub_count[j] = 0;

    /* first pass:
     *   determine all .param with agauss inside and replace by .func
     *   convert
     *     .param xxx1 = 'agauss(x,y,z) * 25'
     *   to
     *     .func xxx1() 'agauss(x,y,z) * 25'
     */
    card = deck;
    for (; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (*curr_line == '*')
            continue;

        /* determine nested depths of subcircuits */
        if (ciprefix(".subckt", curr_line)) {
            subckt_depth++;
            sub_count[subckt_depth]++;
            continue;
        }
        else if (ciprefix(".ends", curr_line)) {
            subckt_depth--;
            continue;
        }

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (ciprefix(".para", curr_line)) {

            char *p, *temper, *equal_ptr, *lhs_b, *lhs_e;

            temper = search_identifier(curr_line, fcn, curr_line);

            if (!temper)
                continue;

            equal_ptr = find_assignment(curr_line);

            if (!equal_ptr) {
                fprintf(stderr,
                        "ERROR: could not find '=' on parameter line '%s'!\n",
                        curr_line);
                fprintf(stderr,
                        "    line no. %d from file %s!\n",
                        card->linenum_orig, card->linesource);
                controlled_exit(EXIT_FAILURE);
            }

            /* .param lines with `,' separated multiple parameters
             *   must have been split in inp_split_multi_param_lines()
             */

            if (find_assignment(equal_ptr + 1)) {
                fprintf(stderr, "ERROR: internal error on line '%s'!\n",
                        curr_line);
                fprintf(stderr,
                    "    line no. %d from file %s!\n",
                    card->linenum_orig, card->linesource);
                controlled_exit(EXIT_FAILURE);
            }

            lhs_b = skip_token(curr_line); // Eat .param.
            lhs_e = skip_back_ws(equal_ptr, curr_line);

            /* skip if this is a function already */
            p = strpbrk(lhs_b, "(,)");
            if (p && p < lhs_e)
                continue;

            if (temper < equal_ptr) {
                fprintf(stderr,
                        "Error: you cannot assign a value to %s\n"
                        "    Line  %s\n",
                        fcn, curr_line);
                fprintf(stderr,
                        "    line no. %d from file %s\n",
                    card->linenum_orig, card->linesource);
                controlled_exit(EXIT_BAD);
            }

            funcname = copy_substring(lhs_b, lhs_e);
            funcbody = copy(equal_ptr + 1);

            *funcs_tail_ptr = inp_new_func(
                    funcname, funcbody, card, sub_count, subckt_depth);
            funcs_tail_ptr = &(*funcs_tail_ptr)->next;

            tfree(funcbody);
        }
    }

    /* second pass:
     *   for each .func entry in `funcs' start the insertion operation:
     *      search each line from the deck which has the suitable
     *      subcircuit nesting data.
     *   for tokens xxx equalling the funcname, replace xxx by xxx().
     */

    for (f = funcs; f; f = f->next) {

        for (j = 0; j < 16; j++)
            sub_count[j] = 0;

        card = deck;
        for (; card; card = card->nextcard) {

            char *new_str = NULL; /* string we assemble here */
            char *curr_line = card->line;
            char *firsttok_str;

            if (*curr_line == '*')
                continue;

            /* determine nested depths of subcircuits */
            if (ciprefix(".subckt", curr_line)) {
                subckt_depth++;
                sub_count[subckt_depth]++;
                continue;
            }
            else if (ciprefix(".ends", curr_line)) {
                subckt_depth--;
                continue;
            }

            /* exclude any command inside .control ... .endc */
            if (ciprefix(".control", curr_line)) {
                skip_control++;
                continue;
            }
            else if (ciprefix(".endc", curr_line)) {
                skip_control--;
                continue;
            }
            else if (skip_control > 0) {
                continue;
            }

            /* if function is not at top level,
               exclude lines which do not have the same subcircuit
               nesting depth and number as found in f */
            if (f->subckt_depth > 0) {
                if (subckt_depth != f->subckt_depth)
                    continue;
                if (sub_count[subckt_depth] != f->subckt_count)
                    continue;
            }

            /* remove first token, ignore it here, restore it later */
            firsttok_str = gettok(&curr_line);
            if (*curr_line == '\0') {
                tfree(firsttok_str);
                continue;
            }

            new_str = inp_functionalise_identifier(curr_line, f->funcname);

            if (new_str == curr_line) {
                tfree(firsttok_str);
                continue;
            }

            /* restore first part of the line */
            new_str = INPstrCat(firsttok_str, ' ', new_str);
            new_str = inp_remove_ws(new_str);

            *card->line = '*';
            /* Enter new line into deck */
            insert_new_line(card, new_str, 0, card->linenum_orig, card->linesource);
        }
    }
    /* final memory clearance */
    tfree(sub_count);
    inp_delete_funcs(funcs);
}


/* append "()" to each 'identifier' in 'curr_line',
 *   unless already there */
static char *inp_functionalise_identifier(char *curr_line, char *identifier)
{
    size_t len = strlen(identifier);
    char *p, *str = curr_line;

    /* Start replacing identifier by func only after the first '=' or '{' */
    char* estr1 = strchr(curr_line, '=');
    char* estr2 = strchr(curr_line, '{');
    char* estr;

    if (!estr1 && !estr2)
        return str;

    if (estr1 && estr2)
        estr = (estr1 < estr2) ? estr1 : estr2;
    else if (estr1)
        estr = estr1;
    else
        estr = estr2;

    for (p = estr; (p = search_identifier(p, identifier, str)) != NULL;)
        if (p[len] != '(') {
            int prefix_len = (int) (p + len - str);
            char *x = str;
            str = tprintf("%.*s()%s", prefix_len, str, str + prefix_len);
            if (x != curr_line)
                tfree(x);
            p = str + prefix_len + 2;
        }
        else {
            p++;
        }

    return str;
}


/* enter function name, nested .subckt depths, and
 * number of .subckt at given level into struct new_func
 * and add line to deck
 */

static struct func_temper *inp_new_func(char *funcname, char *funcbody,
        struct card *card, int *sub_count, int subckt_depth)
{
    struct func_temper *f;
    char *new_str;

    f = TMALLOC(struct func_temper, 1);
    f->funcname = funcname;
    f->next = NULL;
    f->subckt_depth = subckt_depth;
    f->subckt_count = sub_count[subckt_depth];

    /* replace line in deck */
    new_str = tprintf(".func %s() %s", funcname, funcbody);

    *card->line = '*';
    insert_new_line(card, new_str, 0, card->linenum_orig, card->linesource);

    return f;
}


static void inp_delete_funcs(struct func_temper *f)
{
    while (f) {
        struct func_temper *f_next = f->next;
        tfree(f->funcname);
        tfree(f);
        f = f_next;
    }
}


/* look for unquoted parameters and quote them */
/* FIXME, this function seems to be useless and/or buggy and/or naive */
static void inp_quote_params(struct card *c, struct card *end_c,
        struct dependency *deps, int num_params)
{
    bool in_control = FALSE;

    if (cp_getvar("no_auto_braces", CP_BOOL, NULL, 0))
        return;

    for (; c && c != end_c; c = c->nextcard) {

        int i, j, num_terminals;

        char *curr_line = c->line;

        if (ciprefix(".control", curr_line)) {
            in_control = TRUE;
            continue;
        }

        if (ciprefix(".endc", curr_line)) {
            in_control = FALSE;
            continue;
        }

        if (in_control || curr_line[0] == '.' || curr_line[0] == '*')
            continue;

        num_terminals = get_number_terminals(curr_line);

        if (num_terminals <= 0)
            continue;

        /* There are devices that should not get quotes around token directly
           following the terminals. These may be model names, control voltages
           or subckt names. See bugs 384, 730 or Skywater issue 327 */
        if (strchr("fhmouydqjzswx", elem_letter(curr_line)))
            num_terminals++;

        for (i = 0; i < num_params; i++) {

            char *s = curr_line;

            for (j = 0; j < num_terminals + 1; j++)
                s = skip_token(s);

            while ((s = ya_search_identifier(
                            s, deps[i].param_name, curr_line)) != NULL) {

                char *rest = s + strlen(deps[i].param_name);

                if (s > curr_line && (isspace_c(s[-1]) || s[-1] == '=' || s[-1] == ',') &&
                        (isspace_c(*rest) || *rest == '\0'  || *rest == ',' || *rest == ')')) {
                    int prefix_len;

                    if (isspace_c(s[-1])) {
                        s = skip_back_ws(s, curr_line);
                        if (s > curr_line && s[-1] == '{')
                            s--;
                    }

                    if (isspace_c(*rest)) {
                        /* possible case: "{  length }" -> {length} */
                        rest = skip_ws(rest);
                        if (*rest == '}')
                            rest++;
                        else
                            rest--;
                    }

                    prefix_len = (int) (s - curr_line);

                    curr_line = tprintf("%.*s {%s}%s", prefix_len, curr_line,
                            deps[i].param_name, rest);
                    s = curr_line + prefix_len + strlen(deps[i].param_name) +
                            3;

                    tfree(c->line);
                    c->line = curr_line;
                }
                else {
                    s += strlen(deps[i].param_name);
                }
            }
        }
        /* Now check if we have nested {..{  }...}, which is not accepted by numparam code.
           Replace the inner { } by ( ). Do this only when this is not a behavioral device
           which will become a B source. B source handling is special in inp.c. */
        char* cut_line = c->line;
        if (!b_transformation_wanted(cut_line)) {
            cut_line = strchr(cut_line, '{');
            if (cut_line) {
                int level = 1;
                cut_line++;
                while (*cut_line != '\0') {
                    if (*cut_line == '{') {
                        level++;
                        if (level > 1)
                            *cut_line = '(';
                    }
                    else if (*cut_line == '}') {
                        if (level > 1)
                            *cut_line = ')';
                        level--;
                    }
                    cut_line++;
                }
            }
        }
    }
}

/* VDMOS special:
   Check for 'vdmos' in .model line.
   check if 'pchan', then add p to vdmos and ignore 'pchan'.
   If no 'pchan' is found, add n to vdmos.
   Ignore annotations on Vds, Ron, Qg, and mfg.
   Assemble all other tokens in a wordlist, and flatten it
   to become the new .model line.
*/
static int inp_vdmos_model(struct card *deck)
{
#define MODNUMBERS 2048

    struct card *card;
    struct card *vmodels[MODNUMBERS]; /* list of pointers to vdmos model cards */
    int j = 0;
    vmodels[0] = NULL;

    for (card = deck; card; card = card->nextcard) {

        char* curr_line, * cut_line = NULL, * token, * new_line;
        wordlist* wl = NULL, * wlb;

        curr_line = card->line;

        if (ciprefix(".model", curr_line)) {
            cut_line = skip_token(curr_line);
            cut_line = skip_token(cut_line);
            if (cieqn(cut_line, "vdmos", 5)) {
                /* A VDMOS model line, may be vdmosn or vdmosp if re-input. */

                wl_append_word(&wl, &wl, copy_substring(curr_line, cut_line));
                wlb = wl;
                if (search_plain_identifier(cut_line, "pchan") ||
                    tolower_c(cut_line[5]) == 'p') {
                    wl_append_word(NULL, &wl, copy("vdmosp ("));
                }
                else {
                    wl_append_word(NULL, &wl, copy("vdmosn ("));
                }
                cut_line = cut_line + 6; /* skip VDMOS */

                if (ciprefix("nchan", cut_line) || ciprefix("pchan", cut_line))
                    cut_line = cut_line + 5; /* old VDMOS model, skip nchan, pchan */

                cut_line = skip_ws(cut_line);
                if (*cut_line == '(')
                    cut_line = cut_line + 1;
                new_line = NULL;
                while (cut_line && *cut_line) {
                    token = gettok_model(&cut_line);
                    if (token && *token != '\0' &&
                        !ciprefix("pchan", token) && !ciprefix("ron=", token) &&
                        !ciprefix("vds=", token) && !ciprefix("qg=", token) &&
                        !ciprefix("mfg=", token) && !ciprefix("nchan", token))
                        wl_append_word(NULL, &wl, token);
                    else {
                        tfree(token);
                    }
                    if (*cut_line == ')' || *cut_line == '\0') {
                        wl_append_word(NULL, &wl, copy(")"));
                        break;
                    }
                }
                new_line = wl_flatten(wlb);
                tfree(card->line);
                card->line = new_line;
                wl_free(wlb);

                /* add model card pointer to list */
                vmodels[j] = card;
                j++;
                if (j == MODNUMBERS) {
                    vmodels[j - 1] = NULL;
                    break;
                }
                vmodels[j] = NULL;
            }
        }
    }

    /* we don't have vdmos models, so return */
    if (vmodels[0] == NULL)
        return 0;
    if (j == MODNUMBERS)
        fprintf(cp_err, "Warning: Syntax check for VDMOS instances is limited to %d .model cards\n", MODNUMBERS);

    for (card = deck; card; card = card->nextcard) {
        /* we have a VDMOS instance line with 'thermal' flag and thus need exactly 5 nodes
         */
        int i;
        char *curr_line = card->line;
        if (elem_letter(curr_line) == 'm' && cistrstr(curr_line, "thermal")) {
            /* move to model name */
            for (i = 0; i < 6; i++)
                curr_line = nexttok(curr_line);
            if (!curr_line || !*curr_line) {
                fprintf(cp_err,
                    "Error: We need exactly 5 nodes\n"
                    "    drain, gate, source, tjunction, tcase\n"
                    "    in VDMOS instance line with thermal model\n"
                    "    %s\n", card->line);
                fprintf(stderr,
                    "    line no. %d from file %s\n",
                    card->linenum_orig, card->linesource);
                fprintf(stderr, "No circuit loaded!\n");
                if (ft_stricterror)
                    controlled_exit(EXIT_BAD);
                return 1;
            }
            /* next token is the model name of instance */
            char* instmodname = gettok(&curr_line);
            i = 0;
            while (vmodels[i]) {
                char* mod = vmodels[i]->line;
                mod = nexttok(mod); /* skip .model */
                if (ciprefix(instmodname, mod)) {
                    tfree(instmodname);
                    return 0;
                }
                i++;
            }
            fprintf(cp_err,
                "Error: We need exactly 5 nodes\n"
                "    drain, gate, source, tjunction, tcase\n"
                "    in VDMOS instance line with thermal model\n"
                "    %s\n", card->line);
            fprintf(stderr,
                "    line no. %d from file %s\n",
                card->linenum_orig, card->linesource);
            fprintf(stderr, "No circuit loaded!\n");
            tfree(instmodname);
            if (ft_stricterror)
                controlled_exit(EXIT_BAD);
            return 1;
        }
    }
    return 0;
}


/* storage for devices which get voltage source added */
struct replace_currm
{
    struct card *s_start;
    struct card *cline;
    char *rtoken;
    struct replace_currm *next;
};

/* check if fourth token of sname starts with POLY */
static bool is_poly_source(char *sname)
{
    char *nstr = nexttok(sname);
    nstr = nexttok(nstr);
    nstr = nexttok(nstr);
    if (ciprefix("POLY", nstr))
        return TRUE;
    else
        return FALSE;
}

/* Measure current in node 1 of all devices, e.g. I, B, F, G.
   I(V...) will be ignored, I(E...) and I(H...) will be undone if
   they are simple linear sources, however E nonlinear voltage
   source will be converted later to B source,
   therefore we need to add current measurement here.
   First find all ocurrencies of i(XYZ), store their cards, then
   search for XYZ, but only within respective subcircuit, or if
   all happens at top level. Other hierarchy is ignored for now.
   Replace I(XYZ) bx I(V_XYZ), add voltage source V_XYZ with
   suitable extra nodes.
*/
static void inp_meas_current(struct card *deck)
{
    struct card *card, *subc_start = NULL, *subc_prev = NULL;
    struct replace_currm *new_rep, *act_rep = NULL, *rep = NULL;
    char *s, *t, *u, *v, *w;
    int skip_control = 0, subs = 0, sn = 0;

    /* scan through deck and find i(xyz), replace by i(v_xyz) */
    for (card = deck; card; card = card->nextcard) {

        char *curr_line = card->line;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (*curr_line == '*')
            continue;

        if (*curr_line == '.') {
            if (ciprefix(".subckt", curr_line)) {
                subs++;
                subc_prev = subc_start;
                subc_start = card;
            }
            else if (ciprefix(".ends", curr_line)) {
                subs--;
                subc_start = subc_prev;
                /* FIXME: just a hack, needs proper levelling */
                if (subs == 0)
                    subc_start = NULL;
            }
            else
                continue;
        }

        if (!cistrstr(curr_line, "i("))
            continue;

        s = v = w = stripWhiteSpacesInsideParens(curr_line);
        while (s) {
            /* i( may occur more than once in a line */
            s = u = cistrstr(s, "i(");
            /* we have found it, but not (in error) at the beginning of the
             * line */
            if (s && s > v) {
                /* %i( may be part of the node definition in a XSPICE instance, so skip it here */
                if (elem_letter(v) == 'a' && s[-1] == '%') {
                    s++;
                    continue;
                }
                 /* '{' if at beginning of expression, '=' possible in B-line */
                else if (is_arith_char(s[-1]) || s[-1] == '{' || s[-1] == '=' ||
                        isspace_c(s[-1])) {
                    s += 2;
                    if (elem_letter(s) == 'v') {
                        // printf("i(v...) found in\n%s\n not converted!\n\n",
                        // curr_line);
                        continue;
                    }
                    else {
                        char *beg_str, *new_str;
                        get_r_paren(&u);
                        /* token containing name of devices to be measured */
                        t = copy_substring(s, --u);
                        if (ft_ngdebug)
                            printf("i(%s) found in\n%s\n\n", t, v);

                        /* new entry to the end of struct rep */
                        new_rep = TMALLOC(struct replace_currm, 1);
                        new_rep->s_start = subc_start;
                        new_rep->next = NULL;
                        new_rep->cline = card;
                        new_rep->rtoken = t;
                        if (act_rep) {
                            act_rep->next = new_rep;
                            act_rep = act_rep->next;
                        }
                        else
                            rep = act_rep = new_rep;
                        /* change line, convert i(XXX) to i(v_XXX) */
                        beg_str = copy_substring(v, s);
                        new_str = tprintf("%s%s%s", beg_str, "v_", s);
                        if (ft_ngdebug)
                            printf("converted to\n%s\n\n", new_str);
                        tfree(card->line);
                        card->line = s = v = new_str;
                        s++;
                        tfree(beg_str);
                    }
                }
                else
                    s++;
            }
        }
        tfree(w);
    }

    /* return if we did not find any i( */
    if (rep == NULL) {
        return;
    }

    /* scan through all the devices, search for xyz, modify node 1 by adding
       _vmeas, add a line with zero voltage v_xyz, having original node 1 and
       modified node 1. Do this within the top level or the same level of
       subcircuit only. */
    new_rep = rep;
    for (; rep; rep = rep->next) {
        card = rep->s_start;
        subs = 0;
        if (card)
            card = card->nextcard;
        else
            card = deck;
        for (; card; card = card->nextcard) {
            char *tok, *new_tok, *node1, *new_line;
            char *curr_line = card->line;
            /* exclude any command inside .control ... .endc */
            if (ciprefix(".control", curr_line)) {
                skip_control++;
                continue;
            }
            else if (ciprefix(".endc", curr_line)) {
                skip_control--;
                continue;
            }
            else if (skip_control > 0) {
                continue;
            }

            if (*curr_line == '*')
                continue;

            if (*curr_line == '\0')
                continue;

            if (*curr_line == '.') {
                if (ciprefix(".subckt", curr_line))
                    subs++;
                else if (ciprefix(".ends", curr_line))
                    subs--;
                else
                    continue;
            }
            if (subs > 0)
                continue;
            /* We are at now top level or in top level of subcircuit
               where i(xyz) has been found */
            tok = gettok(&curr_line);
            /* done when end of subcircuit is reached */
            if (eqc(".ends", tok) && rep->s_start) {
                tfree(tok);
                break;
            }
            if (eq(rep->rtoken, tok)) {
                /* special treatment if we have an e (VCVS) or h (CCVS)
                source: check if it is a simple linear source, if yes, don't
                do a replacement, instead undo the already done name
                conversion */
                if (((elem_letter(tok) == 'e') || (elem_letter(tok) == 'h')) &&
                        !strchr(curr_line, '=') &&
                        !is_poly_source(card->line)) {
                    /* simple linear e source */
                    char *searchstr = tprintf("i(v_%s)", tok);
                    char *thisline = rep->cline->line;
                    char *findstr = strstr(thisline, searchstr);
                    while (findstr) {
                        if (prefix(searchstr, findstr))
                            memcpy(findstr, "  i(", 4);
                        findstr = strstr(thisline, searchstr);
                        if (ft_ngdebug)
                            printf("i(%s) moved back to i(%s) in\n%s\n\n",
                                    searchstr, tok, rep->cline->line);
                    }
                    tfree(searchstr);
                    tfree(tok);
                    continue;
                }
                node1 = gettok(&curr_line);
                /* Add _vmeas only once to first device node.
                   Continue if we already have modified device "tok" */
                if (!strstr(node1, "_vmeas")) {
                    new_line = tprintf("%s %s_vmeas_%d %s",
                            tok, node1, sn, curr_line);
                    tfree(card->line);
                    card->line = new_line;
                }

                new_tok = tprintf("v_%s", tok);
                /* We have already added a line v_xyz to the deck */
                if (!ciprefix(new_tok, card->nextcard->line)) {
                    /* add new line */
                    new_line = tprintf("%s %s %s_vmeas_%d 0",
                            new_tok, node1, node1, sn);
                    /* insert new_line after card->line */
                    insert_new_line(card, new_line, card->linenum + 1, card->linenum_orig, card->linesource);
                }
                sn++;
                tfree(new_tok);
                tfree(node1);
            }
            tfree(tok);
        }
    }

    /* free rep */
    while (new_rep) {
        struct replace_currm *repn = new_rep->next;
        tfree(new_rep->rtoken);
        tfree(new_rep);
        new_rep = repn;
    }
}


/* syntax check:
   Check if we have a .control ... .endc pair,
   a .if ... .endif pair, a .suckt ... .ends pair */
static void inp_check_syntax(struct card *deck)
{
    struct card *card;
    int check_control = 0, check_subs = 0, check_if = 0, check_ch = 0, ii;
    bool mwarn = FALSE;
    char* subs[10];  /* store subckt lines */
    int ends = 0;  /* store .ends line numbers */
    struct card* bugcard = deck->nextcard; /* if error, store card */
    static bool nesting_once = TRUE;

    if (!bugcard) {
        fprintf(cp_err, "\nWarning: Empty netlist!\n\n");
        return;
    }

    /* prevent crash in inp.c, fcn inp_spsource: */
    if (ciprefix(".param", deck->line) || ciprefix(".meas", deck->line)) {
        fprintf(cp_err, "\nError: title line is missing!\n\n");
        controlled_exit(EXIT_BAD);
    }

    /* When '.probe alli' is set, disable auto bridging and set a flag */
    cp_remvar("probe_alli_given");
    for (card = deck; card; card = card->nextcard) {
        char* cut_line = card->line;
        if (ciprefix(".probe", cut_line) && search_plain_identifier(cut_line, "alli")) {
            bool bi = TRUE;
            cp_vset("probe_alli_given", CP_BOOL, &bi);
            break;
        }
    }

    for (ii = 0; ii < 10; ii++)
        subs[ii] = NULL;

    for (card = deck; card; card = card->nextcard) {
        char *cut_line = card->line;
        if (*cut_line == '*' || *cut_line == '\0')
            continue;
        // check for unusable leading characters and change them to '*'
        if (strchr("=[]?()&%$\"!:,\f", *cut_line)) {
            if (ft_stricterror) {
                fprintf(stderr, "Error: '%c' is not allowed as first character in line %s.\n", *cut_line, cut_line);
                fprintf(stderr,
                    "    line no. %d from file %s\n",
                    card->linenum_orig, card->linesource);
                controlled_exit(EXIT_BAD);
            }
            else {
                if (!check_ch) {
                    fprintf(stderr, "Warning: Unusual leading characters like '%c' or others out of '= [] ? () & %% $\"!:,\\f'\n", *cut_line);
                    fprintf(stderr, "    in netlist or included files, will be replaced with '*'.\n");
                    fprintf(stderr, "    check line  %s\n", cut_line);
                    fprintf(stderr,
                        "    line no. %d from file %s!\n\n",
                        card->linenum_orig, card->linesource);
                    check_ch = 1; /* just one warning */
                }
                *cut_line = '*';
            }
        }
        /* leading end-of-line delimiter ';' silently change to '*' */
        else if (*cut_line == ';') {
            *cut_line = '*';
        }
        // check for .control ... .endc
        if (ciprefix(".control", cut_line)) {
            if (check_control > 0) {
                fprintf(cp_err,
                        "\nError: Nesting of .control statements is not "
                        "allowed!\n\n");
                fprintf(stderr,
                    "    line no. %d from file %s\n",
                    card->linenum_orig, card->linesource);
                controlled_exit(EXIT_BAD);
            }
            check_control++;
            continue;
        }
        else if (ciprefix(".endc", cut_line)) {
            check_control--;
            continue;
        }
        // check for .subckt ... .ends
        else if (ciprefix(".subckt", cut_line)) {
            // warn if m=xx on .subckt line
            if (newcompat.hs && !mwarn) {
                if (cistrstr(cut_line, " m=") || cistrstr(cut_line, " m =")) {
                    fprintf(stderr, "Warning: m=xx on .subckt line will override multiplier m hierarchy!\n\n");
                    mwarn = TRUE;
                }
            }
            // nesting may be critical if params are involved
            if (ft_ngdebug && nesting_once && check_subs > 0 && strchr(cut_line, '=')) {
                fprintf(cp_err,
                    "\nWarning: Nesting of subcircuits with parameters "
                    "is only marginally supported!\n\n");
                nesting_once = FALSE;
            }
            if (check_subs < 10)
                subs[check_subs] = cut_line;
            else
                fprintf(stderr, "Warning: .subckt nesting larger than 10, check may not catch all errors\n");
            check_subs++;
            continue;
        }
        else if (ciprefix(".ends", cut_line)) {
            check_subs--;
            if (check_subs >= 0 && check_subs < 10)
                subs[check_subs] = NULL;
            else if (ends == 0) {/* store first occurence */
                ends = card->linenum_orig;
                bugcard = card;
            }
            continue;
        }
        // check for .if ... .endif
        if (ciprefix(".if", cut_line)) {
            check_if++;
            has_if = TRUE;
            continue;
        }
        else if (ciprefix(".endif", cut_line)) {
            check_if--;
            continue;
        }
        /* check for missing ac <val> in voltage or current source */
        if (check_control == 0 && strchr("VvIi", *cut_line)) {
            int err = 0;
            char* acline;
            /* skip instance name and nodes */
            acline = nexttok(cut_line);
            acline = nexttok(acline);
            acline = nexttok(acline);
            if (!acline) {
                fprintf(stderr, "Error in line   %s\n", cut_line);
                fprintf(stderr, "    Not enough parameters for %c source\n", *cut_line);
                fprintf(stderr,
                    "    line no. %d from file %s\n",
                    card->linenum_orig, card->linesource);
                controlled_exit(EXIT_BAD);
            }
            acline = search_plain_identifier(acline, "ac");
            if (acline == NULL)
                continue;
            /* skip ac */
            char* nacline = acline + 2;
             /* skip white spaces */
            nacline = skip_ws(nacline);
            /* if no numberr token, go to */
            if (*nacline == '\0')
                err = 1;
            else {
                /* skip potential = , found by make check */
                if (*nacline == '=')
                    nacline++;
                char* nnacline = nacline;
                /* get first token after ac */
                char* numtok = gettok_node(&nnacline);
                if (numtok) {
                    char* numtokfree = numtok;
                    /* Check if token is a parameter, to be filled in later */
                    if (*numtok == '\'' || *numtok == '{') {
                        err = 0;
                    }
                    else {
                        /* check if token is a valid number */
                        INPevaluate(&numtok, &err, 0);
                    }
                    tfree(numtokfree);
                }
                else
                    err = 1;
            }
            /* if no number, replace 'ac' by 'ac 1 0' */
            if (err){
                char *begstr = copy_substring(cut_line, acline);
                char* newline = tprintf("%s  ac ( 1 0 ) %s", begstr, nacline);
                tfree(begstr);
                tfree(card->line);
                card->line = newline;
            }
            continue;
        }
    }

    if (check_control > 0) {
        fprintf(cp_err, "\nWarning: Missing .endc statement!\n");
        fprintf(stderr, "    in file %s\n", bugcard->linesource);
        fprintf(cp_err, "    This may cause subsequent errors.\n\n");
    }
    if (check_control < 0) {
        fprintf(cp_err, "\nWarning: Missing .control statement!\n");
        fprintf(stderr, "    in file %s\n", bugcard->linesource);
        fprintf(cp_err, "    This may cause subsequent errors.\n\n");
    }
    if (check_subs != 0) {
        fprintf(cp_err,
                "\nError: Mismatch of .subckt ... .ends statements!\n");
        if (eq("circbyline", bugcard->linesource))
            fprintf(stderr, "in the netlist received from the calling program\n");
        else
            fprintf(stderr, "    in file %s\n", bugcard->linesource);
        fprintf(cp_err, "    This will cause subsequent errors.\n\n");
        if (ends > 0)
            fprintf(cp_err, "Check .ends in line number %d\n", ends);
        else
            fprintf(cp_err, "Check line %s\n", subs[0]);
        controlled_exit(EXIT_BAD);
    }
    if (check_if != 0) {
        fprintf(cp_err, "\nError: Mismatch of .if ... .endif statements!\n");
        fprintf(stderr, "    in file %s\n", bugcard->linesource);
        fprintf(cp_err, "    This may cause subsequent errors.\n\n");
    }
}

/* remove the mfg=mfgname entry from the .model cards */
static void rem_mfg_from_models(struct card *deck)
{
    struct card *card;
    for (card = deck; card; card = card->nextcard) {

        char *curr_line, *end, *start;

        curr_line = start = card->line;
        if (*curr_line == '*' || *curr_line == '\0')
            continue;
        /* remove mfg=name */
        if (ciprefix(".model", curr_line)) {
            start = search_plain_identifier(curr_line, "mfg");
            if (start && start[3] == '=') {
                end = nexttok(start);
                if (*end == '\0')
                    *start = '\0';
                else
                    while (start < end) {
                        *start = ' ';
                        start++;
                    }
            }
            start = search_plain_identifier(curr_line, "icrating");
            if (start && start[8] == '=') {
                end = nexttok(start);
                if (*end == '\0')
                    *start = '\0';
                else
                    while (start < end) {
                        *start = ' ';
                        start++;
                    }
            }
            start = search_plain_identifier(curr_line, "vceo");
            if (start && start[4] == '=') {
                end = nexttok(start);
                if (*end == '\0')
                    *start = '\0';
                else
                    while (start < end) {
                        *start = ' ';
                        start++;
                    }
            }
            start = search_plain_identifier(curr_line, "type");
            /* still retain type=0, type=1, type=+1, or type=-1 */
            if (start && start[4] == '=' && !isdigit_c(start[5]) && !((start[5] == '-' || start[5] == '+') && isdigit_c(start[6]))) {
                end = nexttok(start);
                if (*end == '\0')
                    *start = '\0';
                else
                    while (start < end) {
                        *start = ' ';
                        start++;
                    }
            }
        }
    }
}

/* model type as input, element identifier as output */
static char inp_get_elem_ident(char *type)
{
    if (cieq(type, "r"))
        return 'r';
    else if (cieq(type, "c"))
        return 'c';
    else if (cieq(type, "l"))
        return 'l';
    else if (cieq(type, "nmos"))
        return 'm';
    else if (cieq(type, "pmos"))
        return 'm';
    else if (cieq(type, "numos"))
        return 'm';
    else if (cieq(type, "d"))
        return 'd';
    else if (cieq(type, "numd"))
        return 'd';
    else if (cieq(type, "numd2"))
        return 'd';
    else if (cieq(type, "npn"))
        return 'q';
    else if (cieq(type, "pnp"))
        return 'q';
    else if (cieq(type, "nbjt"))
        return 'q';
    else if (cieq(type, "nbjt2"))
        return 'q';
    else if (cieq(type, "njf"))
        return 'j';
    else if (cieq(type, "pjf"))
        return 'j';
    else if (cieq(type, "nmf"))
        return 'z';
    else if (cieq(type, "pmf"))
        return 'z';
    else if (cieq(type, "nhfet"))
        return 'z';
    else if (cieq(type, "phfet"))
        return 'z';
    else if (cieq(type, "sw"))
        return 's';
    else if (cieq(type, "csw"))
        return 'w';
    else if (cieq(type, "txl"))
        return 'y';
    else if (cieq(type, "cpl"))
        return 'p';
    else if (cieq(type, "ltra"))
        return 'o';
    else if (cieq(type, "urc"))
        return 'u';
    else if (ciprefix("vdmos", type))
        return 'm';
    if (cieq(type, "res"))
        return 'r';
    /* xspice code models do not have unique type names,
       but could also be an OSDI/OpenVAF model. */
    else
        return 'a';
}


static struct card_assoc *find_subckt_1(
        struct nscope *scope, const char *name)
{
    struct card_assoc *p = scope->subckts;
    for (; p; p = p->next)
        if (ng_ideq(name, p->name))
            break;
    return p;
}


static struct card_assoc *find_subckt(struct nscope *scope, const char *name)
{
    for (; scope; scope = scope->next) {
        struct card_assoc *p = find_subckt_1(scope, name);
        if (p)
            return p;
    }
    return NULL;
}


/* Enter the subcircuit that begins with subckt_line into the list of its
   scope. find_subckt_1() returns the first entry of the list with a name,
   and that has to be the definition which is built: a call takes the
   defaults of its parameters from it, inp_fix_subckt_multiplier() gives
   it the parameter 'm', and .probe reads its pins.
   A later definition with a name that the scope has already is ignored,
   with a warning: the first letter of its name on the card is made '_',
   so that numparam and the expansion know it under another name and
   build the first one. Its entry is kept, because inp_rem_levels(),
   rem_unused_xxx() and inp_free_models() reach the scope of a definition
   through the list, but at the end of the list: a search for the name
   ends at the first definition, and no search goes past such an entry
   on its way to a first definition, so a call is looked up as fast as
   in a deck that has every subcircuit once.
   A name that begins with '_' is the same name after that, and of two
   definitions with one name the expansion builds the last: the entry of
   such a definition goes to the head of the list, like that of a first
   one, where the search finds it. */
static void add_subckt(struct nscope *scope, struct card *subckt_line)
{
    char *n = skip_ws(skip_non_ws(subckt_line->line));
    char *name = copy_substring(n, skip_non_ws(n));
    struct card_assoc *first = find_subckt_1(scope, name);
    struct card_assoc *entry = TMALLOC(struct card_assoc, 1);
    entry->name = name;
    entry->line = subckt_line;
    if (first) {
        fprintf(stderr, "Warning: redefinition of .subckt %s, ignored\n",
                name);
        if (*n != '_') {
            /* rename the redefined subcircuit */
            *n = '_';
            struct card_assoc *last = first;
            while (last->next)
                last = last->next;
            entry->next = NULL;
            last->next = entry;
            return;
        }
    }
    entry->next = scope->subckts;
    scope->subckts = entry;
}


/* linked list of models, includes use info */
struct modellist {
    struct card *model;
    char *modelname;
    bool used;
    char elemb;
    struct modellist *next;
};


static struct modellist *inp_find_model_1(
        struct nscope *scope, const char *name)
{
    struct modellist *p = scope->models;
    for (; p; p = p->next) {
        if (model_name_match(name, p->modelname, !inp_case_exact_ids()))
            break;
    }
    return p;
}


static struct modellist *inp_find_model(
        struct nscope *scope, const char *name)
{
    for (; scope; scope = scope->next) {
        struct modellist *p = inp_find_model_1(scope, name);
        if (p)
            return p;
    }
    return NULL;
}

/* scan through deck and add level information to all struct card
 * depending on nested subcircuits */
struct nscope *inp_add_levels(struct card *deck)
{
    struct card *card;
    int skip_control = 0;

    struct nscope *root = TMALLOC(struct nscope, 1);
    root->next = NULL;
    root->subckts = NULL;
    root->models = NULL;

    struct nscope *lvl = root;

    for (card = deck; card; card = card->nextcard) {

        char *curr_line = card->line;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (*curr_line == '.') {
            if (ciprefix(".subckt", curr_line)) {
                add_subckt(lvl, card);
                struct nscope *scope = TMALLOC(struct nscope, 1);
                // lvl->name = ..., or just point to the deck
                scope->next = lvl;
                scope->subckts = NULL;
                scope->models = NULL;
                lvl = card->level = scope;
            }
            else if (ciprefix(".ends", curr_line)) {
                if (lvl == root) {
                    fprintf(stderr, "Error: .subckt/.ends not balanced\n");
                    controlled_exit(1);
                }
                card->level = lvl;
                lvl = lvl->next;
            }
            else {
                card->level = lvl;
            }
        }
        else {
            card->level = lvl;
        }
    }

    if (lvl != root)
        fprintf(stderr, "nesting error\n");

    return root;
}

/* remove the level and subckts entries */
void inp_rem_levels(struct nscope *root)
{
    struct card_assoc *p = root->subckts;
    while (p) {
        inp_rem_levels(p->line->level);
        tfree(p->name);
        struct card_assoc *pn = p->next;
        tfree(p);
        p = pn;
    }
    tfree(root);
}

static void rem_unused_xxx(struct nscope *level)
{
    struct modellist *m = level->models;
    while (m) {
        struct modellist *next_m = m->next;
        if (!m->used)
            m->model->line[0] = '*';
        tfree(m->modelname);
        tfree(m);
        m = next_m;
    }
    level->models = NULL;

    struct card_assoc *p = level->subckts;
    for (; p; p = p->next)
        rem_unused_xxx(p->line->level);
}


static void mark_all_binned(struct nscope *scope, char *name)
{
    struct modellist *p = scope->models;

    for (; p; p = p->next)
        if (model_name_match(name, p->modelname, !inp_case_exact_ids()))
            p->used = TRUE;
}


/* Add every .model card of deck to the models list of its scope.  Returns
   the .control nesting count at the end of the deck, which
   inp_rem_unused_models() carries into its second walk as it always has. */
static int inp_collect_models(struct card *deck)
{
    struct card *card;
    int skip_control = 0;

    /* create a list of .model */
    for (card = deck; card; card = card->nextcard) {

        char *curr_line = card->line;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (*curr_line == '*')
            continue;

        if (ciprefix(".model", curr_line)) {
            struct modellist *modl_new;
            char *model_type = get_model_type(curr_line);
            /* In a deck with .if, the R->B rewrite builds these lists
               before dotifeval() has decided the branches, so a typeless
               card may be in a branch that is not taken.  Leave it out of
               the lists; inp_chk_model_types() reports it once the deck is
               flat, if it is still there. */
            if (!model_type && has_if)
                continue;
            inp_chk_model_type(card, model_type);
            modl_new = TMALLOC(struct modellist, 1);
            modl_new->elemb = inp_get_elem_ident(model_type);
            modl_new->modelname = get_subckt_model_name(curr_line);
            modl_new->model = card;
            modl_new->used = FALSE;
            modl_new->next = card->level->models;
            card->level->models = modl_new;
            tfree(model_type);
        }
    }

    return skip_control;
}


/* Stop the run if the .model card card gave no model type: model_type is
   what get_model_type() returned for it. */
static void inp_chk_model_type(struct card *card, char *model_type)
{
    if (model_type)
        return;
    fprintf(stderr, "Error: no model type given in line %s!\n", card->line);
    fprintf(stderr,
        "    line no. %d from file %s!\n",
        card->linenum_orig, card->linesource);
    controlled_exit(EXIT_BAD);
}


/* Stop the run on any .model card of deck that gives no model type.
   inp_collect_models() makes this check while it builds the model lists,
   but not for a deck that has .if, because a model may be in a branch that
   is not taken: inp_readall() then calls it only for the R->B rewrite, and
   it skips a typeless card.  inp_spsource() calls this
   once the branches are decided and the deck is flat, so a deck with .if
   gets the same diagnostic as one without.  The title line is skipped. */
void inp_chk_model_types(struct card *deck)
{
    struct card *card;
    int skip_control = 0;

    for (card = deck->nextcard; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        if (*curr_line == '*')
            continue;

        if (ciprefix(".model", curr_line)) {
            char *model_type = get_model_type(curr_line);
            inp_chk_model_type(card, model_type);
            tfree(model_type);
        }
    }
}


/* Free the models lists of level and of every scope below it, and leave
   the .model cards alone: unlike rem_unused_xxx(), nothing is commented
   out. */
static void inp_free_models(struct nscope *level)
{
    struct modellist *m = level->models;
    level->models = NULL;
    while (m) {
        struct modellist *next_m = m->next;
        tfree(m->modelname);
        tfree(m);
        m = next_m;
    }

    struct card_assoc *p = level->subckts;
    for (; p; p = p->next)
        inp_free_models(p->line->level);
}


void inp_rem_unused_models(struct nscope *root, struct card *deck)
{
    struct card *card;
    int skip_control = inp_collect_models(deck);

    /* scan through all element lines  that require or may need a model */
    for (card = deck; card; card = card->nextcard) {

        char *curr_line = card->line;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }

        switch (elem_letter(curr_line)) {
            case '*':
            case '.':
            case 'v':
            case 'i':
            case 'b':
            case 'x':
            case 'e':
            case 'h':
            case 'g':
            case 'f':
            case 'k':
            case 't':
                continue;
                break;
            default:
                break;
        }

        /* check if correct model name */
        int num_terminals = get_number_terminals(curr_line);
        /* num_terminals may be 0 for a elements */
        if ((num_terminals != 0) || (elem_letter(curr_line) == 'a')) {
            char *elem_model_name;
            if (elem_letter(curr_line) == 'a')
                elem_model_name = get_adevice_model_name(curr_line);
            else
                elem_model_name = get_model_name(curr_line, num_terminals);

            /* ignore certain cases, for example
             *    'C5 node1 node2 42.0' or 'R2 node1 node2 4k7'
             */
            if (is_a_modelname(elem_model_name, curr_line)) {

                struct modellist *m =
                        inp_find_model(card->level, elem_model_name);
                if (m) {
                    if (elem_letter(curr_line) != m->elemb && !(elem_letter(curr_line) == 'n' && m->elemb == 'a'))
                        fprintf(stderr,
                                "warning, model type mismatch in line\n    "
                                "%s\n",
                                curr_line);
                    mark_all_binned(m->model->level, elem_model_name);
                }
                else {
                    fprintf(stderr, "warning, can't find model '%s' from line\n    "
                           "%s\n",
                            elem_model_name, curr_line);
                }
            }

            tfree(elem_model_name);
        }
    }

    // disable unused .model lines, and free the models assoc lists
    rem_unused_xxx(root);
}


/* The R->B rewrite of inp_compat() and the R card's .model.
 *
 * 'Rxxx n1 n2 [value] model r={equation} ...' becomes a B source.  The B
 * source has no model, so what the model contributes to the resistance has
 * to be written onto the B line as text: numparam has not run yet, and a
 * value may be a {expression}.  An ASRC applies
 *     1 + tc1*d + tc2*d^2,   d = temp + dtemp - 300.15
 * so a model tnom becomes an offset of the instance temperature, dtemp (or
 * temp, because an ASRC ignores dtemp when temp is given), of 27 - tnom.
 * A model without tnom keeps the ASRC's fixed 27 C reference, which differs
 * from a real resistor's only under '.option tnom' other than 27. */

/* the next blank separated token of *s, a {...} group kept whole */
static char *behav_r_next_token(const char **s)
{
    const char *p = skip_ws(*s);
    const char *b = p;
    int lvl = 0;

    if (*p == '\0')
        return NULL;
    for (; *p; p++) {
        if (*p == '{')
            lvl++;
        else if (*p == '}') {
            if (lvl > 0)
                lvl--;
        }
        else if (lvl == 0 && isspace_c(*p))
            break;
    }
    *s = p;
    return copy_substring(b, p);
}


/* The model name of an R card, from rest, the text after its two nodes:
   one optional value token (a number or a whole {...} group) may come
   first.  Returns NULL when the card names no model. */
static char *behav_r_model_token(const char *rest, const char *line)
{
    const char *s = rest;
    char *tok = behav_r_next_token(&s);

    if (tok && (*tok == '{' || *tok == '+' || *tok == '-' || *tok == '.' ||
            isdigit_c(*tok))) {
        tfree(tok);
        tok = behav_r_next_token(&s);
    }
    if (tok && is_a_modelname(tok, line))
        return tok;
    tfree(tok);
    return NULL;
}


/* TRUE if some R card of deck will be rewritten into a B source by
   inp_compat() and names a model */
static bool behav_r_models_wanted(struct card *deck)
{
    struct card *card;
    int skip_control = 0;
    bool wanted = FALSE;

    for (card = deck; card && !wanted; card = card->nextcard) {
        char *curr_line = card->line;

        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }
        if (*curr_line == '*' || elem_letter(curr_line) != 'r')
            continue;

        char *cut_line = curr_line;
        char *title_tok = gettok(&cut_line);
        char *node1 = gettok(&cut_line);
        char *node2 = gettok(&cut_line);
        if (b_transformation_wanted(cut_line)) {
            char *m = behav_r_model_token(cut_line, curr_line);
            wanted = (m != NULL);
            tfree(m);
        }
        tfree(title_tok);
        tfree(node1);
        tfree(node2);
    }

    return wanted;
}


/* the parameters the rewrite reads from a model card or an R card */
struct behav_r_kv {
    char *tc1, *tc2, *tnom, *tce, *dtemp, *temp;
};


static void behav_r_kv_set(char **slot, const char *b, const char *e)
{
    tfree(*slot);
    *slot = copy_substring(b, e);
}


/* Collect the key=value pairs of s, a model card's parameters (model) or
   an R card's text after its nodes.  Tokens are separated by blanks,
   parentheses and commas outside braces; a later pair wins, as it does in
   the device's own parameter parsing.  Keys are the aliases the R device
   accepts: model tc1|tc1r, tc2|tc2r, tce, tnom; instance tc|tc1, tc2, tce,
   dtemp, temp. */
static void behav_r_kv_scan(const char *s, bool model, struct behav_r_kv *kv)
{
    const char *p = s;

    while (*p) {
        while (*p && (isspace_c(*p) || *p == '(' || *p == ')' || *p == ','))
            p++;
        if (*p == '\0')
            break;

        const char *tb = p, *eqp = NULL;
        int lvl = 0;
        for (; *p; p++) {
            if (*p == '{')
                lvl++;
            else if (*p == '}') {
                if (lvl > 0)
                    lvl--;
            }
            else if (lvl == 0) {
                if (isspace_c(*p) || *p == '(' || *p == ')' || *p == ',')
                    break;
                if (*p == '=' && !eqp)
                    eqp = p;
            }
        }
        if (!eqp || eqp == tb || eqp + 1 == p)
            continue;

        char *key = copy_substring(tb, eqp);
        const char *vb = eqp + 1;
        if (cieq(key, "tc1") || (model && cieq(key, "tc1r")) ||
                (!model && cieq(key, "tc")))
            behav_r_kv_set(&kv->tc1, vb, p);
        else if (cieq(key, "tc2") || (model && cieq(key, "tc2r")))
            behav_r_kv_set(&kv->tc2, vb, p);
        else if (cieq(key, "tce"))
            behav_r_kv_set(&kv->tce, vb, p);
        else if (model && cieq(key, "tnom"))
            behav_r_kv_set(&kv->tnom, vb, p);
        else if (!model && cieq(key, "dtemp"))
            behav_r_kv_set(&kv->dtemp, vb, p);
        else if (!model && cieq(key, "temp"))
            behav_r_kv_set(&kv->temp, vb, p);
        tfree(key);
    }
}


static void behav_r_kv_free(struct behav_r_kv *kv)
{
    tfree(kv->tc1);
    tfree(kv->tc2);
    tfree(kv->tnom);
    tfree(kv->tce);
    tfree(kv->dtemp);
    tfree(kv->temp);
}


/* a value as an operand of a new expression: {expr} -> (expr), 1k -> (1k) */
static char *behav_r_operand(const char *v)
{
    size_t n = strlen(v);

    if (n >= 2 && v[0] == '{' && v[n - 1] == '}')
        return tprintf("(%.*s)", (int) (n - 2), v + 1);
    return tprintf("(%s)", v);
}


/* What the B line of R card rname (the card) carries from model mname.
   rest is the card's text after its nodes, equation its {...} value.
   Returns the B line's tc1/tc2/dtemp|temp arguments and sets *noise_args
   to the arguments of the 1 ohm resistor of the noise branch, or returns
   NULL, with a warning, when nothing is carried.
   The model is looked up from the card's own scope outwards; only an exact
   name counts, as an R has no binning.  Two or more exact matches in the
   scope that has any (the branches of an .if, which is resolved later) are
   one model when every card's text after its name is the same, byte for
   byte, and are not resolved when any two differ. */
static char *behav_r_model_args(struct card *card, const char *rname,
        const char *mname, const char *rest, char *equation,
        char **noise_args)
{
    struct modellist *m = NULL;
    struct nscope *scope;
    int nfound = 0;
    bool differ = FALSE;

    *noise_args = NULL;

    for (scope = card->level; scope && nfound == 0; scope = scope->next) {
        struct modellist *p;
        for (p = scope->models; p; p = p->next)
            if (p->elemb == 'r' &&
                    model_name_match(mname, p->modelname,
                            !inp_case_exact_ids()) == 1) {
                if (!m)
                    m = p;
                /* case-lint: stored - two .model cards of this deck, text after the name */
                else if (strcmp(skip_token(skip_token(m->model->line)),
                        skip_token(skip_token(p->model->line))) != 0)
                    differ = TRUE;
                nfound++;
            }
    }

    if (nfound == 0 || differ) {
        fprintf(stderr, "Warning: behavioral R %s: model %s not resolved, "
                "tc1/tc2/tnom not applied\n", rname, mname);
        return NULL;
    }

    if (search_plain_identifier(m->model->line, "temper")) {
        fprintf(stderr, "Warning: behavioral R %s: model %s uses temper, "
                "tc1/tc2/tnom not applied\n", rname, mname);
        return NULL;
    }

    struct behav_r_kv mk = { NULL, NULL, NULL, NULL, NULL, NULL };
    struct behav_r_kv ik = { NULL, NULL, NULL, NULL, NULL, NULL };

    /* the parameters follow '.model name' */
    behav_r_kv_scan(skip_token(skip_token(m->model->line)), TRUE, &mk);

    if (mk.tce) {
        fprintf(stderr, "Warning: behavioral R %s: model %s has tce, which "
                "a B source cannot express, model not applied\n",
                rname, mname);
        behav_r_kv_free(&mk);
        return NULL;
    }

    behav_r_kv_scan(rest, FALSE, &ik);

    /* the instance overrides the model, parameter by parameter */
    const char *tc1 = ik.tc1 ? ik.tc1 : mk.tc1;
    const char *tc2 = ik.tc2 ? ik.tc2 : mk.tc2;

    /* decision 4: warn when the model adds a TC the card does not show.  A
       tc1/tc2 the instance gives itself was carried before the model was,
       and is carried the same way without a model, so it is not warned
       about on either path. */
    bool mtc1 = mk.tc1 && !ik.tc1, mtc2 = mk.tc2 && !ik.tc2;
    if ((mtc1 || mtc2) && search_plain_identifier(equation, "temper"))
        fprintf(stderr, "Warning: behavioral R %s: the expression uses "
                "temper and model %s adds %s, both are applied\n",
                rname, mname, mtc1 ? (mtc2 ? "tc1/tc2" : "tc1") : "tc2");

    char *tcs = tprintf("%s%s%s%s", tc1 ? "tc1=" : "", tc1 ? tc1 : "",
            tc2 ? " tc2=" : "", tc2 ? tc2 : "");

    char *temps;
    if (mk.tnom) {
        char *tn = behav_r_operand(mk.tnom);
        char *t = behav_r_operand(ik.temp ? ik.temp :
                (ik.dtemp ? ik.dtemp : "0"));
        temps = tprintf("%s={%s+27-%s}", ik.temp ? "temp" : "dtemp", t, tn);
        tfree(tn);
        tfree(t);
    }
    else if (ik.temp)
        temps = tprintf("temp=%s", ik.temp);
    else if (ik.dtemp)
        temps = tprintf("dtemp=%s", ik.dtemp);
    else
        temps = copy("");

    char *args = tprintf("%s %s", tcs, temps);

    /* the noise branch's resistor is a real one: it takes the model and the
       instance's own values, and applies the model itself */
    *noise_args = tprintf("%s%s%s%s%s%s%s", mname,
            ik.tc1 ? " tc1=" : "", ik.tc1 ? ik.tc1 : "",
            ik.tc2 ? " tc2=" : "", ik.tc2 ? ik.tc2 : "",
            ik.temp ? " temp=" : (ik.dtemp ? " dtemp=" : ""),
            ik.temp ? ik.temp : (ik.dtemp ? ik.dtemp : ""));

    tfree(tcs);
    tfree(temps);
    behav_r_kv_free(&mk);
    behav_r_kv_free(&ik);

    return args;
}

/* Markus Kuhn <http://www.cl.cam.ac.uk/~mgk25/> -- 2005-03-30
 * License: Modified BSD (see http://www.cl.cam.ac.uk/~mgk25/short-license.html)
 * The utf8_check() function scans the '\0'-terminated string starting
 * at s. It returns a pointer to the first byte of the first malformed
 * or overlong UTF-8 sequence found, or NULL if the string contains
 * only correct UTF-8. It also spots UTF-8 sequences that could cause
 * trouble if converted to UTF-16, namely surrogate characters
 * (U+D800..U+DFFF) and non-Unicode positions (U+FFFE..U+FFFF).
 * In addition we check for some ngspice-specific characters like � etc.*/
#ifndef EXT_ASC
static unsigned char*
utf8_check(unsigned char *s)
{
    while (*s) {
        if (*s < 0x80)
            /* 0xxxxxxx */
            s++;
        else if (*s == 0xb5) {
            /* translate ansi micro � to u */
            *s = 'u';
            s++;
        }
        else if (s[0] == 0xc2 && s[1] == 0xb5) {
            /* translate utf-8 micro � to u */
            s[0] = 'u';
            /* remove second byte */
            unsigned char *y = s + 1;
            unsigned char *z = s + 2;
            while (*z) {
                *y++ = *z++;
            }
            *y = '\0';
            s++;
        }
        else if ((s[0] & 0xe0) == 0xc0) {
            /* 110XXXXx 10xxxxxx */
            if ((s[1] & 0xc0) != 0x80 ||
                (s[0] & 0xfe) == 0xc0)                        /* overlong? */
                return s;
            else
                s += 2;
        }
        else if ((s[0] & 0xf0) == 0xe0) {
            /* 1110XXXX 10Xxxxxx 10xxxxxx */
            if ((s[1] & 0xc0) != 0x80 ||
                (s[2] & 0xc0) != 0x80 ||
                (s[0] == 0xe0 && (s[1] & 0xe0) == 0x80) ||    /* overlong? */
                (s[0] == 0xed && (s[1] & 0xe0) == 0xa0) ||    /* surrogate? */
                (s[0] == 0xef && s[1] == 0xbf &&
                (s[2] & 0xfe) == 0xbe))                      /* U+FFFE or U+FFFF? */
                return s;
            else
                s += 3;
        }
        else if ((s[0] & 0xf8) == 0xf0) {
            /* 11110XXX 10XXxxxx 10xxxxxx 10xxxxxx */
            if ((s[1] & 0xc0) != 0x80 ||
                (s[2] & 0xc0) != 0x80 ||
                (s[3] & 0xc0) != 0x80 ||
                (s[0] == 0xf0 && (s[1] & 0xf0) == 0x80) ||    /* overlong? */
                (s[0] == 0xf4 && s[1] > 0x8f) || s[0] > 0xf4) /* > U+10FFFF? */
                return s;
            else
                s += 4;
        }
        else
            return s;
    }

    return NULL;
}

/* Scan through input deck and check for utf-8 syntax errors */
static void
utf8_syntax_check(struct card *deck)
{
    struct card *card;
    unsigned char *s;

    for (card = deck; card; card = card->nextcard) {

        char *curr_line = card->line;

        if (*curr_line == '*')
            continue;

        s = utf8_check((unsigned char*)curr_line);

        if (s) {
            fprintf(stderr, "Error: UTF-8 syntax error in input deck,\n    line %d at token/word %s\n", card->linenum_orig, s);
            fprintf(stderr, "    input file %s\n", card->linesource);
            if (ft_stricterror)
                controlled_exit(1);
        }
    }
}
#endif

/* if .dc (TEMPER) -15 75 5 if found, replace it by .dc TEMP -15 75 5. */
static void inp_repair_dc_ps(struct card* deck) {
    struct card* card;

    for (card = deck; card; card = card->nextcard) {
        char* curr_line = card->line;
        if (ciprefix(".dc", curr_line)) {
            char* tempstr = cistrstr(curr_line, "(temper)");
            if (tempstr) {
                memcpy(tempstr, "temp    ", 8);
            }
        }
    }
}

#ifdef XSPICE
/* spice2g6 allows to omit the poly(n) statement, if the
   polynomial is one-dimensional (n==1).
   For compatibility with the XSPIXE code, we have to add poly(1) appropriately. */
static int inp_poly_2g6_compat(struct card* deck) {
    struct card* card;
    int skip_control = 0;

    for (card = deck; card; card = card->nextcard) {
        char* curr_line = card->line;
        char* thisline = curr_line;

        /* exclude any command inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            skip_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            skip_control--;
            continue;
        }
        else if (skip_control > 0) {
            continue;
        }


        switch (elem_letter(thisline)) {
        case 'h':
        case 'g':
        case 'e':
        case 'f':
            curr_line = nexttok_noparens(curr_line);
            curr_line = nexttok_noparens(curr_line);
            curr_line = nexttok_noparens(curr_line);
            if (!curr_line) {
                fprintf(stderr, "Error: bad syntax of line\n   %s\n", thisline);
                fprintf(stderr, "    line no %d, file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "No circuit loaded!\n");
                if (ft_stricterror)
                    controlled_exit(EXIT_BAD);
                return 1;
            }
            /* exclude all of the following fourth tokens */
            if (ciprefix("poly", curr_line))
                continue;
            if (ciprefix("value", curr_line))
                continue;
            if (ciprefix("vol", curr_line))
                continue;
            if (ciprefix("table", curr_line))
                continue;
            /* for TABLE with 4 nodes see below */
            if (ciprefix("laplace", curr_line))
                continue;
            if (ciprefix("cur", curr_line))
                continue;
            /* the next four are HSPICE specific */
            if (ciprefix("vccs", curr_line))
                continue;
            if (ciprefix("vcvs", curr_line))
                continue;
            if (ciprefix("ccvs", curr_line))
                continue;
            if (ciprefix("cccs", curr_line))
                continue;
            break;
        default:
            continue;
        }
        /* go beyond the usual nodes and sources */
        switch (elem_letter(thisline)) {
        case 'g':
        case 'e':
            curr_line = nexttok_noparens(curr_line);
            curr_line = nexttok_noparens(curr_line);
            if (!curr_line) {
                fprintf(stderr, "Error: not enough parameters in line\n   %s\n", thisline);
                fprintf(stderr, "    line no %d, file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "No circuit loaded!\n");
                if (ft_stricterror)
                    controlled_exit(EXIT_BAD);
                return 1;
            }
            /* If we now have 'table', just return */
            if (ciprefix("table", curr_line))
                continue;
            /* The next token may be a simple text token or an expression
               enclosed in brackets */
            if (*curr_line == '{') {
                char* tmptok = gettok_char(&curr_line, '}', TRUE, TRUE);
                tfree(tmptok);
            }
            else
                curr_line = nexttok(curr_line);
            if (!curr_line) {
                fprintf(stderr, "Error: not enough parameters in line\n   %s\n", thisline);
                fprintf(stderr, "    line no %d, file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "No circuit loaded!\n");
                if (ft_stricterror)
                    controlled_exit(EXIT_BAD);
                return 1;
            }
            if (*curr_line == '\0')
                continue;
            break;
        case 'f':
        case 'h':
            curr_line = nexttok(curr_line);
            if (!curr_line) {
                fprintf(stderr, "Error: not enough parameters in line\n   %s\n", thisline);
                fprintf(stderr, "    line no %d, file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "No circuit loaded!\n");
                if (ft_stricterror)
                    controlled_exit(EXIT_BAD);
                return 1;
            }
            /* The next token may be a simple text token or an expression
               enclosed in brackets */
            if (*curr_line == '{') {
                char* tmptok = gettok_char(&curr_line, '}', TRUE, TRUE);
                tfree(tmptok);
            }
            else
                curr_line = nexttok(curr_line);
            if (!curr_line) {
                fprintf(stderr, "Error: not enough parameters in line\n   %s\n", thisline);
                fprintf(stderr, "    line no %d, file %s\n", card->linenum_orig, card->linesource);
                fprintf(stderr, "No circuit loaded!\n");
                if (ft_stricterror)
                    controlled_exit(EXIT_BAD);
                return 1;
            }
            if (*curr_line == '\0')
                continue;
            break;
        }
        /* finish if these end tokens are found */
        if (ciprefix("ic=", curr_line)) {
            continue;
        }
        if (ciprefix("m=", curr_line)) {
            continue;
        }
        /* this now seems to be a spice2g6 poly one-dimensional source */
        /* insert poly(1) as the fourth token */
        curr_line = nexttok(thisline);
        curr_line = nexttok(curr_line);
        curr_line = nexttok(curr_line);
        char *endofline = copy(curr_line);
        *curr_line = '\0';
        char* newline = tprintf("%s poly(1) %s", thisline, endofline);
        tfree(card->line);
        card->line = newline;
        tfree(endofline);
    }
    return 0;
}
#endif

/* add path or filepath (without file name) to variable sourcepath */
int add_to_sourcepath(const char* filepath, const char* path)
{
    char* fpath=NULL;
    wordlist *addwl=NULL, *startwl, *endwl;

    if ((filepath && path) || (!filepath && !path))
        return 1;

    /* if filepath, remove file entry */
    if (path)
        fpath = copy(path);
    else
        fpath = ngdirname(filepath);

    if (fpath)
        addwl = cp_doglob(cp_lexer(fpath));
    else
        return 1;

    startwl = wl_from_string("sourcepath=(");

    /* Add expanded fpath to 'sourcepath' list variable. */

    if (cp_getvar("sourcepath", CP_LIST, NULL, 0)) {
        wordlist *wl, *scan, *scan_new, *next;

        wl = vareval("sourcepath");

        /* Are any new paths already in the list? */

        for (scan = wl; scan; scan = scan->wl_next) {
            scan_new = addwl;
            while (scan_new) {
                next = scan_new->wl_next;
                if (!strcmp(scan->wl_word, scan_new->wl_word)) {
                    /* Entries match. */

                    if (scan_new == addwl)
                        addwl = next;
                    wl_delete_slice(scan_new, next);
                }
                scan_new = next;
            }
            if (!addwl) {
                wl_free(startwl);
                wl_free(wl);
                tfree(fpath);
                return 0; // Not an error.
            }
        }
        wl_append(startwl, wl);
    } else {
        /* New sourcepath variable, why not use addwl here? */

        wordlist* wl = wl_from_string(fpath);
        wl_append(startwl, wl);
    }
    /* add new entry */
    if (addwl)
        wl_append(startwl, addwl);

    /* add end section */

    endwl = wl_from_string(")");
    wl_append(startwl, endwl);

//    fprintf(stdout, "Added to variable 'sourcepath':\n  %s\n", fpath);

    com_set(startwl);

    wl_free(startwl);
    tfree(fpath);
    return 0;
}

/* if there is an expression in FIND ... WHEN etc in a .control section,
   use a vector with this expression:
   meas tran yeval2 FIND v(2) WHEN v(1)= 0.9*v(2)
   will become
   let vexprint1 = 0.9*v(2)
   meas tran yeval2 FIND v(2) WHEN v(1)=vexprint1
   unlet vint 
*/
static void inp_meas_control(struct card* card)
{
    int is_control = 0;
    static int replaceno = 1;
    struct card* prevcard = NULL;

    for (; card; prevcard = card, card = card->nextcard) {

        char* equal_ptr = NULL;
        char* curr_line = card->line;
        char* newcurrline = card->line;
        int currlinenumber = card->linenum_orig;

        /* only commands inside .control ... .endc */
        if (ciprefix(".control", curr_line)) {
            is_control++;
            continue;
        }
        else if (ciprefix(".endc", curr_line)) {
            is_control--;
            continue;
        }
        else if (is_control < 1) {
            continue;
        }
        curr_line = skip_ws(curr_line);
        if (ciprefix("meas", curr_line) && (equal_ptr = find_assignment(curr_line)) != NULL) {
            curr_line = equal_ptr + 1;
            while (*curr_line != '\0' && equal_ptr) {
                char* token = gettok(&curr_line);
                if (str_has_arith_char(token)) {
                    char* newtok = tprintf("=vexprint%d", replaceno++);
                    char* begstr = copy_substring(newcurrline, equal_ptr);
                    char* endstr = copy(curr_line);
                    char* newline = tprintf("%s%s %s", begstr, newtok, endstr);
                    char* letline = tprintf("let %s=%s", newtok + 1, token);
                    char* unletline = tprintf("unlet %s", newtok + 1);
                    tfree(newtok);
                    tfree(begstr);
                    tfree(endstr);
                    prevcard = insert_new_line(prevcard, letline, 0, currlinenumber, card->linesource);
                    card = prevcard->nextcard;
                    tfree(card->line);
                    card->line = newline;
                    newcurrline = curr_line = card->line;
                    card = insert_new_line(card, unletline, 0, currlinenumber, card->linesource);
                }
                tfree(token);
                /* next equal sign in line */
                equal_ptr = find_assignment(curr_line);
                if (equal_ptr)
                    curr_line = equal_ptr + 1;
            }
        }
    }
}


#if defined(_WIN32)


/**
 * @brief Resolves a Windows path to its canonical, absolute form using GetFullPathNameW.
 *
 * This function takes a path string (assumed to be UTF-8), converts it to
 * UTF-16, calls the Windows API GetFullPathNameW to resolve '..' and '.'
 * components and make the path absolute, and then converts the result back
 * to a newly allocated UTF-8 string.
 *
 * It handles potential failures during conversion or path resolution.
 * It does NOT automatically add the '\\?\' prefix for long paths, but
 * GetFullPathNameW can produce paths longer than MAX_PATH. The caller
 * might need to add the prefix separately if using the result in APIs
 * that require it for long path support.
 *
 * Using this function however may neglect the ngspice file search sequence,
 * as an absolute path is returned also for relative paths.
 * So restrict this function to paths longer than MAX_PATH.
 *
 * @param input_path The input path string (UTF-8 encoded). Can be relative or
 *                   absolute, may contain '.' or '..'.
 * @return char* A newly allocated UTF-8 string containing the canonical absolute
 *               path, or NULL on failure. The caller is responsible for
 *               calling free() on the returned string. On failure, errno is
 *               set to indicate the error (e.g., ENOMEM, EINVAL, ENOENT).
 */
char* get_windows_canonical_path(const char* input_path) {
    wchar_t* wPathInput = NULL;
    wchar_t* wPathOutput = NULL;
    char* utf8PathOutput = NULL;
    DWORD    inputLenW = 0;
    DWORD    outputLenW = 0;
    DWORD    resultLenW = 0;
    int      inputLenMB = 0;
    int      outputLenMB = 0;
    int      original_errno = errno;

    if (input_path == NULL) {
        errno = EINVAL;
        return NULL;
    }

    inputLenMB = (int)strlen(input_path);

    /* If path length is less than MAX_PATH, just copy and return path. */
    if (inputLenMB < MAX_PATH)
        return copy(input_path);

    if (inputLenMB == 0) {
        inputLenW = 1;
    }
    else {
        inputLenW = MultiByteToWideChar(CP_UTF8, 0, input_path, inputLenMB, NULL, 0);
        if (inputLenW == 0) {
            errno = EINVAL;
            return NULL;
        }
        inputLenW++;
    }

    wPathInput = TMALLOC(wchar_t, inputLenW * sizeof(wchar_t));
    if (!wPathInput) {
        errno = ENOMEM;
        return NULL;
    }

    if (MultiByteToWideChar(CP_UTF8, 0, input_path, inputLenMB + 1, wPathInput, inputLenW) == 0) {
        tfree(wPathInput);
        errno = EINVAL;
        return NULL;
    }

    errno = original_errno;
    outputLenW = GetFullPathNameW(wPathInput, 0, NULL, NULL);
    if (outputLenW == 0) {
        DWORD dwError = GetLastError();
        if (dwError == ERROR_FILE_NOT_FOUND || dwError == ERROR_PATH_NOT_FOUND)
            errno = ENOENT;
        else if (dwError == ERROR_ACCESS_DENIED)
            errno = EACCES;
        else
            errno = EINVAL;
        tfree(wPathInput);
        return NULL;
    }

    wPathOutput = (wchar_t*)malloc(outputLenW * sizeof(wchar_t));
    if (!wPathOutput) {
        tfree(wPathInput);
        errno = ENOMEM;
        return NULL;
    }

    errno = original_errno;
    resultLenW = GetFullPathNameW(wPathInput, outputLenW, wPathOutput, NULL);
    free(wPathInput);

    if (resultLenW == 0 || resultLenW >= outputLenW) {
        DWORD dwError = GetLastError();
        if (dwError == ERROR_FILE_NOT_FOUND || dwError == ERROR_PATH_NOT_FOUND)
            errno = ENOENT;
        else if (dwError == ERROR_ACCESS_DENIED)
            errno = EACCES;
        else
            errno = EINVAL;
        tfree(wPathOutput);
        return NULL;
    }

    outputLenMB = WideCharToMultiByte(CP_UTF8, 0, wPathOutput, -1, NULL, 0, NULL, NULL);
    if (outputLenMB == 0) {
        tfree(wPathOutput);
        errno = EINVAL;
        return NULL;
    }

    utf8PathOutput = (char*)malloc(outputLenMB);
    if (!utf8PathOutput) {
        tfree(wPathOutput);
        errno = ENOMEM;
        return NULL;
    }

    if (WideCharToMultiByte(CP_UTF8, 0, wPathOutput, -1, utf8PathOutput, outputLenMB, NULL, NULL) == 0) {
        tfree(wPathOutput);
        tfree(utf8PathOutput);
        errno = EINVAL;
        return NULL;
    }

    tfree(wPathOutput);
    errno = original_errno;
    return utf8PathOutput;
}
#endif
