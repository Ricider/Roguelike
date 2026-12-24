"""Words the campaign files are written in: nations, places, forces, goals, events.

A campaign is {faction, title, subtitle, era, missions: [...], epilogue}. A mission is a dict:
  title, blurb          its name and one line for the map list
  intro, outro          paragraphs; ("aydar", "...") is somebody of the CAST speaking
  base, cities, active, minus_active, claims, rest, unclaimed    the map (tools/make_story.py)
  setup, extras         nation tweaks and set pieces (MapWar.apply_setup / place_extras)
  goals, fail, bonus    what wins it, what loses it, what is worth extra
  events                radio messages and twists while it is played
  forces                (title, [lines]): the order of battle shown on the map
  ban / decks           cards left out on top of the tech plan, or whole decks
  art or image          a composed picture (tools/story_art.py), or an existing one by name
See Classes/GameBoard/StoryMission.gd for how goals and events play out.
"""

ST, CO, HO, CA = "State Troops", "Corporate Troops", "Horde", "Coalition Army"
FU, ME, IN, PK = "Fundamentalists", "Mercenaries", "Insurgents", "Peace Keepers"

CAST = {
    "bekir": ("General Bekir", "State Troops, commander-in-chief"),
    "aydar": ("Major Aydar", "State Troops, operations"),
    "tufan": ("Quartermaster Tufan", "State Troops, supplies and soup"),
    "rask": ("Colonel Rask", "State Troops, intelligence"),
    "strand": ("Director Strand", "Corporate Troops, chair of the board"),
    "roth": ("Dr. Roth", "Corporate Troops, Project Sunrise"),
    "herald": ("HERALD", "Corporate Troops, planning system"),
    "crow": ("Captain Crow", "Mercenaries, managing captain"),
    "penny": ("Penny Ledger", "Mercenaries, accounts"),
    "tusk": ("Tusk", "Mercenaries, demolitions"),
    "khan": ("The Khan", "Horde, ruler of the steppe"),
    "saran": ("Envoy Saran", "Horde, gold and maps"),
    "voss": ("Marshal Voss", "Horde, armour"),
    "brandt": ("Field Marshal Brandt", "Coalition Army, supreme command"),
    "moreau": ("Minister Moreau", "Coalition Army, trade and industry"),
    "finch": ("Wing Commander Finch", "Coalition Army, air wing"),
    "azar": ("The Preacher Azar", "Fundamentalists, keeper of the Flame"),
    "mirel": ("Captain Mirel", "Fundamentalists, field commander"),
    "kasim": ("Treasurer Kasim", "Fundamentalists, the collection box"),
    "dara": ("Commander Dara", "Insurgents, leader"),
    "baran": ("Old Baran", "Insurgents, veteran of everything"),
    "pip": ("Pip", "Insurgents, radio"),
    "osei": ("Secretary-General Osei", "Peace Keepers, headquarters"),
    "lindqvist": ("Colonel Lindqvist", "Peace Keepers, field command"),
    "noor": ("Analyst Noor", "Peace Keepers, records"),
}

