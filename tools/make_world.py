#!/usr/bin/env python3
"""Generate the hex campaign maps (Assets/Maps/<id>.json) from real coastlines.

Land comes from Natural Earth's public-domain land polygons (downloaded once
and cached in tools/data/): 1:110m by default, or the finer 1:50m / 1:10m
coastlines for maps with a "coast" setting. Each hex samples 7 points
(centre + 6 around it) and is land when 3+ hit land, so thin islands such as
Britain and Japan survive. Terrain is assigned from latitude bands and
hand-placed boxes for real deserts, forests and mountain ranges ('j' tiles
are drawn as dense forest/jungle).

Islands are islands: units cross water by boat, so nothing is joined by land that
isn't in reality. Straits thinner than a hex are cut open (STRAITS), and an isthmus
thinner than a hex is filled in ("isthmus": Panama). Who starts with which island is
worked out on a "linked" copy of the map, where narrow waters are bridged ("bridges",
"bridge") and territory spreads across them; those borders are saved with the map
("start_owner"). Islands far from everyone stay wilderness. The
story maps (make_story.py) are still built on the linked terrain.

Projection: equirectangular over each map's lon/lat box; grid sizes are
chosen so shapes keep their proportions at the map's middle latitude. Hexes
are pointy-top in odd-r layout (odd rows shifted half a hex right), matching
MapCampaign. Only the world maps wrap east-west (at the Bering Strait).

Every map uses the same 8 factions; the city each one starts from is set per
map in MAPS below (the assignments are arbitrary game labels).

    python3 tools/make_world.py              # all maps
    python3 tools/make_world.py europe       # one map
"""
import bisect
import json
import math
import os
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "tools", "data", "ne_%s_land.geojson")
URL = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_%s_land.geojson"
OUT_DIR = os.path.join(ROOT, "Assets", "Maps")

# (lat_min, lat_max, lon_min, lon_max) boxes for terrain, shared by every map
DESERT = [(15, 32, -17, 33), (15, 31, 34, 58), (25, 36, 52, 68), (37, 48, 88, 115), (36, 42, 75, 90),
          (-32, -18, 118, 142), (-28, -17, 12, 24), (28, 37, -118, -103), (-28, -18, -71, -68), (39, 46, 52, 66)]
JUNGLE = [(-14, 5, -76, -45), (-7, 5, 9, 30), (-10, 20, 95, 150), (7, 18, -92, -77), (8, 16, 73, 80), (-24, -12, 44, 51)]
MOUNTAIN = [(27, 37, 72, 100), (-42, -15, -72, -66), (-15, 6, -79, -73), (36, 55, -121, -107), (44, 48, 6, 14),
            (41, 44, 40, 48), (29, 36, 46, 54), (51, 66, 57, 61), (31, 35, -8, 2), (-5, 12, 36, 41), (61, 68, 8, 16),
            (58, 66, -140, -128)]
# extra detail that only shows at regional scale (not used for the world map)
REGIONAL_MOUNTAIN = [(42.3, 43.2, -2, 3), (41.5, 44.2, 12.5, 15.5), (41.5, 45, 16, 21), (47.3, 49.6, 22.3, 26.5),
                     (36.6, 38.4, 30, 37.5), (44.4, 44.9, 33.6, 35.2), (38.5, 41, 39.5, 44), (40.5, 42.5, 22, 26),
                     (34.5, 36.5, 35.5, 36.5), (26, 30, 96, 104), (35, 37.5, 136, 139.5), (37, 39.5, 127.5, 129.5)]
REGIONAL_DESERT = [(29, 31.6, 33.5, 35.5), (31, 36, 36.5, 42)]
REGIONAL_FOREST = [(51, 53.5, 22, 33), (56, 64, 22, 60), (58, 64, 10, 20), (45, 50, 125, 135)]
SNOW_LAT = 64.0

# Straits to keep open where the hexes on both shores would touch: (lat, lon) lines
# cut through the land of every map they cross.
STRAITS = [
    ("Gibraltar", [(35.95, -7.0), (35.95, -5.6), (36.1, -4.0)]),
    ("Dardanelles and Bosporus", [(39.9, 25.9), (40.2, 26.4), (40.5, 27.0), (40.75, 28.0), (41.0, 29.05), (41.5, 29.4)]),
    ("Dover", [(50.2, 0.2), (50.95, 1.45), (51.7, 2.4)]),
    ("Oresund", [(56.4, 12.1), (55.95, 12.7), (55.2, 12.9)]),
    ("Great Belt", [(56.3, 11.2), (55.4, 11.0), (54.5, 11.2)]),
    ("Messina", [(38.6, 15.4), (38.1, 15.6), (37.5, 15.6)]),
    ("Bab-el-Mandeb", [(13.6, 42.7), (12.6, 43.35), (12.0, 44.2)]),
    ("Hormuz", [(26.2, 55.2), (26.6, 56.5), (25.6, 57.0)]),
    ("Malacca", [(5.8, 97.8), (3.6, 100.2), (2.2, 101.9), (1.15, 103.6), (1.1, 104.8)]),
    ("Sunda", [(-7.0, 104.8), (-6.0, 105.8), (-5.0, 106.3)]),
    ("Korea Strait", [(33.4, 128.4), (34.6, 129.5), (35.9, 130.6)]),
    ("Tsugaru", [(41.0, 139.7), (41.45, 140.7), (41.7, 141.9)]),
    ("Tartary", [(46.5, 140.0), (49.0, 141.0), (51.6, 141.6), (53.8, 141.0)]),
    ("Bering Strait", [(67.5, -171.0), (65.8, -169.0), (63.5, -170.0)]),
]

