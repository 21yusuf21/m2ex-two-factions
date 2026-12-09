// KGCM - kaleden koye: haritada kurulan bir kale SURE tur dolu tutulursa yerlesik bir koye donusturulebilir.
// Oyuncu: Lua tarafindaki "Koye donustur" butonu istegi sayaca yazar (kk_istek_x / kk_istek_y), burasi uygular.
// AI: her tur, 10 turu dolmus ve en yakin yerlesimden en az AI_UZAK kare uzak kaleleri kendisi donusturur.
// Sayaclar: kk_<x>_<y> = kalenin ilk goruldugu tur + 1, kk_tur = guncel tur.

local SURE = 10          // kac tur sonra donusturulebilir
local BEDEL = 5000       // donusum bedeli (florin), AI icin de
local AI_UZAK = 8        // AI icin: en yakin yerlesime en az bu kadar kare
local AI_TUR_BASINA = 1
local ISIM_SAYISI = 100
local KOY_NUFUS = 400     // yeni yerlesimin baslangic nufusu
local KALE_TURU = true    // true: en dusuk seviye kale (motte & bailey), false: koy
local KOY_YOLU = false    // koy yolu denemesi: zemin degisiyor ama haritada yol cizilmiyor, kapali

local state = { ticks = 0, probed = false, known = {}, lastTurn = -1, lastCount = -1, job = null, refort = null }

local function log(s) { println("kale_koy: " + s) }
local function iabs(v) { return v < 0 ? -v : v }
local function camp() {
    try { local c = ::Campaign.current(); if (c != null && c.isOpen) return c } catch (e) {}
    return null
}
local function getC(n) { local v = null; try { v = ::game.eventCounter(n) } catch (e) {}; return (v == null) ? 0 : v }
local function setC(n, v) { try { ::game.setEventCounter(n, v) } catch (e) { log("setC EXC " + e) } }

local function fx(o) { try { return o.x } catch (e) {} try { return o.tileX } catch (e) {} return null }
local function fy(o) { try { return o.y } catch (e) {} try { return o.tileY } catch (e) {} return null }

local function factionList(c) {
    local out = []
    local n = 0
    try { n = c.factionCount } catch (e) { n = 40 }
    for (local i = 0; i < n + 2 && i < 64; i++) {
        local f = null
        try { f = c.factionById(i) } catch (e) {}
        if (f != null) out.append(f)
    }
    return out
}
local function fname(f) { try { return f.name } catch (e) {} return "?" }
local function forts(f) {
    local out = []
    local n = 0
    try { n = f.fortCount } catch (e) { return out }
    for (local i = 0; i < n; i++) { try { local k = f.fort(i); if (k != null) out.append(k) } catch (e) {} }
    return out
}

// API'nin belgelerini bir kez gunluge yaz (dogrulama icin)
local function probe(c) {
    if (state.probed) return
    state.probed = true
    local fl = factionList(c)
    if (fl.len() == 0) return
    local f = fl[0]
    foreach (nm in ["foundSettlement", "deleteFort", "createFort"]) {
        try {
            local fn = f[nm]
            local inf = fn.getfuncinfos()
            local s = nm + ":"
            foreach (k, v in inf) {
                if (typeof v == "array") { s += " " + k + "=["; foreach (p in v) s += p + ","; s += "]" }
                else s += " " + k + "=" + v
            }
            log("api " + s)
        } catch (e) { log("api " + nm + " okunamadi: " + e) }
    }
}

local function minSettlementDist(c, x, y) {
    local best = 9999
    foreach (f in factionList(c)) {
        local n = 0
        try { n = f.settlementCount } catch (e) {}
        for (local i = 0; i < n; i++) {
            try {
                local s = f.settlement(i)
                local d = iabs(fx(s) - x); local d2 = iabs(fy(s) - y)
                if (d2 > d) d = d2
                if (d < best) best = d
            } catch (e) {}
        }
    }
    return best
}

local function money(f) { try { return f.money } catch (e) {} try { return f.treasury } catch (e) {} return 0 }
local function setMoney(f, v) {
    try { f.money = v; return } catch (e) {}
    try { f.treasury = v; return } catch (e) { log("para yazilamadi: " + e) }
}

