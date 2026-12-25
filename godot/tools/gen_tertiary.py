"""Writes the six leaning mixed colors' worlds: vermilion.json, amber.json, lime.json, teal.json,
indigo.json and magenta.json. Edit this script and run it (python3 tools/gen_tertiary.py from godot/),
not the json files.

Every world has the same three parts, so that what each color does is learned the same way:
  A. the lesson (x 0 to 780): one object that only the color's power works on stands in the way
  B. the trial (x 780 to 1600): the object again, harder, with foes
  C. the keeper's approach and arena (x 1600 to 2640): foes, then the keeper, then the way out

The numbers the layouts keep to were measured with the Sim: a jump rises 58 px and a double jump
about 100; a plain pit up to about 220 px is crossed by a jump and a dash; a spring throws about 120
px (tertiary.SPRING_VEL), which with the double jump reaches a ledge 130 up and not 160.
"""
import json

G = 150
W = 2700


def base(world_id, name, note, lanterns=(40, 820, 1620, 2260)):
    return {
        "note": note, "name": name, "width": W, "ground": G, "top": -200,
        "solids": [], "platforms": [], "pits": [], "lanterns": list(lanterns),
        "foes": [], "exit": 2670, "arena": [2300, 2640],
    }


def husk(x):
    return {"kind": "husk", "x": x, "facing": -1}


worlds = {}

# ---- vermilion: the rust walls
lv = base("vermilion", "THE VERMILION WORKS",
          "Vermilion (red leaning orange): a rust-works. The tall rusted walls are broken only by the rust-cut, the third cut of the chain.")
lv["rusts"] = [{"id": "r1", "x": 440, "w": 16, "top": G - 140}, {"id": "r2", "x": 1330, "w": 16, "top": G - 140},
               {"id": "r3", "x": 1900, "w": 16, "top": G - 140}]
lv["foes"] = [husk(1100), husk(1210), husk(1700), husk(1840), husk(2000), {"kind": "foreman", "x": 2480, "facing": -1}]
lv["pits"] = [[960, 1060]]
worlds["vermilion"] = lv

# ---- amber: the honeycomb
lv = base("amber", "THE AMBER RELIQUARY",
          "Amber (yellow leaning orange): a reliquary of things kept in resin. A honeycomb wall opens, for good, while two foes beside it are in resin at once.")
lv["combs"] = [{"id": "k1", "x": 520, "w": 16, "need": 2, "top": G - 140}, {"id": "k2", "x": 1380, "w": 16, "need": 2, "top": G - 140},
               {"id": "k3", "x": 1960, "w": 16, "need": 2, "top": G - 140}]
lv["foes"] = [husk(450), husk(470), husk(1300), husk(1330), husk(1500), husk(1880), husk(1900), {"kind": "curator", "x": 2480, "facing": -1}]
worlds["amber"] = lv

# ---- lime: the springs
lv = base("lime", "THE LIME TERRACES",
          "Lime (yellow leaning green): overgrown terraces. A wall too tall to jump has a ledge before it and a ledge after it, 130 px up; only a spring reaches them.")
lv["solids"] = [[480, G - 150, 16, "slick"], [1340, G - 150, 16, "slick"], [1940, G - 150, 16, "slick"]]
lv["platforms"] = [[410, 20, 60], [510, 20, 60], [1270, 20, 60], [1370, 20, 60], [1870, 20, 60], [1970, 20, 60]]
lv["foes"] = [husk(1100), husk(1200), husk(1700), husk(1800), husk(2080), {"kind": "groundskeeper", "x": 2480, "facing": -1}]
worlds["lime"] = lv

# ---- teal: the barges
lv = base("teal", "THE TEAL LAGOON",
          "Teal (blue leaning green): a lagoon of wide black water. The pits are 260 px, too wide to cross. An iron ring on the near bank pulls its barge over when the third cut, the undertow, is made beside it.",
          lanterns=(40, 940, 1700, 2260))
