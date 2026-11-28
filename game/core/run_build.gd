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
	"arc": {"name": "Arc Ink", "family": "Lightning", "values": [1, 2, 3], "text": "Chains to %d extra targets"},
	"thermal": {"name": "Thermal Shock", "requires": {"ember": 2, "frost": 2}, "values": [18], "text": "Hits on chilled foes burst"},
	"wildfire": {"name": "Wildfire", "requires": {"ember": 2, "arc": 2}, "values": [1], "text": "Arc hits spread your burn"},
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
	var card: Dictionary = CARDS[id]
	return card.text if card.has("requires") else card.text % card.values[rank(id)]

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