MAPS = {
    "world": {
        "name": "World", "blurb": "The whole Earth. Wraps east-west at the Bering Strait.",
        "grid": (90, 40), "lon": (-169.0, 191.0), "lat": (80.0, -62.0), "wraps": True,
        "antarctica": True, "americas_split": True, "regional": False,
        "cities": {
            "Insurgents": ("Kabul", 34.53, 69.17), "State Troops": ("Baghdad", 33.31, 44.36),
            "Fundamentalists": ("Timbuktu", 16.77, -3.01), "Mercenaries": ("Kinshasa", -4.32, 15.31),
            "Peace Keepers": ("Rio de Janeiro", -22.91, -43.17), "Horde": ("Moscow", 55.76, 37.62),
            "Coalition Army": ("Paris", 48.86, 2.35), "Corporate Troops": ("San Francisco", 37.77, -122.42),
        },
        # Sulawesi -> New Guinea, on the linked copy only
        "bridges": [(-2.0, 121.0, -2.5, 133.5)],
        # Costa Rica -> Panama -> Colombia: real land, but thinner than a hex
        "isthmus": [(9.5, -84.0, 7.5, -77.0)],
        "islands": [("Havana", 21.4, -79.0)],  # see "islands" below
        # Extra starting cities for nations spread over more than one area.
        "seeds": {
            "Peace Keepers": [("Sydney", -33.87, 151.21)],
            "Horde": [("Beijing", 39.90, 116.40)],
        },
        # Starting territory claims, first match wins: (lat_min, lat_max, lon_min, lon_max)
        # in -180..180 longitudes. Land nobody claims (and claim fragments cut off from
        # a nation's cities) goes to the nearest territory, as on the other maps.
        "claims": [
            ("Fundamentalists", [(0, 37.2, -18, 11.5)]),                           # West & North-West Africa
            ("Corporate Troops", [(8.5, 84, -170, -52), (59, 84, -75, -20)]),       # North America + Greenland
            ("Peace Keepers", [(-60, 8.5, -95, -30), (-45, -9, 110, 156)]),         # South America + Australia
            ("Coalition Army", [(43, 72, -25, 28.5), (36, 44, -10, 28.5), (59.5, 71, 20, 32),
                                (44, 53, 22, 40.5), (51, 57, 22, 32.5)]),           # all of Europe
            ("Horde", [(50, 82, 27, 180), (50, 82, -180, -168), (41, 50, 36, 50), (42, 50, 127, 142),
                       (18, 42, 108, 123), (40, 54, 115, 135)]),                    # Russia + eastern China
        ],
    },
    "europe": {
        "name": "Europe", "blurb": "From Iberia to the Urals, Scandinavia to the North African coast.",
        "grid": (43, 50), "lon": (-12.0, 48.0), "lat": (71.0, 34.0), "wraps": False, "regional": True,
        "cities": {
            "Fundamentalists": ("London", 51.51, -0.13), "Coalition Army": ("Paris", 48.86, 2.35),
            "State Troops": ("Berlin", 52.52, 13.40), "Mercenaries": ("Madrid", 40.42, -3.70),
            "Peace Keepers": ("Rome", 41.90, 12.50), "Horde": ("Moscow", 55.76, 37.62),
            "Corporate Troops": ("Stockholm", 59.33, 18.07), "Insurgents": ("Athens", 37.98, 23.73),
        },
    },
    "byzantium": {
        "name": "Byzantium", "blurb": "The Eastern Mediterranean of the old empire: Balkans, Anatolia, the Levant and Egypt.",
        "grid": (53, 38), "lon": (8.0, 48.0), "lat": (47.0, 27.0), "wraps": False, "regional": True,
        "cities": {
            "State Troops": ("Constantinople", 41.01, 28.98), "Coalition Army": ("Rome", 41.90, 12.50),
            "Mercenaries": ("Carthage", 36.85, 10.32), "Corporate Troops": ("Alexandria", 31.20, 29.92),
            "Horde": ("Trebizond", 41.00, 39.72), "Insurgents": ("Antioch", 36.20, 36.16),
            "Fundamentalists": ("Athens", 37.98, 23.73), "Peace Keepers": ("Jerusalem", 31.77, 35.21),
        },
    },
    "east_asia": {
        "name": "East Asia", "blurb": "China, Mongolia, Korea, Japan, Southeast Asia and the Philippines.",
        "grid": (45, 50), "lon": (88.0, 148.0), "lat": (54.0, 4.0), "wraps": False, "regional": True,
        "bridges": [(22.0, 120.7, 18.4, 121.0)],  # linked copy: Taiwan -> Luzon
        "cities": {
            "Corporate Troops": ("Tokyo", 35.68, 139.69), "State Troops": ("Beijing", 39.90, 116.40),
            "Coalition Army": ("Seoul", 37.57, 126.98), "Peace Keepers": ("Manila", 14.60, 120.98),
            "Mercenaries": ("Bangkok", 13.75, 100.50), "Insurgents": ("Hanoi", 21.03, 105.85),
            "Horde": ("Ulaanbaatar", 47.92, 106.92), "Fundamentalists": ("Shanghai", 31.23, 121.47),
        },
    },
    "north_america": {
        "name": "North America", "blurb": "Alaska to the Caribbean: Canada, the United States, Mexico and Cuba.",
        "grid": (60, 46), "lon": (-170.0, -50.0), "lat": (72.0, 14.0), "wraps": False, "regional": True,
        "cities": {
            "Corporate Troops": ("New York", 40.71, -74.01), "State Troops": ("Chicago", 41.88, -87.63),
            "Peace Keepers": ("Mexico City", 19.43, -99.13), "Coalition Army": ("Winnipeg", 49.90, -97.14),
            "Mercenaries": ("Houston", 29.76, -95.37), "Horde": ("Anchorage", 61.22, -149.90),
            "Insurgents": ("Havana", 23.11, -82.37), "Fundamentalists": ("Los Angeles", 34.05, -118.24),
        },
        # Appalachians, Sierra Madre, Alaska Range; Pacific rainforest and the boreal belt
        "mountains": [(35, 42, -83, -77), (18, 28, -108, -99), (61, 64, -154, -143)],
        "deserts": [(26, 32, -114, -104)],
        "forests": [(42, 50, -125, -121), (48, 57, -100, -62)],
    },
    "british_isles": {
        "name": "British Isles", "blurb": "Great Britain and Ireland, from Cornwall to the Highlands, with the Channel coast.",
        "grid": (31, 42), "lon": (-11.0, 3.0), "lat": (59.2, 49.8), "wraps": False, "regional": True,
        "cities": {
            "Coalition Army": ("London", 51.51, -0.13), "State Troops": ("Birmingham", 52.49, -1.89),
            "Corporate Troops": ("Manchester", 53.48, -2.24), "Fundamentalists": ("Dublin", 53.35, -6.26),
            "Insurgents": ("Belfast", 54.60, -5.93), "Horde": ("Edinburgh", 55.95, -3.19),
            "Mercenaries": ("Cardiff", 51.48, -3.18), "Peace Keepers": ("Cork", 51.90, -8.47),
        },
        # Highlands, Snowdonia/Cambrian Mountains, Lake District/Pennines, Wicklow
        "mountains": [(56.6, 58.6, -6.2, -3.2), (51.8, 53.2, -4.3, -3.4), (54.0, 55.0, -3.3, -2.0), (52.8, 53.2, -6.6, -6.1)],
        "forests": [(55.0, 55.5, -2.9, -2.2), (50.7, 51.1, -1.9, -1.3), (51.6, 51.9, -2.7, -2.4)],
    },
    "bering_strait": {
        "name": "Bering Strait", "blurb": "Where Asia meets America: Chukotka, Kamchatka, the Bering Sea and Alaska.",
        # longitudes run past 180 so the strait sits in the middle of the map
        "grid": (57, 40), "lon": (145.0, 220.0), "lat": (72.0, 50.0), "wraps": False, "regional": True,
        "snow_lat": 66.5,  # tundra and taiga below the Arctic Circle, not all snow
        "cities": {
            "Horde": ("Anadyr", 64.73, 177.51), "Corporate Troops": ("Anchorage", 61.22, -149.90),
            "Coalition Army": ("Nome", 64.50, -165.41), "State Troops": ("Magadan", 59.56, 150.80),
            "Mercenaries": ("Petropavlovsk", 53.02, 158.65), "Insurgents": ("Fairbanks", 64.84, -147.72),
            "Peace Keepers": ("Bethel", 60.79, -161.76), "Fundamentalists": ("Pevek", 69.70, 170.31),
        },
        # Chukotka uplands, Kamchatka volcanoes, Alaska Range; taiga south of the tundra
        "mountains": [(64, 68, 168, 180), (64, 67, -180, -173), (52, 57.5, 157, 161), (61, 64, -154, -143)],
        "forests": [(58, 63.5, -160, -141), (55, 60, 150, 163)],
    },
    "balkans": {
        "name": "Balkans", "blurb": "Between the Adriatic, Aegean and Black Sea, up to the Danube.",
        "grid": (44, 46), "lon": (13.0, 30.0), "lat": (47.5, 36.0), "wraps": False, "regional": True,
        "cities": {
            "State Troops": ("Belgrade", 44.79, 20.45), "Coalition Army": ("Zagreb", 45.81, 15.98),
            "Horde": ("Bucharest", 44.43, 26.10), "Peace Keepers": ("Sofia", 42.70, 23.32),
            "Insurgents": ("Sarajevo", 43.86, 18.41), "Fundamentalists": ("Tirana", 41.33, 19.82),
            "Mercenaries": ("Athens", 37.98, 23.73), "Corporate Troops": ("Istanbul", 41.01, 28.98),
        },
        # its own ranges instead of the broad shared boxes (which would bury the whole
        # peninsula): the Dinaric strip along the Adriatic, Pindus, Rhodope, Balkan Mountains,
        # Transylvanian Alps and the eastern Carpathians, plus the Alps in the corner
        "regional_mountains": [(43.5, 45.0, 15.5, 17.3), (42.5, 44.0, 17.0, 18.8), (41.8, 43.0, 18.8, 20.3),
                               (39.0, 41.0, 20.5, 21.8), (41.3, 42.2, 23.5, 25.5), (42.6, 43.0, 23.0, 26.5),
                               (45.2, 45.7, 22.5, 25.5), (45.7, 47.5, 25.3, 26.3), (46.0, 47.5, 13.0, 14.5)],
        "forests": [(45.9, 47.3, 23.0, 26.0), (44.0, 45.2, 15.5, 17.5)],
    },
    # ---- maps on the finer coastlines ("coast"). Optional settings they use:
    #   "bridge": (max gap, min size)  on the linked copy, auto-bridge only landmasses of at
    #             least `min size` hexes across gaps up to `max gap` (default 3, 2)
    #   "islands": [(name, lat, lon)]  each gets at least one hex and is never auto-bridged; those
    #             nobody owns otherwise start with the nation whose capital is nearest
    #   "straits": more lines to keep open, like STRAITS
    #   "fertile": boxes kept green inside a desert (river valleys)
    "greece": {
        "name": "Greece", "blurb": "The mainland, the Peloponnese, Crete and the Aegean islands, to the coast of Asia Minor.",
        "grid": (46, 52), "lon": (19.3, 29.0), "lat": (42.0, 34.6), "wraps": False, "regional": True,
        "coast": "10m", "bridge": (2, 12),
        "cities": {
            "State Troops": ("Athens", 37.98, 23.73), "Coalition Army": ("Thessaloniki", 40.64, 22.94),
            "Fundamentalists": ("Patras", 38.25, 21.73), "Mercenaries": ("Heraklion", 35.34, 25.13),
            "Insurgents": ("Ioannina", 39.66, 20.85), "Peace Keepers": ("Larissa", 39.64, 22.42),
            "Horde": ("Alexandroupoli", 40.85, 25.87), "Corporate Troops": ("Rhodes", 36.43, 28.22),
        },
        # linked copy: Peloponnese -> Kythira -> Crete, and Rhodes -> Marmaris (so Rhodes holds the coast there)
        "bridges": [(36.5, 23.05, 35.5, 23.65), (36.4, 28.2, 36.9, 28.4)],
        "islands": [("Corfu", 39.6, 19.85), ("Lefkada", 38.72, 20.65), ("Kefalonia", 38.2, 20.55), ("Zakynthos", 37.78, 20.8),
                    ("Skiathos", 39.17, 23.45), ("Skopelos", 39.12, 23.7), ("Skyros", 38.87, 24.55), ("Limnos", 39.9, 25.2),
                    ("Samothrace", 40.45, 25.6), ("Thasos", 40.68, 24.68), ("Lesbos", 39.2, 26.3), ("Chios", 38.4, 26.05),
                    ("Samos", 37.75, 26.8), ("Ikaria", 37.6, 26.15), ("Andros", 37.85, 24.85), ("Tinos", 37.6, 25.15),
                    ("Mykonos", 37.45, 25.38), ("Syros", 37.43, 24.92), ("Kea", 37.62, 24.33), ("Naxos", 37.05, 25.5),
                    ("Paros", 37.07, 25.2), ("Milos", 36.7, 24.42), ("Ios", 36.72, 25.33), ("Santorini", 36.4, 25.43),
                    ("Amorgos", 36.85, 25.9), ("Astypalaia", 36.55, 26.35), ("Patmos", 37.32, 26.55), ("Kos", 36.8, 27.1),
                    ("Karpathos", 35.6, 27.13), ("Athos", 40.3, 24.2), ("Sithonia", 40.08, 23.93), ("Kassandra", 39.94, 23.62),
                    ("Imbros", 40.2, 25.95), ("Tilos", 36.66, 27.5)],
        "straits": [("Euripus", [(39.15, 23.0), (38.85, 23.05), (38.6, 23.45), (38.35, 23.75), (38.1, 24.05), (37.8, 24.35)])],
        # Pindus, Olympus, the Taygetos and Parnon, Rhodope, the White Mountains and Ida, western Anatolia
        "regional_mountains": [(38.6, 40.8, 20.7, 21.7), (39.7, 40.3, 22.1, 22.5), (36.8, 38.1, 22.0, 22.6), (41.2, 41.9, 23.2, 25.4),
                               (35.1, 35.4, 23.8, 24.2), (35.1, 35.35, 24.7, 25.0), (37.5, 39.3, 28.0, 29.0), (40.9, 42.0, 20.2, 21.2)],
        "forests": [(40.4, 41.2, 21.5, 24.2), (37.4, 37.9, 21.5, 22.0), (38.6, 39.2, 21.9, 23.4), (36.8, 37.3, 28.2, 29.0)],
    },
    "scandinavia": {
        "name": "Scandinavia", "blurb": "The Nordic countries and every shore of the Baltic Sea, with its islands.",
        "grid": (42, 68), "lon": (4.0, 32.0), "lat": (71.5, 53.0), "wraps": False, "regional": True,
        "coast": "10m", "bridge": (2, 8), "snow_lat": 67.5,
        "cities": {
            "Corporate Troops": ("Stockholm", 59.33, 18.07), "Mercenaries": ("Oslo", 59.91, 10.75),
            "Coalition Army": ("Copenhagen", 55.68, 12.57), "State Troops": ("Helsinki", 60.17, 24.94),
            "Horde": ("Saint Petersburg", 59.93, 30.34), "Peace Keepers": ("Riga", 56.95, 24.11),
            "Insurgents": ("Gdansk", 54.35, 18.65), "Fundamentalists": ("Tromso", 69.65, 18.96),
        },
        "islands": [("Gotland", 57.5, 18.5), ("Oland", 56.8, 16.65), ("Aland", 60.2, 20.0), ("Bornholm", 55.13, 14.9),
                    ("Saaremaa", 58.4, 22.5), ("Hiiumaa", 58.9, 22.6), ("Rugen", 54.45, 13.4), ("Lofoten", 68.2, 13.9),
                    ("Funen", 55.3, 10.4), ("Lolland", 54.8, 11.4)],
        "regional_mountains": [(59.8, 63.0, 6.8, 9.8), (63.0, 66.5, 12.8, 15.0), (66.5, 69.3, 15.5, 20.5)],
        "forests": [(56.2, 59.0, 13.0, 16.5), (60.0, 66.5, 13.0, 19.5), (61.0, 67.5, 23.5, 32.0), (56.0, 59.5, 24.5, 30.0), (53.2, 54.0, 20.0, 26.0)],
    },
    "mediterranean": {
        "name": "Mediterranean", "blurb": "Every shore of the inland sea, from Gibraltar to the Levant.",
        "grid": (72, 40), "lon": (-9.8, 37.0), "lat": (47.0, 29.5), "wraps": False, "regional": True,
        "coast": "10m", "bridge": (2, 8),
        "cities": {
            "Peace Keepers": ("Rome", 41.90, 12.50), "Mercenaries": ("Barcelona", 41.39, 2.17),
            "Coalition Army": ("Marseille", 43.30, 5.37), "Insurgents": ("Algiers", 36.75, 3.06),
            "Fundamentalists": ("Tripoli", 32.89, 13.19), "State Troops": ("Athens", 37.98, 23.73),
            "Horde": ("Istanbul", 41.01, 28.98), "Corporate Troops": ("Alexandria", 31.20, 29.92),
        },
        "islands": [("Mallorca", 39.6, 3.0), ("Menorca", 39.97, 4.1), ("Ibiza", 38.98, 1.4), ("Corsica", 42.15, 9.1),
                    ("Sardinia", 40.0, 9.1), ("Malta", 35.9, 14.4), ("Corfu", 39.6, 19.85), ("Crete", 35.25, 24.9),
                    ("Lesbos", 39.2, 26.3), ("Rhodes", 36.2, 27.95), ("Cyprus", 35.05, 33.2), ("Djerba", 33.8, 10.9)],
        "mountains": [(32.0, 34.5, -6.5, -1.5), (36.9, 37.4, -4.0, -2.3)],  # Atlas, Sierra Nevada
        "forests": [(43.5, 46.5, 22.0, 26.0), (42.5, 43.6, -8.5, -4.0), (44.5, 46.8, 1.0, 4.0)],
        "fertile": [(29.5, 31.6, 30.0, 32.4)],  # the Nile delta
    },
    "southeast_asia": {
        "name": "Southeast Asia", "blurb": "Indochina, the Malay archipelago, the Philippines, New Guinea and Australia.",
        "grid": (52, 64), "lon": (92.0, 155.0), "lat": (24.0, -44.0), "wraps": False, "regional": True,
        "coast": "50m", "bridge": (2, 5),
        "cities": {
            "Mercenaries": ("Bangkok", 13.75, 100.50), "Insurgents": ("Hanoi", 21.03, 105.85),
            "Corporate Troops": ("Singapore", 1.35, 103.82), "State Troops": ("Jakarta", -6.21, 106.85),
            "Coalition Army": ("Manila", 14.60, 120.98), "Horde": ("Port Moresby", -9.44, 147.18),
            "Peace Keepers": ("Sydney", -33.87, 151.21), "Fundamentalists": ("Perth", -31.95, 115.86),
        },
        # linked copy: Bali -> Flores -> Timor -> Darwin, Borneo -> Sulawesi -> New Guinea, Borneo -> Mindanao
        "bridges": [(-8.4, 115.2, -8.7, 121.0), (-8.7, 121.0, -9.5, 124.5), (-9.5, 124.5, -12.8, 130.9),
                    (-1.5, 116.5, -2.0, 120.5), (-2.0, 121.5, -2.5, 133.0), (5.0, 118.5, 7.0, 122.5)],
        "islands": [("Taiwan", 23.6, 120.9), ("Hainan", 19.2, 109.7), ("Palawan", 9.8, 118.6), ("Bali", -8.4, 115.2), ("Lombok", -8.6, 116.4),
                    ("Sumba", -9.7, 120.0), ("Halmahera", 0.8, 127.9), ("Tasmania", -42.0, 146.6), ("Bougainville", -6.2, 155.0),
                    ("New Britain", -5.6, 150.5), ("Andamans", 12.5, 92.9)],
        "mountains": [(16, 23.5, 97, 99), (15, 22, 103, 106), (-6.5, -3.5, 136, 146), (-37, -28, 148, 151.5), (-4, 1, 99.5, 101.5)],
        "deserts": [(-31, -19, 119, 141)],
        "forests": [(-18, -11, 142, 146), (-14, -11, 130, 136), (-43.6, -41, 145, 147)],
    },
    "middle_east": {
        "name": "Middle East", "blurb": "Turkey, the Levant, Egypt, Arabia, Mesopotamia and Iran.",
        "grid": (54, 55), "lon": (25.0, 64.0), "lat": (43.0, 12.0), "wraps": False, "regional": True,
        "coast": "10m", "bridge": (2, 6),
        "cities": {
            "State Troops": ("Ankara", 39.93, 32.86), "Corporate Troops": ("Cairo", 30.04, 31.24),
            "Horde": ("Tehran", 35.69, 51.39), "Insurgents": ("Baghdad", 33.31, 44.36),
            "Fundamentalists": ("Riyadh", 24.71, 46.68), "Peace Keepers": ("Jerusalem", 31.77, 35.21),
            "Mercenaries": ("Sanaa", 15.37, 44.19), "Coalition Army": ("Dubai", 25.20, 55.27),
        },
        "islands": [("Cyprus", 35.05, 33.2), ("Bahrain", 26.05, 50.55), ("Qeshm", 26.8, 55.9), ("Socotra", 12.5, 53.9)],
        # Hejaz and Yemen highlands, Alborz, Hajar, Sinai
        "mountains": [(13.2, 20.5, 42.8, 44.6), (35.8, 36.9, 50, 55), (22.8, 24.8, 56.2, 58.6), (28, 29.2, 33.4, 34.5)],
        "deserts": [(15, 31, 44.6, 58), (31, 34.5, 53, 60), (26, 31, 57, 61), (36.8, 42, 54.5, 64)],
        "forests": [(40.6, 42, 31, 41.5), (36.3, 37.6, 48.8, 54)],
        # the Nile valley and delta, Mesopotamia, the Levant coast
        "fertile": [(29.8, 31.6, 30.2, 32.3), (24, 29.8, 30.6, 33.0), (30.4, 34.5, 43.6, 48), (34.5, 36.8, 40.5, 43.6), (31, 36.5, 34.5, 36.2)],
    },
}
# The same Earth on twice as many hexes, from the finer coastline.
MAPS["world_2x"] = dict(MAPS["world"], name="World 2x", grid=(128, 57), coast="50m",
                        islands=[("Havana", 22.6, -81.5), ("Santiago de Cuba", 20.8, -77.0), ("Santo Domingo", 18.8, -71.0)],
                        blurb="The whole Earth again on twice as many hexes, with finer coasts. Wraps east-west.")


