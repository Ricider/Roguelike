#!/usr/bin/env python3
"""Generate the story campaigns: every mission's map (Assets/Maps/story_*.json) and
the words of all of them (Assets/Story/campaigns.json, read by scripts/story_text.gd).

The campaigns themselves are written in tools/story/ (one module per faction, eighty
missions in all). Each mission gets its own map file, built on the terrain of a normal
map (make_world.build) and extended with:

  "start_owner": rows of one char per hex: the index (0-9) of the nation in
                 "nations" that owns it at the start of the mission, or "."
  "void":        rows of one char per hex: "x" = outside this mission's war
                 (drawn greyed out, never owned or entered), "." = in play
  "extras":      cards placed on top of every nation's default starting cards
                 (MapWar.place_extras), some of them landing in later rounds
  "setup":       per-nation starting HP, Influence, Money, Bio (MapWar.apply_setup)
  "mission":     objectives, fail conditions, bonuses, events, decks (StoryMission.gd)
  "forces":      the order of battle shown when the mission starts

Only the mission's nations are listed, so nobody else exists on that map.
Territories are lat/lon boxes, so what somebody won in one mission lines up with
what they hold in the next even when the map changes. A claim is either a list of
boxes (minus optional "minus" boxes), a "share": the given fraction of a region's
hexes furthest along a direction, or a "band": a slice of a region along one. Claims
are applied in order, first match wins; active land nobody claims goes to the "rest"
nation if the mission has one, else to the nearest claimant by land.

    python3 -B tools/make_story.py                  # everything
    python3 -B tools/make_story.py 3 story_horde_2  # some maps (and all the words)
    python3 -B tools/make_story.py words            # only the words
"""
import copy
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_world as MW  # noqa: E402
from story import CAMPAIGNS, ORDER  # noqa: E402
from story.common import CAST, OWNS, UNLOCK  # noqa: E402

_WORLD_CLAIMS = {c[0]: c[1] for c in MW.MAPS["world"]["claims"]}

# Extra frames for the campaigns, at the same hex scale as Europe
# (about 1.4 degrees of longitude per hex, 0.74 of latitude per row).
FRAMES = {
    # "Europe & Mediterranean": south to Libya and Egypt, east to the Caucasus
    "story_med": {"grid": (46, 64), "lon": (-12.0, 52.0), "lat": (71.0, 24.0), "wraps": False, "regional": True},
    "steppe": {"grid": (34, 38), "lon": (44.0, 92.0), "lat": (56.0, 28.0), "wraps": False, "regional": True},  # Central Asia
    "sahel": {"grid": (50, 35), "lon": (-18.0, 52.0), "lat": (26.0, 0.0), "wraps": False, "regional": True},  # Sahel, Sudan, Horn
}

ALL_CHAPTERS = {}
for _cid, _camp in CAMPAIGNS.items():
    for _i, _m in enumerate(_camp["missions"]):
        # the State Troops' maps are story_<n>, everybody else's story_<campaign>_<n>
        _mid = "story_%d" % (_i + 1) if _cid == "state" else "story_%s_%d" % (_cid, _i + 1)
        ALL_CHAPTERS[_mid] = dict(_m, campaign=_cid, chapter=_i + 1, faction=_camp["faction"],
                                  unlock=dict(UNLOCK, **_camp.get("unlock", {})))


def in_boxes(boxes, lat, lon):
    lon = MW.norm_lon(lon)
    return any(a <= lat <= b and c <= lon <= d for (a, b, c, d) in boxes)


def base_spec(base):
    if base in FRAMES:
        spec = copy.deepcopy(FRAMES[base])
    else:
        spec = copy.deepcopy(MW.MAPS[base])
        spec.pop("claims", None)
        spec.pop("seeds", None)
    spec["linked"] = True  # chapters are laid out for terrain with land bridges over the straits
    return spec


