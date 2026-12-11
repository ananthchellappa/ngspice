* MODULEFLAG_REACT_REF with react_ref_off == NULL: the file is refused
*
* A module with MODULEFLAG_REACT_REF has the member react_ref_off, an
* array with one entry for every node (src/osdi/osdi.h, "Reference of a
* stored quantity"). Without the flag the member is NULL. A module with
* the flag and a NULL member contradicts itself: the loader has nothing to
* read where the module says its references are. Such a file is not
* loaded, and the loader does not follow the pointer to find that out.
*
* idtref_null.osdi is idtref_hs.osdi with the flag set in the module_flags
* of leakyp, the module without a reset, whose member is NULL (README has
* the bytes). A file is loaded as a whole or not at all, so the model type
* that idtref-twin.cir asks for does not exist. idtref-load-null.expect
* holds the message, which names the module, the file and the member, and
* the one for the model type; the driver fails the test if either is
* missing.
*
* A loader that does not know the flag loads the file and runs the
* circuit.

set prompt = ""
set num_threads = 1
osdi idtref_null.osdi
source idtref-twin.cir
quit 0
