-- KGCM: tek oyunculu iki devlet - ikinci devlet secimi ve tur sirasi (deneme 14)
-- Kampanya haritasinda ikinci devlet henuz secilmediyse bir pencere cikar.
-- Secimden sonra tur sirasi su hale getirilir:
--   [1. devlet, ona yakin devletler..., 2. devlet, ona yakin devletler..., digerleri..., asiler]
-- Yakinlik: iki devletin sehirlerine olan en kisa mesafe (R kare icinde olanlar).
-- Secim olay sayaclarina yazilir (iki_p1, iki_p2, iki_g_<id>); Squirrel modulu bunlari okur.
-- Squirrel modulu her REORDER_EVERY turda iki_yeniden_sirala=1 yapar; o zaman sira yeniden kurulur.

local R = 60            -- yakinlik siniri (harita karesi)
local reported = {}
local lastOrderLog = ""

local function log(s) print("iki_devlet lua: " .. s) end

local function cs()
    local c = nil
    pcall(function() c = gameDataAll.get().campaignStruct end)
    if c == nil then pcall(function() c = M2TW.campaign end) end
    return c
end
local function getC(n)
    local v = 0
    pcall(function() v = M2TWEOP.getScriptCounter(n) or 0 end)
    if type(v) ~= "number" then v = 0 end
    return v
end
local function setC(n, v)
    local ok, e = pcall(function() M2TWEOP.setScriptCounter(n, v) end)
    if not ok then log("setScriptCounter " .. n .. " HATA " .. tostring(e)) end
end

local function factions(c)
    local list = {}
    local n = c.numberOfFactions or 0
    for i = 0, n - 1 do
        local f = nil
        pcall(function() f = c:getFactionByOrder(i) end)
        if f ~= nil then list[#list + 1] = f end
    end
    return list
end

local function setts(f)
    local pts = {}
    pcall(function()
        for i = 0, (f.settlementsNum or 0) - 1 do
            local s = f:getSettlement(i)
            if s ~= nil then pts[#pts + 1] = { s.xCoord, s.yCoord } end
        end
    end)
    return pts
end

local function minDist(a, b)
    local best = 1e9
    for _, p in ipairs(a) do
        for _, q in ipairs(b) do
            local dx, dy = p[1] - q[1], p[2] - q[2]
            local d = math.sqrt(dx * dx + dy * dy)
            if d < best then best = d end
        end
    end
    return best
end

local function playerFaction(c)
    local f = nil
    pcall(function() f = c:getPlayerFaction() end)
    if f == nil then
        pcall(function()
            local id = M2TWEOP.getLocalFactionID()
            for _, g in ipairs(factions(c)) do if g.factionID == id then f = g end end
        end)
    end
    return f
end

local dbg = { t = 0, last = "" }
local function why(s)
    dbg.t = dbg.t + 1
    if s ~= dbg.last then dbg.last = s; log("pencere yok: " .. s) end
end

local function applyOrder(c, p1, p2)
    local list = factions(c)
    local s1, s2 = setts(p1), setts(p2)
    local g1, g2, rest, slave = {}, {}, {}, nil
    for _, f in ipairs(list) do
        if f.factionID ~= p1.factionID and f.factionID ~= p2.factionID then
            if f.name == "slave" then slave = f
            else
                local sf = setts(f)
                local d1, d2 = minDist(sf, s1), minDist(sf, s2)
                if math.min(d1, d2) <= R then
                    if d1 <= d2 then g1[#g1 + 1] = f else g2[#g2 + 1] = f end
                else rest[#rest + 1] = f end
            end
        end
    end
    local want = { p1 }
    for _, f in ipairs(g1) do want[#want + 1] = f end
    want[#want + 1] = p2
    for _, f in ipairs(g2) do want[#want + 1] = f end
    for _, f in ipairs(rest) do want[#want + 1] = f end
    if slave then want[#want + 1] = slave end
    -- secmeli siralama: her pozisyona istenen devleti swap ile getir
    for i = 1, #want do
        local cur = factions(c)
        local here = cur[i]
        if here ~= nil and here.factionID ~= want[i].factionID then
            local ok, e = pcall(function() c:switchFactionOrder(here, want[i]) end)
            if not ok then log("switchFactionOrder HATA: " .. tostring(e)); break end
        end
    end
    -- sayaclar
    setC("iki_p1", p1.factionID + 1)
    setC("iki_p2", p2.factionID + 1)
    for _, f in ipairs(list) do setC("iki_g_" .. f.factionID, 0) end
    for _, f in ipairs(g1) do setC("iki_g_" .. f.factionID, 1) end
    setC("iki_g_ver", getC("iki_g_ver") + 1)
    local names = {}
    for _, f in ipairs(factions(c)) do names[#names + 1] = f.name end
    log("yeni sira: " .. table.concat(names, ", "))
    local gn1, gn2 = {}, {}
    for _, f in ipairs(g1) do gn1[#gn1 + 1] = f.name end
    for _, f in ipairs(g2) do gn2[#gn2 + 1] = f.name end
    log(p1.name .. " grubu: " .. table.concat(gn1, ", ") .. " | " .. p2.name .. " grubu: " .. table.concat(gn2, ", "))
end

function onPluginLoad()
    log("loaded (v1.0)")
end

function draw(pDevice)
    local ok, err = pcall(function()
        local c = cs()
        if c == nil then why("campaignStruct yok"); return end
        local nf = 0
        pcall(function() nf = c.numberOfFactions or 0 end)
        if nf == 0 then why("numberOfFactions=0"); return end
        if getC("iki_p2") > 0 then
            if getC("iki_yeniden_sirala") == 1 then
                setC("iki_yeniden_sirala", 0)
                local p1, p2 = nil, nil
                for _, f in ipairs(factions(c)) do
                    if f.factionID == getC("iki_p1") - 1 then p1 = f end
                    if f.factionID == getC("iki_p2") - 1 then p2 = f end
                end
                if p1 ~= nil and p2 ~= nil then log("sira yeniden kuruluyor"); applyOrder(c, p1, p2)
                else log("yeniden siralama: devlet bulunamadi") end
            end
            why("zaten secildi p2=" .. getC("iki_p2")); return
        end
        if getC("iki_kapali") > 0 then why("kapali"); return end
        local p1 = playerFaction(c)
        if p1 == nil then why("oyuncu devleti bulunamadi (" .. #factions(c) .. " devlet)"); return end
        ImGui.SetNextWindowPos(20, 140, ImGuiCond.FirstUseEver)
        local open, shouldDraw = ImGui.Begin("Ikinci devlet##kgcm", true, ImGuiWindowFlags.AlwaysAutoResize)
        if shouldDraw then
            ImGui.Text("1. devlet: " .. tostring(p1.name))
            ImGui.Text("Ikinci devleti sec:")
            for _, f in ipairs(factions(c)) do
                if f.factionID ~= p1.factionID and f.name ~= "slave" and (f.settlementsNum or 0) > 0 then
                    if ImGui.Button(f.name .. "##s" .. f.factionID, 180, 22) then
                        log("secildi: " .. f.name)
                        applyOrder(c, p1, f)
                    end
                end
            end
            ImGui.Text(" ")
            if ImGui.Button("Tek devlet oyna##kapali", 180, 22) then setC("iki_kapali", 1); log("tek devlet secildi") end
        end
        ImGui.End()
    end)
    if not ok and not reported.draw then
        reported.draw = true
        log("draw HATA: " .. tostring(err))
    end
end
