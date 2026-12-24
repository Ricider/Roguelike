extends Unit
class_name Engineer

func _init():
	super._init(10, 1, false, 10, 20, "Engineer", false, 30)
	SpecialEffect = "At the start of your turn, repairs each of your buildings [next to it] by [3 HP], and next to an enemy [building or flag] steals the plans of one card made there: a copy goes on top of your draw pile. Cheaper cards (in Influence) are likelier; [Missiles] and [Nukes] are far likelier at a flag."