CITY = {
    "Constantinople": (41.01, 28.98), "Trabzon": (41.00, 39.72), "Adana": (37.00, 35.32), "Kars": (40.60, 43.10),
    "Diyarbakir": (37.91, 40.23), "Ankara": (39.93, 32.85), "Izmir": (38.42, 27.14), "Hakkari": (37.57, 43.74),
    "Van": (38.49, 43.38), "Erzurum": (39.90, 41.27), "Sivas": (39.75, 37.02), "Antalya": (36.90, 30.70), "Konya": (37.87, 32.48),
    "Aleppo": (36.20, 37.16), "Mosul": (36.34, 43.13), "Raqqa": (35.95, 39.01), "Deir ez-Zor": (35.33, 40.14),
    "Damascus": (33.51, 36.29), "Cairo": (30.04, 31.24), "Suez": (29.97, 32.55), "Alexandria": (31.10, 29.95), "Aswan": (24.09, 32.90),
    "Luxor": (25.69, 32.64), "Tabuk": (28.38, 36.57), "Aqaba": (29.53, 35.01), "Amman": (31.95, 35.93), "Baghdad": (33.31, 44.37),
    "Basra": (30.51, 47.80), "Erbil": (36.19, 44.01), "Kirkuk": (35.47, 44.39), "Riyadh": (24.71, 46.68), "Kuwait": (29.30, 47.80),
    "Dhahran": (26.29, 50.11), "Sanaa": (15.37, 44.19), "Jeddah": (21.50, 39.20), "Muscat": (23.50, 58.20),
    "Tehran": (35.69, 51.39), "Isfahan": (32.65, 51.67), "Tabriz": (38.08, 46.29), "Mashhad": (36.26, 59.62), "Kermanshah": (34.31, 47.07),
    "Shiraz": (29.59, 52.58),
    "Athens": (37.98, 23.73), "Thessaloniki": (40.64, 22.94), "Heraklion": (35.20, 25.10), "Larissa": (39.64, 22.42), "Edirne": (41.68, 26.56),
    "Sofia": (42.70, 23.32), "Belgrade": (44.79, 20.45), "Bucharest": (44.43, 26.10), "Tbilisi": (41.72, 44.79), "Grozny": (43.32, 45.70),
    "Krasnodar": (45.04, 38.98), "Moscow": (55.76, 37.62), "Volgograd": (48.71, 44.51), "Kyiv": (50.45, 30.52), "Odesa": (46.60, 30.70),
    "Minsk": (53.90, 27.57), "Warsaw": (52.23, 21.01), "Berlin": (52.52, 13.40), "Vienna": (48.21, 16.37), "Budapest": (47.50, 19.04),
    "Prague": (50.08, 14.44), "Krakow": (50.06, 19.94), "Vilnius": (54.69, 25.28), "Riga": (56.95, 24.11), "Munich": (48.14, 11.58),
    "Brussels": (50.85, 4.35), "Paris": (48.86, 2.35), "Lyon": (45.76, 4.84), "Calais": (50.95, 1.86), "Amsterdam": (52.37, 4.90),
    "Hamburg": (53.55, 9.99), "Cologne": (50.94, 6.96), "Reims": (49.26, 4.03), "Orleans": (47.90, 1.91), "Rouen": (49.44, 1.10),
    "Madrid": (40.42, -3.70), "Lisbon": (38.90, -8.90), "Porto": (41.15, -8.40), "Seville": (37.39, -5.98), "Barcelona": (41.50, 2.00),
    "Zaragoza": (41.65, -0.89),
    "Rome": (41.90, 12.50), "Naples": (40.85, 14.27), "Palermo": (38.00, 13.36), "Bari": (41.10, 16.80), "Milan": (45.46, 9.19),
    "London": (51.51, -0.13), "Manchester": (53.48, -2.24), "Leeds": (53.80, -1.55), "Glasgow": (55.86, -4.25), "Belfast": (54.55, -6.10),
    "Inverness": (57.48, -4.22), "Edinburgh": (55.95, -3.19), "Dover": (51.13, 1.31), "Bristol": (51.45, -2.59), "York": (53.96, -1.08),
    "Helsinki": (60.25, 24.94), "Tampere": (61.50, 23.79), "Oulu": (65.01, 25.60), "Viipuri": (60.71, 28.75), "Rovaniemi": (66.50, 25.73),
    "Kola": (68.80, 31.00), "Kirkenes": (69.60, 29.60), "Petrozavodsk": (61.78, 31.40), "Stockholm": (59.33, 18.00), "Oslo": (59.91, 10.75),
    "Tripoli": (32.70, 13.19), "Benghazi": (32.00, 20.30), "Sabha": (27.04, 14.43), "Tobruk": (32.00, 23.90), "Algiers": (36.60, 3.06),
    "Tunis": (36.70, 9.90), "Oran": (35.60, -0.60), "Casablanca": (33.50, -7.40), "Fez": (34.03, -5.00), "Sfax": (34.74, 10.50),
    "New York": (40.80, -74.00), "Houston": (29.90, -95.37), "Atlanta": (33.75, -84.39), "Mexico City": (19.43, -99.13), "Monterrey": (25.67, -100.31),
    "Dallas": (32.78, -96.80), "Chihuahua": (28.63, -106.08), "Veracruz": (19.17, -96.30), "Panama": (15.00, -91.00), "Oaxaca": (17.07, -96.72),
    "Denver": (39.74, -104.99), "Las Vegas": (36.17, -115.14), "Salt Lake City": (40.76, -111.89), "Phoenix": (33.45, -112.07),
    "New Orleans": (30.20, -90.07), "Galveston": (29.60, -95.00), "Miami": (26.00, -80.40), "Havana": (22.90, -82.30), "Merida": (20.90, -89.60),
    "Tampa": (28.00, -82.30), "Santiago de Cuba": (20.20, -76.00), "Boston": (42.36, -71.20), "Halifax": (44.80, -63.60), "Montreal": (45.50, -73.57),
    "Quebec": (46.81, -71.21), "Chicago": (41.88, -87.80), "San Francisco": (37.77, -122.20), "Los Angeles": (34.05, -118.00),
    "Anchorage": (61.40, -149.90), "Nome": (64.70, -165.00), "Fairbanks": (64.84, -147.72), "Magadan": (59.80, 150.80),
    "Provideniya": (64.60, -173.40), "Anadyr": (64.73, 177.00),
    "Beijing": (39.90, 116.40), "Ulaanbaatar": (47.92, 106.92), "Datong": (40.08, 113.30), "Shanghai": (31.30, 120.90), "Hong Kong": (22.60, 114.00),
    "Wuhan": (30.59, 114.30), "Xian": (34.34, 108.94), "Chongqing": (29.56, 106.55), "Shenyang": (41.80, 123.43), "Harbin": (45.80, 126.53),
    "Seoul": (37.57, 127.00), "Tokyo": (35.80, 139.50), "Busan": (35.40, 128.80), "Osaka": (34.80, 135.60), "Pyongyang": (39.03, 125.95),
    "Astana": (51.17, 71.43), "Kabul": (34.53, 69.17), "Tashkent": (41.30, 69.24), "Samarkand": (39.65, 66.96), "Almaty": (43.24, 76.89),
    "Herat": (34.35, 62.20), "Merv": (37.60, 61.83), "Baikonur": (45.96, 63.30), "Aktobe": (50.28, 57.17), "Atyrau": (47.10, 52.50),
    "Omsk": (54.90, 73.37), "Kandahar": (31.62, 65.71), "Dushanbe": (38.56, 68.79), "Karaganda": (49.80, 73.10),
    "Bangkok": (13.90, 100.60), "Hanoi": (21.03, 105.70), "Vientiane": (17.98, 102.63), "Hue": (16.40, 107.40), "Phnom Penh": (11.56, 104.92),
    "Mandalay": (21.98, 96.08), "Saigon": (10.90, 106.60), "Chiang Mai": (18.79, 98.98), "Singapore": (2.00, 103.00), "Manila": (14.90, 120.90),
    "Davao": (7.20, 125.40), "Jakarta": (-6.40, 106.80), "Pontianak": (0.00, 109.60), "Makassar": (-4.50, 119.80), "Kuching": (1.50, 110.80),
    "Balikpapan": (-1.00, 116.50), "Palembang": (-3.00, 104.50), "Cebu": (10.30, 123.80), "Medan": (3.30, 98.60),
    "Khartoum": (15.50, 32.56), "Addis Ababa": (9.03, 38.74), "Mogadishu": (2.30, 45.10), "Djibouti": (11.50, 42.60), "Juba": (4.85, 31.60),
    "El Fasher": (13.63, 25.35), "Port Sudan": (19.40, 36.90), "Abuja": (9.08, 7.40), "Agadez": (16.97, 7.99), "Timbuktu": (16.77, -3.00),
    "Dakar": (14.70, -16.90), "Bamako": (12.64, -8.00), "Ndjamena": (12.13, 15.05), "Niamey": (13.51, 2.11), "Tamanrasset": (22.79, 5.53),
    "Faya": (17.92, 19.10), "Hargeisa": (9.56, 44.06), "Harar": (9.31, 42.12), "Asmara": (15.32, 38.90),
}

