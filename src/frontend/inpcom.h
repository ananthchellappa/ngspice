/*************
 * Header file for inpcom.c
 * 1999 E. Rouat
 ************/

#ifndef ngspice_INPCOM_H
#define ngspice_INPCOM_H

struct card *insert_new_line(struct card *card, char *line,
                             int linenum, int linenum_orig, char *linesource);
char *inp_pathresolve(const char *name);

/* A file that the read of a deck has opened: the deck itself, a .include
   file, a .lib file.  savedeck writes the list into the saved deck, and
   loaddeck refuses a saved deck when one of the files is not what it was
   (inp.c).  doc/claude/specs/saved-deck.md */
struct deck_file {
    char *path;             /* absolute, links resolved */
    long long size;         /* in bytes */
    long long mtime_s;      /* time of the last change: seconds, */
    long mtime_ns;          /* and nanoseconds where the host has them */
    struct deck_file *next;
};

/* The list of the read that inp_readall() has made last, handed over to the
   caller.  *complete is FALSE when a file that was read could not be
   named. */
extern struct deck_file *inp_take_read_files(bool *complete);
extern void inp_free_read_files(struct deck_file *list);
/* path, size and time of a file as it is now; FALSE when there is none */
extern bool inp_stat_file(const char *path, struct deck_file *f);

/* The compatibility mode and the case mode, from the variables of this
   moment, as the read of a deck sets them. */
extern void inp_set_modes(void);

extern char* inp_remove_ws(char* s);
/* gnd is ground on the card that if_run() makes of a command, as it is on
   a card of the deck */
extern char *inp_fix_gnd_command(char *line);
extern char* search_plain_identifier(char* str, const char* identifier);

/* Leading device letter of a card, folded for dispatch only.  Defined in
   inpcom.c; shared so that inp.c and inpcompat.c classify a card the same
   way rather than growing their own copies. */
extern char elem_letter(const char *line);

/* For inp_spsource(), when the pre_ commands of a deck have run: the model
   cards go through inp_casefix() (casefix), and a text in quotes on a card
   of a Verilog-A module gets back the capitals that the default case mode
   took from it.  Only in a build with OSDI. */
extern void inp_osdi_strings(struct card *deck, bool casefix);

#endif