// kaledeki garnizonun komutanini bul (birkac olasi alan adi)
local function fortGeneral(k) {
    local g = null
    try { g = k.governor } catch (e) {}
    if (g != null) return g
    local arm = null
    foreach (nm in ["army", "garrison"]) {
        if (arm != null) break
        try { arm = k[nm] } catch (e) {}
    }
    if (arm == null) return null
    foreach (nm in ["general", "leader", "commander", "character"]) {
        try { g = arm[nm] } catch (e) {}
        if (g != null) return g
    }
    log("garnizon bulundu ama komutani okunamadi")
    return null
}

local DIRS = [[1,0],[-1,0],[0,1],[0,-1],[1,1],[-1,-1],[1,-1],[-1,1]]

// asil donusum: garnizonu disari al, kaleyi sil, koy kur, orduyu iceri sok
// butun devletlerin yerlesimlerini gezip kgcm_village_N adlilari bul: { N = settlement }
local isimLog = false
local function setName(st) {
    foreach (nm in ["name", "internalName", "label", "settlementName"]) {
        local v = null
        try { v = st[nm] } catch (e) {}
        if (typeof v == "string" && v.len() > 0) return v
    }
    return ""
}
local function koyListesi() {
    local out = {}
    local c = camp()
    if (c == null) return out
    local ornek = ""
    foreach (f in factionList(c)) {
        local n = 0
        try { n = f.settlementCount } catch (e) {}
        for (local i = 0; i < n; i++) {
            local st = null
            try { st = f.settlement(i) } catch (e) {}
            if (st == null) continue
            local nm = setName(st)
            if (ornek.len() < 200) ornek += nm + ","
            local num = 0
            if (nm.len() > 13 && nm.slice(0, 13) == "kgcm_village_") {
                try { num = nm.slice(13).tointeger() } catch (e) {}
            }
            local minor = false
            try { minor = st.isMinorSettlement ? true : false } catch (e) {}
            // adi oyunda degistirilmis koyler de ikincil yerlesim olarak taninir
            if (num <= 0 && minor) num = 1000 + fx(st) * 1000 + fy(st)
            if (num > 0) out[num] <- st
        }
    }
    if (!isimLog) { isimLog = true; log("ornek yerlesim adlari: " + ornek) }
    return out
}
// kalenin cevresinde koy kurulabilecek kareler (yakindan uzaga). Kalenin kendi karesi de aday.
local function tileAt(x, y) { try { return ::stratMap.tile(x, y) } catch (e) {} return null }
local function tb(t, nm) { try { return t[nm] ? true : false } catch (e) {} return false }
local function siteOk(x, y, fortX, fortY) {
    local t = tileAt(x, y)
    if (t == null) return false
    if (!tb(t, "isLand") || tb(t, "isBorder") || tb(t, "isImpassable") || tb(t, "hasRiver") || tb(t, "hasCliff") || tb(t, "hasVolcano")) return false
    if (tb(t, "hasSettlement")) return false
    if (tb(t, "hasFort") && !(x == fortX && y == fortY)) return false
    local g = ""
    try { g = t.groundTypeName } catch (e) {}
    local dense = false
    try { dense = (g != null && g.tolower().indexof("dense") != null) } catch (e) {}
    if (dense) return false
    for (local dx = -1; dx <= 1; dx++) for (local dy = -1; dy <= 1; dy++) {
        if (dx == 0 && dy == 0) continue
        local n = tileAt(x + dx, y + dy)
        if (n == null) continue
        if (tb(n, "hasSettlement")) return false
        if (tb(n, "hasFort") && !(x + dx == fortX && y + dy == fortY)) return false
    }
    return true
}
local function candidates(x, y) {
    local out = []
    for (local r = 0; r <= 3; r++) {
        for (local dx = -r; dx <= r; dx++) for (local dy = -r; dy <= r; dy++) {
            if (iabs(dx) != r && iabs(dy) != r) continue
            if (siteOk(x + dx, y + dy, x, y)) out.append([x + dx, y + dy])
        }
    }
    return out
}