# regions: boxes of (lat_min, lat_max, lon_min, lon_max)
BALKANS = [(44.0, 45.9, 13.4, 29.9), (45.9, 48.3, 22.0, 30.0), (42.2, 44.0, 15.0, 29.9),
           (39.0, 42.2, 18.9, 29.9), (34.5, 39.0, 19.5, 29.9)]
ANATOLIA = [(36.6, 42.2, 26.0, 41.5), (36.8, 41.3, 41.5, 44.8), (35.8, 36.6, 35.7, 36.7)]
LEVANT_ARABIA = [(24.0, 37.2, 34.2, 48.5)]          # the Fertile Crescent and northern Arabia
ARABIA_FULL = [(12.0, 37.2, 34.2, 48.5), (12.0, 26.0, 48.5, 60.0)]
EGYPT = [(22.0, 31.7, 24.9, 34.2)]
EGYPT_FULL = [(22.0, 31.7, 24.9, 36.0)]
LIBYA = [(19.5, 33.5, 9.6, 24.9)]
RUSSIA_EUROPE = [(60.5, 71.0, 31.0, 60.0), (56.0, 60.5, 28.3, 60.0), (52.3, 56.0, 32.5, 60.0),
                 (50.0, 52.3, 36.8, 60.0), (46.5, 50.0, 40.0, 60.0), (43.3, 46.5, 36.6, 49.0)]
