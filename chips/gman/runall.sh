#!/bin/bash
# usage: runall.sh chip
SF=/home/user/starfallexa-i/sfsim-iterate/scripts
C=${1:-gman.txt}
cd /home/user/starfallexa-i/chips/gman
for s in ../../scores/gman/*.json drive.json combo.json punch_wall.json stress.json; do
 ( echo "== $s"; python3 $SF/sfsim.py run $C -s $s --no-frames --no-story 2>&1 | grep -E "^(RESULT|ERROR|EXPECT|SCORE|CPU server|ENTITIES|WARN)" | head -8 ) > /tmp/claude-0/ra_$(basename $s).out &
done; wait
cat /tmp/claude-0/ra_*.out
