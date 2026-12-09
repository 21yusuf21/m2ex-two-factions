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
        local open, shouldDraw = ImGui.Begin("Second faction##kgcm", true, ImGuiWindowFlags.AlwaysAutoResize)
        if shouldDraw then
            ImGui.Text("First faction: " .. tostring(p1.name))
            ImGui.Text("Choose the second faction:")
            for _, f in ipairs(factions(c)) do
                if f.factionID ~= p1.factionID and f.name ~= "slave" and (f.settlementsNum or 0) > 0 then
                    if ImGui.Button(f.name .. "##s" .. f.factionID, 180, 22) then
                        log("secildi: " .. f.name)
                        applyOrder(c, p1, f)
                    end
                end
            end
            ImGui.Text(" ")
            if ImGui.Button("Play a single faction##kapali", 180, 22) then setC("iki_kapali", 1); log("tek devlet secildi") end
        end
        ImGui.End()
    end)
    if not ok and not reported.draw then
        reported.draw = true
        log("draw HATA: " .. tostring(err))
    end
end

---------------------------------------------------------------------------------------------
-- KARA VEBA: dogudan batiya yayilir; her sehirde toplam 5 tur surer, sonra bir daha tutmaz.
---------------------------------------------------------------------------------------------
local VEBA_BASLA = 55      -- ilk dogu sehirlerinin hastalandigi tur
local VEBA_YAYILMA = 12    -- en dogudan en batiya kac turda ulasir
local VEBA_SURE = 5        -- her sehirde kac tur

