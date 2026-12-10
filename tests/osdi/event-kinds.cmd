* an event function the loader does not schedule is not ignored
*
* The compiled module leaves the scheduling of its events to the simulator:
* it runs the statement of an event when the simulator says the event
* occurs, and never on its own account. A simulator that loads a module
* whose events it does not schedule therefore runs it with every such
* statement dead, and says nothing.
*
* The loader schedules cross() and timer(). evkinds_hs.osdi has one module
* that waits for above() and one that waits for absdelta(). The file is not
* loaded, each module is named with its reason, and the model types the
* netlist asks for do not exist. event-kinds.expect holds the messages; the
* driver fails the test if one is missing.

set prompt = ""
osdi evkinds_hs.osdi
source evkinds.cir
quit 0
