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
nodes += [end("S22", 1190, G - BEAM), node("B22", 1420, G - BEAM, "stone")]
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


# --- The Ash Market, x 2000 to 3000 --------------------------------------------------------------------
import math


def fit(a, b, length, id=None):
    """The via point that bends a wick from a to b (x, y) up into an arch so that it runs `length` px."""
    mx = (a[0] + b[0]) / 2.0
    lo, hi = -600.0, (a[1] + b[1]) / 2.0     # the peak is above the chord: y from far up down to the chord's middle
    for _ in range(60):
        my = (lo + hi) / 2.0
        d = math.dist(a, (mx, my)) + math.dist((mx, my), b)
        if d > length:
            lo = my      # too long: bring the peak down toward the chord
        else:
            hi = my
    return [[round(mx, 1), round(my, 1)]]


# A shine from the ground has its beam at G - BEAM; from a stall 20 px up at G - 20 - BEAM, so two starts on one
# wall of the room are told apart by where she stands (an old rule here: the beam lights every start it crosses).
ST = G - 20
SB = ST - BEAM
GB = G - BEAM

# 3.1 The stalls. A double bowl at x 2280 wants the fronts of two wicks within 30 frames of each other. W31a is 300 px
# (200 frames) from a start on the ground, W2 is 150 px (100 frames) from a start she shines from a stall; the cool-down
# of the shine (60 frames) is what sets the time between.
n0, e0 = len(nodes), len(edges)
solid(2105, ST, 60, "plateau")
nodes += [end("S31a", 2020, GB), end("S31b", 2140, SB), node("DB31", 2280, 100, "double_stone")]
edges += [{"id": "w31a", "a": "S31a", "b": "DB31", "via": fit((2020, GB), (2280, 100), 300)},
          {"id": "w31b", "a": "S31b", "b": "DB31", "via": fit((2140, SB), (2280, 100), 150)}]
