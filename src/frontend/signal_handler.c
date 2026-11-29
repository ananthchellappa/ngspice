/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Wayne A. Christopher, U. C. Berkeley CAD Group
**********/
/*
 * The signal routines for spice 3 and nutmeg.
 */

#include "ngspice/ngspice.h"
#include "ngspice/ifsim.h"
#include "ngspice/iferrmsg.h"
#include "ngspice/cpdefs.h"
#include "ngspice/ftedefs.h"
#include "ngspice/ftedev.h"
#include <setjmp.h>
#include <signal.h>
#include "signal_handler.h"
#include "plotting/graf.h"

#ifdef SIGTTIN
#include <unistd.h>
#endif

#if defined(HAVE_POLL_H) && defined(HAVE_SETITIMER) && defined(HAVE_SIGACTION) && defined(SIGALRM)
#include <poll.h>
#include <errno.h>
#include <sys/time.h>
#define SERVER_WATCH
#endif

#ifdef HAS_WINGUI
void winmessage(char* new_msg);
#endif

#ifdef HAVE_GNUREADLINE
/* Added GNU Readline Support 11/3/97 -- Andrew Veliath <veliaa@rpi.edu> */
/* from spice3f4 patch to ng-spice. jmr */
#include <readline/readline.h>
#include <readline/history.h>
#endif

#ifdef HAVE_BSDEDITLINE
/* SJB added edit line support 2005-05-05 */
#include <editline/readline.h>
#endif /* HAVE_BSDEDITLINE */

JMP_BUF jbuf;

/* The (void) signal handlers... SIGINT is the only one that gets reset (by
 * cshpar) so it is global. They are ifdef BSD because of the sigmask
 * stuff in sigstop. We set the interrupt flag and return if ft_setflag
 * is TRUE.
 */


/* The purpose of ft_sigintr_cleanup() is to handle all processing of asynchronous
 * signals which require user process context. Some kernel services are not
 * allowed to be called from asynchronous signal handlers. (e.g. mutexes)
 */

void
ft_sigintr_cleanup(void)
{
    gr_clean();  /* Clean up plot window */

    /* sjb - what to do for editline???
       The following are not supported in editline */
#if defined(HAVE_GNUREADLINE)
    /*  Clean up readline after catching signals  */
    /*  One or all of these might be superfluous  */
    /*  The pipe server does not use readline and has no terminal to put
        back in order.  */
    if (!ft_pipeserver) {
        (void) rl_free_line_state();
        (void) rl_cleanup_after_signal();
        (void) rl_reset_after_signal();
    }
#endif /* defined(HAVE_GNUREADLINE) || defined(HAVE_BSDEDITLINE) */

    /* An interrupt during a 'source' longjmps out of inp_readall(), which
       therefore never lowers its own guard; this is where that jump lands.
       doc/codex/issues/0061 */
    inp_netlist_read_reset();

    /* A circuit that was being built when the jump was made is given up,
       and the circuit that was loaded before it is the current one again
       (inp.c).  */
    inp_load_recover();

    /* The command that was running did not do its work ('endreply').  */
    cp_cmd_abandoned();

    /* To restore screen after an interrupt to a plot for instance */
    cp_interactive = !ft_pipeserver;
    cp_resetcontrol(TRUE);
}


/*  invoke this function upon keyboard interrupt  */
void
ft_sigintr(void)
{
    static int interrupt_counter = 0;

    /* fprintf(cp_err, "Received interrupt.  Handling it  . . . . .\n"); */

    /* Reinstall ft_signintr as the signal handler. */
    (void) signal(SIGINT, (SIGNAL_FUNCTION) ft_sigintr);

    /* The pipe server between two commands: there is nothing to stop, and
       a jump out of the read of the next line could lose a part of it.  An
       interrupt that arrives when the analysis it was meant for has just
       ended is such a one. */
    if (ft_pipeserver && cp_cwait)
        return;

    if (ft_intrpt) {    /* check to see if we're being interrupted repeatedly */
        fprintf(cp_err, "\nInterrupted again (ouch)\n");
        interrupt_counter++;
    } else {
        fprintf(cp_err, "\nInterrupted once . . .\n");
        ft_intrpt = TRUE;
        interrupt_counter = 1;
    }

    if (interrupt_counter >= 3) {
        fprintf(cp_err, "\nKilling, since %d interrupts have been requested\n\n", interrupt_counter);
        ft_trap_fatal = FALSE;  /* this one is meant to end the process */
        controlled_exit(1);
    }

    if (ft_setflag) {
        return;     /* just return without aborting simulation if ft_setflag = TRUE */
    }

    /* here we jump to the start of command processing in main() after resetting everything.  */
    cp_background = FALSE;
    LONGJMP(jbuf, 1);
}


