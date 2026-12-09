* a model compiled without hidden state is not touched by any of this
*
* quant_compact.osdi is quant.va compiled the default way, where transition()
* returns its input. The descriptor has the same layout as quant_hs.osdi and
* an accept() of its own, so this is the path that tells "the module has no
* hidden state" from "the descriptor is too short to say". The output is the
* input level: it steps with the input, and tr = 1 ns is not seen.
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
osdi quant_compact.osdi
source quant-ramp.cir
tran 5p 16n

let r50 = -1
meas tran r50 when v(out)=0.5 rise=1
if abs(r50 - 2.0005e-9) > 0.6e-12
  echo "ERROR: v(out) passes 0.5 V at $&r50, expected with the input, 2.0005 ns"
  quit 1
end
meas tran a find v(out) at=2.1n
if abs(a - 1) > 1e-9
  echo "ERROR: v(out) at 2.1 ns is $&a, expected 1: there is no ramp without hidden state"
  quit 1
end
meas tran a find v(out) at=8.1n
if abs(a) > 1e-9
  echo "ERROR: v(out) at 8.1 ns is $&a, expected 0"
  quit 1
end

echo "INFO: without hidden state transition() passes its input through"
quit 0
