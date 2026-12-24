#!/usr/bin/env python3
"""Vector art for the interface: nation flags, icons and modifier badges.

    python3 tools/make_svg_art.py

Writes Assets/Players/<nation>/flag_hd.svg (3:2 cloths, also waved on the 3D map),
Assets/UI/icons/<name>.svg and Assets/UI/modifiers/<name>.svg. Only shapes and
gradients are used (Godot's SVG importer has no text or filters). Then let Godot import.
"""
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def write(path, w, h, body, defs=""):
    path = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><defs>%s</defs>%s</svg>\n' % (w, h, w, h, defs, body))


def star(cx, cy, r, fill, n=5, inner=0.40, rot=-90, extra=""):
    pts = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180.0 / n)
        q = r if i % 2 == 0 else r * inner
        pts.append("%.1f,%.1f" % (cx + math.cos(a) * q, cy + math.sin(a) * q))
    return '<polygon points="%s" fill="%s" %s/>' % (" ".join(pts), fill, extra)


def lin(i, *stops, x2=0, y2=1):
    s = "".join('<stop offset="%s" stop-color="%s"/>' % (o, c) for o, c in stops)
    return '<linearGradient id="%s" x1="0" y1="0" x2="%s" y2="%s">%s</linearGradient>' % (i, x2, y2, s)


def rad(i, *stops):
    s = "".join('<stop offset="%s" stop-color="%s"/>' % (o, c) for o, c in stops)
    return '<radialGradient id="%s" cx="0.5" cy="0.4" r="0.7">%s</radialGradient>' % (i, s)


W, H = 600, 400


def rect(x, y, w, h, c, extra=""):
    return '<rect x="%s" y="%s" width="%s" height="%s" fill="%s" %s/>' % (x, y, w, h, c, extra)


def circ(x, y, r, c, extra=""):
    return '<circle cx="%s" cy="%s" r="%s" fill="%s" %s/>' % (x, y, r, c, extra)


def path(d, c, extra=""):
    return '<path d="%s" fill="%s" %s/>' % (d, c, extra)


