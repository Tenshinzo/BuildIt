class_name Upgrades
extends RefCounted
## Die Auswahl aus dem Upgrade-Baum für das Testhaus.
## Kennungen sind dieselben wie in der Planung, Preise und Wirkungen auf die Größe des Hauses abgestimmt.

## Bereiche der Werkbank in dieser Reihenfolge. "sub" ist die Überschrift innerhalb des Bereichs.
const GROUPS := {
	"Tools": "Better hammers, saws and screwdrivers",
	"Technique": "Work faster and earn more",
	"Material": "Carry more, walk less",
	"Moving": "Get around the site",
	"Insight": "See more, day and night",
}

const LIST: Array[Dictionary] = [
	{"id": "h2", "sub": "Hammer", "name": "Mallet", "group": "Tools", "price": 60, "need": [], "text": "Hammering 1.7x as fast as the first hammer."},
	{"id": "h3", "sub": "Hammer", "name": "Electric hammer", "group": "Tools", "price": 160, "need": ["h2"], "text": "Hammering 2.8x as fast as the first hammer."},
	{"id": "h4", "sub": "Hammer", "name": "Jackhammer", "group": "Tools", "price": 460, "need": ["h3"], "text": "Hammering 4.5x as fast as the first hammer."},
	{"id": "s2", "sub": "Saw", "name": "Japanese saw", "group": "Tools", "price": 60, "need": [], "text": "Sawing 1.5x as fast as the first saw."},
	{"id": "s3", "sub": "Saw", "name": "Jigsaw", "group": "Tools", "price": 140, "need": ["s2"], "text": "Sawing 2.3x as fast as the first saw."},
	{"id": "s4", "sub": "Saw", "name": "Circular saw", "group": "Tools", "price": 400, "need": ["s3"], "text": "Sawing 3.4x as fast as the first saw."},
	{"id": "sl", "sub": "Saw", "name": "Guide rail", "group": "Tools", "price": 80, "need": ["s2"], "text": "The saw forgives twice as much when your aim is off the line."},
	{"id": "d2", "sub": "Screwdriver", "name": "Ratchet", "group": "Tools", "price": 60, "need": [], "text": "Screwing 1.5x as fast as the first screwdriver."},
	{"id": "d3", "sub": "Screwdriver", "name": "Cordless driver", "group": "Tools", "price": 140, "need": ["d2"], "text": "Screwing 2.3x as fast as the first screwdriver."},
	{"id": "d4", "sub": "Screwdriver", "name": "Impact driver", "group": "Tools", "price": 400, "need": ["d3"], "text": "Screwing 3.4x as fast as the first screwdriver."},
	{"id": "dg", "sub": "Screwdriver", "name": "Click grip", "group": "Tools", "price": 80, "need": ["d2"], "text": "The golden zone lasts 30 % longer."},
	{"id": "t0", "sub": "All jobs", "name": "Work gloves", "group": "Technique", "price": 50, "need": [], "text": "All three jobs 5 % faster."},
	{"id": "t1", "sub": "All jobs", "name": "Practised grip", "group": "Technique", "price": 140, "need": ["t0"], "text": "All three jobs another 10 % faster."},
	{"id": "t2", "sub": "All jobs", "name": "Muscle memory", "group": "Technique", "price": 360, "need": ["t1"], "text": "All three jobs another 15 % faster."},
	{"id": "ta", "sub": "Switching tools", "name": "Auto grip", "group": "Technique", "price": 110, "need": [], "text": "Look at a part and the right tool is in your hand."},
	{"id": "e1", "sub": "Pay", "name": "Hourly wage I", "group": "Technique", "price": 50, "need": [], "text": "10 % more money for your work."},
	{"id": "e2", "sub": "Pay", "name": "Hourly wage II", "group": "Technique", "price": 110, "need": ["e1"], "text": "Another 15 % more money."},
	{"id": "e3", "sub": "Pay", "name": "Hourly wage III", "group": "Technique", "price": 280, "need": ["e2"], "text": "Another 25 % more money."},
	{"id": "v0", "sub": "Bag", "name": "Belt pouch", "group": "Material", "price": 50, "need": [], "text": "Carry 40 instead of 30."},
	{"id": "v1", "sub": "Bag", "name": "Tool vest", "group": "Material", "price": 120, "need": ["v0"], "text": "Carry 50."},
	{"id": "v2", "sub": "Bag", "name": "Carrying frame", "group": "Material", "price": 300, "need": ["v1"], "text": "Carry 65."},
	{"id": "vz", "sub": "Less waste", "name": "Hardly any offcuts", "group": "Material", "price": 150, "need": ["v0"], "text": "Each piece of material lasts 20 % longer."},
	{"id": "m0", "sub": "Walking", "name": "Work shoes", "group": "Moving", "price": 30, "need": [], "text": "Walk 10 % faster."},
	{"id": "m1", "sub": "Walking", "name": "Sprint", "group": "Moving", "price": 100, "need": ["m0"], "text": "Hold Shift to run, 50 % faster."},
	{"id": "is", "sub": "Finding work", "name": "Scanner", "group": "Insight", "price": 60, "need": [], "text": "Press C: open spots glow through walls."},
	{"id": "il", "sub": "Light", "name": "Headlamp", "group": "Insight", "price": 100, "need": [], "text": "Press F: light for the night."},
]


static func find(id: String) -> Dictionary:
	for u in LIST:
		if u.id == id:
			return u
	return {}


## Summe der Zuschläge, die ein Spieler schon gekauft hat
static func sum(site: Site, pid: int, parts: Dictionary) -> float:
	var out := 0.0
	for id: String in parts:
		if site.has(pid, id):
			out += parts[id]
	return out