void
sigfloat(int code)
{
    fperror("Error", code);
    rewind(cp_out);
    (void) signal(SIGFPE, (SIGNAL_FUNCTION) sigfloat);
    LONGJMP(jbuf, 1);
}

/* Shared handler for SIGTTIN and SIGTTOU.  Restart event handling if caught
 * attempting terminal IO as a background process.
 */

bool cp_background = FALSE;

#ifdef SIGTTIN
void
sigttio(void)
{
    if (cp_cwait) {
        /* Attempted command input/output on the terminal while in background.
         * Set background flag and restart event loop.
         */
        cp_background = TRUE;
        LONGJMP(jbuf, 1);
    } else {
        /* Non-command terminal IO in background. That should never happen.
         * Stop.
         */

        (void) signal(SIGTSTP, SIG_DFL);
        (void) kill(getpid(), SIGTSTP); /* This should stop us */
    }
}

/* Is this a background process? */

void test_background(void)
{
    pid_t terminal_group;
    int   tty;

    tty = open("/dev/tty", O_RDONLY);
    if (tty < 0) {
        cp_background = TRUE; // No controlling terminal, so "in background".
        return;
    }
    terminal_group = tcgetpgrp(tty); // Posix 2001, so portable.
    close(tty);
    cp_background = (terminal_group != getpgrp());
}
#endif

/* The pipe server and its owner.  The server ends when its input ends, but
 * it does not read its input while an analysis runs, and an analysis may
 * run for very long.  So once a second it looks at the other end of its
 * standard output: when that is a pipe (or a socket, or a terminal) and
 * the reader is gone, nobody can read an answer any more and the process
 * ends at once, whatever it is doing.  A standard output that is a file
 * never reports this, and a writer that has closed the standard input is no
 * sign either: 'printf ... | ngspice --pipe-server' has commands still to
 * run.  doc/claude/specs/pipe-server.md
 */

#ifdef SERVER_WATCH
static void
server_watch_tick(int sig)
{
    static const char msg[] =
        "\nngspice: the reader of the standard output is gone, the pipe server ends\n";
    struct pollfd p;
    int saved_errno = errno;

    NG_IGNORE(sig);

    p.fd = STDOUT_FILENO;
    p.events = 0;
    p.revents = 0;
    if (poll(&p, 1, 0) > 0 && (p.revents & (POLLERR | POLLHUP))) {
        /* only functions that are safe in a signal handler */
        if (write(STDERR_FILENO, msg, sizeof(msg) - 1) < 0) {
            ;
        }
        _exit(EXIT_BAD);
    }
    errno = saved_errno;
}
#endif

void
ft_server_watch(void)
{
#ifdef SERVER_WATCH
    static bool started = FALSE;
    struct sigaction sa;
    struct itimerval tv;

    if (started)
        return;
    started = TRUE;

    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = server_watch_tick;
    sigemptyset(&sa.sa_mask);
    sa.sa_flags = SA_RESTART;   /* a read that the tick interrupts goes on */
    if (sigaction(SIGALRM, &sa, NULL) != 0)
        return;

    tv.it_interval.tv_sec = 1;
    tv.it_interval.tv_usec = 0;
    tv.it_value = tv.it_interval;
    (void) setitimer(ITIMER_REAL, &tv, NULL);
#endif
}


/* This should give a new prompt if cshpar is waiting for input.  */

#ifdef SIGTSTP

void
sigstop(void)
{
    gr_clean();
    (void) signal(SIGTSTP, SIG_DFL);
    (void) kill(getpid(), SIGTSTP); /* This should stop us */
}


void
sigcont(void)
{
    (void) signal(SIGTSTP, (SIGNAL_FUNCTION) sigstop);
    test_background();
    if (cp_cwait)
        LONGJMP(jbuf, 1);
}


#endif


/* Special (void) signal handlers. */

void
sigill(void)
{
    fprintf(cp_err, "\ninternal error -- illegal instruction\n");
    fatal();
}


void
sigbus(void)
{
    fprintf(cp_err, "\ninternal error -- bus error\n");
    fatal();
}


void
sigsegv(void)
{
    fprintf(cp_err, "\ninternal error -- segmentation violation\n");
#ifdef HAS_WINGUI
    winmessage("Fatal error in NGSPICE");
#endif
    fatal();
}

void
sigsegvsh(void)
{
    fprintf(cp_err, "\ninternal error -- segmentation violation\n");
    controlled_exit(EXIT_SEGV);
}


void
sig_sys(void)
{
    fprintf(cp_err, "\ninternal error -- bad argument to system call\n");
    fatal();
}