def flags():
    out = {}
    # Insurgents: an orange sun rising over dark hills on ochre
    b = rect(0, 0, W, H, "#c98a3d") + rect(0, 0, W, 150, "#d99f50")
    for i in range(13):
        a = math.radians(180 + i * 15)
        a0, a1 = a - 0.055, a + 0.055
        b += '<polygon points="300,270 %.1f,%.1f %.1f,%.1f" fill="#f4661b"/>' % (300 + 235 * math.cos(a0), 270 + 235 * math.sin(a0), 300 + 235 * math.cos(a1), 270 + 235 * math.sin(a1))
    b += circ(300, 270, 122, "#c98a3d") + circ(300, 270, 104, "#f4661b") + circ(300, 270, 78, "#ff8a35")
    b += path("M0 400 L0 300 L95 232 L170 288 L262 212 L345 284 L430 226 L600 312 L600 400 Z", "#3b2415")
    b += path("M0 400 L0 352 L140 306 L300 350 L470 300 L600 352 L600 400 Z", "#24150c")
    out["Insurgents"] = b
    # State Troops: navy over red, a gold star between
    b = rect(0, 0, W, H, "#1d3160") + rect(0, 288, W, 112, "#b8232f") + rect(0, 276, W, 14, "#f0c04a")
    b += star(300, 150, 104, "#f6c644") + star(300, 150, 70, "#ffdd76")
    out["State Troops"] = b
    # Fundamentalists: a white flame in a black triangle on green and white
    b = rect(0, 0, W, H, "#2d5a35") + rect(0, 134, W, 132, "#efe9d8")
    b += '<polygon points="0,0 330,200 0,400" fill="#17150f"/><polygon points="0,38 268,200 0,362" fill="none" stroke="#e0a92e" stroke-width="9"/>'
    b += path("M96 288 C40 260 52 205 84 178 C82 204 96 210 102 206 C92 168 112 136 142 116 C136 150 178 172 176 222 C175 262 142 290 96 288 Z", "#e0a92e")
    b += path("M108 282 C78 266 86 232 106 214 C108 234 122 232 124 208 C144 224 152 246 146 262 C140 278 124 286 108 282 Z", "#fff3cf")
    out["Fundamentalists"] = b
    # Mercenaries: a skull over crossed blades, a blood-red hoist
    b = rect(0, 0, W, H, "#17181c") + rect(0, 0, 110, H, "#8e1f1f") + rect(110, 0, 10, H, "#d8b14a")
    for s in (1, -1):
        b += '<g transform="translate(362 226) rotate(%d)"><polygon points="-9,-176 0,-198 9,-176 9,96 -9,96" fill="#aeb6bf"/><rect x="-40" y="92" width="80" height="15" rx="5" fill="#d8b14a"/><rect x="-9" y="104" width="18" height="52" rx="5" fill="#7a4a25"/></g>' % (44 * s)
    b += path("M362 76 C290 76 252 124 256 182 C258 216 278 232 292 240 L296 282 C298 294 306 298 318 298 L406 298 C418 298 426 294 428 282 L432 240 C446 232 466 216 468 182 C472 124 434 76 362 76 Z", "#f1eee3")
    b += circ(320, 190, 30, "#17181c") + circ(404, 190, 30, "#17181c") + '<polygon points="362,214 348,244 376,244" fill="#17181c"/>'
    for x in (330, 351, 372, 393):
        b += rect(x - 3, 262, 6, 36, "#17181c")
    out["Mercenaries"] = b
    # Peace Keepers: a white globe in olive branches on sky blue
    b = rect(0, 0, W, H, "#3d8fd6") + circ(300, 178, 98, "none", 'stroke="#fff" stroke-width="12"')
    for r in (66, 33):
        b += circ(300, 178, r, "none", 'stroke="#fff" stroke-width="7"')
    for a in range(0, 180, 45):
        c, s = math.cos(math.radians(a)) * 98, math.sin(math.radians(a)) * 98
        b += '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#fff" stroke-width="7"/>' % (300 - c, 178 - s, 300 + c, 178 + s)
    for s in (1, -1):
        b += '<path d="M300 344 C%d 338 %d 264 %d 150" fill="none" stroke="#fff" stroke-width="9"/>' % (300 + s * 110, 300 + s * 160, 300 + s * 140)
        for i, (x, y, an) in enumerate([(66, 327, -8), (103, 303, -28), (128, 272, -48), (143, 236, -66), (148, 198, -80), (142, 160, -95)]):
            for q in (-1, 1):
                b += '<g transform="translate(%s %s) rotate(%s)"><ellipse cx="0" cy="0" rx="21" ry="8.5" fill="#fff"/></g>' % (300 + s * (x + q * 13), y - q * 5, s * an + q * 34)
    out["Peace Keepers"] = b
    # Horde: a black bear's claw marks torn through crimson
    b = rect(0, 0, W, H, "#a81f24") + rect(0, 0, W, 34, "#17110f") + rect(0, 366, W, 34, "#17110f")
    for i in range(4):
        x = 168 + i * 82
        d = [0, -16, -16, 0][i]
        b += path("M%d %d C%d %d %d %d %d %d C%d %d %d %d %d %d Z" % (x + 58, 66 + d, x + 50, 150, x + 20, 230, x - 34, 326 - d, x - 22, 244, x + 4, 150, x + 58, 66 + d), "#17110f")
        b += path("M%d %d C%d %d %d %d %d %d C%d %d %d %d %d %d Z" % (x + 50, 92 + d, x + 42, 160, x + 14, 230, x - 20, 292 - d, x - 8, 230, x + 14, 160, x + 50, 92 + d), "#f0b53a")
    out["Horde"] = b
    # Coalition Army: a white cross edged in green on slate, a ring of stars
    b = rect(0, 0, W, H, "#2c5a55") + rect(0, 158, W, 84, "#eef1ee") + rect(166, 0, 84, H, "#eef1ee") + rect(0, 178, W, 44, "#1c7a4a") + rect(186, 0, 44, H, "#1c7a4a")
    b += circ(208, 200, 92, "#22453f") + circ(208, 200, 92, "none", 'stroke="#eef1ee" stroke-width="10"')
    for i in range(8):
        a = math.radians(i * 45 - 90)
        b += star(208 + 62 * math.cos(a), 200 + 62 * math.sin(a), 16, "#f6c644")
    b += star(208, 200, 30, "#f6c644")
    out["Coalition Army"] = b
    # Corporate Troops: a hexagonal coin and circuit traces on violet
    b = rect(0, 0, W, H, "#3c2270") + '<polygon points="0,400 600,0 600,400" fill="#4c2d8c"/>'
    for y, x1 in ((90, 180), (200, 150), (310, 180)):
        for s in (1, -1):
            x0 = 0 if s == 1 else 600
            xe = 300 - s * (300 - x1)
            b += '<polyline points="%d,%d %d,%d %d,%d" fill="none" stroke="#1fd6b8" stroke-width="9"/>' % (x0, y, xe, y, 300 - s * 90, 200 + (y - 200) * 0.45) + circ(x0 + s * 62, y, 14, "#1fd6b8")
    hexa = lambda r: " ".join("%.1f,%.1f" % (300 + r * math.cos(math.radians(60 * k - 90)), 200 + r * math.sin(math.radians(60 * k - 90))) for k in range(6))
    b += '<polygon points="%s" fill="#c9922a"/><polygon points="%s" fill="#f6c644"/><polygon points="%s" fill="none" stroke="#c9922a" stroke-width="8"/>' % (hexa(122), hexa(108), hexa(86))
    b += path("M338 160 C326 142 306 138 288 142 C262 148 256 180 280 192 L318 206 C330 212 326 230 308 232 C292 234 278 228 268 216 L252 238 C262 250 276 256 290 258 L290 276 L312 276 L312 258 C350 252 362 206 332 188 L292 172 C284 166 292 158 306 160 C314 161 320 166 324 172 Z", "#7a5210")
    out["Corporate Troops"] = b
    for n, b in out.items():
        write("Assets/Players/%s/flag_hd.svg" % n, W, H, b)
    return out