// donusum iki asamali: once garnizon disari (motor bunu bir sonraki karelerde isler), sonra kale silinip koy kurulur
local function convert(c, f, k) {
    if (state.job != null) { log("bir donusum zaten suruyor"); return false }
    local x = fx(k), y = fy(k)
    if (x == null || y == null) { log("kale konumu okunamadi"); return false }
    if (money(f) < BEDEL) { log(fname(f) + " " + x + "," + y + ": para yetmiyor"); return false }
    local cand = candidates(x, y)
    if (cand.len() == 0) {
        log(fname(f) + " " + x + "," + y + ": cevrede koy kurulacak uygun kare yok")
        setC("kkh_" + x + "_" + y, 1)
        return false
    }
    log(fname(f) + " " + x + "," + y + ": " + cand.len() + " aday kare, ilki " + cand[0][0] + "," + cand[0][1])
    // kalede duran butun karakterler (komutan, ikinci ordular, ajanlar)
    local inside = []
    local gen = fortGeneral(k)
    if (gen != null && typeof gen == "string") { log("komutan alani yazi dondurdu: " + gen); gen = null }
    if (gen != null && fx(gen) != x) gen = null
    if (gen != null) inside.append(gen)
    local n = 0
    try { n = f.characterCount } catch (e) {}
    for (local i = 0; i < n; i++) {
        local ch = null
        try { ch = f.character(i) } catch (e) {}
        if (ch == null || ch == gen) continue
        if (fx(ch) == x && fy(ch) == y) inside.append(ch)
    }
    log(fname(f) + " " + x + "," + y + ": kalede " + inside.len() + " karakter")
    if (inside.len() == 0) log("kalede kimse yok, dogrudan siliniyor")
    local moved = []
    foreach (ch in inside) {
        local ok = false
        foreach (d in DIRS) {
            try { ok = ch.relocate(x + d[0], y + d[1]) } catch (e) { log("relocate EXC " + e) }
            if (ok) { log("disari: " + (x + d[0]) + "," + (y + d[1])); break }
        }
        if (ok) moved.append(ch)
        else log("bir karakter disari cikarilamadi")
    }
    // kale secili/isaretli kalirsa silinince arayuz cokuyor: once secimi baska bir seye al
    local sel = false
    local insan = 0
    try { insan = f.isPlayerControlled } catch (e) {}
    if (insan == 0) sel = true   // AI kalesi: oyuncu onu secmis olamaz
    foreach (ch in moved) { if (sel) break; try { local r = ch.select(); sel = (r == null) ? true : r } catch (e) {} }
    if (!sel) { try { local r = f.capital.select(); sel = (r == null) ? true : r } catch (e) {} }
    if (!sel) {
        local n2 = 0
        try { n2 = f.settlementCount } catch (e) {}
        for (local i = 0; i < n2 && !sel; i++) { try { local r = f.settlement(i).select(); sel = (r == null) ? true : r } catch (e) {} }
    }
    log("secim degisti: " + sel)
    if (!sel) {
        log(fname(f) + " " + x + "," + y + ": secim degistirilemedi, guvenlik icin iptal")
        foreach (ch in moved) { try { ch.relocate(x, y) } catch (e) {} }
        return false
    }
    state.job = { f = f, x = x, y = y, gen = gen, moved = moved, tries = 0, cand = cand, wait = 2 }
    return true
}

