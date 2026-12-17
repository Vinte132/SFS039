    -- v28.2 COLLECTOR, server half: "!gman prof [seconds | off]" starts it on the owner's game and samples this
    -- chip's server load 10 times a second for the same time, then sends the result (see "gm_profs" for the order).
    local PROFS = { on = false }
    function PROFS.start(sec)
        PROFS.on, PROFS.n, PROFS.sum, PROFS.tsum, PROFS.peak, PROFS.endT = sec > 0, 0, 0, 0, 0, curtime() + sec
        timer.remove("gm_profs")
        netRel(60, function() if alive(OWNER) and netOpen("gm_prof") then net.writeUInt(sec, 9) net.send(OWNER) end end)
        if sec <= 0 then return end
        timer.create("gm_profs", 0.1, 0, GMAN_GUARD("collector", function()
            local mx = cpuMax()
            local l = cpuAverage() / mx
            PROFS.n, PROFS.sum, PROFS.tsum = PROFS.n + 1, PROFS.sum + l, PROFS.tsum + cpuTotalAverage() / mx
            if l > PROFS.peak then PROFS.peak = l end
            if curtime() < PROFS.endT then return end
            timer.remove("gm_profs")
            PROFS.on = false
            local n, mean, tmean, peak = PROFS.n, PROFS.sum / PROFS.n, PROFS.tsum / PROFS.n, PROFS.peak
            netRel(80, function()
                if alive(OWNER) and netOpen("gm_profs") then
                    net.writeFloat(mx * 1e6) net.writeFloat(mean) net.writeFloat(peak) net.writeFloat(tmean) net.writeUInt(mmin(n, 65535), 16)
                    net.writeUInt(mmin(NETQ.skip, 65535), 16) net.writeUInt(mmin(NETQ.drop, 65535), 16)
                    net.send(OWNER)
                end
            end)
        end))
    end
