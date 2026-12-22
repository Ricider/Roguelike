extends Building
class_name Hospital

func _init():
	super._init(25, 0, 25, 30, "Hospital", 30)
	SpecialEffect = "Patches up your army: at the start of your turn, each of your units within [2 hexes] regains [3 HP] (never above its maximum). Several Hospitals don't stack, and buildings aren't repaired."
