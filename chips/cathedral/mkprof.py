# builds prof_<name>.txt: the chip + a full mesh triangle budget, so the scene draw path runs in sfsim
import sys
s=open(sys.argv[1]).read().split('\n')
inj=['if CLIENT then local m0 = mesh; mesh = setmetatable({ trianglesLeftRender = function() return 1000000 end }, { __index = m0 }) end']
open(sys.argv[2],'w').write('\n'.join(s[:3]+inj+s[3:]))
