* .options defas sets the default source area and leaves defad alone
*
* CKTsetOpt() (src/spicelib/analysis/cktsopt.c) stored a defas that was
* given into the field of defad. A deck with ".options defas=3p" ran every
* MOS device that has no AS at a source area of 0, and every one that has
* no AD at a drain area of 3p.
*
* A level 1 transistor without AS and AD takes both from the defaults.
* Three circuits: both options given, defas alone, defad alone. Each
* number that a check reads is seeded with a value that fails, in the plot
* of the operating point, so an area that cannot be read fails the check.
*
* It fails on a ngspice with the slip at the first check: "both given: the
* source area is not defas".

set prompt = ""
set num_threads = 1

* --- both given
circbyline default areas: defad and defas
circbyline .model nm nmos level=1
circbyline m1 d g 0 0 nm w=1u l=1u
circbyline vd d 0 1
circbyline vg g 0 1
circbyline .options defad=1e-12 defas=2e-12
circbyline .end
op
let as1 = -1
let ad1 = -1
let as1 = @m1[as]
let ad1 = @m1[ad]
if not (abs(as1 - 2e-12) < 1e-18)
  echo "ERROR: both given: the source area is not defas"
  quit 1
end
if not (abs(ad1 - 1e-12) < 1e-18)
  echo "ERROR: both given: the drain area is not defad"
  quit 1
end

* --- defas alone: the drain area stays at its default of 0
circbyline default areas: defas alone
circbyline .model nm nmos level=1
circbyline m1 d g 0 0 nm w=1u l=1u
circbyline vd d 0 1
circbyline vg g 0 1
circbyline .options defas=3e-12
circbyline .end
op
let as2 = -1
let ad2 = -1
let as2 = @m1[as]
let ad2 = @m1[ad]
if not (abs(as2 - 3e-12) < 1e-18)
  echo "ERROR: defas alone: the source area is not defas"
  quit 1
end
if not (abs(ad2) < 1e-18)
  echo "ERROR: defas alone: the drain area is not 0"
  quit 1
end

* --- defad alone: the source area stays at its default of 0
circbyline default areas: defad alone
circbyline .model nm nmos level=1
circbyline m1 d g 0 0 nm w=1u l=1u
circbyline vd d 0 1
circbyline vg g 0 1
circbyline .options defad=4e-12
circbyline .end
op
let as3 = -1
let ad3 = -1
let as3 = @m1[as]
let ad3 = @m1[ad]
if not (abs(ad3 - 4e-12) < 1e-18)
  echo "ERROR: defad alone: the drain area is not defad"
  quit 1
end
if not (abs(as3) < 1e-18)
  echo "ERROR: defad alone: the source area is not 0"
  quit 1
end

echo "INFO: defas is the default source area and defad the default drain area"
quit 0
