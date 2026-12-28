class_name Upgrades
extends RefCounted
## Die Auswahl aus dem Upgrade-Baum für den ersten Testbuild.
## Kennungen, Preise und Wirkungen sind dieselben wie in der Planung, damit Spielstände später passen.

## Bereiche der Werkbank in dieser Reihenfolge. "sub" ist die Überschrift innerhalb des Bereichs.
const GROUPS := {
	"Tools": "Better hammers, saws and screwdrivers",
	"Technique": "Work faster and earn more",
	"Material": "Carry more, walk less",
	"Moving": "Get around the site",
	"Insight": "See more, day and night",
}

const LIST: Array[Dictionary] = [
	{"id": "h2", "sub": "Hammer", "name": "Mallet", "group": "Tools", "price": 120, "need": [], "text": "Hammering 2.5x as fast."},
	{"id": "s2", "sub": "Saw", "name": "Japanese saw", "group": "Tools", "price": 120, "need": [], "text": "Sawing 2.5x as fast."},
	{"id": "d2", "sub": "Screwdriver", "name": "Ratchet", "group": "Tools", "price": 120, "need": [], "text": "Screwing 2.5x as fast."},
	{"id": "t0", "sub": "All jobs", "name": "Work gloves", "group": "Technique", "price": 80, "need": [], "text": "All three jobs 5 % faster."},
	{"id": "e1", "sub": "Pay", "name": "Hourly wage I", "group": "Technique", "price": 100, "need": [], "text": "10 % more money for your work."},
	{"id": "v0", "sub": "Bag", "name": "Belt pouch", "group": "Material", "price": 80, "need": [], "text": "Carry 40 instead of 30."},
	{"id": "m0", "sub": "Walking", "name": "Work shoes", "group": "Moving", "price": 50, "need": [], "text": "Walk 10 % faster."},
	{"id": "m1", "sub": "Walking", "name": "Sprint", "group": "Moving", "price": 200, "need": ["m0"], "text": "Hold Shift to run, 50 % faster."},
	{"id": "is", "sub": "Finding work", "name": "Scanner", "group": "Insight", "price": 150, "need": [], "text": "Press C: open spots glow through walls."},
	{"id": "il", "sub": "Light", "name": "Headlamp", "group": "Insight", "price": 250, "need": [], "text": "Press F: light for the night."},
]


static func find(id: String) -> Dictionary:
	for u in LIST:
		if u.id == id:
			return u
	return {}
