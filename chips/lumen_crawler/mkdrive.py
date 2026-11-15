# test copy: the owner counts as seated (sfsim has no enterVehicle)
import sys
src, dst = sys.argv[1], sys.argv[2]
s = open(src).read()
for a, b in [("local DRIVE = false                 -- the owner is in the seat (everyone knows)", "local DRIVE = IS_OWNER"),
             ("    DRIVE = d\nend)", "    DRIVE = d or IS_OWNER\nend)"),
             ("net.receive(\"mech_drive\", function() DRIVE = net.readBool() end)", "net.receive(\"mech_drive\", function() DRIVE = net.readBool() or IS_OWNER end)")]:
    assert s.count(a) == 1, a
    s = s.replace(a, b)
open(dst, "w").write(s)
