"""The eight story campaigns, one module each (see common.py for the vocabulary).
tools/make_story.py turns them into Assets/Maps/story_*.json and Assets/Story/campaigns.json,
tools/story_art.py draws their pictures and tools/story_portraits.py their cast."""
from . import state, corporate, horde, coalition, fundamentalists, mercenaries, insurgents, peacekeepers

ORDER = ["state", "corporate", "horde", "coalition", "fundamentalists", "mercenaries", "insurgents", "peacekeepers"]
CAMPAIGNS = {"state": state.CAMPAIGN, "corporate": corporate.CAMPAIGN, "horde": horde.CAMPAIGN,
             "coalition": coalition.CAMPAIGN, "fundamentalists": fundamentalists.CAMPAIGN,
             "mercenaries": mercenaries.CAMPAIGN, "insurgents": insurgents.CAMPAIGN, "peacekeepers": peacekeepers.CAMPAIGN}
