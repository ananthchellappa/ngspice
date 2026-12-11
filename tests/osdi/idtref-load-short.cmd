* MODULEFLAG_REACT_REF in a descriptor that is too short for react_ref_off:
* the file is refused
*
* A module with MODULEFLAG_REACT_REF says that its descriptor has the
* member react_ref_off, the references of its stored quantities
* (src/osdi/osdi.h, "Reference of a stored quantity"). The member is the
* last one of the descriptor and makes it 416 bytes long. A loader reads
* it only if the flag is set and the descriptor is long enough, so a
* module with the flag in a descriptor of 408 bytes contradicts itself:
* what lies behind its end is not its own, and without the references the
* loader would take its tolerances from the unknown again and say nothing.
* Such a file is not loaded.
*
* idtref_short.osdi is idtref_hs.osdi with the constant
* OSDI_DESCRIPTOR_SIZE overwritten from 416 to 408, and with
* OSDI_NUM_DESCRIPTORS overwritten from 6 to 1: the descriptors of the
* file are 416 bytes apart, so a loader that steps through them by 408
* bytes finds only the first one, leakyr, where it is (README has the
* bytes). idtref-load-short.expect holds the message, which names the
* module, the file and the member, and the one for the model type that
* does not exist; the driver fails the test if either is missing.
*
* A loader that does not know the flag loads the file and runs the
* circuit.

set prompt = ""
set num_threads = 1
osdi idtref_short.osdi
source idtref-late.cir
quit 0
