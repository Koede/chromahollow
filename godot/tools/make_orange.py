#!/usr/bin/env python3
"""Writes godot/orange.json, the Amber Hearth's level, from a short description of its rooms.

Rooms are built from design doc section 9, a station at a time. Every shine start (a wick end she lights
by holding her beam on it) hangs at the height of her shield, 24 px above her feet, so a level beam finds
it. `hearth_plan` is what the bot does in each room and what the tests prove. Run from the repo root:
    python3 godot/tools/make_orange.py
"""
import json
import os

G = 150            # the ground
BEAM = 24          # her shield (the shine's start) is this far above her feet
GATE_H = 130       # a gate is taller than any jump of hers


def end(id, x, y):
    return {"id": id, "x": x, "y": y, "kind": "end"}


def node(id, x, y, kind):
    return {"id": id, "x": x, "y": y, "kind": kind}


nodes, edges, solids, machines, foes, bakers, plan, rooms = [], [], [], [], [], [], [], []
_mark = [0, 0]


def room(id, at, past, n0, e0):
    """A room's own wicks and braziers: she leaves it unsolved, behind her, and it is as it began."""
    rooms.append({"id": id, "at": at, "past": past, "nodes": [n["id"] for n in nodes[n0:]], "edges": [e["id"] for e in edges[e0:]]})


def solid(*s):
    solids.append(list(s))
    return len(solids) - 1


