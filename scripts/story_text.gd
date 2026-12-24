# StoryText: the words of the story campaigns (see scripts/story.gd), and the way
# to look them up. The campaigns are written in tools/story/ (one module per faction);
# tools/make_story.py turns them into Assets/Story/campaigns.json and the mission maps.
# Eight campaigns share one history: StoryCampaigns.ACTS puts all their missions in order.
# Each mission: title, image, intro (paragraphs; [speaker, line] is somebody of the cast
# talking), goals, bonus, objective (the goals as one sentence), and the outro shown after
# you win it, over the next mission's illustration (the campaign's finale after the last).
# Optional "briefing" / "combat_briefing" are shown on the map.
extends RefCounted
class_name StoryText

const CHRONICLE_TITLE := "CAMPAIGNS"
const CHRONICLE_SUBTITLE := "Eight factions, one history. Each campaign tells a different part of it."
const PATH := "res://Assets/Story/campaigns.json"

# Campaign menu order: the State Troops' saga first, then the rest in order of their first act.
const ORDER := ["state", "corporate", "horde", "coalition", "fundamentalists", "mercenaries", "insurgents", "peacekeepers"]

const DEFEAT_TITLE := "The Flag Falls"
const DEFEAT := [
	"The last gold flag lies in the mud.",
	"History will remember the State Troops as a footnote: brave, underpaid and badly outnumbered.",
	"But history is written by whoever is still standing. Pick it up and try again.",
]

static var _data: Dictionary = {}

static func _book() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {"cast": {}, "campaigns": {}}
	return _data

# A campaign's record: faction, title, subtitle, era, chapters, epilogue.
static func campaign(cid: String) -> Dictionary:
	return (_book()["campaigns"] as Dictionary).get(cid if cid != "" else "state", {})

static func count(cid: String = "state") -> int:
	return (campaign(cid).get("chapters", []) as Array).size()

# Mission n (1-based) of a campaign.
static func chapter(cid: String, n: int) -> Dictionary:
	var chs: Array = campaign(cid).get("chapters", [])
	if chs.is_empty():
		return {}
	return (chs[clampi(n, 1, chs.size()) - 1] as Dictionary).duplicate(true)

# The campaign's finale, shown after its last mission: {title, lines, image}.
static func epilogue(cid: String) -> Dictionary:
	var d: Dictionary = (campaign(cid).get("epilogue", {}) as Dictionary).duplicate(true)
	if not d.has("image"):
		d["image"] = "%s_end" % cid
	return d

# What the story screen says when a mission is lost: {title, lines, image}. `reason`:
# the mission's own words for what went wrong (StoryMission.fail_text).
static func defeat(cid: String, reason: String = "") -> Dictionary:
	var state := cid == "state" or cid == ""
	var faction := str(campaign(cid).get("faction", "Their"))
	var lines: Array = DEFEAT.duplicate() if state else [
		"The last %s flag lies in the mud." % faction,
		"This is not how the story went, and history is not in the habit of changing its mind.",
		"Pick the flag up and make it go the way it should.",
	]
	if reason != "":
		lines[0] = reason
	return {"title": DEFEAT_TITLE if reason == "" else "Mission Failed", "lines": lines, "image": "defeat" if state else "defeat_%s" % cid}

# The map a mission is played on (tools/make_story.py).
static func map_id(cid: String, n: int) -> String:
	return ("story_%d" % n) if (cid == "state" or cid == "") else ("story_%s_%d" % [cid, n])

static func acts() -> Array:
	return StoryCampaigns.ACTS

static func image(name: String) -> Texture2D:
	var path := "res://Assets/Story/%s.png" % name
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

# The people who talk to the player: {name, role}, and their portrait (tools/story_portraits.py).
static func cast(id: String) -> Dictionary:
	return (_book()["cast"] as Dictionary).get(id, {})

static func portrait(id: String) -> Texture2D:
	return image("cast/" + id)
