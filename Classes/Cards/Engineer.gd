extends Unit
class_name Engineer

func _init():
	super._init(10, 1, false, 10, 20, "Engineer", false, 30)
	SpecialEffect = "Your buildings can be placed within [2 hexes] of it, on your own land. At the start of your turn, repairs each of your buildings [next to it] by [3 HP], and next to an enemy [building or flag] has a [25%] chance to steal the plans of that building or of a card made there: a copy goes on top of your draw pile. Cheaper cards (in Influence) are likelier. A flag can also give [Missiles] and [Nukes]."
