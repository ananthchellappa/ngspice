*ng_script
* Helper of accuracy-read.cmd: what 'set' without arguments lists for the
* name curaccuracy, where the Option: line of a raw file has brought that
* name into the environment of the current plot.
*
* The listing goes into a file together with what the command says on the
* standard error, and the file is read back line by line. A line of the
* listing is a mark, a blank and the name, so the name is looked for in
* that place: a variable whose value names it is not counted. The caller
* names in acc_want the word that the line of curaccuracy has, or "none"
* where the listing has no such line, and says in acc_what what was done
* before.
*
* Held:
*   - the line of acrlanded is there once. That is the second name of the
*     raw file, so the listing was read and has the environment of the
*     plot;
*   - the line of curaccuracy is there once and has the word, or is not
*     there;
*   - no line says "no such variable".
*
* The four counts are made by the caller, in the plot const, with a value
* that fails.
set >& acr_set.txt
set acl_f = -1
fopen acl_f acr_set.txt r
if $acl_f < 0
  echo "ERROR: $acc_what: the listing of set was not written to a file"
  quit 1
end
let const.acl_landed = 0
let const.acl_name = 0
let const.acl_word = 0
let const.acl_nosuch = 0
set acl_n = 1
while $acl_n >= 0
  set acl_ln = "none"
  fread acl_ln $acl_f acl_n
  if $acl_n >= 0
    set acl_p = -1
    strstr acl_p "_$acl_ln" " acrlanded"
    if $acl_p = 2
      let const.acl_landed = const.acl_landed + 1
    end
    set acl_p = -1
    strstr acl_p "_$acl_ln" " curaccuracy"
    if $acl_p = 2
      let const.acl_name = const.acl_name + 1
      set acl_p = -1
      strstr acl_p "_$acl_ln" "$acc_want"
      if $acl_p >= 0
        let const.acl_word = const.acl_word + 1
      end
    end
    set acl_p = -1
    strstr acl_p "_$acl_ln" "no such variable"
    if $acl_p >= 0
      let const.acl_nosuch = const.acl_nosuch + 1
    end
  end
end
fclose $acl_f
if not (abs(const.acl_landed - 1) < 0.5)
  echo "ERROR: $acc_what: the test is broken, the listing of set has $&const.acl_landed lines of acrlanded, the name that the raw file brings beside curaccuracy"
  quit 1
end
set acl_same = 99
strcmp acl_same "$acc_want" "none"
if $acl_same = 0
  if not (abs(const.acl_name) < 0.5)
    echo "ERROR: $acc_what: the listing of set has $&const.acl_name lines of curaccuracy, a name that is not defined"
    quit 1
  end
else
  if not (abs(const.acl_name - 1) < 0.5)
    echo "ERROR: $acc_what: the listing of set has $&const.acl_name lines of curaccuracy, not one"
    quit 1
  end
  if not (abs(const.acl_word - 1) < 0.5)
    echo "ERROR: $acc_what: the line of curaccuracy in the listing of set has not the word $acc_want"
    quit 1
  end
end
if not (abs(const.acl_nosuch) < 0.5)
  echo "ERROR: $acc_what: set without arguments says 'no such variable', $&const.acl_nosuch lines"
  quit 1
end
