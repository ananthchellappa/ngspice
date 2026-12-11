* An entry of react_ref_off that points outside the instance data: the
* file is refused
*
* An entry of react_ref_off is the offset of a double in the instance data
* of the module, or UINT32_MAX (src/osdi/osdi.h, "Reference of a stored
* quantity"). The loader reads that double in every evaluation, so an
* entry whose double does not lie inside the instance data, offset + 8 >
* instance_size, would have it read what belongs to something else. Such
* a file is not loaded.
*
* idtref_outside.osdi is idtref_hs.osdi with the entry of the unknown of
* leakyr overwritten from 176 to 228 (README has the bytes). The instance
* data of leakyr are 232 bytes long: the entry itself is inside, and the
* last four bytes of its double are not, so a loader that compares the
* offset alone with the size lets it pass. idtref-load-outside.expect
* holds the message, which names the module, the file, the member and the
* instance data, and the one for the model type that does not exist; the
* driver fails the test if either is missing.
*
* A loader that does not know the member loads the file and runs the
* circuit.

set prompt = ""
set num_threads = 1
osdi idtref_outside.osdi
source idtref-late.cir
quit 0
