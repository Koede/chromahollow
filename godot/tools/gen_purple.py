import json
G = 150
rooms = []; solids = []; platforms = []; pits = []; lanterns = []; foes = []
veins = []; sluices = []; valves = []; forks = []; channels = []; throats = []; gates = []
vessels = []; plans = {}; basins = []; seams = []; glass = []; arena = []; warps = []

def room(id, x0, x1, solved):
    rooms.append({"id": id, "x0": x0, "x1": x1, "solved_when": solved})

def wall(x):
    solids.append([x, 40, 12, "wall"]); return len(solids) - 1

def vein(id, color, pts, end=None):
    d = {"id": id, "color": color, "points": pts}
    if end: d["end"] = end
    veins.append(d)

def gate(id, vein_id, x):
    i = wall(x)
    gates.append({"id": id, "vein": vein_id, "solid": i})

# ---- Wing 1: the Receiving Hall (0 to 2080)
room("dock", 0, 320, "always"); lanterns.append(60)
room("hall", 320, 800, "gate:gH")
vein("hv", "red", [[340, 128], [760, 128]], {"kind": "gate", "id": "gH"})
sluices.append({"id": "sH", "vein": "hv", "x": 500, "y": 128})
gate("gH", "hv", 770)
plans["hall"] = [["slash", "sH", "gate:gH"]]
room("pool", 800, 1200, "always"); lanterns.append(830)
pits.append([880, 950])
vein("pb", "blue", [[820, 150], [1180, 150]], {"kind": "drain", "id": ""})
channels.append({"id": "pc", "vein": "pb", "x0": 860, "x1": 970, "y": 150, "depth": 12})
room("corridor", 1200, 1760, "always")
foes.append({"kind": "stitcher", "x": 1560, "facing": -1})
room("orderly", 1760, 2080, "always"); lanterns.append(1800)
vessels.append({"id": "VP", "color": "purple", "need": 999999, "x": 2150, "y": 128})
vein("ov", "red", [[1900, 138], [2140, 138]], {"kind": "vessel", "id": "VP"})

# ---- The Rotunda (2080 to 2560)
room("rotunda", 2080, 2560, "always"); lanterns.append(2200)
vessels.append({"id": "VR", "color": "red", "x": 2300, "y": 128, "mirror": "VRf"})
vessels.append({"id": "VB", "color": "blue", "x": 2400, "y": 128, "mirror": "VBf"})
# the Afterglow's first seam: a ledge on the Rotunda's east side (66 px up) ends in a dusk-glass wall that only purple's rend
# tears (the orderly's lamp points at it), and past it a door to the Quiet Ward; the Quiet Ward's own door leads back
platforms.append([2400, 84, 160])
seams.append({"id": "rq", "x": 2500, "floor": 84, "top": 24, "reward": "quiet"})
warps.append({"id": "to_quiet", "at": 2545, "dir": 1, "y": 84, "to": 11640, "face": 1, "needs": "seam:rq"})
plans["rotunda"] = [["rend", "rq", "seam:rq", "quiet"]]


# ---- Wing 2: the Fever Ward (2560 to 5520)
room("long_vein", 2560, 3280, "gate:gE1"); lanterns.append(2580)
vein("lv1", "red", [[2580, 128], [2700, 128], [2700, 88], [2900, 88], [2900, 128], [3060, 128]], {"kind": "gate", "id": "G1"})
sluices.append({"id": "s1", "vein": "lv1", "x": 2650, "y": 128})
sluices.append({"id": "s2", "vein": "lv1", "x": 2800, "y": 88})
platforms.append([2740, 110, 120])
gate("G1", "lv1", 3080)
vein("lv2", "red", [[3100, 128], [3260, 128]], {"kind": "gate", "id": "gE1"})
sluices.append({"id": "s3", "vein": "lv2", "x": 3180, "y": 128})
gate("gE1", "lv2", 3268)
plans["long_vein"] = [["slash", "s1", "sluice:s1"], ["slash", "s2", "sluice:s2"], ["slash", "s3", "gate:gE1"]]

