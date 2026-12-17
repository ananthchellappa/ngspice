* limit-words.cmd: the commands of limit-words.cli, which says what they
* are for.
set prompt = ""
set num_threads=1
source tran-temp-tc.cir
set w1 = ( uic )
set w2 = ( $w1 $w1 )
set w4 = ( $w2 $w2 )
set w8 = ( $w4 $w4 )
set w16 = ( $w8 $w8 )
set w32 = ( $w16 $w16 )
set w64 = ( $w32 $w32 )
set w128 = ( $w64 $w64 )
set w256 = ( $w128 $w128 )
set w512 = ( $w256 $w256 )
* 1000 words: 512 + 256 + 128 + 64 + 32 + 8
ac $w512 $w256 $w128 $w64 $w32 $w8
* 1001 words
ac $w512 $w256 $w128 $w64 $w32 $w8 $w1
* 1003 words
tran 1u 20u $w512 $w256 $w128 $w64 $w32 $w8 $w1
echo "limwords plot behind tran: $curplot"
echo "limwords status behind tran: $sim_status"
quit 0