local function finishJob(c) {
    local j = state.job
    if (j.wait > 0) { j.wait--; return }
    j.tries++
    local f = j.f, x = j.x, y = j.y, gen = j.gen
    local k = null
    foreach (kk in forts(f)) if (fx(kk) == x && fy(kk) == y) k = kk
    if (j.tries == 1) {
        local gn = fortGeneral(k == null ? {} : k)
        log("2. asama: kalede hala komutan " + (gn == null ? "yok" : ("var " + fx(gn) + "," + fy(gn))))
    }
    local del = false
    if (k == null) { del = true; log("kale bos kalinca oyun tarafindan kaldirildi") }
    else { try { del = f.deleteFort(k) } catch (e) { log("deleteFort EXC " + e) } }
    if (!del) {
        if (j.tries < 8) return
        log(fname(f) + " " + x + "," + y + ": kale silinemedi, iptal")
        foreach (ch in j.moved) { try { ch.relocate(x, y) } catch (e) {} }
        state.job = null
        return
    }
    state.job = null
    local mevcut = koyListesi()
    local idx = getC("kk_isim") + 1
    while (idx <= ISIM_SAYISI) {
        if (!(idx in mevcut)) break
        idx++
    }
    if (idx > ISIM_SAYISI) { log("koy isimleri bitti"); state.refort = { f = f, x = x, y = y, moved = j.moved, wait = 3 }; return }
    local name = "kgcm_village_" + idx
    local s = null, sx = null, sy = null
    foreach (cc in j.cand) {
        foreach (sec in [true, false]) {
            try { s = f.foundSettlement(cc[0], cc[1], name, 0, KALE_TURU, sec) } catch (e) { log("foundSettlement EXC " + e) }
            if (s != null) break
        }
        if (s != null) { sx = cc[0]; sy = cc[1]; break }
    }
    if (s == null) {
        // kaleyi ayni karede hemen geri kurmak oyunu cokertti; bir sonraki taramada kur
        log(fname(f) + " " + x + "," + y + ": koy kurulamadi, kale sonra geri kurulacak")
        state.refort = { f = f, x = x, y = y, moved = j.moved, wait = 3 }
        setC("kkh_" + x + "_" + y, 1)
        return
    }
    foreach (ch in j.moved) {
        local ok = false
        try { ok = ch.relocate(sx, sy) } catch (e) {}
        if (!ok) { try { ok = ch.moveTo(sx, sy) } catch (e) {} }
        log("koye giriyor: " + ok)
    }
    setC("kk_isim", idx)
    local popOk = false
    try { s.population = KOY_NUFUS; popOk = true } catch (e) {}
    if (!popOk) { try { s.populationSize = KOY_NUFUS; popOk = true } catch (e) { log("nufus yazilamadi: " + e) } }
    try { s.select() } catch (e) {}
    setMoney(f, money(f) - BEDEL)
    setC("kk_" + x + "_" + y, 0)
    log(fname(f) + " " + x + "," + y + ": kale yerlesime donusturuldu (kale=" + KALE_TURU + ", " + name + ") koy " + sx + "," + sy)
}

local function findFort(c, x, y) {
    foreach (f in factionList(c)) foreach (k in forts(f)) if (fx(k) == x && fy(k) == y) return [f, k]
    return null
}

// kaleleri kaydet (yeni kale -> ilk goruldugu tur), kaybolanlarin sayacini sil
local function register(c, tn) {
    local seen = {}
    local total = 0
    foreach (f in factionList(c)) {
        foreach (k in forts(f)) {
            local x = fx(k), y = fy(k)
            if (x == null) continue
            total++
            local key = "kk_" + x + "_" + y
            seen[key] <- true
            if (getC(key) == 0) { setC(key, tn + 1); log("yeni kale: " + fname(f) + " " + x + "," + y + " tur " + tn) }
            local fid = -1
            try { fid = f.factionId } catch (e) { try { fid = f.id } catch (e2) { try { fid = f.index } catch (e3) {} } }
            if (getC("kko_" + x + "_" + y) != fid + 1) setC("kko_" + x + "_" + y, fid + 1)
        }
    }
    foreach (key, _ in state.known) if (!(key in seen)) { setC(key, 0); setC("kko" + key.slice(2), 0); log("kale kayboldu: " + key) }
    state.known = seen
    if (total != state.lastCount) { state.lastCount = total; log("haritadaki kale sayisi: " + total) }
}

// her tur: AI icin donusum
local function onTurn(c, tn) {
    setC("kk_tur", tn)
    foreach (f in factionList(c)) {
        local human = 0
        try { human = f.isPlayerControlled } catch (e) {}
        if (human != 0) continue
        local done = 0
        foreach (k in forts(f)) {
            if (done >= AI_TUR_BASINA) break
            local x = fx(k), y = fy(k)
            if (x == null) continue
            local v = getC("kk_" + x + "_" + y)
            if (v == 0) continue
            if (tn - (v - 1) < SURE) continue
            local gen = fortGeneral(k)
            if (gen != null && minSettlementDist(c, x, y) >= AI_UZAK) {
                if (convert(c, f, k)) done++
            }
        }
    }
}