room("sluice_row", 3280, 3840, "gate:gE2"); lanterns.append(3300)
vein("sr", "red", [[3300, 128], [3820, 128]], {"kind": "gate", "id": "gE2"})
sluices.append({"id": "s4", "vein": "sr", "x": 3420, "y": 128})
sluices.append({"id": "s5", "vein": "sr", "x": 3700, "y": 128})
gate("gE2", "sr", 3828)
foes.append({"kind": "stitcher", "x": 3560, "facing": -1})
plans["sluice_row"] = [["slash", "s4", "sluice:s4"], ["slash", "s5", "gate:gE2"]]

room("lane", 3840, 4480, "gate:gE3"); lanterns.append(3860)
platforms.append([3960, 84, 360])
vein("ln", "red", [[3860, 64], [4440, 64]], {"kind": "gate", "id": "gE3"})
sluices.append({"id": "s6", "vein": "ln", "x": 4100, "y": 64})
gate("gE3", "ln", 4468)
foes.append({"kind": "gurney", "x": 4350, "facing": -1})
plans["lane"] = [["slash", "s6", "gate:gE3"]]

room("valves", 4480, 5040, "gate:gE4"); lanterns.append(4500)
vein("vv0", "red", [[4500, 128], [4620, 128]])
vein("vA", "red", [[4620, 128], [4780, 128]])
vein("vD1", "red", [[4620, 128], [4620, 100], [4680, 100]], {"kind": "drain", "id": ""})
vein("vG", "red", [[4780, 128], [5020, 128]], {"kind": "gate", "id": "gE4"})
vein("vD2", "red", [[4780, 128], [4780, 100], [4840, 100]], {"kind": "drain", "id": ""})
valves.append({"id": "v1", "vein": "vv0", "x": 4620, "y": 128, "branch_a": "vA", "branch_b": "vD1", "start": "b"})
valves.append({"id": "v2", "vein": "vA", "x": 4780, "y": 128, "branch_a": "vG", "branch_b": "vD2", "start": "b"})
gate("gE4", "vG", 5028)
plans["valves"] = [["flip", "v1", "valve:v1=a"], ["flip", "v2", "valve:v2=a"]]

room("feeder", 5040, 5520, "gate:gE5"); lanterns.append(5060)
vein("rf", "red", [[5060, 128], [5480, 128]], {"kind": "vessel", "id": "VRf"})
sluices.append({"id": "s7", "vein": "rf", "x": 5400, "y": 128})
vessels.append({"id": "VRf", "color": "red", "x": 5490, "y": 120})
foes.append({"kind": "stitcher", "x": 5200, "facing": -1})
foes.append({"kind": "gurney", "x": 5330, "facing": -1})
plans["feeder"] = [["slash", "s7", "vessel:VRf"]]
gates.append({"id": "gE5", "vein": "rf", "solid": wall(5508)})

# ---- Wing 3: the Cold Ward (5520 to 8360)
def fork(id, vein_id, a, b, default):
    forks.append({"id": id, "vein": vein_id, "branch_a": a, "branch_b": b, "default": default})

def channel(id, vein_id, x0, x1, y, throat_x=None, throat_id=None, drain=None):
    channels.append({"id": id, "vein": vein_id, "x0": x0, "x1": x1, "y": y, "depth": 12})
    if throat_id:
        throats.append({"id": throat_id, "channel": id, "x": throat_x, "y": y, "drain": drain})

room("still_water", 5520, 6080, "always"); lanterns.append(5540)
vein("sw", "blue", [[5530, 150], [6070, 150]], {"kind": "drain", "id": ""})
for i, x in enumerate([5640, 5800, 5960]):
    pits.append([x, x + 60])
    channel("sw%d" % i, "sw", x - 10, x + 70, 150)