def icons():
    d = "Assets/UI/icons/%s.svg"
    write(d % "hp", 128, 128, path("M64 114 C20 80 10 60 10 42 C10 22 25 12 40 12 C51 12 60 18 64 28 C68 18 77 12 88 12 C103 12 118 22 118 42 C118 60 108 80 64 114 Z", "url(#g)") + path("M40 24 C28 25 22 34 23 45 C27 36 33 30 44 29 Z", "#ffb3b3"), lin("g", (0, "#ff5a5f"), (1, "#a50f1f")))
    write(d % "bio", 128, 128, path("M48 12 H80 V22 H76 V50 L108 100 C114 110 108 118 98 118 H30 C20 118 14 110 20 100 L52 50 V22 H48 Z", "#d9f3e4") + path("M42 74 H86 L103 101 C107 108 103 112 96 112 H32 C25 112 21 108 25 101 Z", "url(#g)") + circ(56, 94, 6, "#d8ffd8") + circ(76, 86, 4.5, "#d8ffd8") + circ(70, 102, 4, "#d8ffd8"), lin("g", (0, "#6ee06a"), (1, "#1f8a3a")))
    write(d % "money", 128, 128, circ(64, 64, 54, "#a8701a") + circ(64, 60, 52, "url(#g)") + circ(64, 60, 40, "none", 'stroke="#b57a1c" stroke-width="5"') + path("M82 46 C76 36 66 34 58 36 C44 39 42 55 54 61 L74 68 C80 71 78 80 69 81 C61 82 54 79 49 73 L41 84 C46 90 53 93 60 94 L60 102 L70 102 L70 94 C89 91 94 68 79 59 L60 51 C56 48 60 44 67 45 C71 45 74 48 76 51 Z", "#8a5a10"), rad("g", (0, "#ffe89a"), (1, "#e6a92c")))
    write(d % "influence", 128, 128, star(64, 68, 58, "#9a6512", inner=0.46) + star(64, 64, 56, "url(#g)", inner=0.46) + star(64, 64, 34, "#fff0b8", inner=0.46), lin("g", (0, "#ffe07a"), (1, "#e8a020")))
    write(d % "sword", 128, 128, '<g transform="rotate(45 64 64)"><polygon points="55,14 64,0 73,14 73,86 55,86" fill="#dfe7ee"/><polygon points="64,0 73,14 73,86 64,86" fill="#a9b6c2"/><rect x="38" y="84" width="52" height="11" rx="5" fill="#e6b23a"/><rect x="58" y="94" width="12" height="24" rx="4" fill="#7a4a25"/><circle cx="64" cy="122" r="7" fill="#e6b23a"/></g>')
    write(d % "income", 128, 128, circ(50, 78, 38, "#a8701a") + circ(50, 75, 37, "url(#g)") + circ(50, 75, 27, "none", 'stroke="#b57a1c" stroke-width="4"') + path("M92 10 L120 42 L102 42 L102 78 L82 78 L82 42 L64 42 Z", "#4fd06a", 'stroke="#14532a" stroke-width="5" stroke-linejoin="round"'), rad("g", (0, "#ffe89a"), (1, "#e6a92c")))


