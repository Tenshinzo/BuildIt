class_name Upgrades
extends RefCounted
## Der Upgrade-Baum. Kennungen sind dieselben wie in der Planung, Preise und Wirkungen auf die Größe des Hauses abgestimmt.
## sb (Kurvenblatt) und sd (Diamantblatt) lohnen sich erst am großen Gebäude und in der Testwelt: Am Haus gibt es keine Bögen und nur acht Ecksteine zum Sägen.
## sn (Schubsgewehr) ist nur Spaß und bleibt bei 100, auch am großen Gebäude.
## "shared" gilt für alle auf der Baustelle, der Rest nur für den, der es kauft.

## Bereiche der Werkbank in dieser Reihenfolge. "sub" ist die Überschrift innerhalb des Bereichs.
const GROUPS := {
	"Tools": "Better hammers, saws and screwdrivers",
	"Technique": "Work faster with every tool",
	"Pay": "Earn more for the same work",
	"Material": "Carry more, walk less",
	"Moving": "Get around the site",
	"Insight": "See more, day and night",
	"Robots": "Small helpers that work for you",
	"Fun": "Not useful at all, but good for a laugh",
}

const LIST: Array[Dictionary] = [
	{"id": "h2", "sub": "Hammer", "name": "Mallet", "group": "Tools", "price": 60, "need": [], "text": "Hammering 1.7x as fast as the first hammer."},
	{"id": "h3", "sub": "Hammer", "name": "Electric hammer", "group": "Tools", "price": 160, "need": ["h2"], "text": "Hammering 2.8x as fast as the first hammer."},
	{"id": "h4", "sub": "Hammer", "name": "Jackhammer", "group": "Tools", "price": 460, "need": ["h3"], "text": "Hammering 4.5x as fast as the first hammer."},
	{"id": "ht", "sub": "Hammer", "name": "Sense of rhythm", "group": "Tools", "price": 90, "need": ["h2"], "text": "A blow in the right moment counts 75 % more instead of 50 %."},
	{"id": "hd", "sub": "Hammer", "name": "Double strike", "group": "Tools", "price": 240, "need": ["ht"], "text": "Every fifth blow in rhythm hits twice."},
	{"id": "hm", "sub": "Hammer", "name": "Twin piston", "group": "Tools", "price": 270, "need": ["h3"], "text": "Two pistons instead of one: hammering 25 % faster."},
	{"id": "hw", "sub": "Hammer", "name": "Shock wave", "group": "Tools", "price": 560, "need": ["h4"], "text": "A fifth of every blow also reaches other hammer parts within 1.5 m."},
	{"id": "h5", "sub": "Hammer", "name": "Impulse hammer", "group": "Tools", "price": 900, "need": ["h4"], "text": "Hammering 7x as fast as the first hammer."},
	{"id": "hk", "sub": "Hammer", "name": "Chain impulse", "group": "Tools", "price": 1370, "need": ["h5"], "text": "A finished hammer part pushes its neighbours 15 % ahead."},
	{"id": "s2", "sub": "Saw", "name": "Japanese saw", "group": "Tools", "price": 60, "need": [], "text": "Sawing 1.5x as fast as the first saw."},
	{"id": "s3", "sub": "Saw", "name": "Jigsaw", "group": "Tools", "price": 140, "need": ["s2"], "text": "Sawing 2.3x as fast as the first saw."},
	{"id": "s4", "sub": "Saw", "name": "Circular saw", "group": "Tools", "price": 400, "need": ["s3"], "text": "Sawing 3.4x as fast as the first saw."},
	{"id": "sl", "sub": "Saw", "name": "Guide rail", "group": "Tools", "price": 80, "need": ["s2"], "text": "The saw forgives twice as much when your aim is off the line."},
	{"id": "sp", "sub": "Saw", "name": "Stacked cut", "group": "Tools", "price": 240, "need": ["sl"], "text": "One cut also saws a second, equal board nearby."},
	{"id": "sb", "sub": "Saw", "name": "Curve blade", "group": "Tools", "price": 270, "need": ["s3"], "text": "Curved cuts go 40 % faster. This house has none, the big building will."},
	{"id": "sd", "sub": "Saw", "name": "Diamond blade", "group": "Tools", "price": 560, "need": ["s4"], "text": "Sawing stone goes 50 % faster. This house has only a few corner stones to saw, the big building will have many."},
	{"id": "s5", "sub": "Saw", "name": "Laser saw", "group": "Tools", "price": 900, "need": ["s4"], "text": "Sawing 5.2x as fast as the first saw."},
	{"id": "ss", "sub": "Saw", "name": "Beam splitter", "group": "Tools", "price": 1370, "need": ["s5"], "text": "Two more equal boards within 5 m are sawn along."},
	{"id": "d2", "sub": "Screwdriver", "name": "Ratchet", "group": "Tools", "price": 60, "need": [], "text": "Screwing 1.5x as fast as the first screwdriver."},
	{"id": "d3", "sub": "Screwdriver", "name": "Cordless driver", "group": "Tools", "price": 140, "need": ["d2"], "text": "Screwing 2.3x as fast as the first screwdriver."},
	{"id": "d4", "sub": "Screwdriver", "name": "Impact driver", "group": "Tools", "price": 400, "need": ["d3"], "text": "Screwing 3.4x as fast as the first screwdriver."},
	{"id": "dg", "sub": "Screwdriver", "name": "Click grip", "group": "Tools", "price": 80, "need": ["d2"], "text": "The golden zone lasts 30 % longer."},
	{"id": "dz", "sub": "Screwdriver", "name": "Twin bit", "group": "Tools", "price": 240, "need": ["dg"], "text": "Drives two neighbouring screws at the same time."},
	{"id": "da", "sub": "Screwdriver", "name": "Flywheel", "group": "Tools", "price": 270, "need": ["d3"], "text": "Keep screwing and the speed rises by up to 30 %."},
	{"id": "ds", "sub": "Screwdriver", "name": "Serial run", "group": "Tools", "price": 560, "need": ["d4"], "text": "End a part with a perfect screw, then click on another one within 1 m: its first screw is already a third in."},
	{"id": "d5", "sub": "Screwdriver", "name": "Magnet driver", "group": "Tools", "price": 900, "need": ["d4"], "text": "Screwing 5.2x as fast as the first screwdriver."},
	{"id": "dm", "sub": "Screwdriver", "name": "Magnetic field", "group": "Tools", "price": 1370, "need": ["d5"], "text": "All screws of a part turn in at the same time."},
	{"id": "t0", "sub": "All jobs", "name": "Work gloves", "group": "Technique", "price": 50, "need": [], "text": "All three jobs 5 % faster."},
	{"id": "t1", "sub": "All jobs", "name": "Practised grip", "group": "Technique", "price": 140, "need": ["t0"], "text": "All three jobs another 10 % faster."},
	{"id": "t2", "sub": "All jobs", "name": "Muscle memory", "group": "Technique", "price": 360, "need": ["t1"], "text": "All three jobs another 15 % faster."},
	{"id": "t3", "sub": "All jobs", "name": "Master hand", "group": "Technique", "price": 1290, "need": ["t2"], "text": "All three jobs another 20 % faster."},
	{"id": "tb", "sub": "All jobs", "name": "Master builder", "group": "Technique", "price": 2110, "need": ["t3", "h5", "s5", "d5"], "text": "Each big part you finish doubles the speed of all tools for 10 seconds."},
	{"id": "ta", "sub": "Switching tools", "name": "Auto grip", "group": "Technique", "price": 110, "need": [], "text": "Look at a part and the right tool is in your hand."},
	{"id": "tg", "sub": "Switching tools", "name": "Tool belt", "group": "Technique", "price": 60, "need": [], "text": "Changing tools takes no time at all, instead of half a second."},
	{"id": "tw", "sub": "Rhythm of work", "name": "Momentum", "group": "Technique", "price": 160, "need": ["t0"], "text": "Work without a break and you get up to 25 % faster within a minute."},
	{"id": "tt", "sub": "Rhythm of work", "name": "Team beat", "group": "Technique", "price": 170, "need": ["tw"], "text": "15 % faster while somebody else works on the same part. Robots count too."},
	{"id": "tk", "sub": "Rhythm of work", "name": "Coffee pot", "group": "Technique", "price": 100, "need": [], "shared": true, "text": "A small table with coffee next to the workbench. Everybody can take a cup: 20 % faster for 3 minutes."},
	{"id": "e1", "sub": "Wage", "name": "Hourly wage I", "group": "Pay", "price": 50, "need": [], "text": "10 % more money for your work."},
	{"id": "e2", "sub": "Wage", "name": "Hourly wage II", "group": "Pay", "price": 110, "need": ["e1"], "text": "Another 15 % more money."},
	{"id": "e3", "sub": "Wage", "name": "Hourly wage III", "group": "Pay", "price": 280, "need": ["e2"], "text": "Another 25 % more money."},
	{"id": "e4", "sub": "Wage", "name": "Hourly wage IV", "group": "Pay", "price": 750, "need": ["e3"], "text": "Another 25 % more money."},
	{"id": "e5", "sub": "Wage", "name": "Hourly wage V", "group": "Pay", "price": 1650, "need": ["e4"], "text": "Another 30 % more money."},
	{"id": "eg", "sub": "Wage", "name": "Golden trowel", "group": "Pay", "price": 2500, "need": ["e5"], "text": "5 % more money. You can buy it again and again, each time for half as much more."},
	{"id": "er", "sub": "Wage", "name": "Regular customer", "group": "Pay", "price": 490, "need": ["e3"], "text": "All your further upgrades cost 10 % less."},
	{"id": "ep", "sub": "Bonuses", "name": "Precision pay", "group": "Pay", "price": 170, "need": ["e1"], "text": "Good timing and accurate sawing also earn up to 25 % more money."},
	{"id": "ea", "sub": "Bonuses", "name": "Completion bonus", "group": "Pay", "price": 100, "need": [], "text": "Every part you finish pays 10 % of its value on top."},
	{"id": "ew", "sub": "Bonuses", "name": "Variety", "group": "Pay", "price": 110, "need": [], "text": "Change to another job and earn 20 % more for 20 seconds."},
	{"id": "ej", "sub": "For everybody", "name": "Section bonus", "group": "Pay", "price": 410, "need": ["ea"], "shared": true, "text": "A finished section pays as much as two minutes of work."},
	{"id": "es", "sub": "For everybody", "name": "Donation box", "group": "Pay", "price": 240, "need": ["ea"], "shared": true, "text": "Visitors donate every minute: 5 % of what a minute of work brings you, even during breaks."},
	{"id": "ef", "sub": "For everybody", "name": "Guided tours", "group": "Pay", "price": 800, "need": ["es"], "shared": true, "text": "Visitors donate twice as much, and you can see them walk around the site."},
	{"id": "v0", "sub": "Bag", "name": "Belt pouch", "group": "Material", "price": 50, "need": [], "text": "Carry 40 instead of 30."},
	{"id": "v1", "sub": "Bag", "name": "Tool vest", "group": "Material", "price": 120, "need": ["v0"], "text": "Carry 50."},
	{"id": "v2", "sub": "Bag", "name": "Carrying frame", "group": "Material", "price": 300, "need": ["v1"], "text": "Carry 65."},
	{"id": "v3", "sub": "Bag", "name": "Cargo pack", "group": "Material", "price": 830, "need": ["v2"], "text": "Carry 85."},
	{"id": "v4", "sub": "Bag", "name": "Hover crate", "group": "Material", "price": 1580, "need": ["v3"], "text": "Carry 110. The crate floats along behind you."},
	{"id": "vz", "sub": "Less waste", "name": "Hardly any offcuts", "group": "Material", "price": 150, "need": ["v0"], "text": "Each piece of material lasts 20 % longer."},
	{"id": "vg", "sub": "Sharing", "name": "Throwing", "group": "Material", "price": 70, "need": [], "text": "Throw material to teammates up to 15 m away. Hold E while looking at them."},
	{"id": "wt", "sub": "Sharing", "name": "Walkie-talkie", "group": "Material", "price": 200, "need": [], "text": "Hold X to talk to teammates anywhere on the site. They need a walkie-talkie too."},
	{"id": "vm", "sub": "Sharing", "name": "Material radio", "group": "Material", "price": 160, "need": ["vg"], "text": "See what your teammates carry and what they are running out of."},
	{"id": "va", "sub": "Sharing", "name": "Delivery pay I", "group": "Material", "price": 170, "need": ["vg"], "text": "Material you hand to a teammate earns 20 % more when it is used, instead of 10 %."},
	{"id": "vl", "sub": "Sharing", "name": "Delivery pay II", "group": "Material", "price": 460, "need": ["va"], "text": "Material you hand over earns 30 % more."},
	{"id": "vk", "sub": "Crates", "name": "Material crate", "group": "Material", "price": 120, "need": [], "shared": true, "text": "A crate for 60 pieces to set down where you work. Everybody can take from it. Look at it and press G to carry it."},
	{"id": "vb", "sub": "Crates", "name": "Large crates", "group": "Material", "price": 310, "need": ["vk"], "shared": true, "text": "Three crates instead of one, each for 100 pieces."},
	{"id": "vs", "sub": "Crates", "name": "Wheelbarrow", "group": "Material", "price": 200, "need": ["vk"], "shared": true, "text": "Moves 100 pieces at once. You walk slower while you push it."},
	{"id": "vh", "sub": "Crates", "name": "Crate hoist", "group": "Material", "price": 510, "need": ["vb", "ma"], "shared": true, "text": "Crates set down at the foot of the scaffold ride up on their own."},
	{"id": "vd", "sub": "Drones", "name": "Delivery drone", "group": "Material", "price": 720, "need": ["vk", "r1"], "text": "Call it and it brings a load for the tool in your hand, to you or to the teammate you look at."},
	{"id": "vx", "sub": "Drones", "name": "Drone swarm", "group": "Material", "price": 1440, "need": ["vd", "vb"], "shared": true, "text": "Drones add 10 pieces to every crate each minute. Look at a crate and press R to leave it out."},
	{"id": "m0", "sub": "Walking", "name": "Work shoes", "group": "Moving", "price": 30, "need": [], "text": "Walk 10 % faster."},
	{"id": "m1", "sub": "Walking", "name": "Sprint", "group": "Moving", "price": 100, "need": ["m0"], "text": "Hold Shift to run, 50 % faster."},
	{"id": "mk", "sub": "Climbing", "name": "Climbing gloves", "group": "Moving", "price": 100, "need": [], "text": "You pull yourself up twice as fast and reach edges half a metre higher."},
	{"id": "ms", "sub": "Climbing", "name": "Grappling hook", "group": "Moving", "price": 270, "need": ["mk"], "text": "Pulls you to any firm spot within 20 m."},
	{"id": "ma", "sub": "Lifts and ropes", "name": "Goods lift", "group": "Moving", "price": 240, "need": [], "shared": true, "text": "A lift at each scaffold takes you up without stairs."},
	{"id": "mz", "sub": "Lifts and ropes", "name": "Zip line", "group": "Moving", "price": 410, "need": ["ms"], "shared": true, "text": "A rope between two points of your choice. Everybody can ride it."},
	{"id": "mr", "sub": "Lifts and ropes", "name": "Recall button", "group": "Moving", "price": 340, "need": ["ma"], "text": "Takes you to the workbench and back again, once every 10 minutes."},
	{"id": "mj", "sub": "Jetpack", "name": "Jetpack", "group": "Moving", "price": 410, "need": [], "text": "Hold Space in the air: short bursts, about one storey high."},
	{"id": "mt", "sub": "Jetpack", "name": "Large tank", "group": "Moving", "price": 560, "need": ["mj"], "text": "The thrust lasts twice as long."},
	{"id": "mh", "sub": "Jetpack", "name": "Hover jets", "group": "Moving", "price": 1050, "need": ["mt"], "text": "Let go of Space and you stay in the air, with both hands free to work. Ctrl brings you down."},
	{"id": "mn", "sub": "Jetpack", "name": "Afterburner", "group": "Moving", "price": 800, "need": ["mj"], "text": "Shift in the air: a fast push forward."},
	{"id": "mu", "sub": "Jetpack", "name": "Endless flight", "group": "Moving", "price": 1960, "need": ["mh"], "text": "The jetpack never has to recharge."},
	{"id": "ik", "sub": "Finding work", "name": "Blueprint map", "group": "Insight", "price": 80, "need": [], "text": "Press M: roll out a blueprint on the ground. It shows what is finished in every section, and everyone nearby can read it."},
	{"id": "is", "sub": "Finding work", "name": "Scanner", "group": "Insight", "price": 60, "need": [], "text": "Press C: open spots glow through walls."},
	{"id": "ig", "sub": "Finding work", "name": "Far sight", "group": "Insight", "price": 190, "need": ["is"], "text": "The scanner reaches 30 m instead of 10."},
	{"id": "iw", "sub": "Finding work", "name": "Signpost", "group": "Insight", "price": 330, "need": ["ig"], "text": "The scanner also lays a trail of light to the next part for your tool."},
	{"id": "ir", "sub": "Finding work", "name": "Parts list", "group": "Insight", "price": 120, "need": ["is"], "text": "Shows how many parts of this section are left for each tool."},
	{"id": "il", "sub": "Light", "name": "Headlamp", "group": "Insight", "price": 100, "need": [], "text": "Press F: light for the night."},
	{"id": "ib", "sub": "Light", "name": "Wide beam", "group": "Insight", "price": 170, "need": ["il"], "text": "The headlamp shines twice as wide and reaches further."},
	{"id": "ia", "sub": "Light", "name": "Work lamps", "group": "Insight", "price": 270, "need": ["il"], "shared": true, "text": "Three lamps to set down. They come on by themselves at night, for everybody."},
	{"id": "im", "sub": "Light", "name": "Floodlight mast", "group": "Insight", "price": 560, "need": ["ia"], "shared": true, "text": "Lights up a whole side of the site at night."},
	{"id": "if", "sub": "Holograms", "name": "Colour filter", "group": "Insight", "price": 140, "need": ["is"], "text": "Shows only the holograms that fit the tool in your hand."},
	{"id": "iv", "sub": "Holograms", "name": "Preview", "group": "Insight", "price": 450, "need": ["ir"], "text": "Shows this section as it will look when it is finished."},
	{"id": "r1", "sub": "Crew", "name": "Hammer robot", "group": "Robots", "price": 190, "need": [], "text": "Hammers on its own at 10 % of the speed of your hammer. Fetches its own stone."},
	{"id": "rs", "sub": "Crew", "name": "Saw robot", "group": "Robots", "price": 280, "need": ["r1"], "text": "Saws on its own at 10 % of the speed of your saw. Fetches its own wood."},
	{"id": "rd", "sub": "Crew", "name": "Screw robot", "group": "Robots", "price": 280, "need": ["rs"], "text": "Screws on its own at 10 % of the speed of your screwdriver. Fetches its own screws."},
	{"id": "rz", "sub": "Crew", "name": "Second crew", "group": "Robots", "price": 1220, "need": ["rd"], "text": "One more robot for each job."},
	{"id": "ra", "sub": "Speed", "name": "Quick motors I", "group": "Robots", "price": 330, "need": ["r1"], "text": "Robots reach 14 % of your speed instead of 10 %."},
	{"id": "rb", "sub": "Speed", "name": "Quick motors II", "group": "Robots", "price": 750, "need": ["ra"], "text": "Robots reach 18 % of your speed."},
	{"id": "rc", "sub": "Speed", "name": "Quick motors III", "group": "Robots", "price": 1520, "need": ["rb"], "text": "Robots reach 25 % of your speed."},
	{"id": "rn", "sub": "Speed", "name": "Night shift", "group": "Robots", "price": 530, "need": ["ra", "il"], "text": "Robots work 50 % faster at night."},
	{"id": "rk", "sub": "Reach", "name": "Climbing feet", "group": "Robots", "price": 410, "need": ["r1"], "text": "Robots also work high up on the walls."},
	{"id": "rh", "sub": "Reach", "name": "Hover module", "group": "Robots", "price": 950, "need": ["rk", "mj"], "text": "Robots also reach the roof."},
	{"id": "ro", "sub": "Orders", "name": "Work order", "group": "Robots", "price": 240, "need": ["r1"], "text": "Mark a spot. Your robots work there first."},
	{"id": "rv", "sub": "Orders", "name": "Foreman", "group": "Robots", "price": 1810, "need": ["rz", "ro"], "text": "Robots start with the parts that others are waiting for."},
	{"id": "sn", "sub": "Pranks", "name": "Sniper rifle", "group": "Fun", "price": 100, "need": [], "text": "Shoots foam balls that shove your teammates around. Nobody gets hurt or loses anything. One shot every 4 seconds."},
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