room("the_fork", 6080, 6680, "gate:gF"); lanterns.append(6100)
vein("cf0", "blue", [[6420, 150], [6500, 150]])
vein("cfa", "blue", [[6500, 150], [6500, 120], [6644, 120]], {"kind": "gate", "id": "gF"})
vein("cfd", "blue", [[6500, 150], [6600, 150]], {"kind": "drain", "id": ""})
fork("fF", "cf0", "cfa", "cfd", "cfd")
channel("cF", "cfd", 6510, 6600, 150, 6555, "tF", "cfd")
gate("gF", "cfa", 6650)
plans["the_fork"] = [["plug", "tF", "gate:gF"]]

room("glass_wall", 6680, 7160, "glass:gw"); lanterns.append(6700)
glass = [{"id": "gw", "x": 6900, "w": 48}]
plans["glass_wall"] = [["shatter", "gw", "glass:gw"]]

room("two_throats", 7160, 7880, "gate:gT"); lanterns.append(7180)
platforms.append([7480, 110, 200])
vein("tt0", "blue", [[7500, 110], [7560, 110]])
vein("tt1", "blue", [[7560, 110], [7560, 150], [7700, 150]])
vein("td2", "blue", [[7560, 110], [7640, 110]], {"kind": "drain", "id": ""})
vein("tt2", "blue", [[7700, 150], [7700, 125], [7860, 125]], {"kind": "gate", "id": "gT"})
vein("td1", "blue", [[7700, 150], [7780, 150]], {"kind": "drain", "id": ""})
fork("f3", "tt0", "tt1", "td2", "td2")
fork("f2", "tt1", "tt2", "td1", "td1")
channel("c2", "td2", 7570, 7640, 110, 7605, "t2", "td2")
channel("c1", "td1", 7710, 7780, 150, 7745, "t1", "td1")
gate("gT", "tt2", 7868)
foes.append({"kind": "gurney", "x": 7620, "facing": 1})
foes.append({"kind": "bandager", "x": 7800, "facing": -1})
plans["two_throats"] = [["plug", "t2", "plug:t2"], ["plug", "t1", "gate:gT"]]

room("blue_feeder", 7880, 8360, "vessel:VBf"); lanterns.append(7900)
platforms.append([8040, 80, 200])
vein("cb0", "blue", [[7900, 150], [8060, 150], [8060, 80], [8120, 80]])
vein("cbm", "blue", [[8120, 80], [8120, 60], [8300, 60]], {"kind": "vessel", "id": "VBf"})
vein("cbd", "blue", [[8120, 80], [8200, 80]], {"kind": "drain", "id": ""})
fork("f5", "cb0", "cbm", "cbd", "cbd")
channel("c5", "cbd", 8130, 8200, 80, 8165, "t5", "cbd")
vessels.append({"id": "VBf", "color": "blue", "x": 8300, "y": 60})
plans["blue_feeder"] = [["plug", "t5", "vessel:VBf"]]

# ---- Wing 4: the Dispensary (8360 to 11160), open only once the red and blue vessels are full
room("first_basin", 8360, 9000, "basin:D1"); lanterns.append(8380)
solids.append([8364, 40, 12, "wall"])
gates.append({"id": "gDin", "when": "vessel:VRf,vessel:VBf", "solid": len(solids) - 1})
vein("rD1", "red", [[8400, 110], [8700, 110]], {"kind": "basin", "id": "D1"})
sluices.append({"id": "sD1", "vein": "rD1", "x": 8440, "y": 110})
vein("bD10", "blue", [[8400, 150], [8500, 150]])
vein("bD1m", "blue", [[8500, 150], [8500, 130], [8700, 130]], {"kind": "basin", "id": "D1"})
vein("bD1d", "blue", [[8500, 150], [8600, 150]], {"kind": "drain", "id": ""})
fork("fD1", "bD10", "bD1m", "bD1d", "bD1d")
channel("cD1", "bD1d", 8510, 8600, 150, 8555, "tD1", "bD1d")
pits.append([8730, 8990])
basins.append({"id": "D1", "x": 8700, "y": 120, "red_vein": "rD1", "blue_vein": "bD1m", "platform": [[8730, 150, 260]]})
plans["first_basin"] = [["slash", "sD1", "sluice:sD1"], ["plug", "tD1", "basin:D1"]]