g31 = solid(2292, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g31", "fed": "DB31", "solid": g31}]
plan += [{"id": "3.1", "at": 2000, "past": 2300, "do": [
    {"shine": "S31a", "stand": 2004, "face": 1, "edge": "w31a"},
    {"shine": "S31b", "stand": 2115, "face": 1, "edge": "w31b"},
    {"wait": "DB31", "stand": 2200, "gate": "g31"}]}]
room("3.1", 2000, 2300, n0, e0)

# 3.2 The long wick. A double hearthstone at x 2580 is fed by W3 (300 px) and W4 (150 px) from a junction. Lit together,
# W4 is far too early. She slashes W4 just past the junction first so it is a stub, shines the start (from a stall,
# so the beam misses the cut), and relights the stub's cut end from the ground when its front will arrive with W3's.
n0, e0 = len(nodes), len(edges)
solid(2380, ST, 30, "plateau")
JX, JY = 2440, GB
nodes += [end("S32", 2425, SB), node("J32", JX, JY, "junction"), node("DS32", 2580, 100, "double_stone")]
edges += [{"id": "tr32", "a": "S32", "b": "J32"},
          {"id": "w32a", "a": "J32", "b": "DS32", "via": fit((JX, JY), (2580, 100), 300)},
          {"id": "w32b", "a": "J32", "b": "DS32", "via": [[2500, GB]]}]
g32 = solid(2588, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g32", "fed": "DS32", "solid": g32}]
foes += [{"kind": "tender", "x": 2520, "facing": -1}]
plan += [{"id": "3.2", "at": 2300, "past": 2600, "do": [
    {"cut": "w32b", "stand": 2424, "face": 1},
    {"shine": "S32", "stand": 2390, "face": 1, "edge": "tr32"},
    {"shine": "stub", "stand": 2424, "face": 1, "fire": "w32b", "after": "tr32", "delay": 120},
    {"wait": "DS32", "stand": 2560, "gate": "g32"}]}]
room("3.2", 2300, 2600, n0, e0)

# 3.3 The crowd. A floor wick under a soot patch in the middle of the room runs to a hearthstone that holds the exit
# gate; two tenders and a hound are in the way. Any foe's fire on the patch lights it, or she shines the second start
# (the gate behind it stops the beam) in a quiet moment.
n0, e0 = len(nodes), len(edges)
nodes += [end("A33", 2680, G - 2), node("ST33", 2780, G - 2, "stone"), end("S33", 2760, GB)]
edges += [{"id": "e33a", "a": "A33", "b": "ST33", "soot": [20]}, {"id": "e33b", "a": "S33", "b": "ST33"}]
g33 = solid(2788, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g33", "fed": "ST33", "solid": g33}]
foes += [{"kind": "tender", "x": 2740, "facing": -1}, {"kind": "tender", "x": 2765, "facing": -1}, {"kind": "hearth_hound", "x": 2650, "facing": 1}]
plan += [{"id": "3.3", "at": 2600, "past": 2800, "do": [
    {"shine": "S33", "stand": 2640, "face": 1, "edge": "e33b", "until": "ST33"},
    {"wait": "ST33", "gate": "g33"}]}]
room("3.3", 2600, 2800, n0, e0)

# 3.4 The beacon. The main beacon, a double hearthstone at x 2990, is fed by W5 (300 px, 200 frames) from a start she
# shines from a ledge, and W6 (110 frames) from a start on the ground across three heat grates. The walk over the grates,
# by the wave, is the delay between the two shines (the second cannot come sooner than 60 frames after the first).
n0, e0 = len(nodes), len(edges)
solid(2805, ST, 40, "plateau")
nodes += [end("S34a", 2860, SB), end("S34b", 2975, GB), node("BC34", 2990, 60, "double_stone")]
edges += [{"id": "w5", "a": "S34a", "b": "BC34", "via": fit((2860, SB), (2990, 60), 300)},
          {"id": "w6", "a": "S34b", "b": "BC34", "via": fit((2975, GB), (2990, 60), 165)}]
# A low pillar past the grates stops a level beam, so the start on the ground can only be shone from beyond them.
solid(2942, G - 30, 8, "wall")
for i, hx in enumerate([2850, 2882, 2914]):
    machines += [{"type": "heat", "x": hx, "w": 24, "phase": 60 * i}]
plan += [{"id": "3.4", "at": 2800, "past": 3000, "do": [
    {"shine": "S34a", "stand": 2815, "face": 1, "edge": "w5", "sync": True},
    {"shine": "S34b", "stand": 2962, "face": 1, "edge": "w6", "after": "w5", "delay": 70},
    {"wait": "BC34", "stand": 2966}]}]
room("3.4", 2800, 3000, n0, e0)


# --- The Long Table, x 3000 to 4200 ----------------------------------------------------------------------
# 4.1 The tabletops. The floor is a pit of coals (a fall is one hit and back to the lantern); the way on is five tables
# of 60 px with 50 px gaps, 500 px in all (the doc's 90 and 20: her width takes 9 px off a gap and a fall of under 16 px is vaulted out of, so a gap that costs her something is wide). Wickrunners ride a wick along the tops toward her: the first wick lets them go
# when she steps on the first table, and she slashes it from there so that they drop at the gap (a cut is 24 px, and a
# slash takes about 45 frames); the second starts mid-room, when she steps on the third table, and is cut the same way.
# Every post is a junction so the shine finds nothing here. (The doc's runners leave at once; these wait 40 frames, the
# time to read the wick glow, so that the cut is made in time with 30 frames to spare.)
n0, e0 = len(nodes), len(edges)
TB = G - 20                      # a table's top
TW = G - 22                      # the wick along it, at the height of her feet
pits += [[3030, 3530]]   # (the lantern puts her back at 3014: on the ground, not in the coals)
for k in range(5):
    solid(3020 + 110 * k, TB, 60, "plateau", TB + 8)
nodes += [node("P41a", 3036, TW, "junction"), node("Q41a", 3250, TW, "junction"),
          node("P41b", 3276, TW, "junction"), node("Q41b", 3522, TW, "junction")]
edges += [{"id": "R41a", "a": "P41a", "b": "Q41a"}, {"id": "R41b", "a": "P41b", "b": "Q41b"}]
drops += [{"at": 3022, "until": 3520, "edge": "R41a", "s": 204, "dir": -1, "n": 3, "gap": 24, "d0": 40},
          {"at": 3245, "until": 3520, "edge": "R41b", "s": 236, "dir": -1, "n": 3, "gap": 24, "d0": 40}]
plan += [{"id": "4.1", "at": 3000, "past": 3520, "do": [
    {"cut": "R41a", "stand": 3028, "face": 1},
    {"clear": "R41a", "stand": 3028},
    {"cut": "R41b", "stand": 3252, "face": 1},
    {"clear": "R41b", "stand": 3252}]}]
room("4.1", 3000, 3520, n0, e0)

# 4.2 The bellows. A bellows-man at x 3760 is fed by a wick along the floor from a bowl at x 3552. The first cut point,
# x 3590, is 170 px from it, outside its 120 px jet; the second, x 3625, is 135. A cut 130 px or more from it makes it gutter
# for 240 frames, open to every blow (about two strings and an axe); if it lives, it rekindles and a second cut puts it out again.
n0, e0 = len(nodes), len(edges)
nodes += [node("BW42", 3552, G - 24, "bowl"), node("FB42", 3760, G - 2, "junction")]
edges += [{"id": "F42", "a": "BW42", "b": "FB42", "via": [[3552, G - 2]]}]
foes += [{"kind": "bellows", "x": 3760, "facing": -1, "feed": "F42", "roam": 0}]   # (it keeps its post: one who took the kitchen route left it alive, and it must not creep to the head of the table)
plan += [{"id": "4.2", "at": 3520, "past": 3800, "do": [
    {"cut": "F42", "stand": 3558, "face": 1}]}]
room("4.2", 3520, 3800, n0, e0)

# 4.3 The kitchen. A way over 4.2 for one who cannot get past the bellows-man: from the last table, a double jump up to a
# counter that runs over the road (the bellows-man's jet runs along the floor and does not reach her up there), over two
# heat grates, to a ledge past the lantern at 3800, and down onto the road at 3860. The grates are in the counter's own
# floor (y), so the road below is not scorched, and the counter is a thin shelf (a ceiling for the road, 92 px up: a jump of hers under it still clears a jet).
CTOP = G - 100
solid(3560, CTOP, 230, "plateau", CTOP + 8)
solid(3795, G - 50, 65, "plateau", G - 42)
for i, hx in enumerate([3600, 3660]):
    machines += [{"type": "heat", "x": hx, "w": 24, "phase": 60 * i, "y": CTOP}]

# 4.4 The head of the table. A bellows-man at x 4080 guards a gate fed by a double hearthstone at x 4090. A wick W1 runs 130 px
# (87 frames) from a start at x 3912 to a junction (high, at x 3850); its outlet A (250 px, 167 frames) goes on to the
# hearthstone, and its outlet B runs down and along the floor to the bellows-man, with a cut point at x 3950 (the gap starts at
# x 3938, 142 px from him: more than the 130 that starves him, and a step outside his 160 of sight). The second start, W2, is
# 250 px of wick of its own to the same stone. She shines the first start from the stall (20 px up), steps down, slashes B and
# shines the second start from the ground, 80 to 117 frames after the first (the cool-down of the shine is what makes it 80 at
# the earliest): the fronts meet within 30 frames. The two beams are 20 px apart and cannot light each other's start. The doc's
# numbers do not add up on the road (a 150 px outlet cannot reach a stone 190 px away, and 4.3's ledge hangs over x 3860), so the
# bellows-man stands at 4080 and the outlets are as long as the road needs, and equal, which keeps the doc's window. Both beams
# go right, so that nothing behind her (the cut wicks of 4.1) is lit.
n0, e0 = len(nodes), len(edges)
solid(3876, ST, 30, "plateau")
JX4 = 3850
nodes += [end("S44a", 3912, SB), node("J44", JX4, 60, "junction"), node("FB44", 4080, G - 2, "junction"),
          end("S44b", 4012, GB), node("DS44", 4090, 70, "double_stone")]
edges += [{"id": "tr44", "a": "S44a", "b": "J44", "via": fit((3912, SB), (JX4, 60), 130)},
          {"id": "b44", "a": "J44", "b": "FB44", "via": [[JX4, G - 2]]},
          {"id": "a44", "a": "J44", "b": "DS44", "via": fit((JX4, 60), (4090, 70), 250)},
          {"id": "w44b", "a": "S44b", "b": "DS44", "via": fit((4012, GB), (4090, 70), 250)}]
foes += [{"kind": "bellows", "x": 4080, "facing": -1, "feed": "b44"}]
g44 = solid(4104, G - GATE_H, 12, "gate")
machines += [{"type": "gate", "id": "g44", "fed": "DS44", "solid": g44}]

# 4.5 The last beacon. The hearthstone's own wick, 100 px (67 frames), runs on to the main beacon at x 4180 over the flat road
# (a ramp of low steps stopped her, with no auto-step in the sim: she walks). (The wick belongs to this room's list, not a room of its own: it burns after she has left the
# head of the table, and a room she has left is put back as it began.)
nodes += [node("BC45", 4180, 70, "beacon")]
edges += [{"id": "rl45", "a": "DS44", "b": "BC45", "via": fit((4090, 70), (4180, 70), 100), "relay": True}]
plan += [{"id": "4.4", "at": 3800, "past": 4100, "do": [
    {"shine": "S44a", "stand": 3891, "face": 1, "edge": "tr44"},
    {"cut": "b44", "stand": 3918, "face": 1},
    {"shine": "S44b", "stand": 3918, "face": 1, "edge": "w44b", "after": "tr44", "delay": 80},
    {"wait": "DS44", "stand": 4020, "gate": "g44"}]},
    {"id": "4.5", "at": 4100, "past": 4200, "do": [
    {"wait": "BC45", "stand": 4172}]}]
room("4.4", 3800, 4200, n0, e0)

# 4.6 The Hearth Hall, x 4260 to 5100: the Hearthwarden. Flat floor, a hall to itself, no door but the one she came in by (the
# fight shuts it behind her; see `_story_hearthwarden`). It stands by its great hearth at x 4900 (the boss's `home`). Its fire is
# fed by the draught cord, a dry wick that hangs at the height of her shield along the floor of the hall from x 4340 to
# x 4860: a red slash (the third cut) that cuts it 130 px or more from the Warden starves it for 200 frames, twice a fight. The
# cord is a room of its own, so it is whole again on a respawn and when she goes back out of the hall.
n0, e0 = len(nodes), len(edges)
nodes += [node("HC0", 4340, GB, "junction"), node("HC1", 4860, GB, "junction")]
edges += [{"id": "hw_feed", "a": "HC0", "b": "HC1", "via": []}]
foes += [{"kind": "hearthwarden", "x": 4900, "facing": -1, "feed": "hw_feed"}]
room("4.6", 4240, 5160, n0, e0)

lv = {
    "note": "The Amber Hearth, orange world. Generated by godot/tools/make_orange.py: edit that, not this. Lanterns at the "
            "head of every station (design doc section 3). Borrows Gray Hollow's picture as a backdrop until the stage "
            "has its own bake. `hearth_plan` is what the bot does in each room and what the tests prove.",
    "width": 5160, "ground": G, "top": -350,
    "solids": solids, "platforms": [], "pits": pits,
    "lanterns": [0, 800, 1750, 2000, 2600, 3000, 3800, 4200],
    "arena": [4260, 5100], "hearth": 5040, "exit": 5130,
    "wicks": {"nodes": nodes, "edges": edges},
    "machines": machines, "foes": foes, "bakers": bakers, "drops": drops, "rooms": rooms,
    "hearth_plan": plan,
}

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "orange.json")
with open(out, "w") as f:
    json.dump(lv, f, indent=1)
    f.write("\n")
print("wrote", os.path.normpath(out))
