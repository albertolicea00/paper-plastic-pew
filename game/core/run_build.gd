class_name RunBuild
extends RefCounted
## The draft catalog and the limits of one player's run.

const LIMIT = 20
const FAMILY_LIMIT = 3
const FUSION_LIMIT = 2
const OPENING = ["size", "rate", "spread"]
const CARDS = {
	"size": {"name": "Bigger Shots", "values": [35, 70, 105, 140], "text": "%d%% wider shots"},
	"rate": {"name": "Rapid Fire", "values": [6.5, 8.0, 9.5, 11.0], "text": "%.1f shots / sec"},
	"spread": {"name": "Spread Shot", "values": [2, 3], "text": "%d shots in a fan"},
	"force": {"name": "Heavy Ink", "values": [15, 18, 21], "text": "%d damage per shot"},
	"pierce": {"name": "Piercing Ink", "values": [1, 2], "text": "Pierces %d extra targets"},
	"vigor": {"name": "Second Wind", "values": [20, 40], "text": "+%d max health"},
	"dash": {"name": "Quick Step", "values": [0.92, 0.74], "text": "%.2f sec dash cooldown"},
	"magnet": {"name": "Soul Reach", "values": [2.1, 2.9], "text": "%.1f m soul pickup range"},
	"haste": {"name": "Light Foot", "values": [8.1, 8.7], "text": "%.1f m/s movement speed"},
	"ember": {"name": "Ember Ink", "family": "Fire", "values": [6, 8, 10], "text": "Burns for %d damage / sec"},
	"frost": {"name": "Frost Ink", "family": "Ice", "values": [15, 30, 45], "text": "Slows enemies by %d%%"},
	"arc": {"name": "Arc Ink", "family": "Lightning", "values": [1, 2, 3], "text": "Every 4th volley chains to %d"},
	"bird": {"name": "Inkwing", "family": "Familiar", "values": [20, 26, 32], "intervals": [2.4, 1.9, 1.4], "text": "%d damage · %.1f s recharge"},
	"kunai": {"name": "Orbiting Kunai", "family": "Blades", "values": [1, 2, 3], "text": "%d orbiting blades"},
	"thermal": {"name": "Thermal Shock", "requires": {"ember": 2, "frost": 2}, "values": [18], "text": "Hits on chilled foes burst"},
	"wildfire": {"name": "Wildfire", "requires": {"ember": 2, "arc": 2}, "values": [1], "text": "Arc hits spread your burn"},
	"ice_blades": {"name": "Ice Blades", "requires": {"frost": 2, "kunai": 2}, "values": [1.3], "text": "Blades chill and hit chilled foes harder"},
	"stormwing": {"name": "Stormwing", "requires": {"arc": 2, "bird": 2}, "values": [0.4], "text": "Inkwing hits launch an arc"},
	"feather_guard": {"name": "Feather Guard", "requires": {"bird": 2, "kunai": 2}, "values": [5], "text": "Inkwing kills trigger a blade pulse"},
}

const DETAILS = {
	"size": "Shots are wider and can clip enemies the centerline would miss.",
	"rate": "Reduces the time between blaster volleys.",
	"spread": "Each pellet carries your blaster upgrades.",
	"force": "Raises each pellet's direct damage and the blaster damage used by Arc Ink.",
	"pierce": "A pellet keeps 72% of its damage after each enemy it passes through.",
	"vigor": "Each rank also restores 20 health when acquired.",
	"dash": "Lets you dash again sooner.",
	"magnet": "Lets you collect souls without stepping as close to them.",
	"haste": "Lets you reposition faster between dashes.",
	"ember": "Blaster hits refresh a 3-second burn, dealt in half-second ticks.",
	"frost": "Blaster hits slow movement for 2 seconds. Bosses take half the slow.",
	"arc": "The first hit of a charged volley chains for 40% of that pellet's damage per bounce.",
	"bird": "Your familiar swoops at visible enemies within 14 m.",
	"kunai": "Each orbiting blade deals %d damage on contact. Hits share a cooldown per target.",
	"thermal": "On a chilled target, a blaster hit bursts for 18 damage within 2.8 m.",
	"wildfire": "Every arc bounce applies your full Ember Ink burn.",
	"ice_blades": "Blades apply Frost Ink and deal 30% extra damage to already-chilled enemies.",
	"stormwing": "A swoop launches a chain using your Arc Ink rank and 40% of the swoop's damage per bounce.",
	"feather_guard": "A lethal swoop pulses within 4.5 m of you for 5 damage per orbiting blade.",
}

var ranks: Dictionary = {}
var picks = 0
var families = 0
var fusions = 0

func rank(id: String) -> int:
	return ranks.get(id, 0)

func cap(id: String) -> int:
	return CARDS[id].values.size()

func value(id: String) -> float:
	return CARDS[id].values[rank(id) - 1]

func preview(id: String) -> String:
	return _effect_at(id, rank(id) + 1)

func current_effect(id: String) -> String:
	return _effect_at(id, rank(id))

func description(id: String) -> String:
	return DETAILS[id] % (8 + 2 * rank(id)) if id == "kunai" else DETAILS[id]

func _effect_at(id: String, level: int) -> String:
	var card: Dictionary = CARDS[id]
	if card.has("requires"):
		return card.text
	var at = level - 1
	if card.has("intervals"):
		return card.text % [card.values[at], card.intervals[at]]
	return card.text % card.values[at]

func can_take(id: String) -> bool:
	if picks >= LIMIT or not CARDS.has(id) or rank(id) >= cap(id):
		return false
	var card: Dictionary = CARDS[id]
	if card.has("requires"):
		if fusions >= FUSION_LIMIT:
			return false
		for required in card.requires:
			if rank(required) < card.requires[required]:
				return false
	elif card.has("family") and rank(id) == 0 and families >= FAMILY_LIMIT:
		return false
	return true

func take(id: String) -> bool:
	if not can_take(id):
		return false
	var card: Dictionary = CARDS[id]
	if card.has("requires"):
		fusions += 1
	elif card.has("family") and rank(id) == 0:
		families += 1
	ranks[id] = rank(id) + 1
	picks += 1
	return true

## Test builds can combine more families and fusions than a normal draft.
## Prerequisite ranks still apply because fusion effects use their stats.
func set_test_rank(id: String, level: int) -> void:
	level = clampi(level, 0, cap(id))
	if level == 0:
		ranks.erase(id)
	else:
		var requirements: Dictionary = CARDS[id].get("requires", {})
		for key in requirements:
			ranks[key] = maxi(rank(key), requirements[key])
		ranks[id] = level
	for key in ranks.keys():
		var requirements: Dictionary = CARDS[key].get("requires", {})
		for required in requirements:
			if rank(required) < requirements[required]:
				ranks.erase(key)
				break
	picks = 0
	families = 0
	fusions = 0
	for key in ranks:
		picks += rank(key)
		families += int(CARDS[key].has("family"))
		fusions += int(CARDS[key].has("requires"))

func draft() -> Array:
	if picks == 0:
		return OPENING.duplicate()
	var pool = CARDS.keys().filter(can_take)
	pool.shuffle()
	var cards: Array = []
	for category in ["requires", "family"]:
		for id in pool:
			var card: Dictionary = CARDS[id]
			if card.has(category):
				cards.append(id)
				pool.erase(id)
				break
	cards.append_array(pool.slice(0, 3 - cards.size()))
	return cards
