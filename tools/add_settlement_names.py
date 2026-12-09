#!/usr/bin/env python3
"""Add the settlement names used by kale_koy.nut (kgcm_village_1 .. kgcm_village_100)
to a mod's imperial_campaign_regions_and_settlement_names.txt and rebuild its .strings.bin.

Usage: python add_settlement_names.py <path to mods/<yourmod>/data/text>

Backups are written next to the originals (*_backup). Run it once; a second run is refused.
Without these names the game crashes as soon as a fort is converted.
"""
import os, struct, sys

NAMES = ["Ashford", "Brightwater", "Oakhollow", "Stonebridge", "Millbrook", "Westmarch", "Eastwatch", "Redhill", "Greenvale", "Highfield", "Northgate", "Southmere", "Ironwood", "Willowby", "Fairhaven", "Thornbury", "Elmstead", "Coldspring", "Riverbend", "Larkfield", "Kalinovka", "Berezovo", "Sosnovka", "Lipovka", "Dubrovka", "Ozerki", "Polyana", "Zarechye", "Gorodok", "Selishche", "Novoselki", "Krasnoye", "Belaya", "Glinka", "Rybnoye", "Ostrov", "Lesnoye", "Kamenka", "Vysokoye", "Brod", "Karaagac", "Yenikoy", "Kizilca", "Akpinar", "Cayirli", "Esentepe", "Pinarbasi", "Yesilova", "Sogutlu", "Tasli", "Ain Zarqa", "Tell Abyad", "Qasr Amir", "Bir Salem", "Wadi Rum", "Kafr Nahr", "Deir Hanna", "Bab Sahl", "Jisr Nur", "Ras Tala", "Neudorf", "Waldheim", "Steinbach", "Lindenau", "Rosenthal", "Grunberg", "Altdorf", "Bergen", "Hohenau", "Wiesental", "Villanueva", "Torremar", "Castilnovo", "Puebla Alta", "Valdeflor", "Montejo", "Riosol", "Pradera", "Fuentebella", "Santa Ines", "Novigrad", "Belopolje", "Zagorje", "Dolac", "Podgora", "Brestovac", "Kosovac", "Ravnica", "Lipnik", "Studenac", "Skalby", "Norrvik", "Holmsund", "Ekeby", "Lundholm", "Fjallby", "Strandvik", "Bjorkas", "Tallmo", "Ostra"]

def main(folder):
    txt = os.path.join(folder, "imperial_campaign_regions_and_settlement_names.txt")
    binf = txt + ".strings.bin"
    raw = open(txt, "rb").read()
    text = raw.decode("utf-16")
    if "{kgcm_village_1}" in text:
        sys.exit("names already present, nothing to do")
    data = open(binf, "rb").read()
    open(txt + "_backup", "wb").write(raw)
    open(binf + "_backup", "wb").write(data)

    # .strings.bin: int16 2, int16 2048, int32 count, then count x (uint16 len + UTF-16 key, uint16 len + UTF-16 value)
    a, b, n = struct.unpack("<hhi", data[:8])
    o = 8
    for _ in range(n):
        for _ in range(2):
            l = struct.unpack("<H", data[o:o + 2])[0]
            o += 2 + 2 * l
    body, tail = data[8:o], data[o:]
    add = b""
    for i, v in enumerate(NAMES, 1):
        for s in ("kgcm_village_%d" % i, v):
            add += struct.pack("<H", len(s)) + s.encode("utf-16-le")
    open(binf, "wb").write(struct.pack("<hhi", a, b, n + len(NAMES)) + body + add + tail)

    text = text.lstrip("\ufeff")
    if not text.endswith("\n"):
        text += "\r\n"
    text += "".join("{kgcm_village_%d}%s\r\n" % (i, v) for i, v in enumerate(NAMES, 1))
    open(txt, "wb").write(b"\xff\xfe" + text.encode("utf-16-le"))
    print("added %d names" % len(NAMES))

if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