def mission_of(map_id, ch, g, ll, owner):
    """The mission record the game plays by, with every city turned into a hex."""
    me = ch["faction"]

    def place(c, wanted, what):
        name, lat, lon = c
        pool = [h for h, o in owner.items() if wanted(o)]

        def d(h):
            hlat, hlon = ll[h]
            return math.hypot(hlat - lat, ((hlon - lon + 180.0) % 360.0 - 180.0) * math.cos(math.radians(lat)))
        best = min(pool, key=lambda h: (d(h), h))
        if d(best) > 2.6:
            print("  ! %s: %s %s is %.1f degrees off" % (map_id, what, name, d(best)))
        return {"name": name, "hex": list(best)}

    def resolved(goal):
        r = dict(goal)
        if "cities" in r:
            mine = r["type"] == "keep"
            r["cities"] = [place(c, (lambda o: o == me) if mine else (lambda o: o != me), r["type"]) for c in r["cities"]]
        if "city" in r:
            r["city"] = place(r["city"], lambda o: True, "goal")
        return r

    unlocked_at = ch["unlock"]
    later = sorted(c for c, at in unlocked_at.items() if at > ch["chapter"])
    decks = {}
    for nation in ch["cities"]:
        rule = dict(ch.get("decks", {}).get(nation, {}))
        if "only" not in rule and later:
            rule["ban"] = later
        if rule:
            decks[nation] = rule
    events = []
    for i, e in enumerate(ch.get("events", [])):
        e = copy.deepcopy(e)
        e["id"] = "e%d" % i
        for step in e["do"]:
            if "objective" in step:
                step["objective"] = resolved(step["objective"])
        events.append(e)
    m = {"objectives": [resolved(o) for o in ch["goals"]], "fail": [resolved(f) for f in ch.get("fail", [])],
         "bonus": [resolved(b) for b in ch.get("bonus", [])], "events": events, "decks": decks,
         "unlocks": sorted(c for c, at in unlocked_at.items() if at == ch["chapter"] and at > 1 and c in OWNS[me])}
    ids = [o["id"] for o in m["objectives"] + m["bonus"]]
    assert len(set(ids)) == len(ids), (map_id, "objective ids repeat", ids)
    for e in events:
        assert "done" not in e["when"] or e["when"]["done"] in ids, (map_id, "event waits for", e["when"])
        for who, _line in e["radio"]:
            assert who in CAST, (map_id, "unknown speaker", who)
    tags = {r["tag"] for r in ch["extras"] if "tag" in r}
    for o in m["objectives"] + m["bonus"] + m["fail"]:
        assert "tag" not in o or o["tag"] in tags, (map_id, "nobody is tagged", o["tag"])
    return m


def words():
    """Assets/Story/campaigns.json: titles, briefings, epilogues and the cast."""
    def spoken(lines):
        for l in lines:
            assert isinstance(l, str) or l[0] in CAST, l
        return [l if isinstance(l, str) else list(l) for l in lines]
    out = {"cast": {k: {"name": v[0], "role": v[1]} for k, v in CAST.items()}, "campaigns": {}}
    for cid in ORDER:
        c = CAMPAIGNS[cid]
        chapters = []
        for i, m in enumerate(c["missions"]):
            goals = [g["text"] for g in m["goals"]] + [f["rule"] for f in m.get("fail", [])]
            ch = {"title": m["title"], "image": m.get("image", "%s_m%d" % (cid, i + 1)), "intro": spoken(m["intro"]), "goals": goals,
                  "bonus": [b["text"] + (" (by round %d)" % b["by"] if "by" in b else "") for b in m.get("bonus", [])], "objective": ". ".join(goals) + ".", "outro": spoken(m["outro"])}
            for key in ("briefing", "combat_briefing"):
                if key in m:
                    ch[key] = m[key]
            chapters.append(ch)
        ep = dict(c["epilogue"], lines=spoken(c["epilogue"]["lines"]))
        out["campaigns"][cid] = {k: c[k] for k in ("faction", "title", "subtitle", "era")}
        out["campaigns"][cid].update(chapters=chapters, epilogue=ep)
    path = os.path.join(MW.ROOT if hasattr(MW, "ROOT") else os.path.dirname(os.path.dirname(MW.OUT_DIR)), "Assets", "Story", "campaigns.json")
    with open(path, "w") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
    print("words:", path)