CAUCASUS_RU = [(43.3, 46.5, 36.6, 49.0)]
# Georgia, Armenia and Azerbaijan up to the Caucasus ridge
TRANSCAUCASUS = [(39.0, 43.3, 40.0, 50.0)]
EU = [(36.0, 43.8, -9.6, 3.4), (42.3, 51.2, -5.0, 6.0), (47.8, 49.0, 6.0, 8.3), (49.0, 55.1, 2.5, 15.0),
      (47.3, 49.0, 6.0, 15.0), (46.4, 49.0, 9.5, 17.2), (36.5, 46.4, 6.6, 18.6), (49.0, 55.0, 12.0, 24.1),
      (45.8, 49.0, 15.0, 22.0), (54.0, 59.7, 21.0, 28.2), (55.3, 69.1, 11.0, 31.6), (54.5, 57.8, 8.0, 12.7),
      (51.4, 55.4, -10.6, -5.9)]
UK = [(49.9, 61.0, -8.3, 1.8)]
SWITZERLAND = [(45.8, 47.8, 5.9, 10.5)]
NW_CORNER = UK + [(48.4, 51.1, -5.2, 3.6)]           # Britain and northern France
ANTARCTICA = [(-90.0, -58.0, -180.0, 180.0)]


def city(name):
    return (name,) + CITY[name]


# --------------------------------------------------------------- places for cards
RANDOM, MOUNTAIN = {"random": True}, {"random": True, "terrain": "mountain"}


def near(name):
    return {"near": list(CITY[name])}


def border(nation, **kw):
    return dict({"border": nation}, **kw)


def beside(id):
    return {"next_to": id}


def inside(*boxes):
    return {"random_in": [list(b) for b in boxes]}


# {"nation", "card", "count", "at", hp (start damaged), id (so others can stand beside it),
#  turn (lands as a reinforcement in that round), tag (a mission target, or somebody to protect:
#  its hp can be anything), pace (a convoy: at most that many hexes a turn)}
def ex(nation, card, count, at, hp=None, id=None, turn=None, tag=None, pace=None):
    d = {"nation": nation, "card": card, "count": count, "at": at}
    for k, v in (("hp", hp), ("id", id), ("turn", turn), ("tag", tag), ("pace", pace)):
        if v is not None:
            d[k] = v
    return d


# ------------------------------------------------------------------------- goals
def goal(type, text, id=None, **kw):
    d = dict({"type": type, "text": text}, **kw)
    d["id"] = id or type + "_" + str(kw.get("tag") or kw.get("nation") or "").replace(" ", "").lower()
    return d


def conquer(text, nation=None, **kw):
    return goal("conquer", text, **dict(kw, **({"nation": nation} if nation else {})))


def breaks(nation, n, text, **kw):
    return goal("break", text, nation=nation, n=n, **kw)


def land(n, text, **kw):
    return goal("land", text, n=n, **kw)


def capture(names, text, **kw):
    return goal("capture", text, cities=[city(c) for c in names], **kw)


