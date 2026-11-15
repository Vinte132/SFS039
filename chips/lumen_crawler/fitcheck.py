# every cabin prop's 8 box corners (body frame) against the hologram shell (union of the two eggs)
import math, json, re
M = json.load(open("titan_idle.json"))["models"]
FL, CE = -40, 46
def basis(f, u):
    f = norm(f); d = sum(a*b for a, b in zip(f, u)); u = norm([u[i]-f[i]*d for i in range(3)])
    l = [u[1]*f[2]-u[2]*f[1], u[2]*f[0]-u[0]*f[2], u[0]*f[1]-u[1]*f[0]]
    return f, l, u
def norm(v): l = math.sqrt(sum(a*a for a in v)); return [a/l for a in v]
P = "models/hunter/plates/"
S = [("floor",P+"plate3x5.mdl",(0,0,FL-1.75),(0,1,0),(0,0,1)),("ceil",P+"plate2x5.mdl",(0,0,CE+1.75),(0,1,0),(0,0,1)),
("wallL",P+"plate2x5.mdl",(0,60,3),(0,-.2588,.9659),(0,-.9659,-.2588)),("wallR",P+"plate2x5.mdl",(0,-60,3),(0,.2588,.9659),(0,.9659,-.2588)),
("front",P+"plate2x3.mdl",(120.5,0,3),(0,0,1),(-1,0,0)),("rearL",P+"plate1x2.mdl",(-120.5,47.7,3),(0,1,0),(1,0,0)),("rearR",P+"plate1x2.mdl",(-120.5,-47.7,3),(0,1,0),(1,0,0)),
("hatch",P+"plate1x2.mdl",(-121.5,0,FL+47.7),(0,1,0),(1,0,0)),
("postL",P+"plate05x2.mdl",(60,52,3),(0,1,0),(1,0,0)),("postR",P+"plate05x2.mdl",(60,-52,3),(0,1,0),(1,0,0)),
("bulkL",P+"plate1x2.mdl",(-40,44,3),(0,1,0),(1,0,0)),("bulkR",P+"plate1x2.mdl",(-40,-44,3),(0,1,0),(1,0,0)),("door",P+"plate1x2.mdl",(-43,0,3),(0,1,0),(1,0,0)),
("stripL",P+"plate025x5.mdl",(0,40,CE-2),(0,1,0),(0,0,1)),("seatP","models/nova/airboat_seat.mdl",(82,26,FL+.8),(0,-1,0),(0,0,1)),
("console","models/props_combine/combine_intmonitor001.mdl",(111,0,FL),(-1,0,0),(0,0,1)),("monL","models/props_lab/monitor01a.mdl",(98,50,8),(-.5,-.87,0),(0,0,1)),
("couchL","models/props_interiors/furniture_couch01a.mdl",(10,42,FL+21.6),(0,-1,0),(0,0,1)),("pseat","models/nova/airboat_seat.mdl",(26,38,FL+8),(-1,0,0),(0,0,1)),
("pbox2","models/props_lab/powerbox01a.mdl",(-96,44,FL+25.5),(0,-1,0),(0,0,1)),("table","models/props_c17/furnituretable001a.mdl",(-78,-46,FL+18.2),(0,1,0),(0,0,1)),
("mon2","models/props_lab/monitor01a.mdl",(-84,-50,FL+50.1),(0,1,0),(0,0,1))]
def shell(x, y, z):
    a = (x/208)**2 + (y/120)**2 + (z/93)**2
    b = ((x+110.2)/171.4)**2 + (y/108.75)**2 + ((z-6.9)/86.1)**2
    return min(a, b)
for name, m, p, f, u in S:
    mn, mx = M[m]["mins"], M[m]["maxs"]
    F, L, U = basis(f, u)
    worst = 0; wc = None
    for cx in (mn[0], mx[0]):
        for cy in (mn[1], mx[1]):
            for cz in (mn[2], mx[2]):
                w = [p[i] + F[i]*cx + L[i]*cy + U[i]*cz for i in range(3)]
                v = shell(*w)
                if v > worst: worst, wc = v, w
    print(f"{name:8s} worst {worst:.2f} {'OUT' if worst > 1 else 'ok '} at ({wc[0]:.0f},{wc[1]:.0f},{wc[2]:.0f})")