lv["pits"] = [[640, 900], [1380, 1640], [2000, 2220]]
lv["rings"] = [{"id": "g1", "x": 600, "barge": "b1"}, {"id": "g2", "x": 1340, "barge": "b2"}, {"id": "g3", "x": 1960, "barge": "b3"}]
lv["barges"] = [{"id": "b1", "x": 856, "y": G, "w": 44, "dock": 646}, {"id": "b2", "x": 1596, "y": G, "w": 44, "dock": 1386},
                {"id": "b3", "x": 2176, "y": G, "w": 44, "dock": 2006}]
lv["foes"] = [husk(1000), husk(1120), husk(1200), husk(1800), {"kind": "harbormaster", "x": 2480, "facing": -1}]
worlds["teal"] = lv

# ---- indigo: the stars
lv = base("indigo", "THE INDIGO OBSERVATORY",
          "Indigo (blue leaning purple): an observatory under a night sky. The pits are 260 px; the stars over them are solid only while indigo is worn.",
          lanterns=(40, 940, 1700, 2260))
lv["pits"] = [[640, 900], [1400, 1660], [2000, 2220]]
lv["stars"] = [[648, 128, 30], [706, 110, 30], [764, 110, 30], [822, 128, 30], [870, 128, 28],
               [1408, 128, 30], [1466, 110, 30], [1524, 110, 30], [1582, 128, 30], [1630, 128, 28],
               [2008, 128, 30], [2064, 110, 30], [2120, 128, 30], [2176, 128, 30]]
lv["foes"] = [husk(1000), husk(1120), husk(1200), husk(1780), {"kind": "astronomer", "x": 2480, "facing": -1}]
worlds["indigo"] = lv

# ---- magenta: the curtains
lv = base("magenta", "THE MAGENTA THEATRE",
          "Magenta (red leaning purple): a theatre. A curtain stays drawn until an ovation, every fourth landed cut in a row, is given within 90 px of it. Mannequins stand where the practice is.")
lv["curtains"] = [{"id": "c1", "x": 560, "w": 14, "top": G - 140}, {"id": "c2", "x": 1400, "w": 14, "top": G - 140},
                  {"id": "c3", "x": 1990, "w": 14, "top": G - 140}]
lv["foes"] = [{"kind": "mannequin", "x": 470, "facing": 1}, {"kind": "mannequin", "x": 510, "facing": 1},
              husk(1100), husk(1200),
              {"kind": "mannequin", "x": 1310, "facing": 1}, {"kind": "mannequin", "x": 1350, "facing": 1},
              husk(1700), husk(1800),
              {"kind": "mannequin", "x": 1900, "facing": 1}, {"kind": "mannequin", "x": 1940, "facing": 1},
              {"kind": "impresario", "x": 2480, "facing": -1}]
worlds["magenta"] = lv

# each world's lingering survivor, met on the last stretch before the arena (survivors.gd)
SURVIVORS = {
    "vermilion": ("smith", "EVERY BLADE WE HONED RUSTED OVERNIGHT. WE CALLED IT MERCY."),
    "amber": ("archivist", "WE SEALED WHAT WE LOVED SO IT COULD NOT CHANGE. IT DID NOT."),
    "lime": ("grafter", "CUT IT BACK AND IT LEAPS. ONCE, WE STOPPED CUTTING."),
    "teal": ("netmender", "THE NETS COME UP EMPTY. I MEND THEM ANYWAY."),
    "indigo": ("starkeeper", "I COUNTED THE STARS UNTIL NO ONE WAS LEFT TO TELL."),
    "magenta": ("understudy", "I LEARNED EVERY PART. NOBODY EVER LET ME PLAY ONE."),
}
for k, (sid, line) in SURVIVORS.items():
    worlds[k]["survivors"] = [{"id": sid, "x": 2240, "line": line}]

for k, lv in worlds.items():
    # the gating objects must stand in the corridor with room to cut on the approach side
    json.dump(lv, open(k + ".json", "w"), indent=1)
    print("wrote", k + ".json")