local function allSettlements(c)
    local out = {}
    for _, f in ipairs(factions(c)) do
        pcall(function()
            for i = 0, (f.settlementsNum or 0) - 1 do
                local s = f:getSettlement(i)
                if s ~= nil then out[#out + 1] = s end
            end
        end)
    end
    return out
end

local function isPlagued(s)
    local v = nil
    pcall(function() v = s.plagued end)
    if v == nil then pcall(function() v = s.isPlagued end) end
    return v == true or (type(v) == "number" and v ~= 0)
end
local function setPlague(s, on)
    local ok = pcall(function() s.plagued = on and 1 or 0 end)
    if not ok then ok = pcall(function() s.plagued = on end) end
    if not ok then ok = pcall(function() s.isPlagued = on and 1 or 0 end) end
    return ok
end

local function vebaTur(c)
    local turn = c.turnNumber or 0
    if turn < VEBA_BASLA or turn > VEBA_BASLA + VEBA_YAYILMA + VEBA_SURE + 2 then return end
    if getC("veba_son_tur") == turn + 1 then return end      -- bu tur islendi
    setC("veba_son_tur", turn + 1)
    local list = allSettlements(c)
    if getC("veba_maxx") == 0 then
        local mx, mn = -1, 100000
        for _, s in ipairs(list) do
            if s.xCoord > mx then mx = s.xCoord end
            if s.xCoord < mn then mn = s.xCoord end
        end
        setC("veba_maxx", mx + 1); setC("veba_minx", mn + 1)
        log("veba basladi: x " .. mn .. " .. " .. mx .. ", " .. #list .. " sehir")
    end
    local mx, mn = getC("veba_maxx") - 1, getC("veba_minx") - 1
    local span = math.max(1, mx - mn)
    local yeni, biten = 0, 0
    for _, s in ipairs(list) do
        local key = "veba_" .. s.xCoord .. "_" .. s.yCoord
        local st = getC(key)
        local plan = VEBA_BASLA + math.floor((mx - s.xCoord) / span * VEBA_YAYILMA)
        if st == 0 then
            if turn >= plan or isPlagued(s) then
                if not isPlagued(s) then setPlague(s, true) end
                setC(key, 1); yeni = yeni + 1
            end
        elseif st > 0 then
            if st >= VEBA_SURE then setPlague(s, false); setC(key, -1); biten = biten + 1
            else setC(key, st + 1); if not isPlagued(s) then setPlague(s, true) end end
        elseif st < 0 and isPlagued(s) then
            setPlague(s, false)                               -- 5 turunu doldurmus: tekrar tutmaz
        end
    end
    if yeni > 0 or biten > 0 then log("veba tur " .. turn .. ": " .. yeni .. " yeni sehir, " .. biten .. " sehir kurtuldu") end
end

---------------------------------------------------------------------------------------------
-- SECKIN BIRIM SINIRI: her seckin birimden, devletin kalelerinin toplam carpani kadar egitilebilir.
-- castle = 1, fortress = 2, citadel = 3 (motte & bailey ve ahsap kale = 0). Tum devletler icin.
-- Sinir en az SECKIN_ALT (2). Sinir asilirsa yeni egitilen birim dagitilir ve parasi iade edilir. Eldeki birimlere dokunulmaz.
---------------------------------------------------------------------------------------------
local SECKIN = {}
local SECKIN_ALT = 2      -- kalesi az ya da hic olmayan devletler icin alt sinir
for _, n in ipairs({
    "Knights Templar", "Knights Hospitaller", "Teutonic Knights", "Knights of Santiago", "Ritterbruder",
    "Dismounted Ritterbruder", "Dismounted Templar", "Dismounted Hospitaller", "Dismounted Teutonic Knights",
    "Marshall of the Templars", "Marshall of the Hospitallers", "Templar Confrere Knights",
    "Varangian Guard", "Kataphractoi", "Janissary Heavy Inf", "Janissary Musketeers", "Quapukulu",
    "Khan's Guard", "Royal Mamluks", "Khassaki", "Tabardariyya", "Hashishim", "Swiss Guard",
    "Gothic Knights", "Dismounted Gothic Knights", "Lancers", "Polish Nobles", "Highland Nobles",
    "Huscarls", "Dismounted Huscarls", "Tsars Guard", "Conquistadores", "Spanish Dragoons", "Cossack Musketeers",
}) do SECKIN[n] = true end

local function kaleCarpani(f)
    local cap = 0
    pcall(function()
        for i = 0, (f.settlementsNum or 0) - 1 do
            local s = f:getSettlement(i)
            local castle = false
            pcall(function() castle = (s.isCastle == true or s.isCastle == 1) end)
            if castle then
                local lv = s.level or 0                 -- 0 motte, 1 ahsap, 2 castle, 3 fortress, 4 citadel
                if lv >= 2 then cap = cap + (lv - 1) end
            end
        end
    end)
    return cap
end

local function birimSay(f, tip)
    local n = 0
    pcall(function()
        for i = 0, (f.stacksNum or 0) - 1 do
            local st = f:getStack(i)
            if st ~= nil then
                for j = 0, (st.numOfUnits or 0) - 1 do
                    local u = st:getUnit(j)
                    if u ~= nil and u.eduEntry ~= nil and u.eduEntry.eduType == tip then n = n + 1 end
                end
            end
        end
    end)
    return n
end

local egitimLog = false
function onUnitTrained(eventData)
    local ok, err = pcall(function()
        local u = eventData.unit
        if u == nil then if not egitimLog then egitimLog = true; log("onUnitTrained: eventData.unit yok") end; return end
        local tip = u.eduEntry.eduType
        if not SECKIN[tip] then return end
        local f = eventData.faction
        if f == nil then pcall(function() f = u.army.faction end) end
        if f == nil then pcall(function() f = eventData.settlement.faction end) end
        if f == nil then log("seckin birim: devlet bulunamadi (" .. tip .. ")"); return end
        local cap, n = math.max(SECKIN_ALT, kaleCarpani(f)), birimSay(f, tip)
        if n > cap then
            local cost = 0
            pcall(function() cost = u.eduEntry.recruitCost end)
            pcall(function() f.money = f.money + cost end)
            u:kill()
            log("seckin sinir: " .. f.name .. " " .. tip .. " " .. n .. "/" .. cap .. " -> dagitildi, " .. cost .. " iade")
        end
    end)
    if not ok then log("onUnitTrained HATA: " .. tostring(err)) end
end

-- draw() icinden turda bir veba kontrolu
local _draw = draw
function draw(pDevice)
    local ok, e = pcall(function() local c = cs(); if c ~= nil and (c.numberOfFactions or 0) > 0 then vebaTur(c) end end)
    if not ok and not reported.veba then reported.veba = true; log("veba HATA: " .. tostring(e)) end
    _draw(pDevice)
end

---------------------------------------------------------------------------------------------
-- KALEDEN KOYE (oyuncu butonu). Asil isi script/modules/kale_koy.nut yapar.
-- Kendi kalendeki orduyu sec: kale KK_SURE turdur ayaktaysa "Koye donustur" butonu cikar.
---------------------------------------------------------------------------------------------
local KK_SURE = 10
local KK_BEDEL = 5000
local function kkSecili()
    local ch = nil
    pcall(function() ch = M2TW.selectionInfo.selectedCharacter end)
    if ch == nil then pcall(function() ch = M2TW.uiCardManager.selectedCharacter end) end
    return ch
end
local kkSon = ""
local function kkKonum()
    -- once secili kale (kaleye tiklaninca), yoksa secili karakter
    local k = nil
    pcall(function() k = M2TW.uiCardManager.selectedFort end)
    if k == nil then pcall(function() k = M2TW.selectionInfo.selectedFort end) end
    if k ~= nil then
        local x, y = nil, nil
        pcall(function() x = k.xCoord; y = k.yCoord end)
        if x == nil then pcall(function() x = k.x; y = k.y end) end
        local fid = nil
        pcall(function() fid = k.faction.factionID end)
        if fid == nil then pcall(function() fid = k.ownerFaction.factionID end) end
        if x ~= nil then return x, y, "kale", fid end
    end
    local ch = kkSecili()
    if ch ~= nil then
        local x, y = nil, nil
        pcall(function() x = ch.xCoord; y = ch.yCoord end)
        local fid = nil
        pcall(function() fid = ch.faction.factionID end)
        if fid == nil then pcall(function() fid = ch.armyLeaded.faction.factionID end) end
        if x ~= nil then return x, y, "karakter", fid end
    end
    return nil
end
local function kkPencere(c)
    local x, y, ne, kfid = kkKonum()
    if x == nil then return end
    local v = getC("kk_" .. x .. "_" .. y)
    local sahip = getC("kko_" .. x .. "_" .. y)
    if sahip == 0 and kfid ~= nil then sahip = kfid + 1 end
    local yerel = playerFaction(c)
    local sec = ne .. " " .. x .. "," .. y .. " kk=" .. v .. " sahip=" .. sahip .. " yerel=" .. tostring(yerel and yerel.factionID)
    if sec ~= kkSon then kkSon = sec; log("kale_koy secim: " .. sec) end
    if v == 0 or yerel == nil or sahip ~= yerel.factionID + 1 then return end
    local f = yerel
    local yas = getC("kk_tur") - (v - 1)
    ImGui.SetNextWindowPos(20, 300, ImGuiCond.FirstUseEver)
    local open, shouldDraw = ImGui.Begin("Fort##kgcmkk", true, ImGuiWindowFlags.AlwaysAutoResize)
    if shouldDraw then
        if getC("kkh_" .. x .. "_" .. y) == 1 then
            ImGui.Text("No valid castle site near this fort.")
        elseif yas >= KK_SURE then
            ImGui.Text("This fort has stood for " .. yas .. " turns.")
            ImGui.Text("Cost: " .. KK_BEDEL .. " florins")
            local para = 0
            pcall(function() para = f.money end)
            if para >= KK_BEDEL then
                if ImGui.Button("Convert to castle##kk", 180, 22) then
                    setC("kk_istek_x", x + 1); setC("kk_istek_y", y + 1)
                    log("kale_koy istek: " .. x .. "," .. y)
                end
            else
                ImGui.Text("Not enough florins.")
            end
        else
            ImGui.Text("Can become a castle in " .. (KK_SURE - yas) .. " turn(s).")
        end
    end
    ImGui.End()
end
local _draw3 = draw
function draw(pDevice)
    _draw3(pDevice)
    local ok, e = pcall(function()
        local c = cs()
        if c == nil or (c.numberOfFactions or 0) == 0 then return end
        kkPencere(c)
    end)
    if not ok and not reported.kk then reported.kk = true; log("kale_koy HATA: " .. tostring(e)) end
end
