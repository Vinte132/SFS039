-- Offline harness only. Insert the chip's exact send gate and interpolation code.
local mabs, mmin, mmax = math.abs, math.min, math.max
local function mclamp(x,a,b) return mmin(b,mmax(a,x)) end
local CNT, M_GROUND = {}, 0
local function run(fps,phase,loss,delay)
    local ST = {mode=0, vx=0,vy=0,vz=0}
    local net={getBytesLeft=function() return 10000 end}
    -- SEND_GATE
        return true
    end
    -- RECEIVER
    local queue, count, gap, last, wake, errorMax = {},0,0,nil,nil,0
    local first = 2+phase/100
    local stop = first+1
    local lost = false
    for frame=1,6*fps do
        local t=frame/fps
        local active=t>=first and t<stop
        ST.drive,ST.vx=active,active and 300 or 0
        if sendSnap(t) then
            count=count+1
            local drop=not lost and ((loss==1 and t>=first) or (loss==2 and t>=stop))
            if drop then lost=true else
                queue[#queue+1]={t=t,px=mclamp(t-first,0,1)*300,py=0,pz=0,
                  vx=ST.vx,vy=0,vz=0,yaw=0,aimY=0,aimP=0,charge=0}
            end
        end
        while queue[1] and queue[1].t+delay<=t do
            local packet=table.remove(queue,1)
            if last then gap=mmax(gap,t-last) end
            last=t
            local list=SNAP.list
            list[#list+1]=packet
            if #list>12 then table.remove(list,1) end
        end
        remoteUpdate(1/fps)
        if not wake and ST.px and ST.px>0 then wake=t-first end
        if t>=stop+delay+0.1 then errorMax=mmax(errorMax,mabs(ST.px-300)) end
    end
    local function ms(x) return math.floor(x*1000+0.5) end
    print(count,ms(gap),ms(assert(wake)),ms(errorMax))
end
for _,fps in ipairs({30,60,90,120}) do
    for phase=0,9 do
        for loss=0,2 do
            for _,delay in ipairs({0,0.08}) do run(fps,phase,loss,delay) end
        end
    end
end
