# StoryCampaigns: the order of the whole history. Eight campaigns (their words are in
# Assets/Story/campaigns.json, written in tools/story/) each tell a slice of it; ACTS
# puts every mission of every campaign in the order it happened.
extends RefCounted
class_name StoryCampaigns

# [campaign, mission] pairs under each act.
const ACTS := [
	{"title": "Act I: Before the Storm", "chapters": [
		["corporate", 1], ["peacekeepers", 1], ["horde", 1], ["corporate", 2], ["horde", 2], ["peacekeepers", 2], ["horde", 3],
		["horde", 4], ["corporate", 3], ["corporate", 4], ["horde", 5], ["coalition", 1], ["coalition", 2], ["coalition", 3],
		["corporate", 5], ["mercenaries", 1], ["corporate", 6]]},
	{"title": "Act II: The Proxy Wars", "chapters": [
		["insurgents", 1], ["insurgents", 2], ["horde", 6], ["mercenaries", 2], ["fundamentalists", 1], ["insurgents", 3], ["horde", 7],
		["fundamentalists", 2], ["insurgents", 4], ["fundamentalists", 3], ["corporate", 7], ["fundamentalists", 4], ["peacekeepers", 3],
		["fundamentalists", 5], ["mercenaries", 3], ["fundamentalists", 6], ["mercenaries", 4], ["mercenaries", 5], ["mercenaries", 6],
		["coalition", 4], ["coalition", 5], ["corporate", 8], ["coalition", 6], ["coalition", 7], ["peacekeepers", 4], ["fundamentalists", 7],
		["fundamentalists", 8], ["fundamentalists", 9], ["horde", 8], ["coalition", 8], ["insurgents", 5], ["insurgents", 6]]},
	{"title": "Act III: A State of Emergency", "chapters": [
		["state", 1], ["state", 2], ["state", 3], ["state", 4], ["fundamentalists", 10], ["state", 5], ["mercenaries", 7], ["peacekeepers", 5],
		["mercenaries", 8], ["state", 6], ["state", 7], ["mercenaries", 9], ["insurgents", 7], ["corporate", 9], ["horde", 9],
		["peacekeepers", 6], ["state", 8], ["coalition", 9], ["state", 9], ["coalition", 10]]},
	{"title": "Act IV: The World Against Us", "chapters": [
		["insurgents", 8], ["insurgents", 9], ["peacekeepers", 7], ["peacekeepers", 8], ["mercenaries", 10], ["peacekeepers", 9],
		["corporate", 10], ["horde", 10], ["peacekeepers", 10], ["insurgents", 10], ["state", 10]]},
]
