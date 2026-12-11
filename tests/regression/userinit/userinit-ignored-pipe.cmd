* a test driver keeps the account of the user out of an 'ngspice -p' run
*
* tests/bin/check_userinit.sh gives this file to check_pipe.sh and to
* check_osdi.sh, each time with a HOME whose .spiceinit ends the run with
* status 3 and with SPICE_SCRIPTS naming a directory with another init
* script. Neither is read, so the run comes to the last line, and the
* history that ngspice writes when it ends goes into a HOME of the driver's
* own.
set num_threads=1
echo userinit 3 the command file ran
quit 0