def destroy(tag, text, **kw):
    return goal("destroy", text, tag=tag, **kw)


def survive(n, text, **kw):
    return goal("survive", text, n=n, **kw)


def reach(tag, where, text, n=1, **kw):
    return goal("reach", text, tag=tag, city=city(where), n=n, **kw)


def bank(n, text, **kw):
    return goal("bank", text, n=n, **kw)


# "rule": the line in the objective tracker; "text": what the defeat screen says
def turns(n, text="Time ran out."):
    return {"type": "turns", "n": n, "rule": "Finish within %d rounds" % n, "text": text}


def protect(tag, rule, text, all=False):
    return {"type": "protect", "tag": tag, "rule": rule, "text": text, "all": all}


def keep(names, text, rule=None):
    return {"type": "keep", "cities": [city(c) for c in names], "text": text,
            "rule": rule or "Do not lose " + " or ".join(names)}


def collapses(n, text="Your army has collapsed once too often."):
    return {"type": "collapses", "n": n, "text": text,
            "rule": "Do not collapse" + ("" if n == 1 else " %d times" % n)}


def bonus(g, influence=30, by=None, **more):
    d = dict(g, reward=dict({"influence": influence}, **more))
    d["id"] = "bonus_" + d["id"]
    if by:
        d["by"] = by
    return d


def unscathed(tag, text, influence=30):
    return bonus(goal("keepsafe", text, tag=tag), influence)


def unbroken(text="Win without collapsing once", influence=30):
    return bonus(goal("intact", text), influence)


# ------------------------------------------------------------------------ events
def _event(when, radio, do):
    return {"when": when, "radio": [list(r) for r in radio], "do": list(do)}


def on_turn(n, radio, *do):
    return _event({"turn": n}, radio, do)


def on_done(id, radio, *do):
    return _event({"done": id}, radio, do)


def on_break(nation, radio, *do, n=1):
    return _event({"collapse": nation, "n": n}, radio, do)


def on_lost(tag, radio, *do):
    return _event({"lost": tag}, radio, do)


def lands(*rules):
    return {"extras": list(rules)}


def give(nation, **what):
    return {"give": {nation: what}}


def new_goal(g):
    return {"objective": g}


def defect(frm, to, where, radius=2):
    return {"defect": {"from": frm, "to": to, "near": list(CITY[where]), "radius": radius}}


def strike(by, card, where):
    return {"strike": {"by": by, "card": card, "near": list(CITY[where])}}


def cards(**counts):
    return {"cards": {k.replace("_", " "): v for k, v in counts.items()}}


# --------------------------------------------------------------------- tech plan
# Each campaign opens its arsenal a step at a time: what a mission has not reached
# yet is left out of every deck and shop on its map (set pieces excepted).
UNLOCK = {"Artilery": 2, "Anti Aircraft": 2, "Hospital": 3, "Corporation": 3, "Drone": 3, "Special Ops": 4, "Interceptor": 4,
          "Airport": 5, "Fighter Jet": 5, "Rocket Launcher": 6, "Howitzer": 7, "Bomber Jet": 7, "Missile": 8, "Nuke": 9}
# what each nation's deck holds beyond Infantry, Tank, Wall, Housing, Factory, Barracks, Engineer
OWNS = {
    ST: ["Artilery", "Anti Aircraft", "Hospital", "Missile"],
    CO: ["Bomber Jet", "Corporation", "Interceptor", "Rocket Launcher", "Drone", "Fighter Jet", "Airport", "Missile", "Nuke"],
    HO: ["Fighter Jet", "Drone", "Special Ops", "Airport", "Artilery", "Anti Aircraft", "Bomber Jet", "Missile", "Nuke"],
    CA: ["Drone", "Fighter Jet", "Bomber Jet", "Artilery", "Airport", "Rocket Launcher", "Corporation", "Special Ops", "Hospital", "Interceptor", "Missile", "Nuke"],
    FU: ["Anti Aircraft", "Artilery"],
    ME: ["Anti Aircraft", "Artilery", "Drone", "Interceptor"],
    IN: ["Drone", "Anti Aircraft"],
    PK: ["Interceptor", "Hospital", "Drone", "Anti Aircraft", "Airport", "Fighter Jet", "Corporation"],
}