// KOY YOLLARI: oyunun yollari bolgeler arasi; koy kendi yolunu yapinca bolgenin yolu gelisiyor ama
// koye giden yol cizilmiyor. Koyden en yakin yola kadar olan kareleri yol zeminine ceviriyoruz
// (8 toprak yol, 9 tas yol). Zemin degisikligi kayda yazilmadigi icin her yuklemede ve her tur yeniden uygulanir.
local function roadLevelOf(st) {
    local lv = 0, info = ""
    foreach (pair in [["highways", 3], ["c_highways", 3], ["paved_roads", 2], ["c_paved_roads", 2], ["roads", 1], ["c_roads", 1]]) {
        local h = null
        try { h = st.hasBuildingLevel(pair[0], false) } catch (e) {
            try { h = st.hasBuildingLevel(pair[0]) } catch (e2) { info += " " + pair[0] + "=EXC(" + e2 + ")" }
        }
        if (h) { info += " " + pair[0]; if (pair[1] > lv) lv = pair[1] }
    }
    return [lv, info]
}
local function gtype(t) { local g = -1; try { g = t.groundType } catch (e) {}; return (g == null) ? -1 : g }
// hedef: en yakin yol karesi, yerlesim (sehir ya da baska koy) ya da daha once yapilmis koy yolu
local function nearestTarget(x, y, own) {
    for (local r = 1; r <= 25; r++) {
        for (local dx = -r; dx <= r; dx++) for (local dy = -r; dy <= r; dy++) {
            if (iabs(dx) != r && iabs(dy) != r) continue
            local px = x + dx, py = y + dy
            if ((px + "_" + py) in own) continue
            local t = tileAt(px, py)
            if (t == null) continue
            if (tb(t, "hasRoad") || tb(t, "hasSettlement")) return [px, py, "yol/yerlesim"]
            local g = gtype(t)
            if (g == 8 || g == 9) return [px, py, "koy yolu"]
        }
    }
    return null
}
local yolBoya = {}   // koy no -> { "x_y": true } bu koyun kendi yol kareleri
local function koyYollari(sessiz = false) {
    if (!KOY_YOLU) return
    local bulunan = 0, enBuyuk = 0
    local koyler = koyListesi()
    foreach (i, st in koyler) {
        bulunan++; if (i <= ISIM_SAYISI && i > enBuyuk) enBuyuk = i
        local sx = fx(st), sy = fy(st)
        local r = roadLevelOf(st)
        local lv = r[0]
        if (!sessiz) log("koy " + i + " (" + sx + "," + sy + "): yol seviyesi " + lv + " |" + r[1])
        if (lv == 0) continue
        if (!(i in yolBoya)) yolBoya[i] <- {}
        local own = yolBoya[i]
        local hedef = nearestTarget(sx, sy, own)
        if (hedef == null) { log("koy " + i + ": 25 kare icinde baglanacak yer yok"); continue }
        local path = null
        try { path = ::stratMap.movePath(sx, sy, hedef[0], hedef[1], -1, -1) } catch (e) { log("movePath EXC " + e) }
        if (path == null) { log("koy " + i + ": " + hedef[0] + "," + hedef[1] + " icin yol bulunamadi"); continue }
        local zemin = (lv >= 2) ? 9 : 8
        local boyandi = 0, toplam = 0, ilk = ""
        foreach (pt in path.tiles) {
            toplam++
            local px = null, py = null
            try { px = pt.x; py = pt.y } catch (e) { try { px = pt[0]; py = pt[1] } catch (e2) {} }
            if (px == null || (px == sx && py == sy)) continue
            local t = tileAt(px, py)
            if (t == null || !tb(t, "isLand") || tb(t, "hasSettlement") || tb(t, "hasRoad")) continue
            local g = gtype(t)
            own[px + "_" + py] <- true
            if (g == zemin) continue
            local ok = false
            try { t.setGroundType(zemin); ok = true } catch (e) { log("setGroundType EXC " + e); break }
            if (ok) { boyandi++; if (ilk == "") ilk = px + "," + py + " " + g + "->" + gtype(t) }
        }
        if (!sessiz || boyandi > 0) log("koy " + i + ": hedef " + hedef[0] + "," + hedef[1] + " (" + hedef[2] + "), yol " + toplam + " kare, " + boyandi + " kare degisti" + (ilk == "" ? "" : (", ilk: " + ilk)))
    }
    if (enBuyuk > getC("kk_isim")) setC("kk_isim", enBuyuk)
    if (!sessiz) log("yol taramasi: " + bulunan + " koy bulundu")
}