def build_chapter(map_id, polys):
    ch = ALL_CHAPTERS[map_id]
    n = ch["chapter"]
    spec = base_spec(ch["base"])
    spec["name"] = ch["title"]
    spec["blurb"] = ch["blurb"]
    spec["cities"] = ch["cities"]
    data = MW.build(map_id, spec, polys)
    g = MW.Grid(spec)
    W, H = g.W, g.H
    rows = data["rows"]
    names = [nd["name"] for nd in data["nations"]]
    land = {(x, y) for y in range(H) for x in range(W) if rows[y][x] != "."}
    ll = {(x, y): g.center(x, y) for y in range(H) for x in range(W)}

    def active(h):
        lat, lon = ll[h]
        if ch.get("active") is not None and not in_boxes(ch["active"], lat, lon):
            return False
        return not in_boxes(ch.get("minus_active", []), lat, lon)

    owner = {}
    for claim in ch["claims"]:
        nation = claim["nation"]
        if "band" in claim:
            # a slice [lo, hi) of the whole region ordered along "dir" (owned hexes keep their owner)
            region = [h for h in land if active(h) and in_boxes(claim["band"], *ll[h])]
            lats = [ll[h][0] for h in region]
            lons = [MW.norm_lon(ll[h][1]) for h in region]
            dx, dy = claim["dir"]

            def bscore(h):
                lat, lon = ll[h]
                fx = (MW.norm_lon(lon) - min(lons)) / max(max(lons) - min(lons), 1e-6)
                fy = (max(lats) - lat) / max(max(lats) - min(lats), 1e-6)
                return (fx * dx + fy * dy, h)
            region.sort(key=bscore, reverse=True)
            lo, hi = claim["range"]
            for h in region[int(round(len(region) * lo)):int(round(len(region) * hi))]:
                owner.setdefault(h, nation)
            continue
        if "share" in claim:
            cand = [h for h in land if h not in owner and active(h) and in_boxes(claim["share"], *ll[h])]
            lats = [ll[h][0] for h in cand]
            lons = [MW.norm_lon(ll[h][1]) for h in cand]
            dx, dy = claim["dir"]

            def score(h):
                lat, lon = ll[h]
                fx = (MW.norm_lon(lon) - min(lons)) / max(max(lons) - min(lons), 1e-6)
                fy = (max(lats) - lat) / max(max(lats) - min(lats), 1e-6)
                return fx * dx + fy * dy
            cand.sort(key=score, reverse=True)
            for h in cand[:int(round(len(cand) * claim["fraction"]))]:
                owner[h] = nation
            continue
        for h in land:
            if h in owner or not active(h):
                continue
            lat, lon = ll[h]
            boxes = claim["boxes"] if "boxes" in claim else _WORLD_CLAIMS[claim["world"]]
            if in_boxes(boxes, lat, lon) and not in_boxes(claim.get("minus", []), lat, lon):
                owner[h] = nation
    # unclaimed land in play: the "rest" nation, else the nearest claimant by land
    leftover = [h for h in land if h not in owner and active(h)]
    if ch.get("unclaimed") == "void":
        pass # the war is exactly what the claims cover: anything else is greyed out below
    elif ch.get("rest"):
        for h in leftover:
            owner[h] = ch["rest"]
    else:
        queue = list(owner.keys())
        head = 0
        while head < len(queue):
            cur = queue[head]
            head += 1
            for nb in g.neighbors(*cur):
                if nb in land and nb not in owner and active(nb):
                    owner[nb] = owner[cur]
                    queue.append(nb)
    # capitals: the owned hex nearest the real city
    for nd in data["nations"]:
        city, lat, lon = ch["cities"][nd["name"]]
        mine = [h for h, o in owner.items() if o == nd["name"]]
        if not mine:
            raise SystemExit("%s: %s owns no land" % (map_id, nd["name"]))

        def geo_d(h):
            hlat, hlon = ll[h]
            dlon2 = (hlon - lon + 180.0) % 360.0 - 180.0
            return math.hypot(hlat - lat, dlon2 * math.cos(math.radians(lat)))
        best = min(mine, key=geo_d)
        nd["x"], nd["y"] = best
    # anything not in play (and not owned) is greyed out
    data["start_owner"] = ["".join(str(names.index(owner[(x, y)])) if (x, y) in owner else "." for x in range(W)) for y in range(H)]
    data["void"] = ["".join("." if ((x, y) in owner or (active((x, y)) and (x, y) not in land)) else "x" for x in range(W)) for y in range(H)]
    data["story_chapter"] = n
    data["story_campaign"] = ch["campaign"]
    data["extras"] = ch.get("extras", [])
    data["setup"] = ch.get("setup", {})
    title, lines = ch.get("forces", ("", []))
    data["forces"] = {"title": title, "lines": lines} if lines else {}
    data["mission"] = mission_of(map_id, ch, g, ll, owner)
    with open(os.path.join(MW.OUT_DIR, map_id + ".json"), "w") as f:
        json.dump(data, f, indent=1)
    counts = {nm: sum(1 for o in owner.values() if o == nm) for nm in names}
    print("%-26s %s" % (map_id, ", ".join("%s %d" % kv for kv in counts.items())))
    return data


def main(args):
    words()
    wanted = [("story_%s" % a if a.isdigit() else a) for a in args if a != "words"]
    if args == ["words"]:
        return
    lands = {}
    for map_id in wanted or list(ALL_CHAPTERS):
        base = ALL_CHAPTERS[map_id]["base"]
        coast = "110m" if base in FRAMES else MW.MAPS[base].get("coast", "110m")
        if coast not in lands:
            polys = MW.load_polys(coast)
            lands[coast] = polys if coast == "110m" else MW.FineLand(polys)
        build_chapter(map_id, lands[coast])


if __name__ == "__main__":
    main(sys.argv[1:])
