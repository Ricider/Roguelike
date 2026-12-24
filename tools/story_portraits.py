#!/usr/bin/env python3
"""Pixel portraits of the people who talk to the player in the story campaigns
(tools/story/common.py CAST): 48x48 busts saved x4 in Assets/Story/cast/<id>.png.

    python3 -B tools/story_portraits.py        # all of them + build/previews/cast.png
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import retro_overhaul as R  # noqa: E402
from story.common import CAST  # noqa: E402

OUT = os.path.join(R.ROOT, "Assets", "Story", "cast")
N = 48
INK = (26, 20, 34)

# backdrop and uniform per faction: (dark, light, cloth, trim)
FACTION = {
    "state": ((70, 54, 20), (128, 100, 36), (150, 118, 46), (240, 206, 96)),
    "corporate": ((12, 44, 52), (20, 88, 92), (40, 50, 62), (84, 236, 214)),
    "horde": ((54, 18, 18), (116, 40, 34), (96, 34, 32), (226, 176, 84)),
    "coalition": ((16, 44, 30), (36, 88, 56), (52, 84, 60), (206, 214, 200)),
    "fundamentalists": ((40, 20, 54), (86, 46, 108), (84, 48, 104), (250, 170, 70)),
    "mercenaries": ((46, 18, 16), (90, 40, 34), (62, 56, 54), (190, 60, 48)),
    "insurgents": ((60, 34, 12), (134, 80, 30), (122, 92, 56), (250, 150, 40)),
    "peacekeepers": ((16, 44, 74), (50, 104, 156), (92, 150, 200), (240, 246, 252)),
}
TAN, FAIR, BROWN, DARK, OLIVE, PALE = (214, 160, 118), (238, 194, 160), (164, 108, 74), (110, 70, 50), (196, 146, 100), (232, 208, 190)
GREY, WHITE, BLACK, RED, BLOND, CHEST = (150, 150, 156), (226, 226, 230), (40, 34, 42), (170, 72, 36), (222, 184, 96), (92, 58, 36)

# hair: short, bald, long, bun, curly, mohawk, bob, wild; hat: cap, beret, fur, hood, helmet,
# headset, scarf; face: moustache, beard, longbeard, stubble; extra: glasses, patch, scar, visor, cigar
PEOPLE = {
    "bekir": ("state", TAN, "short", WHITE, "cap", "moustache", [], dict(wide=2, smile=1)),
    "aydar": ("state", OLIVE, "bun", BLACK, "beret", None, [], {}),
    "tufan": ("state", TAN, "bald", GREY, None, "moustache", ["ladle"], dict(wide=3, smile=1)),
    "rask": ("state", PALE, "short", BLACK, None, None, ["glasses", "scar"], dict(wide=-1)),
    "strand": ("corporate", FAIR, "bob", BLOND, None, None, ["earpiece"], dict(suit=1)),
    "roth": ("corporate", OLIVE, "wild", GREY, None, "stubble", ["glasses"], dict(cloth=(226, 230, 234))),
    "herald": None,
    "crow": ("mercenaries", FAIR, "long", BLACK, "tricorn", "stubble", ["patch"], dict(smile=1)),
    "penny": ("mercenaries", DARK, "curly", BLACK, None, None, ["glasses", "pencil"], dict(smile=1)),
    "tusk": ("mercenaries", FAIR, "mohawk", RED, None, "beard", ["tusks"], dict(wide=4, smile=1)),
    "khan": ("horde", TAN, "short", WHITE, "fur", "longbeard", [], {}),
    "saran": ("horde", OLIVE, "long", BLACK, None, None, ["goldring"], dict(smile=1, cloth=(140, 44, 60))),
    "voss": ("horde", FAIR, "short", CHEST, "ushanka", "moustache", ["cigar"], dict(wide=4)),
    "brandt": ("coalition", PALE, "bun", GREY, "cap", None, [], {}),
    "moreau": ("coalition", FAIR, "short", CHEST, None, "thin", [], dict(suit=1, smile=1)),
    "finch": ("coalition", BROWN, "bob", BLACK, "flight", None, [], dict(smile=1)),
    "azar": ("fundamentalists", TAN, "short", GREY, "hood", "longbeard", [], {}),
    "mirel": ("fundamentalists", BROWN, "long", CHEST, "scarf", None, ["scar"], {}),
    "kasim": ("fundamentalists", TAN, "bald", BLACK, None, "thin", ["goldring"], dict(wide=4, smile=1)),
    "dara": ("insurgents", OLIVE, "wild", CHEST, "band", None, ["scar"], dict(smile=1)),
    "baran": ("insurgents", TAN, "bald", WHITE, "flat", "longbeard", [], {}),
    "pip": ("insurgents", TAN, "curly", CHEST, "headset", None, ["freckles"], dict(wide=-2, smile=1, young=1)),
    "osei": ("peacekeepers", DARK, "bun", GREY, None, None, ["earrings"], dict(suit=1)),
    "lindqvist": ("peacekeepers", FAIR, "short", BLOND, "beret", "beard", [], dict(wide=2)),
    "noor": ("peacekeepers", BROWN, "bob", BLACK, None, None, ["glasses", "pencil"], dict(wide=-1)),
}


def tone(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3])


def backdrop(g, faction):
    dark, light = FACTION[faction][:2]
    for y in range(N):
        for x in range(N):
            t = y / N + (((x + y) & 1) * 0.06)
            g.p(x, y, tuple(int(light[i] + (dark[i] - light[i]) * min(1, t)) for i in range(3)))
        if y % 4 == 3:  # a radio screen's scan lines
            for x in range(N):
                c = g.get(x, y)
                g.p(x, y, tone(c, 0.86))


def herald(g):
    """The planning system: a visor of light where a face would be."""
    backdrop(g, "corporate")
    neon = (84, 236, 214)
    g.ellipse(24, 23, 13, 16, INK)
    g.ellipse(24, 23, 12, 15, (34, 44, 58))
    g.ellipse(21, 18, 6, 8, (48, 62, 80))
    g.r(13, 19, 22, 7, INK)
    for x in range(14, 34):
        g.p(x, 22 + (1 if (x // 2) % 3 == 0 else 0) - (2 if x % 7 == 3 else 0), neon)
    g.r(18, 31, 12, 1, neon)
    g.r(21, 33, 6, 1, tone(neon, 0.6))
    for x in (10, 37):
        g.r(x, 17, 2, 10, tone(neon, 0.7))
    g.r(8, 41, 32, 7, INK)
    g.r(9, 42, 30, 6, (34, 44, 58))
    g.r(22, 43, 4, 3, neon)


def person(g, spec):
    faction, skin, hair, hcol, hat, beard, extra, o = spec
    backdrop(g, faction)
    cloth, trim = o.get("cloth", FACTION[faction][2]), FACTION[faction][3]
    w = 10 + o.get("wide", 0) // 2
    shade, lite = tone(skin, 0.78), tone(skin, 1.12)
    hd, hl = tone(hcol, 0.7), tone(hcol, 1.25)
    cx, top, chin = 24, 10, 35
    # hair behind the head
    if hair in ("long", "wild", "bob", "curly"):
        low = {"long": 42, "wild": 35, "bob": 34, "curly": 32}[hair]
        r = w + (4 if hair in ("wild", "curly") else 3)
        g.ellipse(cx, 20, r + 1, 13, INK)
        g.r(cx - r - 1, 19, 2 * r + 3, low - 18, INK)
        g.ellipse(cx, 20, r, 12, hcol)
        g.r(cx - r, 19, 2 * r + 1, low - 19, hcol)
        for x in range(cx - r, cx + r + 1, 3):
            g.r(x, 20, 1, low - 21, hd)
        if hair in ("wild", "curly"):
            for i, x in enumerate(range(cx - r - 1, cx + r + 2, 4)):
                g.disc(x, 11 + abs(x - cx) // 3 + (i % 2), 3, hcol)
                g.p(x, 9 + abs(x - cx) // 3, hl)
    if hair == "bun":
        g.disc(cx + 9, 9, 5, INK)
        g.disc(cx + 9, 9, 4, hcol)
    # shoulders and neck
    sh = 17 + o.get("wide", 0)
    for y in range(37, N):
        half = min(sh, 9 + (y - 37) * 3)
        g.r(cx - half - 1, y, 2 * half + 3, 1, INK)
        g.r(cx - half, y, 2 * half + 1, 1, cloth if y > 38 else tone(cloth, 1.2))
    g.r(cx - 5, 32, 11, 8, INK)
    g.r(cx - 4, 32, 9, 8, shade)
    if o.get("suit"):
        for d in range(8):
            g.r(cx - 7 + d, 39 + d, 15 - 2 * d, 1, (236, 236, 240))
        g.r(cx - 1, 40, 3, 8, trim)
    else:
        g.r(cx - 7, 39, 5, 2, trim)
        g.r(cx + 3, 39, 5, 2, trim)
        g.r(cx, 41, 1, 7, tone(cloth, 0.7))
        g.r(cx - sh + 2, 43, 5, 2, trim)
        g.r(cx + sh - 6, 43, 5, 2, trim)
    # head
    g.ellipse(cx, 23, w + 1, 13, INK)
    g.r(cx - w - 1, 16, 2 * w + 3, 12, INK)
    g.ellipse(cx, 23, w, 12, skin)
    g.r(cx - w, 17, 2 * w + 1, 10, skin)
    for y in range(14, 34):  # light from the left
        for x in range(cx + w // 2 + 1, cx + w + 1):
            if g.get(x, y) == R.rgba(skin):
                g.p(x, y, shade)
    g.r(cx - w + 2, 16, 3, 2, lite)
    for x in (cx - w - 2, cx + w + 1):  # ears
        g.r(x, 21, 2, 5, INK)
        g.r(x if x < cx else x, 22, 1, 3, skin if x < cx else shade)
    # hair on top
    if hair not in ("bald", "mohawk"):
        g.ellipse(cx, 13, w + 1, 6, INK)
        g.ellipse(cx, 13, w, 5, hcol)
        g.r(cx - w, 13, 2, 7, hcol)
        g.r(cx + w - 1, 13, 2, 7, hd)
        g.r(cx - w + 3, 10, 6, 1, hl)
        if hair in ("bob", "long"):
            for d in range(5):
                g.r(cx - w + 1, 14 + d, w - 2 * d + 2, 1, hcol)
    elif hair == "mohawk":
        g.r(cx - 3, 3, 7, 11, INK)
        g.r(cx - 2, 4, 5, 10, hcol)
        g.r(cx - 2, 4, 1, 9, hl)
    else:
        g.r(cx - w, 19, 2, 5, hcol)
        g.r(cx + w - 1, 19, 2, 5, hd)
    # eyes, brows, nose, mouth
    brow = hd if hcol != WHITE else GREY
    for x in (cx - 6, cx + 3):
        g.r(x, 20, 4, 1, brow)
        g.r(x, 22, 4, 2, (246, 246, 250))
        g.r(x + 1, 22, 2, 2, INK)
        if o.get("young"):
            g.r(x + 1, 21, 2, 3, INK)
            g.p(x + 1, 21, (255, 255, 255))
    g.r(cx, 23, 2, 4, shade)
    g.r(cx - 1, 26, 3, 1, tone(skin, 0.62))
    lip = tone(skin, 0.52)
    g.r(cx - 3, 30, 7, 1, lip)
    if o.get("smile"):
        g.p(cx - 4, 29, lip)
        g.p(cx + 4, 29, lip)
    # beards
    if beard in ("beard", "longbeard"):
        low = 37 if beard == "beard" else 44
        for y in range(26, low):
            half = w - max(0, (y - 32)) * (1 if beard == "longbeard" else 2) // (2 if beard == "longbeard" else 1)
            if half <= 0:
                continue
            for x in range(cx - half, cx + half + 1):
                if abs(x - cx) > w - 3 - max(0, y - 28) or y > 31 or y == 28:
                    g.p(x, y, hcol if (x + y) % 4 else hd)
        g.r(cx - 3, 30, 7, 1, lip)
    if beard == "moustache":
        g.r(cx - 6, 28, 13, 2, hcol)
        g.r(cx - 7, 29, 3, 2, hcol)
        g.r(cx + 5, 29, 3, 2, hd)
        g.r(cx, 28, 1, 1, hd)
    if beard == "thin":
        g.r(cx - 4, 28, 9, 1, hd)
        g.r(cx - 1, 33, 3, 2, hd)
    if beard == "stubble":
        for y in range(27, 35):
            for x in range(cx - w + 1, cx + w):
                if (x + y) % 2 and g.get(x, y) in (R.rgba(skin), R.rgba(shade)):
                    g.p(x, y, tone(skin, 0.7))
    # hats
    b = cx - w - 2
    bw = 2 * w + 5
    if hat == "cap":
        g.r(b - 1, 6, bw + 2, 8, INK)
        g.r(b, 7, bw, 6, cloth)
        g.r(b + 1, 5, bw - 2, 2, tone(cloth, 1.15))
        g.r(b, 11, bw, 2, trim)
        g.r(b + 1, 14, bw - 2, 2, INK)
        g.disc(cx, 8, 2, trim)
    elif hat in ("beret", "flat"):
        g.ellipse(cx - 2, 10, w + 4, 5, INK)
        g.ellipse(cx - 2, 10, w + 3, 4, trim if faction == "peacekeepers" and False else tone(cloth, 0.8))
        g.r(b, 13, bw, 2, INK)
        if hat == "beret":
            g.disc(cx + 6, 10, 2, trim)
        else:
            g.r(b - 2, 13, 9, 2, tone(cloth, 0.6))
    elif hat in ("fur", "ushanka"):
        fur = (120, 92, 66) if hat == "fur" else (90, 84, 82)
        g.r(b - 1, 5, bw + 2, 10, INK)
        g.r(b, 6, bw, 8, fur)
        for x in range(b, b + bw):
            for y in range(6, 14):
                if (x * 7 + y * 5) % 4 == 0:
                    g.p(x, y, tone(fur, 0.7))
        if hat == "fur":
            g.ellipse(cx, 5, w - 2, 5, INK)
            g.ellipse(cx, 5, w - 3, 4, tone(cloth, 1.2))
            g.disc(cx, 9, 2, trim)
        else:
            for x in (b - 2, b + bw - 2):
                g.r(x - 1, 12, 6, 15, INK)
                g.r(x, 12, 4, 14, fur)
            g.disc(cx, 9, 2, (220, 50, 40))
    elif hat == "tricorn":
        g.ellipse(cx, 11, w + 8, 4, INK)
        g.ellipse(cx, 10, w + 7, 3, (54, 42, 48))
        g.r(cx - w, 3, 2 * w + 1, 7, INK)
        g.r(cx - w + 1, 4, 2 * w - 1, 6, (66, 52, 58))
        g.r(cx - w - 4, 11, 2 * w + 9, 1, trim)
    elif hat == "hood":
        for y in range(3, 40):
            out = min(w + 6, 5 + (y - 3) * 2)
            for x in range(cx - out, cx + out + 1):
                inner = ((x - cx) / (w + 0.5)) ** 2 + ((y - 24) / 12.5) ** 2 < 1.0
                if not inner and not (y > 27 and abs(x - cx) < w):
                    edge = abs(x - cx) >= out - 0
                    g.p(x, y, INK if edge else (cloth if x < cx + 4 else tone(cloth, 0.75)))
        g.r(cx - 4, 9, 9, 1, trim)
        g.disc(cx, 8, 1, trim)
    elif hat == "scarf":
        g.r(b, 9, bw, 4, INK)
        g.r(b + 1, 9, bw - 2, 3, trim)
        g.r(cx - 8, 36, 17, 5, INK)
        g.r(cx - 7, 36, 15, 4, trim)
        g.r(cx - 7, 38, 15, 1, tone(trim, 0.7))
    elif hat == "band":
        g.r(b, 13, bw, 4, INK)
        g.r(b + 1, 14, bw - 2, 2, trim)
        g.r(b - 2, 15, 3, 7, trim)
    elif hat == "headset":
        for x in (b - 1, b + bw - 3):
            g.r(x - 1, 18, 6, 9, INK)
            g.r(x, 19, 4, 7, (90, 96, 110))
        g.r(b + 2, 6, bw - 4, 2, INK)
        g.r(b + 3, 7, bw - 6, 1, (120, 126, 140))
        g.ln(b + 1, 27, cx - 5, 32, INK)
        g.r(cx - 6, 31, 3, 2, (220, 60, 50))
    elif hat == "flight":
        g.ellipse(cx, 12, w + 3, 8, INK)
        g.ellipse(cx, 12, w + 2, 7, (110, 72, 44))
        for x in (b - 1, b + bw - 3):
            g.r(x, 14, 4, 15, INK)
            g.r(x + 1, 14, 2, 14, (110, 72, 44))
        for x in (cx - 8, cx + 1):  # goggles pushed up
            g.r(x, 8, 8, 6, INK)
            g.r(x + 1, 9, 6, 4, (130, 200, 220))
            g.r(x + 1, 9, 2, 1, (240, 250, 255))
    # odds and ends
    gold = (250, 210, 90)
    if "glasses" in extra:
        for x in (cx - 8, cx + 2):
            for i in range(7):
                g.p(x + i, 20, INK), g.p(x + i, 25, INK)
            for j in range(6):
                g.p(x, 20 + j, INK), g.p(x + 6, 20 + j, INK)
            g.p(x + 1, 21, (255, 255, 255))
        g.r(cx - 1, 22, 3, 1, INK)
    if "patch" in extra:
        g.ln(cx - w, 16, cx + w, 23, INK)
        g.r(cx + 2, 20, 6, 5, INK)
    if "scar" in extra:
        g.ln(cx - 7, 24, cx - 5, 29, tone(skin, 1.3))
    if "earpiece" in extra:
        g.r(cx + w, 23, 2, 3, trim)
        g.ln(cx + w, 26, cx + 5, 30, trim)
    if "pencil" in extra:
        g.ln(cx + w - 1, 17, cx + w + 4, 12, gold, 2)
    if "ladle" in extra:
        g.ln(38, 47, 41, 31, (180, 186, 196), 2)
        g.disc(42, 28, 4, INK)
        g.disc(42, 28, 3, (200, 206, 216))
    if "tusks" in extra:
        g.r(cx - 5, 30, 2, 4, WHITE)
        g.r(cx + 4, 30, 2, 4, WHITE)
    if "goldring" in extra or "earrings" in extra:
        g.r(cx - w - 2, 26, 2, 3, gold)
        g.r(cx + w + 1, 26, 2, 3, gold)
    if "cigar" in extra:
        g.r(cx + 3, 30, 8, 2, (120, 76, 44))
        g.r(cx + 11, 30, 1, 2, (255, 120, 50))
    if "freckles" in extra:
        for x in (cx - 7, cx - 5, cx + 4, cx + 6):
            g.p(x, 26, tone(skin, 0.66))


def draw(id):
    g = R.Pix(N, N)
    if PEOPLE[id] is None:
        herald(g)
    else:
        person(g, PEOPLE[id])
    trim = FACTION["corporate"][3] if PEOPLE[id] is None else FACTION[PEOPLE[id][0]][3]
    for i in range(N):  # frame
        for x, y in ((i, 0), (i, N - 1), (0, i), (N - 1, i)):
            g.p(x, y, trim)
    return g


def main():
    assert set(PEOPLE) == set(CAST), set(PEOPLE) ^ set(CAST)
    os.makedirs(OUT, exist_ok=True)
    shots = []
    for id in CAST:
        g = draw(id)
        g.save(os.path.join(OUT, id + ".png"), 4)
        shots.append(g)
    prev = os.path.join(R.ROOT, "build", "previews")
    os.makedirs(prev, exist_ok=True)
    R.sheet(shots, 8, 3, os.path.join(prev, "cast.png"))
    print("%d portraits" % len(shots))


if __name__ == "__main__":
    main()
