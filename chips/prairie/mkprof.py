# test copy: full mesh triangle budget + URL texture callbacks fired (sfsim never fires them)
import sys
s=open(sys.argv[1]).read().split('\n')
inj='''if CLIENT then local m0 = mesh; mesh = setmetatable({ trianglesLeftRender = function() return 1000000 end }, { __index = m0 }) end
if CLIENT then
    local hp0 = hasPermission; hasPermission = function(p, ...) if p == "material.urlcreate" then return true end return hp0(p, ...) end
    local m0 = material
    material = setmetatable({ create = function(sh)
        local m = m0.create(sh)
        local real = m.setTextureURL
        rawset(m, "setTextureURL", function(self, key, url, cb, done)
            real(self, key, url)
            timer.simple(0.5, function() if cb then cb(self, url, 2048, 2048, function() end) end if done then done(self, url) end end)
        end)
        return m
    end }, { __index = m0 })
end'''.split('\n')
open(sys.argv[2],'w').write('\n'.join(s[:3]+inj+s[3:]))