class Grid:
    def __init__(self, spec):
        self.W, self.H = spec["grid"]
        self.lon0, self.lon1 = spec["lon"]
        self.lat_top, self.lat_bot = spec["lat"]
        self.wraps = spec["wraps"]
        self.span = self.lon1 - self.lon0

    def center(self, x, y):
        fx = (x + 0.5 * (y & 1) + 0.5) / self.W
        fy = (y + 0.5) / self.H
        return self.lat_top - fy * (self.lat_top - self.lat_bot), self.lon0 + fx * self.span

    def neighbors(self, x, y):
        dirs = [(1, 0), (1, 1), (0, 1), (-1, 0), (0, -1), (1, -1)] if y & 1 else \
               [(1, 0), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1)]
        for dx, dy in dirs:
            nx, ny = x + dx, y + dy
            if not 0 <= ny < self.H:
                continue
            if self.wraps:
                nx %= self.W
            elif not 0 <= nx < self.W:
                continue
            yield nx, ny

    def dist(self, a, b):
        best = 10 ** 9
        for shift in ((-self.W, 0, self.W) if self.wraps else (0,)):
            ax, ay = a
            bx, by = b[0] + shift, b[1]
            aq = ax - (ay - (ay & 1)) // 2
            bq = bx - (by - (by & 1)) // 2
            dq, dr = aq - bq, ay - by
            best = min(best, (abs(dq) + abs(dr) + abs(dq + dr)) // 2)
        return best

    def line(self, a, b):
        """Hexes on the straight line a->b (cube lerp), the short way round when wrapping."""
        ax, ay = a
        bx, by = b
        if self.wraps:
            if bx - ax > self.W // 2:
                bx -= self.W
            elif ax - bx > self.W // 2:
                bx += self.W
        aq, ar = ax - (ay - (ay & 1)) // 2, ay
        bq, br = bx - (by - (by & 1)) // 2, by
        n = max(abs(aq - bq), abs(ar - br), abs((aq + ar) - (bq + br)))
        out = []
        for i in range(n + 1):
            t = i / max(n, 1)
            q = aq + (bq - aq) * t
            r = ar + (br - ar) * t
            s = -q - r
            rq, rr, rs = round(q), round(r), round(s)
            dq, dr, ds = abs(rq - q), abs(rr - r), abs(rs - s)
            if dq > dr and dq > ds:
                rq = -rr - rs
            elif dr > ds:
                rr = -rq - rs
            x = rq + (rr - (rr & 1)) // 2
            out.append((x % self.W if self.wraps else x, rr))
        return [h for h in out if 0 <= h[0] < self.W]


def norm_lon(lon):
    return (lon + 180.0) % 360.0 - 180.0


def load_polys(res="110m"):
    path = DATA % res
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        print("downloading", URL % res)
        urllib.request.urlretrieve(URL % res, path)
    gj = json.load(open(path))
    polys = []
    for f in gj["features"]:
        g = f["geometry"]
        parts = [g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]
        for poly in parts:
            ring = poly[0]
            xs = [p[0] for p in ring]
            ys = [p[1] for p in ring]
            polys.append((min(xs), max(xs), min(ys), max(ys), ring, poly[1:]))
    return polys


def inside(ring, lon, lat):
    c = False
    j = len(ring) - 1
    for i in range(len(ring)):
        xi, yi = ring[i]
        xj, yj = ring[j]
        if (yi > lat) != (yj > lat) and lon < (xj - xi) * (lat - yi) / (yj - yi + 1e-12) + xi:
            c = not c
        j = i
    return c


def is_land(polys, lat, lon):
    lon = norm_lon(lon)
    if isinstance(polys, FineLand):
        return polys.has(lat, lon)
    for x0, x1, y0, y1, ring, _holes in polys:
        if x0 <= lon <= x1 and y0 <= lat <= y1 and inside(ring, lon, lat):
            return True
    return False


class FineLand:
    """The finer coastlines have hundreds of thousands of points, so instead of
    testing every polygon per sample this keeps the sorted coast crossings of each
    sampled latitude (land between odd and even ones). Inland seas count as water."""

    def __init__(self, polys):
        self.polys = polys
        self.by_lat = {}
        self.edges = {}
        for (_x0, _x1, _y0, _y1, ring, holes) in polys:
            for r in [ring] + holes:
                for (xi, yi), (xj, yj) in zip(r, r[1:]):
                    if yi != yj:
                        for band in range(math.floor(min(yi, yj)), math.floor(max(yi, yj)) + 1):
                            self.edges.setdefault(band, []).append((xi, yi, xj, yj))

    def has(self, lat, lon):
        key = round(lat, 6)
        if key not in self.by_lat:
            self.by_lat[key] = sorted((xj - xi) * (key - yi) / (yj - yi) + xi
                                      for (xi, yi, xj, yj) in self.edges.get(math.floor(key), []) if (yi > key) != (yj > key))
        return bisect.bisect(self.by_lat[key], lon) % 2 == 1


def in_boxes(boxes, lat, lon, ragged=None):
    """True if (lat, lon) is in any box. With ragged=(x, y), hexes near a box
    edge drop out pseudo-randomly so regional terrain has natural outlines."""
    lon = norm_lon(lon)
    for a, b, c, d in boxes:
        if a <= lat <= b and c <= lon <= d:
            if ragged is None:
                return True
            edge = min((lat - a) / max(b - a, 1e-6), (b - lat) / max(b - a, 1e-6),
                       (lon - c) / max(d - c, 1e-6), (d - lon) / max(d - c, 1e-6))
            x, y = ragged
            noise = ((x * 73856093) ^ (y * 19349663) ^ 0x5bd1e995) % 1000 / 1000.0
            if edge > 0.18 or noise < 0.55 + edge * 2.0:
                return True
    return False


def components(g, land):
    seen = {}
    comps = []
    for h in land:
        if h in seen:
            continue
        stack = [h]
        seen[h] = len(comps)
        comp = []
        while stack:
            c = stack.pop()
            comp.append(c)
            for n in g.neighbors(*c):
                if n in land and n not in seen:
                    seen[n] = len(comps)
                    stack.append(n)
        comps.append(comp)
    return comps, seen


def start_owners(g, land, nations, spec):
    """Who holds what at the start: the same steps as MapCampaign.new_campaign."""
    owner, seeds = {}, {}
    for n in nations:
        seeds[n["name"]] = [(p["x"], p["y"]) for p in [n] + n["seeds"]]
        for h in seeds[n["name"]]:
            owner[h] = n["name"]
    claims = spec.get("claims", [])
    for h in land:
        if h not in owner:
            for (nm, boxes) in claims:
                if in_boxes(boxes, *g.center(*h)):
                    owner[h] = nm
                    break
    for nm, own in seeds.items():
        keep, stack = set(own), list(own)
        while stack:
            for t in g.neighbors(*stack.pop()):
                if owner.get(t) == nm and t not in keep:
                    keep.add(t)
                    stack.append(t)
        for h in [h for h, o in owner.items() if o == nm and h not in keep]:
            del owner[h]

    def americas(h):
        return spec.get("americas_split", False) and -170.0 < norm_lon(g.center(*h)[1]) <= -20.0

    claimed = {c[0] for c in claims}
    for first in (True, False):
        queue = [h for h, o in owner.items() if not first or o not in claimed]
        for cur in queue:  # grows while we walk it: breadth-first
            for t in g.neighbors(*cur):
                if t in land and t not in owner and americas(t) == americas(cur):
                    owner[t] = owner[cur]
                    queue.append(t)
    return owner


NEAR_ISLAND = 6  # hexes of open water; further out an island is wilderness (New Zealand, Antarctica)


def build(map_id, spec, polys):
    """The map as played. With spec["linked"] (story maps) the terrain keeps its land bridges."""
    linked = build_terrain(map_id, spec, polys, True)
    if spec.get("linked"):
        return write_map(map_id, spec, *linked)
    g, lland, _grid, lnations = linked
    was = start_owners(g, lland, lnations, spec)
    g, land, grid, nations = build_terrain(map_id, spec, polys, False)
    owner = {h: was[h] for h in land if h in was}
    for comp in components(g, land)[0]:
        if not any(h in owner for h in comp):
            # nobody reached it: it goes to whoever holds the nearest land, if that is close by
            d, nm = min((g.dist(h, t), was[t]) for h in comp for t in was)
            if d <= NEAR_ISLAND:
                owner.update({h: nm for h in comp})
    for n in nations:
        for p in [n] + n["seeds"]:
            owner[(p["x"], p["y"])] = n["name"]
    data = write_map(map_id, spec, g, land, grid, nations)
    index = {n["name"]: str(i) for i, n in enumerate(nations)}
    data["start_owner"] = ["".join(index[owner[(x, y)]] if (x, y) in owner else "." for x in range(g.W)) for y in range(g.H)]
    save_map(map_id, data)
    return data


def to_hex(g, lat, lon):
    fy = (g.lat_top - lat) / (g.lat_top - g.lat_bot)
    y = min(g.H - 1, max(0, int(fy * g.H)))
    x = int(((lon - g.lon0) / g.span) * g.W - 0.5 * (y & 1))
    return min(g.W - 1, max(0, x)), y


def cut_straits(g, land, spec):
    for (_name, pts) in STRAITS + spec.get("straits", []):
        for (la1, lo1), (la2, lo2) in zip(pts, pts[1:]):
            for i in range(201):  # dense enough to leave no gap on any grid
                la, lo = la1 + (la2 - la1) * i / 200, lo1 + (lo2 - lo1) * i / 200
                lo = g.lon0 + (lo - g.lon0) % 360.0  # maps may count longitudes past 180
                if g.lat_bot < la < g.lat_top and lo < g.lon1:
                    land.discard(to_hex(g, la, lo))


def samples(g, h):
    """The hex's centre and 6 points around it."""
    lat, lon = g.center(*h)
    dlat = abs(g.lat_top - g.lat_bot) / g.H * 0.33
    dlon = g.span / g.W * 0.33
    return [(lat, lon)] + [(lat + dlat * math.sin(a), lon + dlon * math.cos(a)) for a in [k * math.pi / 3 for k in range(6)]]


def detach_islands(g, land, spec, polys):
    """Named islands whose strait is thinner than a hex: open it on the mainland's side."""
    if not isinstance(polys, FineLand):
        return
    isles, spots = [], {to_hex(g, la, lo) for (_n, la, lo) in spec.get("islands", [])}
    for (_name, la, lo) in spec.get("islands", []):
        best = None
        for (x0, x1, y0, y1, ring, _holes) in polys.polys:
            if x1 - x0 > 8 or y1 - y0 > 8 or not (x0 - 0.5 < lo < x1 + 0.5 and y0 - 0.5 < la < y1 + 0.5):
                continue
            d = 0.0 if inside(ring, lo, la) else min(math.hypot(px - lo, py - la) for (px, py) in ring)
            if best is None or d < best[0]:
                best = (d, ring)
        mine = {to_hex(g, la, lo)}
        if best is not None and best[0] < 0.4:
            mine |= {h for h in land if g.dist(h, to_hex(g, la, lo)) <= 12
                     and sum(inside(best[1], x, y) for (y, x) in samples(g, h)) >= 3}
        isles.append(mine)
    every = set().union(*isles, spots) if isles else spots
    cities = {to_hex(g, la, lo) for (_c, la, lo) in spec["cities"].values()}
    for mine in isles:
        for h in mine:
            for t in list(g.neighbors(*h)):
                if t not in every and t not in cities:
                    land.discard(t)


def build_terrain(map_id, spec, polys, linked):
    g = Grid(spec)
    W, H = g.W, g.H
    rows_last = H - 1 if spec.get("antarctica") else H
    land = set()
    for y in range(rows_last):
        for x in range(W):
            if sum(1 for p in samples(g, (x, y)) if is_land(polys, *p)) >= 3:
                land.add((x, y))
    if not linked:
        cut_straits(g, land, spec)
        detach_islands(g, land, spec, polys)
    # Hand-placed links: a real isthmus, and (linked copy) straits too wide to auto-bridge
    for (la1, lo1, la2, lo2) in spec.get("isthmus", []) + (spec.get("bridges", []) if linked else []):
        for h in g.line(to_hex(g, la1, lo1), to_hex(g, la2, lo2)):
            land.add(h)
    for (_name, la, lo) in spec.get("islands", []):
        land.add(to_hex(g, la, lo))  # small islands get their hex even when it is mostly sea
    # Linked copy: join every sizeable landmass to its nearest neighbour when the
    # water gap is at most 3 hexes. Far islands stay separate.
    max_gap, min_size = spec.get("bridge", (3, 2))
    named = {to_hex(g, la, lo) for (_name, la, lo) in spec.get("islands", [])}  # these stay islands
    for _ in range(40 if linked else 0):
        comps, owner = components(g, land)
        comps.sort(key=len, reverse=True)
        joined = False
        apart = {h for comp in comps if len(comp) < 30 and named.intersection(comp) for h in comp}
        for comp in comps[1:]:
            if len(comp) < min_size or comp[0] in apart:
                continue
            cid = owner[comp[0]]
            best = None
            for a in comp:
                for b in land:
                    if owner[b] == cid or b in apart:
                        continue
                    d = g.dist(a, b)
                    if d <= max_gap and (best is None or d < best[0]):
                        best = (d, a, b)
            if best is not None:
                for h in g.line(best[1], best[2]):
                    land.add(h)
                joined = True
                break
        if not joined:
            break
    regional_m = spec.get("regional_mountains", REGIONAL_MOUNTAIN)
    mountains = (MOUNTAIN if "regional_mountains" not in spec else []) + (regional_m if spec.get("regional") else []) + spec.get("mountains", [])
    deserts = DESERT + (REGIONAL_DESERT if spec.get("regional") else []) + spec.get("deserts", [])
    forests = JUNGLE + (REGIONAL_FOREST if spec.get("regional") else []) + spec.get("forests", [])
    grid = [["." for _ in range(W)] for _ in range(H)]
    for (x, y) in land:
        lat, lon = g.center(x, y)
        rag = (x, y) if spec.get("regional") else None
        if abs(lat) >= spec.get("snow_lat", SNOW_LAT) or in_boxes([(58, 84, -60, -18)], lat, lon):
            t = "s"
        elif in_boxes(mountains, lat, lon, rag):
            t = "m"
        elif in_boxes(spec.get("fertile", []), lat, lon):
            t = "g"
        elif in_boxes(deserts, lat, lon, rag):
            t = "d"
        elif in_boxes(forests, lat, lon, rag):
            t = "j"
        else:
            t = "g"
        grid[y][x] = t
    if spec.get("antarctica"):
        for x in range(W):
            if 8 <= x <= W - 10:
                grid[H - 1][x] = "s"
    # Capitals: the free land hex whose centre is nearest the real city
    nations = []
    taken = set()
    for name, (city, lat, lon) in spec["cities"].items():
        def geo_d(h):
            hlat, hlon = g.center(*h)
            dlon2 = (hlon - lon + 180.0) % 360.0 - 180.0
            return math.hypot(hlat - lat, dlon2 * math.cos(math.radians(lat)))
        best = min((h for h in land if h not in taken), key=geo_d)
        taken.add(best)
        nations.append({"name": name, "capital": city, "x": best[0], "y": best[1], "seeds": []})
    for n in nations:
        for (city, lat, lon) in spec.get("seeds", {}).get(n["name"], []):
            def geo_d2(h):
                hlat, hlon = g.center(*h)
                dlon2 = (hlon - lon + 180.0) % 360.0 - 180.0
                return math.hypot(hlat - lat, dlon2 * math.cos(math.radians(lat)))
            best = min((h for h in land if h not in taken), key=geo_d2)
            taken.add(best)
            n["seeds"].append({"city": city, "x": best[0], "y": best[1]})
    comps, owner = components(g, land)
    # Linked copy: named islands no capital can reach by land start as an extra city of the nation
    # whose capital is nearest, so they are fought over, not wilderness.
    held = {owner[(n["x"], n["y"])] for n in nations}
    for (city, lat, lon) in spec.get("islands", []) if linked else []:
        h = to_hex(g, lat, lon)
        if owner[h] in held:
            continue
        held.add(owner[h])
        near = min(nations, key=lambda n: g.dist(h, (n["x"], n["y"])))
        near["seeds"].append({"city": city, "x": h[0], "y": h[1]})
    return g, land, grid, nations


def write_map(map_id, spec, g, land, grid, nations):
    W, H = g.W, g.H
    comps, owner = components(g, land)
    main = max(comps, key=len)
    print("%-10s grid %dx%d, land %d, landmasses %d" % (map_id, W, H, len(land), len(comps)))
    for n in nations:
        size = len(comps[owner[(n["x"], n["y"])]])
        flag = "" if size == len(main) else "   (its own landmass, %d hexes)" % size
        print("   %-17s %-15s (%d,%d)%s" % (n["name"], n["capital"], n["x"], n["y"], flag))
    data = {
        "id": map_id, "name": spec["name"], "blurb": spec["blurb"],
        "grid_w": W, "grid_h": H, "wraps": g.wraps,
        "lon0": g.lon0, "lon_span": g.span, "lat_top": g.lat_top, "lat_bot": g.lat_bot,
        "americas_split": bool(spec.get("americas_split", False)),
        "rows": ["".join(r) for r in grid],
        "nations": nations,
        "claims": [{"nation": n, "boxes": [list(b) for b in boxes]} for (n, boxes) in spec.get("claims", [])],
    }
    save_map(map_id, data)
    return data


def save_map(map_id, data):
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(os.path.join(OUT_DIR, map_id + ".json"), "w") as f:
        json.dump(data, f, indent=1)


def main(ids):
    lands = {}
    for map_id in ids or list(MAPS):
        coast = MAPS[map_id].get("coast", "110m")
        if coast not in lands:
            polys = load_polys(coast)
            lands[coast] = polys if coast == "110m" else FineLand(polys)
        build(map_id, MAPS[map_id], lands[coast])


if __name__ == "__main__":
    main(sys.argv[1:])
