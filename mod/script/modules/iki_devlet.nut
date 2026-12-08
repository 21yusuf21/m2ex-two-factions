// M2EX - two human factions in a single-player campaign, with defensive battles you can fight.
// Squirrel half. Works together with eopdata/eopscripts/luapluginscript.lua (faction picker + turn order).
//
// How it works, every year:
//   1. Faction 1 (local) plays, then the AI factions near it play while it is local -> you fight its defences.
//   2. At faction 2's slot (it is flagged human, so the AI never runs for it): control + save + load
//      gives faction 2 a full, normal turn. Loading restarts the remaining sequence, so faction 1 and its
//      group are frozen (aiFrozen) for the rest of the year and do not move twice.
//   3. Faction 2's neighbours and everyone else play while faction 2 is local.
//   4. The new year starts with faction 2 local: its empty turn is ended automatically, control goes back
//      to faction 1 at its own slot (control + save + load), frozen factions are released.
//   Every REORDER_EVERY turns, at the start of faction 1's turn, the Lua half recomputes the
//   neighbour groups and the turn order (borders move after conquests).
// State lives in event counters (iki_p1, iki_p2, iki_g_<id>, iki_tur, iki_gecis, iki_basla), so it survives saves.

local REORDER_EVERY = 5            // kac turda bir sira yeniden kurulsun

local T = null, E = null          // isimler sayaclardan cozulur
local TGROUP = []
local SAVE = "iki_devlet_gecis"
local state = { gver = -1, ticks = 0, done = null, saveAt = 0, tries = 0, logged = {}, endPending = -1, endTries = 0 }

local function log(s) { println("iki_devlet: " + s) }
local function camp() {
    try { local c = ::Campaign.current(); if (c != null && c.isOpen) return c } catch (e) {}
    return null
}
local function cmd(verb, rest) {
    local out = ""
    try { out = ::game.runConsoleCommand(verb, rest) } catch (e) { out = "EXC " + e }
    return (out == null) ? "" : out
}
local function scmd(verb) { try { return ::game.runScriptCommand(verb, "") ? "ok" : "fail" } catch (e) { return "EXC" } }
local function getC(n) { local v = null; try { v = ::game.eventCounter(n) } catch (e) {}; return (v == null) ? 0 : v }
local function setC(n, v) { try { ::game.setEventCounter(n, v) } catch (e) { log("setC EXC " + e) } }
local function fz(c, name, v) { try { local f = c.factionByName(name); if (f != null) f.aiFrozen = v } catch (e) { log("freeze " + name + " EXC " + e) } }

local function turn() { return getC("iki_tur") }

local function maybeReorder() {
    // yilin guvenli ani: 1. devlet yerel, o yil henuz baska kimse oynamadi
    local tn = turn()
    if (tn > 0 && tn % REORDER_EVERY == 0 && getC("iki_sira_tur") != tn) {
        setC("iki_sira_tur", tn)
        setC("iki_yeniden_sirala", 1)
        log("tur " + tn + ": sira yeniden kurulacak")
    }
}

local function resolve(c) {
    local p1 = getC("iki_p1"), p2 = getC("iki_p2")
    if (p1 <= 0 || p2 <= 0) { T = null; E = null; return false }
    local f1 = c.factionById(p1 - 1), f2 = c.factionById(p2 - 1)
    if (f1 == null || f2 == null) return false
    local n1 = null, n2 = null
    try { n1 = f1.name } catch (x) {}
    try { n2 = f2.name } catch (x) {}
    if (n1 == null || n2 == null) return false
    local gv = getC("iki_g_ver")
    if (T != n1 || E != n2 || gv != state.gver) {
        T = n1; E = n2; TGROUP = []; state.gver = gv
        for (local i = 0; i < 64; i++) {
            if (getC("iki_g_" + i) == 1) {
                local g = c.factionById(i)
                if (g != null) { try { TGROUP.append(g.name) } catch (x) {} }
            }
        }
        log("devletler: " + T + " + " + E + " | " + T + " grubu: " + TGROUP.len() + " devlet")
    }
    return true
}

local function endTurnNow() {
    // bekleyen mesajlari kapat, sonra HUD'daki Turu Bitir dugmesi gibi turu bitir
    cmd("clear_messages", "")
    local r = false
    try { r = require("game.ui").endTurn() } catch (x) { log("endTurn EXC " + x); return false }
    return r ? true : false
}

