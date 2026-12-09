* a hidden-state model in a descriptor that cannot carry accept() is refused
*
* The OSDI 0.5 descriptor grew at its end: accept(), the transition() table
* and the $discontinuity slot came after jacobian_values. A model built
* before that stops short of them, and what lies past its end is not its
* own. quant_short.osdi is quant_hs.osdi with the constant
* OSDI_DESCRIPTOR_SIZE overwritten from 400 to 360, the size of that earlier
* layout, so the loader has to act on the size and not on what it could read.
*
* Such a module says that it keeps hidden state and gives the loader no way
* to rotate it. Run as if it had none it would give a wrong waveform and no
* message, so the file is not loaded at all, and the model type the netlist
* names does not exist. short-descriptor.expect holds the two messages; the
* driver fails the test if either is missing.

set prompt = ""
osdi quant_short.osdi
source quant-ramp.cir
quit 0
