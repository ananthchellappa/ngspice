*ng_script
* Helper of accuracy-read.cmd: the variable curaccuracy reads the word that
* the caller names in acc_want.
*
* The two are compared as strings. acc_same is seeded with a value that
* fails, so a read that gives nothing fails too: a ngspice without the
* variable says "no such variable" and leaves the word out. The caller
* says in acc_what what was done before the read.
set acc_same = 99
strcmp acc_same "$curaccuracy" "$acc_want"
if $acc_same <> 0
  echo "ERROR: $acc_what: curaccuracy is '$curaccuracy', not $acc_want"
  quit 1
end