local function arm(c) {
    // yil 0 / ilk acilis: Memlugu insan yap ki sirasinda AI oynamasin
    local t = c.factionByName(T), e = c.factionByName(E)
    if (t == null || e == null) return
    if (t.isPlayerControlled != 0 && e.isPlayerControlled == 0) {
        e.isPlayerControlled = 1
        try { e.aiFrozen = 0 } catch (x) {}
        log("ilk kurulum: " + E + " insan yapildi")
    }
    setC("iki_basla", 1)
}

local function doSave() {
    local ok1 = false, ok2 = false
    try { ok1 = ::game.save(SAVE) } catch (e) { log("save EXC " + e) }
    if (ok1) { try { ok2 = ::game.load(SAVE) } catch (e) { log("load EXC " + e) } }
    log("save=" + ok1 + " load=" + ok2)
}

local function tick(...) {
    state.ticks++
    if (state.ticks % 15 != 0) return
    try {
        local c = camp()
        if (c == null) return
        if (!resolve(c)) return
        if (getC("iki_basla") == 0) arm(c)
        local cur = c.currentFaction
        if (cur == null) return
        local t = c.factionByName(T), e = c.factionByName(E)
        if (t == null || e == null) return
        local who = (cur == t) ? T : ((cur == e) ? E : null)
        if (who == null) { state.done = null; state.tries = 0; return }

        if (who == E && state.endPending == turn()) {
            state.endTries++
            local ok = endTurnNow()
            if (ok || state.endTries % 20 == 1) log("yil basi bos tur bitirme denemesi " + state.endTries + " -> " + ok)
            if (ok || state.endTries >= 200) state.endPending = -1
            return
        }
        if (state.done == who + turn()) {
            if (state.saveAt > 0 && state.ticks >= state.saveAt) { state.saveAt = 0; doSave() }
            return
        }
        if (state.tries >= 6) return

        if (who == E) {
            if (e.isPlayerControlled == 0) return
            state.tries++
            local r = cmd("control", E)
            if (r == "err: player faction is already the target faction") {
                // Memluk zaten yerel
                if (getC("iki_gecis") == turn() + 1) { state.done = E + turn(); state.tries = 0; return }  // yil ortasi gecisten sonra
                // yeni yil Memlukle basladi: Selcuklu ve grubunu coz, Selcuklunun sirasini bekle,
                // Memlugun bu bos yil-basi turunu hemen bitir.
                t.isPlayerControlled = 1
                try { t.aiFrozen = 0 } catch (x) {}
                foreach (g in TGROUP) fz(c, g, 0)
                log("tur " + turn() + " basi: " + E + " yerel, bos tur bitiriliyor; " + T + " sirasini bekleyecek")
                state.done = E + turn(); state.tries = 0
                state.endPending = turn(); state.endTries = 0
                return
            }
            log("tur " + turn() + " slot " + c.factionTurnIndex + ": " + E + " sirasi -> control: '" + r + "'")
            if (r != "") return
            // yil ortasi gecis: Selcuklu ve grubu yilin geri kalaninda donuk
            t.isPlayerControlled = 0
            try { t.aiFrozen = 1 } catch (x) { log("aiFrozen EXC " + x) }
            foreach (g in TGROUP) fz(c, g, 1)
            setC("iki_gecis", turn() + 1)
            scmd("enable_entire_ui"); scmd("enable_cursor")
            state.done = E + turn(); state.tries = 0; state.saveAt = state.ticks + 150
            return
        }
        // who == T
        if (t.isPlayerControlled == 0) return          // donuk tekrar sirasi
        state.tries++
        local r = cmd("control", T)
        if (r == "err: player faction is already the target faction") {
            state.done = T + turn(); state.tries = 0
            maybeReorder()
            return
        }
        log("tur " + turn() + " slot " + c.factionTurnIndex + ": " + T + " sirasi -> control: '" + r + "'")
        if (r != "") return
        e.isPlayerControlled = 1
        try { e.aiFrozen = 0 } catch (x) {}
        maybeReorder()                                   // kayittan once: yeni sira kayda girsin
        scmd("enable_entire_ui"); scmd("enable_cursor")
        state.done = T + turn(); state.tries = 0; state.saveAt = state.ticks + 150
    } catch (x) { if (!("tick" in state.logged)) { state.logged.tick <- 1; log("tick ERROR " + x) } }
}

::events.on("turnChanged", function(n, ...) {
    try { setC("iki_tur", n.tointeger()) } catch (x) {}
    log("yeni tur " + n)
})
::events.on("campaignTick", tick)
::events.on("campaignMapLoaded", function(...) { log("map loaded, tur=" + turn() + " gecis=" + getC("iki_gecis")) })

log("module v1.0 loaded")
