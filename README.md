# M2EX: two human factions in single player, with defensive battles you can fight

Medieval II: Total War (M2EX) autoresolves every AI-turn battle against a human faction when
a campaign has more than one human player. This also happens in hotseat. So in a shared
campaign you can never fight your own defensive battles.

This script pack gives you a **single-player** campaign where you play **two factions**. You
fight most of the defensive battles of both of them.

Tested with M2EX release 04/12 and the KGCM mod (Kingdoms Grand Campaign).
It does not use any KGCM-specific data, so it should work with any M2EX mod.

## How it works

The game's single-player engine gives a turn to only one human per year.
The pack works around this with a few tricks:

1. **Turn order.** When the campaign starts, a small window lets you pick the second faction.
   The turn order is then rearranged live with `switchFactionOrder`:
   `faction 1, factions near faction 1, faction 2, factions near faction 2, everyone else, rebels`.
   "Near" means the shortest distance between the two factions' settlements, within 60 tiles.
   A faction near both goes to the closer side.
2. **Handing over the turn.** Faction 2 is flagged as human (`isPlayerControlled = 1`), so its
   AI never runs. When its slot comes, the script runs the console `control` command and then
   saves and reloads the game. The reload is needed: after `control` alone, the UI stays locked
   in the AI-turn state.
3. **No double moves.** The reload restarts the remaining turn sequence. So faction 1 and its
   group are frozen (`aiFrozen = 1`) for the rest of that year and do not move a second time.
4. **New year.** The year starts with faction 2 as the local faction. Its empty turn is ended
   automatically (`clear_messages` + `endTurn`). Control then goes back to faction 1 at its own
   slot, and the frozen factions are released.
5. **Borders move.** Every 5 turns (`REORDER_EVERY` in `iki_devlet.nut`) the neighbour groups and
   the turn order are recomputed at the start of faction 1's turn, so conquests are taken into account.

Result: both factions play once per year. The AI factions near faction 1 move while faction 1
is on screen, so you fight those battles. The same goes for faction 2 and its neighbours.

## Install

Copy the folders from `mod/` into your mod folder (for KGCM: `mods/kgcm/`):

```
mods/<yourmod>/script/modules/iki_devlet.nut
mods/<yourmod>/eopdata/eopscripts/luapluginscript.lua
```

If your mod already has a `luapluginscript.lua`, merge the two files. Do not overwrite yours.

Recommended in `medieval2.preference.cfg`, with the game closed:

```
ai_factions = skip
campaign_map_speed_up = 1
```

## Use

1. Start a **single-player** campaign with your first faction.
2. On the campaign map, pick the second faction in the **"Ikinci devlet"** window.
   **"Tek devlet oyna"** turns the system off for that campaign.
3. Play as usual. A short loading screen appears each time control switches between your factions.

## Known limits

- Faction 1's group moves while faction 1 is local. Faction 2's group and every other
  faction move while faction 2 is local. An attack on the faction that is not on screen
  at that moment is still autoresolved.
- Frozen factions get their slot a second time. Their income or build progress may be
  processed twice a year.
- The save `iki_devlet_gecis.sav` is overwritten at every switch.
- The script writes `iki_devlet:` lines to `system.log.txt`.

---

## Türkçe özet

M2EX, birden fazla insan oyuncu olan kampanyalarda AI turundaki her savaşı otomatik çözüyor.
Bu paket, tek oyunculu bir kampanyada iki devleti oynamanızı ve iki devletin savunma
savaşlarının çoğunu kendiniz yönetmenizi sağlıyor.

Kurulum: `mod/` içindeki iki dosyayı modunuzun klasörüne kopyalayın.
Kullanım:
- Kampanyayı ilk devletinizle tek oyunculu modda başlatın.
- Haritadaki "Ikinci devlet" penceresinden ikinci devleti seçin.
- Kontrol bir devletten diğerine geçerken her seferinde kısa bir yükleme ekranı çıkar.
- Sınırlar değiştiği için tur sırası her 5 turda bir yeniden kurulur (`iki_devlet.nut` içindeki `REORDER_EVERY`).
# M2EX: two human factions in single player, with defensive battles you can fight

