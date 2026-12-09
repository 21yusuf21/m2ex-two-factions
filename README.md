# M2EX: two human factions in single player, with defensive battles you can fight

Plus three optional extras, tuned for KGCM: forts that become castles, a Black Death wave,
and an elite unit cap. See [Extras](#extras-tuned-for-kgcm).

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
mods/<yourmod>/script/modules/kale_koy.nut          (extra: forts to castles)
mods/<yourmod>/eopdata/eopscripts/luapluginscript.lua
```

`kale_koy.nut` also needs 100 settlement names in the mod's text files, or the game crashes
when a fort is converted. Run this once, with the game closed:

```
python tools/add_settlement_names.py "<game>/mods/<yourmod>/data/text"
```

If your mod already has a `luapluginscript.lua`, merge the two files. Do not overwrite yours.

Recommended in `medieval2.preference.cfg`, with the game closed:

```
ai_factions = skip
campaign_map_speed_up = 1
```

## Use

1. Start a **single-player** campaign with your first faction.
2. On the campaign map, pick the second faction in the **"Second faction"** window.
   **"Play a single faction"** turns the system off for that campaign.
3. Play as usual. A short loading screen appears each time control switches between your factions.

## Known limits

- Faction 1's group moves while faction 1 is local. Faction 2's group and every other
  faction move while faction 2 is local. An attack on the faction that is not on screen
  at that moment is still autoresolved.
- Frozen factions get their slot a second time. Their income or build progress may be
  processed twice a year.
- The save `iki_devlet_gecis.sav` is overwritten at every switch.
- The script writes `iki_devlet:` lines to `system.log.txt`.

## Extras (tuned for KGCM)

These live in the same `luapluginscript.lua` and in `kale_koy.nut`. Each one is independent of the
two-faction system. Their settings are constants at the top of each section.

### Forts become castles (`kale_koy.nut`)

- A fort that stands for **10 turns** (`SURE`) can be turned into the lowest castle level
  (motte and bailey) for **5000 florins** (`BEDEL`).
- Select your fort or the army inside it: a **"Fort"** window shows the turns left, then a
  **"Convert to castle"** button.
- The script moves the garrison out, removes the fort, founds the castle and moves the
  garrison back in.
- The castle is placed on the nearest valid tile within 3 tiles. Region borders, rivers,
  cliffs, dense forest and tiles next to another settlement or fort are skipped.
- It starts with 400 population (`KOY_NUFUS`) and grows to a citadel the normal way.
- The AI converts its own forts too: at most one per faction per turn, only 8 or more tiles
  (`AI_UZAK`) from any settlement, and only if it can pay. This fills empty land such as the
  Russian steppe.
- In a region owned by someone else the castle is a secondary settlement. The region's owner
  does not change.
- Road building is disabled in these castles. The game's roads only link the main settlements
  of regions, and a road built here would only upgrade the region's road. M2EX has no call that
  creates a new road.
- Forts are counted from the turn the script first sees them, so after loading an older save the
  10 turns start again.

### Black Death wave

- Starts at turn 55 (`VEBA_BASLA`) in the easternmost settlements.
- Moves west across the map in 12 turns (`VEBA_YAYILMA`).
- Each settlement is plagued for 5 turns (`VEBA_SURE`) and is not infected again.

### Elite unit cap

- Each listed elite unit (`SECKIN`, a KGCM unit list) may be trained as many times as the
  faction's castles allow: castle 1, fortress 2, citadel 3, summed over all castles.
- Every faction may train at least 2 of each (`SECKIN_ALT`), so small or castle-less factions are
  not shut out.
- A unit trained over the cap is disbanded at once and its cost refunded. Units already in the
  field are never touched.
- Applies to the AI too.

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

Ekler (KGCM'ye göre ayarlı):
- **Kaleden kaleye:** Haritada 10 tur ayakta kalan bir kale 5000 florine en düşük seviye kaleye
  (motte and bailey) dönüştürülebilir. Nüfusla citadel'e kadar büyür. AI da kendi kalelerini
  dönüştürür. Bu kalelerde yol inşası kapalıdır. Kurulumdan önce `tools/add_settlement_names.py`
  bir kez çalıştırılmalı, yoksa dönüşümde oyun çöker.
- **Kara Veba:** 55. turda en doğudaki şehirlerde başlar, 12 turda batıya ulaşır, her şehirde 5 tur sürer.
- **Seçkin birim sınırı:** Her seçkin birimden kalelerin toplamı kadar (castle 1, fortress 2, citadel 3),
  ama en az 2 tane eğitilebilir. Fazlası dağıtılır, parası iade edilir. AI için de geçerlidir.