// bu yerlesimlerde yol insasi kapali: siradaki yol insasini iptal et, biten yolu yik (para iade)
local yolKuyrukLog = false
local function yolEngelle() {
    foreach (i, st in koyListesi()) {
        local n = 0
        try { n = st.constructionQueueCount } catch (e) {}
        for (local q = n - 1; q >= 0; q--) {
            local item = null
            try { item = st.queuedConstruction(q) } catch (e) {}
            if (item == null) continue
            local yol = false, ozet = ""
            try {
                foreach (k, v in item) {
                    ozet += k + "=" + v + " "
                    if (typeof v == "string" && v.tolower().indexof("road") != null) yol = true
                }
            } catch (e) {}
            if (!yolKuyrukLog) { yolKuyrukLog = true; log("insaat kuyrugu ornegi: " + ozet) }
            if (yol) {
                local ok = false
                try { ok = st.removeQueuedConstruction(q) } catch (e) { log("removeQueuedConstruction EXC " + e) }
                log("yerlesim " + i + ": yol insasi iptal edildi (" + ok + ")")
            }
        }
        foreach (ch in ["hinterland_roads", "hinterland_castle_roads"]) {
            local b = null
            try { b = st.buildingOfChain(ch) } catch (e) {}
            if (b != null) {
                local ok = false
                try { ok = st.destroyBuilding(ch, true) } catch (e) { try { ok = st.destroyBuilding(ch) } catch (e2) { log("destroyBuilding EXC " + e2) } }
                log("yerlesim " + i + ": " + ch + " yikildi (" + ok + ")")
            }
        }
    }
}

local function tick(...) {
    state.ticks++
    if (state.ticks % 20 != 0) return
    try {
        local c = camp()
        if (c == null) return
        probe(c)
        if (state.job != null) { finishJob(c); return }
        if (state.refort != null) {
            local r = state.refort
            r.wait--
            if (r.wait <= 0) {
                state.refort = null
                local k = null
                try { k = r.f.createFort(r.x, r.y, -1) } catch (e) { log("createFort EXC " + e) }
                log("kale geri kuruldu: " + (k != null))
                foreach (ch in r.moved) { try { ch.relocate(r.x, r.y) } catch (e) {} }
            }
            return
        }
        local tn = 0
        try { tn = c.turnNumber } catch (e) { tn = getC("kk_tur") }
        if (tn != state.lastTurn) { state.lastTurn = tn; setC("kk_tur", tn); register(c, tn); onTurn(c, tn); try { koyYollari() } catch (e) { log("yol EXC " + e) } }
        else if (state.ticks % 100 == 0) register(c, tn)
        if (state.ticks % 100 == 0) { try { yolEngelle() } catch (e) { log("yolEngelle EXC " + e) } }
        // yol binasi tur icinde de bitebilir (ya da konsolla kurulabilir): birkac saniyede bir yeniden bak
        if (state.ticks % 400 == 0) { try { koyYollari(true) } catch (e) { log("yol EXC " + e) } }
        local ix = getC("kk_istek_x"), iy = getC("kk_istek_y")
        if (ix > 0 && iy > 0) {
            setC("kk_istek_x", 0); setC("kk_istek_y", 0)
            local r = findFort(c, ix - 1, iy - 1)
            if (r == null) log("istek: " + (ix - 1) + "," + (iy - 1) + " kalesi bulunamadi")
            else {
                local h = 0
                try { h = r[0].isPlayerControlled } catch (e) {}
                if (h != 0) convert(c, r[0], r[1]); else log("istek reddedildi: kale bir oyuncu devletinin degil")
            }
        }
    } catch (e) { log("tick EXC " + e) }
}

::events.on("campaignTick", tick)
log("yuklendi")
