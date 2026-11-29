#!/usr/bin/env python3
"""F1 control: `ngspice -p` with a pseudo-terminal as its controlling terminal.

Without a controlling terminal and without DISPLAY, `ngspice -p` crashes at start
(check F1a).  This probe gives the same command a pseudo-terminal as controlling
terminal and nothing else: standard input and output stay on pipes and DISPLAY
stays unset.  It prints one line:

    answers=<0|1> echo=<0|1> history=<0|1> exits_at_end_of_input=<0|1>

answers  the reply to `echo HELLO-PIPE` arrived on the output pipe
echo     the command itself came back behind a prompt ("ngspice 1 -> echo HELLO-PIPE")
history  a readline history file was written in $HOME
exits... the process ended within 5 s after its input was closed (no `quit` sent)

usage: f1_pty_probe.py <ngspice> [timeout-seconds [flag]]      (HOME and DISPLAY as inherited)

flag is the mode flag, -p when it is left out; repro.sh gives --pipe-server
to a binary that sets server_version.
"""
import fcntl, glob, os, select, subprocess, sys, termios, time

binary = sys.argv[1]
limit = sys.argv[2] if len(sys.argv) > 2 else "120"
flag = sys.argv[3] if len(sys.argv) > 3 else "-p"
home = os.environ.get("HOME", "")


def history_files():
    """name -> (size, modification time) of every readline history file in $HOME"""
    found = {}
    for name in glob.glob(os.path.join(home, ".*_history")):
        st = os.stat(name)
        found[name] = (st.st_size, st.st_mtime_ns)
    return found


before = history_files()

master, slave = os.openpty()


def own_terminal():
    os.setsid()
    fcntl.ioctl(slave, termios.TIOCSCTTY, 0)


p = subprocess.Popen(["timeout", limit, binary, flag], stdin=subprocess.PIPE,
                     stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0,
                     preexec_fn=own_terminal)
os.close(slave)
p.stdin.write(b"echo HELLO-PIPE\n")
buf = b""
deadline = time.time() + 10
while b"\nHELLO-PIPE\n" not in b"\n" + buf and time.time() < deadline:
    ready, _, _ = select.select([p.stdout], [], [], 0.5)
    if ready:
        chunk = os.read(p.stdout.fileno(), 4096)
        if not chunk:
            break
        buf += chunk
answers = b"\nHELLO-PIPE\n" in b"\n" + buf
echo = b"-> echo HELLO-PIPE" in buf

p.stdin.close()                     # end of input, no `quit`
deadline = time.time() + 5
while p.poll() is None and time.time() < deadline:
    time.sleep(0.05)
exits = p.poll() is not None
if not exits:
    p.terminate()                   # only the process this script started
    try:
        p.wait(5)
    except subprocess.TimeoutExpired:
        p.kill()
        p.wait()
os.close(master)
history = history_files() != before
print("answers=%d echo=%d history=%d exits_at_end_of_input=%d" % (answers, echo, history, exits))