Medieval II: Total War (M2EX) autoresolves every AI-turn battle against a human faction when
a campaign has more than one human player. This also happens in hotseat. So in a shared
campaign you can never fight your own defensive battles.

This script pack gives you a **single-player** campaign where you play **two factions**. You
fight most of the defensive battles of both of them.

Tested with M2EX release 04/12 and the KGCM mod (Kingdoms Grand Campaign).
It does not use any KGCM-specific data, so it should work with any M2EX mod.

## How it works

The game's single-player engine gives a turn to only one human per year.
The pack works around this with a few tricks:

1. **Turn order.** When the campaign starts, a small window lets you pick the second faction.
   The turn order is then rearranged live with `switchFactionOrder`:
   `faction 1, factions near faction 1, faction 2, factions near faction 2, everyone else, rebels`.
   "Near" means the shortest distance between the two factions' settlements, within 60 tiles.
   A faction near both goes to the closer side.
2. **Handing over the turn.** Faction 2 is flagged as human (`isPlayerControlled = 1`), so its
   AI never runs. When its slot comes, the script runs the console `control` command and then
   saves and reloads the game. The reload is needed: after `control` alone, the UI stays locked
   in the AI-turn state.
3. **No double moves.** The reload restarts the remaining turn sequence. So faction 1 and its
   group are frozen (`aiFrozen = 1`) for the rest of that year and do not move a second time.
4. **New year.** The year starts with faction 2 as the local faction. Its empty turn is ended
   automatically (`clear_messages` + `endTurn`). Control then goes back to faction 1 at its own
   slot, and the frozen factions are released.

Result: both factions play once per year. The AI factions near faction 1 move while faction 1
is on screen, so you fight those battles. The same goes for faction 2 and its neighbours.

## Install

Copy the folders from `mod/` into your mod folder (for KGCM: `mods/kgcm/`):

```
mods/<yourmod>/script/modules/iki_devlet.nut
mods/<yourmod>/eopdata/eopscripts/luapluginscript.lua
```

If your mod already has a `luapluginscript.lua`, merge the two files. Do not overwrite yours.

Recommended in `medieval2.preference.cfg`, with the game closed:

```
ai_factions = skip
campaign_map_speed_up = 1
```

## Use

1. Start a **single-player** campaign with your first faction.
2. On the campaign map, pick the second faction in the **"Ikinci devlet"** window.
   **"Tek devlet oyna"** turns the system off for that campaign.
3. Play as usual. A short loading screen appears each time control switches between your factions.

## Known limits

- Faction 1's group moves while faction 1 is local. Faction 2's group and every other
  faction move while faction 2 is local. An attack on the faction that is not on screen
  at that moment is still autoresolved.
- Frozen factions get their slot a second time. Their income or build progress may be
  processed twice a year.
- The save `iki_devlet_gecis.sav` is overwritten at every switch.
- The script writes `iki_devlet:` lines to `system.log.txt`.

---

## Türkçe özet

M2EX, birden fazla insan oyuncu olan kampanyalarda AI turundaki her savaşı otomatik çözüyor.
Bu paket, tek oyunculu bir kampanyada iki devleti oynamanızı ve iki devletin savunma
savaşlarının çoğunu kendiniz yönetmenizi sağlıyor.

Kurulum: `mod/` içindeki iki dosyayı modunuzun klasörüne kopyalayın.
Kullanım:
- Kampanyayı ilk devletinizle tek oyunculu modda başlatın.
- Haritadaki "Ikinci devlet" penceresinden ikinci devleti seçin.
- Kontrol bir devletten diğerine geçerken her seferinde kısa bir yükleme ekranı çıkar.