def modifiers():
    def badge(name, c0, c1, art):
        plate = path("M64 4 L116 22 V66 C116 96 92 114 64 124 C36 114 12 96 12 66 V22 Z", "#e2b04a") + path("M64 12 L109 28 V66 C109 91 88 107 64 116 C40 107 19 91 19 66 V28 Z", "url(#g)")
        write("Assets/UI/modifiers/%s.svg" % name, 128, 128, plate + art, lin("g", (0, c0), (1, c1)))
    w = "#f7f3e6"
    man = lambda x, y, k: '<g transform="translate(%s %s) scale(%s)"><circle cx="0" cy="-17" r="9" fill="%s"/><path d="M-15 20 C-15 0 -9 -6 0 -6 C9 -6 15 0 15 20 Z" fill="%s"/></g>' % (x, y, k, w, w)
    badge("Conscription", "#5d7d3a", "#2d4420", man(40, 62, 0.95) + man(88, 62, 0.95) + man(64, 72, 1.35))
    badge("Guerilla Warfare", "#7a5a34", "#3b2815", path("M34 86 C32 58 48 38 92 34 C94 72 74 92 46 88 Z", "#8fc04a") + path("M34 96 C44 72 60 56 82 44", "none", 'stroke="#2c4a16" stroke-width="6" stroke-linecap="round"'))
    badge("State of emergency", "#c2373f", "#6e1218", rect(54, 34, 20, 58, w, 'rx="3"') + rect(35, 53, 58, 20, w, 'rx="3"'))
    badge("Fanaticism", "#7d3c98", "#3d1a52", path("M58 102 C32 94 32 66 48 50 C48 62 55 66 59 63 C53 44 62 28 77 22 C74 40 96 50 95 74 C94 92 78 104 58 102 Z", "#ffb03a") + path("M62 98 C48 90 52 74 62 66 C64 76 70 75 71 64 C81 72 84 84 80 91 C76 98 69 101 62 98 Z", "#fff0c0"))
    badge("Corruption", "#3f7a4a", "#1a3d24", circ(64, 64, 30, "#f0bd42") + circ(64, 64, 22, "none", 'stroke="#a8701a" stroke-width="4"') + '<line x1="36" y1="92" x2="92" y2="36" stroke="#1a3d24" stroke-width="8"/>' + rect(60, 48, 8, 32, "#8a5a10"))
    teeth = "".join('<rect x="57" y="24" width="14" height="16" rx="3" fill="%s" transform="rotate(%d 64 64)"/>' % (w, a) for a in range(0, 360, 45))
    badge("Advanced Robotics", "#2b7fa3", "#123c54", teeth + circ(64, 64, 29, w) + circ(64, 64, 17, "#123c54") + circ(64, 64, 9, "#5fe6ff"))
    badge("Aerial Supremacy", "#3a74c4", "#173567", path("M64 24 L71 52 L106 76 L106 84 L71 74 L69 92 L80 101 L80 106 L64 102 L48 106 L48 101 L59 92 L57 74 L22 84 L22 76 L57 52 Z", w))
    badge("Defensive Doctrine", "#6c7681", "#343b44", path("M64 32 L94 43 V66 C94 84 80 94 64 100 C48 94 34 84 34 66 V43 Z", w) + path("M64 42 V89 C52 84 44 77 44 65 V49 Z", "#8d9aa8"))


flags()
icons()
modifiers()
print("vector art written")