room("two_basins", 9000, 9760, "basin:B"); lanterns.append(9020)
vein("rA", "red", [[9030, 110], [9150, 110]], {"kind": "basin", "id": "A"})
sluices.append({"id": "sA", "vein": "rA", "x": 9070, "y": 110})
vein("bA0", "blue", [[9030, 150], [9080, 150]])
vein("bAm", "blue", [[9080, 150], [9080, 130], [9150, 130]], {"kind": "basin", "id": "A"})
vein("bAd", "blue", [[9080, 150], [9170, 150]], {"kind": "drain", "id": ""})
fork("fA", "bA0", "bAm", "bAd", "bAd")
channel("cA", "bAd", 9090, 9170, 150, 9130, "tA", "bAd")
pits.append([9250, 9510])
basins.append({"id": "A", "x": 9150, "y": 120, "red_vein": "rA", "blue_vein": "bAm", "platform": [[9240, 150, 300]]})
vein("rB", "red", [[9560, 110], [9640, 110]], {"kind": "basin", "id": "B"})
sluices.append({"id": "sB", "vein": "rB", "x": 9580, "y": 110})
vein("bB0", "blue", [[9030, 170], [9215, 170], [9215, 150]])
vein("bBm", "blue", [[9215, 150], [9215, 170], [9640, 170], [9640, 130]], {"kind": "basin", "id": "B"})
vein("bBd", "blue", [[9215, 150], [9180, 150]], {"kind": "drain", "id": ""})
fork("fB", "bB0", "bBm", "bBd", "bBd")
channel("cB", "bBd", 9180, 9215, 150, 9198, "tB", "bBd")
basins.append({"id": "B", "x": 9640, "y": 120, "red_vein": "rB", "blue_vein": "bBm", "second_slab": True})
gates.append({"id": "gD2", "basin": "B", "solid": wall(9748)})
plans["two_basins"] = [["slash", "sA", "sluice:sA"], ["plug", "tA", "basin:A"], ["slash", "sB", "sluice:sB"], ["plug", "tB", "basin:B"]]

room("the_pair", 9760, 10360, "basin:P"); lanterns.append(9780)
vein("rP", "red", [[9780, 110], [10200, 110]], {"kind": "basin", "id": "P"})
sluices.append({"id": "sP", "vein": "rP", "x": 9900, "y": 110})
vein("bP0", "blue", [[9780, 150], [10000, 150]])
vein("bPm", "blue", [[10000, 150], [10000, 130], [10200, 130]], {"kind": "basin", "id": "P"})
vein("bPd", "blue", [[10000, 150], [10090, 150]], {"kind": "drain", "id": ""})
fork("fP", "bP0", "bPm", "bPd", "bPd")
channel("cP", "bPd", 10010, 10090, 150, 10050, "tP", "bPd")
basins.append({"id": "P", "x": 10200, "y": 120, "red_vein": "rP", "blue_vein": "bPm"})
gates.append({"id": "gD3", "basin": "P", "solid": wall(10348)})
foes.append({"kind": "drop", "color": "red", "x": 10110, "facing": -1, "wake_when": "sluice:sP"})
foes.append({"kind": "drop", "color": "blue", "x": 10140, "facing": -1, "wake_when": "sluice:sP"})
plans["the_pair"] = [["slash", "sP", "sluice:sP"], ["plug", "tP", "basin:P"]]