# --- The Watch Steps, x 0 to 800 ---------------------------------------------------------------------
# 1.1 The first fire. The baker lights a 134 px wick that runs along the floor to a bowl at a gate.
# (The wick hangs at the height of her shield, not on the floor: she is faster than a front, and one on the floor
# would catch her from behind on her first steps. A hearthstone, so the gate stays open for good.)
n0, e0 = len(nodes), len(edges)
nodes += [end("A1", 36, G - BEAM), node("B1", 170, G - BEAM, "stone")]
edges += [{"id": "e11", "a": "A1", "b": "B1"}]
g1 = solid(180, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g1", "fed": "B1", "solid": g1}]
bakers += [{"node": "A1", "at": 16}]
plan += [{"id": "1.1", "at": 0, "past": 200, "do": [{"wait": "B1", "stand": 30, "gate": "g1"}]}]
room("1.1", 0, 200, n0, e0)

# 1.2 The shine. A pit wider than any jump (the sim's longest is about 190 px, so 230); its drawbridge winch
# is fed by a hearthstone at the end of a 146 px wick whose start is across the pit.
n0, e0 = len(nodes), len(edges)
PIT0, PIT1 = 250, 480
pits = [[PIT0, PIT1]]
# She shines from a ledge 16 px up so her beam is not the one that finds the second start of 1.3 down the road.
LEDGE = G - 16
solid(200, LEDGE, PIT0 - 200, "plateau")
nodes += [end("S2", 530, LEDGE - BEAM), node("W2", 470, 40, "stone")]
edges += [{"id": "e12", "a": "S2", "b": "W2", "via": [[530, 40]]}]
br2 = solid(PIT0, G, PIT1 - PIT0, "bridge", G + 6)
machines += [{"type": "gate", "id": "br2", "fed": "W2", "solid": br2, "bridge": True}]
plan += [{"id": "1.2", "at": 200, "past": 500, "do": [
    {"shine": "S2", "stand": 240, "face": 1, "edge": "e12"},
    {"wait": "W2", "stand": 240, "gate": "br2"}]}]
room("1.2", 200, 500, n0, e0)

# 1.3 The first tender and the beacon. Three ledges climb to the beacon; a wick starts at a soot patch and runs
# up them. The tender's fire on the patch lights it, or she shines the second start.
n0, e0 = len(nodes), len(edges)
solid(670, 134, 40, "plateau")
solid(710, 118, 40, "plateau")
solid(750, 102, 50, "plateau")
nodes += [end("A3", 570, G - 2), node("J3", 610, G - 2, "junction"), end("S3", 630, G - BEAM), node("BC3", 785, 100, "beacon")]
edges += [{"id": "e31", "a": "A3", "b": "J3", "soot": [20]},
          {"id": "e32", "a": "J3", "b": "S3"},
          {"id": "e33", "a": "J3", "b": "BC3", "via": [[670, 148], [670, 132], [710, 132], [710, 116], [750, 116], [750, 100]]}]
foes += [{"kind": "tender", "x": 650, "facing": -1}]
plan += [{"id": "1.3", "at": 500, "past": 800, "do": [
    {"shine": "S3", "stand": 560, "face": 1, "edge": "e31"},
    {"wait": "BC3"}]}]
room("1.3", 500, 800, n0, e0)


# --- The Kilns, x 800 to 2000 ------------------------------------------------------------------------
# A hanging wick is at the height of her chest (a slash cuts it) or of her shield (the shine finds its end). Rooms where
# she shines stand her on a ledge 16 to 20 px up, so her beam is not the one that finds a start further along the line.
heats, drops = [], []

# 2.1 The fork. A wick from a start on the far side of the room runs 181 px to a junction. Outlet A climbs to a bowl
# that opens the gate. Outlet B runs to a hanging bowl that lets three wickrunners down onto the floor wick, and she
# can cut it at x 1050 from her ledge (a slash is red, the shine yellow: two stances in 147 frames).
# (B hangs at 102, above her feet on the ledge: a wick at foot height would burn her where she stands to cut it.
# A, a hearthstone, opens the gate for good.)
n0, e0 = len(nodes), len(edges)
LEDGE2 = G - 20
solid(1020, LEDGE2, 50, "plateau")
nodes += [end("S21", 830, LEDGE2 - BEAM), node("J21", 1010, 102, "junction"), node("GA", 1110, 60, "stone"),
          node("HB", 1130, 102, "bowl"), end("F1", 1150, G - 2), end("F2", 900, G - 2)]
edges += [{"id": "e21", "a": "S21", "b": "J21"},
          {"id": "e21a", "a": "J21", "b": "GA", "via": [[1050, 60]]},
          {"id": "e21b", "a": "J21", "b": "HB"},
          {"id": "fl21", "a": "F1", "b": "F2"}]
g21 = solid(1145, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g21", "fed": "GA", "solid": g21}]
drops += [{"node": "HB", "edge": "fl21", "s": 10, "dir": 1, "n": 3, "gap": 24}]
plan += [{"id": "2.1", "at": 800, "past": 1150, "do": [
    {"shine": "S21", "stand": 1040, "face": -1, "edge": "e21"},
    {"cut": "e21b", "stand": 1040, "face": 1},
    {"wait": "GA", "stand": 1100, "gate": "g21"}]}]
room("2.1", 800, 1150, n0, e0)

# 2.2 The grates. Three heat grates of 48 px, 60 frames apart, between the entry and a gate; a 230 px wick along the
# top is shone from the entry, and she crosses by the wave in the 153 frames its front takes (the gate holds 360).
n0, e0 = len(nodes), len(edges)
nodes += [end("S22", 1190, G - BEAM), node("B22", 1420, G - BEAM, "bowl")]
edges += [{"id": "e22", "a": "S22", "b": "B22"}]
g22 = solid(1432, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g22", "fed": "B22", "solid": g22}]
for i, hx in enumerate([1224, 1296, 1368]):
    machines += [{"type": "heat", "x": hx, "w": 48, "phase": 60 * i}]
plan += [{"id": "2.2", "at": 1150, "past": 1450, "do": [
    {"shine": "S22", "stand": 1170, "face": 1, "edge": "e22"},
    {"wait": "B22", "stand": 1415, "gate": "g22"}]}]
room("2.2", 1150, 1450, n0, e0)

# 2.3 The hound hall. A 120 px floor wick from a soot patch to a hearthstone that latches the exit gate; the hound's
# lunge, ending on the patch, lights it, or she shines the second start.
n0, e0 = len(nodes), len(edges)
nodes += [end("A23", 1560, G - 2), node("ST23", 1680, G - 2, "stone"), end("S23", 1700, G - BEAM)]
edges += [{"id": "e23a", "a": "A23", "b": "ST23", "soot": [20]}, {"id": "e23b", "a": "S23", "b": "ST23"}]
g23 = solid(1740, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g23", "fed": "ST23", "solid": g23}]
foes += [{"kind": "hearth_hound", "x": 1500, "facing": 1}]
plan += [{"id": "2.3", "at": 1450, "past": 1750, "do": [
    {"shine": "S23", "stand": 1620, "face": 1, "edge": "e23b", "until": "ST23"},
    {"wait": "ST23", "gate": "g23"}]}]
room("2.3", 1450, 1750, n0, e0)

# 2.4 The beacon kiln. A wick from a start at the lantern climbs to a junction up high; outlet A runs on to the main
# beacon; outlet B drops 90 px to a heat bank that would flare the beacon's landing. She cuts B from a ledge at x 1940.
n0, e0 = len(nodes), len(edges)
LEDGE4 = G - 16
solid(1880, LEDGE4, 50, "plateau")
nodes += [end("S24", 1770, LEDGE4 - BEAM), node("J24", 1920, 60, "junction"), node("BC4", 1985, 60, "beacon"), node("HBL", 1940, G - 2, "bowl")]
edges += [{"id": "e24", "a": "S24", "b": "J24"},
          {"id": "e24a", "a": "J24", "b": "BC4"},
          {"id": "e24b", "a": "J24", "b": "HBL", "via": [[1940, 60]]}]
machines += [{"type": "heat", "x": 1950, "w": 48, "phase": 0, "fed": "HBL"}]
foes += [{"kind": "tender", "x": 1975, "facing": -1}]
plan += [{"id": "2.4", "at": 1750, "past": 2000, "do": [
    {"shine": "S24", "stand": 1900, "face": -1, "edge": "e24"},
    {"cut": "e24b", "stand": 1908, "face": 1},
    {"wait": "BC4"}]}]
room("2.4", 1750, 2000, n0, e0)

lv = {
    "note": "The Amber Hearth, orange world. Generated by godot/tools/make_orange.py: edit that, not this. Lanterns at the "
            "head of every station (design doc section 3). Borrows Gray Hollow's picture as a backdrop until the stage "
            "has its own bake. `hearth_plan` is what the bot does in each room and what the tests prove.",
    "width": 5160, "ground": G, "top": -350,
    "solids": solids, "platforms": [], "pits": pits,
    "lanterns": [0, 800, 1750, 2000, 2600, 3000, 3800, 4200],
    "wicks": {"nodes": nodes, "edges": edges},
    "machines": machines, "foes": foes, "bakers": bakers, "drops": drops, "rooms": rooms,
    "hearth_plan": plan,
}

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "orange.json")
with open(out, "w") as f:
    json.dump(lv, f, indent=1)
    f.write("\n")
print("wrote", os.path.normpath(out))