room("cistern", 10360, 11160, "basin:C"); lanterns.append(10380)
vein("rC", "red", [[10380, 110], [10950, 110]], {"kind": "basin", "id": "C"})
sluices.append({"id": "sC", "vein": "rC", "x": 10440, "y": 110})
vein("bC0", "blue", [[10380, 150], [10800, 150]])
vein("bCm", "blue", [[10800, 150], [10800, 130], [10950, 130]], {"kind": "basin", "id": "C"})
vein("bCd", "blue", [[10800, 150], [10890, 150]], {"kind": "drain", "id": ""})
fork("fC", "bC0", "bCm", "bCd", "bCd")
channel("cC", "bCd", 10810, 10890, 150, 10850, "tC", "bCd")
basins.append({"id": "C", "x": 10950, "y": 120, "red_vein": "rC", "blue_vein": "bCm", "stir": 300, "second_slab": True, "vessel": "VP"})
# the cistern setting fills the cracked vessel in the Rotunda, and that lifts the door to the Long Ward
gates.append({"id": "gD4", "when": "vessel:VP", "solid": wall(11148)})
foes.append({"kind": "bandager", "x": 10520, "facing": 1})
plans["cistern"] = [["slash", "sC", "sluice:sC"], ["plug", "tC", "basin:C"]]

# ---- the Long Ward: a lantern just inside the door, then the Matron's hall (360 px, nothing in it but her and a bed)
room("long_ward", 11160, 11600, "never"); lanterns.append(11180)
foes.append({"kind": "matron", "x": 11500, "facing": -1})
arena = [11200, 11540]
bed = 11380
solids.append([11562, 40, 12, "wall"])    # the hall's far wall: the Quiet Ward is reached only through the Rotunda's seam
# once she is beaten the door behind has a way back to the Rotunda, from the vessel's side only
warps.append({"id": "shortcut", "at": 11170, "dir": -1, "to": 2470, "face": -1, "needs": "matron"})

# ---- the Quiet Ward (the optional fifth wing, 11600 to 13120), behind the Rotunda's seam
room("cot", 11600, 12080, "seam:cs"); lanterns.append(11620)
warps.append({"id": "from_quiet", "at": 11610, "dir": -1, "to": 2470, "face": -1, "needs": ""})
seams.append({"id": "cs", "x": 11900, "reward": "bruise"})
plans["cot"] = [["rend", "cs", "seam:cs", "quiet"]]
room("bruise_hall", 12080, 12720, "always"); lanterns.append(12100)
foes.append({"kind": "stitcher", "x": 12300, "facing": -1})
foes.append({"kind": "drop", "color": "red", "x": 12560, "facing": -1})
foes.append({"kind": "drop", "color": "blue", "x": 12590, "facing": -1})
room("ledger", 12720, 13120, "always"); lanterns.append(12740)
ledger = 12900
width = 13120

out = {"note": "The Violet Hospice. Slices 5 to 8: the whole Hospice, the Matron, the Quiet Ward. Generated by tools/gen_purple.py.",
       "name": "The Violet Hospice", "width": width, "ground": G, "top": -200,
       "solids": solids, "platforms": platforms, "pits": pits, "lanterns": lanterns, "exit": 11500, "bed": bed, "dock": 40, "ledger": ledger, "warps": warps,
       "foes": foes, "rooms": rooms, "veins": veins, "sluices": sluices, "valves": valves, "forks": forks,
       "channels": channels, "throats": throats, "gates": gates, "plans": plans, "basins": basins,
       "vessels": vessels, "seams": seams, "glass": glass, "arena": arena}
# the lingering survivor (survivors.gd), and the reopening secrets (secrets.gd): stars up to the Rotunda's dome, and the
# ward curtain that an ovation on the stitcher draws
out["survivors"] = [{"id": "nurse", "x": 11000, "line": "THEY CALLED IT A FEVER. IT WAS THE COLOR, TRYING TO LEAVE."}]
out["stars"] = [[2120, 104, 30], [2172, 56, 30], [2224, 8, 30], [2176, -40, 30], [2128, -80, 30]]
out["secrets"] = [
    {"id": "purple_sky", "needs": ["indigo"], "how": "stand", "x": 2196, "floor": -114, "perch": [2176, -114], "art": "dome"},
    {"id": "purple_stage", "needs": ["magenta"], "how": "applause", "x": 1700, "floor": 150, "art": "stage"}]
out["platforms"].append([2164, -114, 64])
json.dump(out, open(__import__("os").path.join(__import__("os").path.dirname(__file__), "..", "purple.json"), "w"), indent=1)
print("ok", len(solids), "solids")
