class_name Upgrades
extends RefCounted
## Der Upgrade-Baum. Kennungen sind dieselben wie in der Planung, Preise und Wirkungen auf die Größe des Hauses abgestimmt.
## sb (Kurvenblatt) und sd (Diamantblatt) lohnen sich erst am großen Gebäude und in der Testwelt: Am Haus gibt es keine Bögen und nur vier Ecksteine zum Sägen.
## sn (Schubsgewehr) ist nur Spaß und bleibt bei 69, auch am großen Gebäude. "was" ist der Preis bis Version 0.4.0.
## "shared" kauft einer für alle: was auf der Baustelle steht und alles, was mehr Geld bringt. Der Rest gilt nur für den, der es kauft.

## Bereiche der Werkbank in dieser Reihenfolge. "sub" ist die Überschrift innerhalb des Bereichs.
const GROUPS := {
	"Tools": "Better hammers, saws and screwdrivers",
	"Technique": "Work faster with every tool",
	"Pay": "Earn more, for the whole team",
	"Material": "Carry more, walk less",
	"Steel": "Carry and weld steel",
	"Moving": "Get around the site",
	"Insight": "See and hear more, day and night",
	"Robots": "Small helpers that work for you",
	"Fun": "Not useful at all, but good for a laugh",
}

## Hat jeder von Anfang an: Stirnlampe und Walkie-Talkie. Bis Version 0.4.0 kosteten sie so viel.
const BASIC := {"il": 100, "wt": 200}

const LIST: Array[Dictionary] = [
	{"id": "h2", "sub": "Hammer", "name": "Mallet", "group": "Tools", "price": 60, "need": [], "text": "Hammers 70% faster than your first hammer."},
	{"id": "h3", "sub": "Hammer", "name": "Electric hammer", "group": "Tools", "price": 160, "need": ["h2"], "text": "Hammers 65% faster than the Mallet."},
	{"id": "h4", "sub": "Hammer", "name": "Jackhammer", "group": "Tools", "price": 460, "need": ["h3"], "text": "Hammers 61% faster than the Electric hammer."},
	{"id": "ht", "sub": "Hammer", "name": "Sense of rhythm", "group": "Tools", "price": 90, "need": ["h2"], "text": "A well-timed blow counts 75% more instead of 50%."},
	{"id": "hd", "sub": "Hammer", "name": "Double strike", "group": "Tools", "price": 240, "need": ["ht"], "text": "Every fifth well-timed blow in a row hits twice."},
	{"id": "hm", "sub": "Hammer", "name": "Twin piston", "group": "Tools", "price": 270, "need": ["h3"], "text": "Hammers 25% faster."},
	{"id": "hw", "sub": "Hammer", "name": "Shock wave", "group": "Tools", "price": 560, "need": ["h4"], "text": "Every blow also works on other hammer parts nearby, with 20% of its force: the ones right beside it and everything within 1.5 m."},
	{"id": "h5", "sub": "Hammer", "name": "Impulse hammer", "group": "Tools", "price": 900, "need": ["h4"], "text": "Hammers 56% faster than the Jackhammer."},
	{"id": "hk", "sub": "Hammer", "name": "Chain impulse", "group": "Tools", "price": 1370, "need": ["h5"], "text": "Finish a hammer part and the parts next to it are 15% done as well."},
	{"id": "s2", "sub": "Saw", "name": "Japanese saw", "group": "Tools", "price": 60, "need": [], "text": "Saws 54% faster than your first saw."},
	{"id": "s3", "sub": "Saw", "name": "Jigsaw", "group": "Tools", "price": 140, "need": ["s2"], "text": "Saws 50% faster than the Japanese saw."},
	{"id": "s4", "sub": "Saw", "name": "Circular saw", "group": "Tools", "price": 400, "need": ["s3"], "text": "Saws 47% faster than the Jigsaw."},
	{"id": "sl", "sub": "Saw", "name": "Guide rail", "group": "Tools", "price": 80, "need": ["s2"], "text": "You can be twice as far off the line before the saw slows down."},
	{"id": "sp", "sub": "Saw", "name": "Stacked cut", "group": "Tools", "price": 240, "need": ["sl"], "text": "Saw one board and a second one like it nearby is sawn too."},
	{"id": "sb", "sub": "Saw", "name": "Curve blade", "group": "Tools", "price": 270, "need": ["s3"], "text": "Saws curves 40% faster. This house has no curves, the big building will."},
	{"id": "sd", "sub": "Saw", "name": "Diamond blade", "group": "Tools", "price": 560, "need": ["s4"], "text": "Saws stone 2.5 times as fast. Only the corner stones need it here, the station has long slanted cuts."},
	{"id": "s5", "sub": "Saw", "name": "Laser saw", "group": "Tools", "price": 900, "need": ["s4"], "text": "Saws 55% faster than the Circular saw."},
	{"id": "ss", "sub": "Saw", "name": "Beam splitter", "group": "Tools", "price": 1370, "need": ["s5"], "text": "Saw one board and two more like it within 5 m are sawn too."},
	{"id": "d2", "sub": "Screwdriver", "name": "Ratchet", "group": "Tools", "price": 60, "need": [], "text": "Drives screws 54% faster than your first screwdriver."},
	{"id": "d3", "sub": "Screwdriver", "name": "Cordless driver", "group": "Tools", "price": 140, "need": ["d2"], "text": "Drives screws 50% faster than the Ratchet."},
	{"id": "d4", "sub": "Screwdriver", "name": "Impact driver", "group": "Tools", "price": 400, "need": ["d3"], "text": "Drives screws 47% faster than the Cordless driver."},
	{"id": "dg", "sub": "Screwdriver", "name": "Click grip", "group": "Tools", "price": 80, "need": ["d2"], "text": "The golden zone lasts 30% longer, so good timing is easier."},
	{"id": "dz", "sub": "Screwdriver", "name": "Twin bit", "group": "Tools", "price": 240, "need": ["dg"], "text": "Drives two neighbouring screws at the same time."},
	{"id": "da", "sub": "Screwdriver", "name": "Flywheel", "group": "Tools", "price": 270, "need": ["d3"], "text": "The longer you keep screwing, the faster you get: up to 30%."},
	{"id": "ds", "sub": "Screwdriver", "name": "Serial run", "group": "Tools", "price": 560, "need": ["d4"], "text": "Finish a part with a perfect screw, then click another part within 1 m: its first screw is already a third in."},
	{"id": "d5", "sub": "Screwdriver", "name": "Magnet driver", "group": "Tools", "price": 900, "need": ["d4"], "text": "Drives screws 55% faster than the Impact driver."},
	{"id": "dm", "sub": "Screwdriver", "name": "Magnetic field", "group": "Tools", "price": 1370, "need": ["d5"], "text": "Drives all screws of a part at the same time."},
	{"id": "t0", "sub": "All jobs", "name": "Work gloves", "group": "Technique", "price": 50, "need": [], "text": "You work 5% faster with every tool."},
	{"id": "t1", "sub": "All jobs", "name": "Practised grip", "group": "Technique", "price": 140, "need": ["t0"], "text": "You work 15% faster with every tool, instead of 5%."},
	{"id": "t2", "sub": "All jobs", "name": "Muscle memory", "group": "Technique", "price": 360, "need": ["t1"], "text": "You work 30% faster with every tool, instead of 15%."},
	{"id": "t3", "sub": "All jobs", "name": "Master hand", "group": "Technique", "price": 1290, "need": ["t2"], "text": "You work 50% faster with every tool, instead of 30%."},
	{"id": "tb", "sub": "All jobs", "name": "Master builder", "group": "Technique", "price": 2110, "need": ["t3", "h5", "s5", "d5"], "text": "Finish a big part and you work twice as fast for 10 seconds."},
	{"id": "ta", "sub": "Switching tools", "name": "Auto grip", "group": "Technique", "price": 110, "need": [], "text": "Look at a part and the right tool is in your hand."},
	{"id": "tg", "sub": "Switching tools", "name": "Tool belt", "group": "Technique", "price": 60, "need": [], "text": "Switch tools instantly."},
	{"id": "tw", "sub": "Rhythm of work", "name": "Momentum", "group": "Technique", "price": 160, "need": ["t0"], "text": "Keep working without a break and you get faster: up to 25% after a minute."},
	{"id": "tt", "sub": "Rhythm of work", "name": "Team beat", "group": "Technique", "price": 170, "need": ["tw"], "text": "You work 15% faster while somebody else works on the same part. Robots count too."},
	{"id": "tk", "sub": "Rhythm of work", "name": "Coffee pot", "group": "Technique", "price": 100, "need": [], "shared": true, "text": "A coffee table next to the workbench. One cup makes you 20% faster for 3 minutes."},
	{"id": "e1", "sub": "Wage", "name": "Hourly wage I", "group": "Pay", "price": 50, "need": [], "shared": true, "text": "Everybody earns 10% more."},
	{"id": "e2", "sub": "Wage", "name": "Hourly wage II", "group": "Pay", "price": 110, "need": ["e1"], "shared": true, "text": "Everybody earns 25% more, instead of 10%."},
	{"id": "e3", "sub": "Wage", "name": "Hourly wage III", "group": "Pay", "price": 280, "need": ["e2"], "shared": true, "text": "Everybody earns 50% more, instead of 25%."},
	{"id": "e4", "sub": "Wage", "name": "Hourly wage IV", "group": "Pay", "price": 750, "need": ["e3"], "shared": true, "text": "Everybody earns 75% more, instead of 50%."},
	{"id": "e5", "sub": "Wage", "name": "Hourly wage V", "group": "Pay", "price": 1650, "need": ["e4"], "shared": true, "text": "Everybody earns 105% more, instead of 75%."},
	{"id": "eg", "sub": "Wage", "name": "Golden trowel", "group": "Pay", "price": 2500, "need": ["e5"], "shared": true, "text": "Everybody earns another 5% more. You can buy it again and again, but the price goes up by half each time."},
	{"id": "er", "sub": "Wage", "name": "Regular customer", "group": "Pay", "price": 490, "need": ["e3"], "shared": true, "text": "All other upgrades cost everybody 10% less."},
	{"id": "ep", "sub": "Bonuses", "name": "Precision pay", "group": "Pay", "price": 170, "need": ["e1"], "shared": true, "text": "Good timing and careful sawing earn everybody up to 25% more."},
	{"id": "ea", "sub": "Bonuses", "name": "Completion bonus", "group": "Pay", "price": 100, "need": [], "shared": true, "text": "Every part you finish pays 10% extra."},
	{"id": "ew", "sub": "Bonuses", "name": "Variety", "group": "Pay", "price": 110, "need": [], "shared": true, "text": "Whoever switches to a different tool earns 20% more for 20 seconds."},
	{"id": "ej", "sub": "Bonuses", "name": "Section bonus", "group": "Pay", "price": 410, "need": ["ea"], "shared": true, "text": "Finishing a section pays a bonus worth two minutes of work."},
	{"id": "es", "sub": "Visitors", "name": "Donation box", "group": "Pay", "price": 240, "need": ["ea"], "shared": true, "text": "Visitors donate every minute, even while you take a break: 5% of what you usually earn in a minute."},
	{"id": "ef", "sub": "Visitors", "name": "Guided tours", "group": "Pay", "price": 800, "need": ["es"], "shared": true, "text": "Visitors donate twice as much, and you can see them walk around the site."},
	{"id": "va", "sub": "Deliveries", "name": "Delivery pay I", "group": "Pay", "price": 170, "need": ["vg"], "shared": true, "text": "Material handed to a teammate earns 20% more when they use it, instead of 10%."},
	{"id": "vl", "sub": "Deliveries", "name": "Delivery pay II", "group": "Pay", "price": 460, "need": ["va"], "shared": true, "text": "Material handed to a teammate earns 30% more when they use it, instead of 20%."},
	{"id": "v0", "sub": "Bag", "name": "Belt pouch", "group": "Material", "price": 50, "need": [], "text": "Your bag holds 40 pieces instead of 30."},
	{"id": "v1", "sub": "Bag", "name": "Tool vest", "group": "Material", "price": 120, "need": ["v0"], "text": "Your bag holds 50 pieces instead of 40."},
	{"id": "v2", "sub": "Bag", "name": "Carrying frame", "group": "Material", "price": 300, "need": ["v1"], "text": "Your bag holds 65 pieces instead of 50."},
	{"id": "v3", "sub": "Bag", "name": "Cargo pack", "group": "Material", "price": 830, "need": ["v2"], "text": "Your bag holds 85 pieces instead of 65."},
	{"id": "v4", "sub": "Bag", "name": "Hover crate", "group": "Material", "price": 1580, "need": ["v3"], "text": "You carry 110 pieces instead of 85. The crate floats along behind you."},
	{"id": "vz", "sub": "Less waste", "name": "Hardly any offcuts", "group": "Material", "price": 150, "need": ["v0"], "text": "Stone, wood and screws last 20% longer."},
	{"id": "vg", "sub": "Sharing", "name": "Throwing", "group": "Material", "price": 70, "need": [], "text": "Throw material to teammates up to 15 m away. Look at them and hold the right mouse button."},
	{"id": "vk", "sub": "Crates", "name": "Material crate", "group": "Material", "price": 120, "need": [], "shared": true, "text": "A crate for 60 pieces to set down where you work. Everybody can take from it. Press {carry} to carry it, and fill it right at the supply piles."},
	{"id": "vb", "sub": "Crates", "name": "Large crates", "group": "Material", "price": 310, "need": ["vk"], "shared": true, "text": "Three crates instead of one, and each holds 100 pieces instead of 60."},
	{"id": "vh", "sub": "Crates", "name": "Crate hoist", "group": "Material", "price": 510, "need": ["vb", "ma"], "shared": true, "text": "Crates set down at the foot of the scaffold ride up on their own."},
	{"id": "vd", "sub": "Drones", "name": "Delivery drone", "group": "Material", "price": 720, "need": ["vk", "r1"], "text": "Call it and it brings a load for the tool in your hand, to you or to the teammate you look at."},
	{"id": "vx", "sub": "Drones", "name": "Drone swarm", "group": "Material", "price": 1440, "need": ["vd", "vb"], "shared": true, "text": "Drones add 10 pieces to every crate each minute, mostly of what is running low. Look at a crate and press {drone} to leave it out."},
	{"id": "wn", "sub": "Welding", "name": "Steady hand", "group": "Steel", "price": 90, "need": [], "text": "You can be twice as far off the seam and still get the bonus for steady welding."},
	{"id": "w4", "sub": "Welding", "name": "Shielding gas set", "group": "Steel", "price": 220, "need": [], "text": "Welds 50% faster than the simple welding set."},
	{"id": "w5", "sub": "Welding", "name": "Laser welding set", "group": "Steel", "price": 480, "need": ["w4"], "text": "Welds 53% faster than the Shielding gas set."},
	{"id": "wp", "sub": "Welding", "name": "Spot welding", "group": "Steel", "price": 300, "need": ["w4"], "text": "A single click finishes a short seam, like those at the ends of beams."},
	{"id": "wd", "sub": "Welding", "name": "Double seam", "group": "Steel", "price": 650, "need": ["w5"], "text": "Weld one side and the seam on the opposite side is welded along with it."},
	{"id": "wm", "sub": "Carrying", "name": "Magnet grips", "group": "Steel", "price": 120, "need": [], "text": "You walk at normal speed while carrying steel."},
	{"id": "wx", "sub": "Carrying", "name": "Exoskeleton", "group": "Steel", "price": 450, "need": ["wm"], "text": "Carry two beams or two plates at once."},
	{"id": "wl", "sub": "Carrying", "name": "Steel cart", "group": "Steel", "price": 240, "need": ["wm"], "shared": true, "text": "A cart for six beams or plates. Press {carry} to push it and load it at the steel rack with the left mouse button. Everybody can load and unload it."},
	{"id": "wk", "sub": "Crane", "name": "Crane", "group": "Steel", "price": 600, "need": [], "shared": true, "text": "Mark a spot and the crane brings a steel beam there every 20 seconds, as long as one can be fitted nearby. If it waits, the spot says why. Mark it again to remove the spot."},
	{"id": "wg", "sub": "Crane", "name": "Vacuum lifter", "group": "Steel", "price": 500, "need": ["wk"], "shared": true, "text": "The crane also brings steel plates and glass panes."},
	{"id": "wc", "sub": "Crane", "name": "Fast crane", "group": "Steel", "price": 750, "need": ["wk"], "shared": true, "text": "The crane delivers every 12 seconds instead of every 20."},
	{"id": "m0", "sub": "Walking", "name": "Work shoes", "group": "Moving", "price": 30, "need": [], "text": "Walk 10% faster."},
	{"id": "m1", "sub": "Walking", "name": "Sprint", "group": "Moving", "price": 100, "need": ["m0"], "text": "Hold {sprint} to run 50% faster than you walk."},
	{"id": "mk", "sub": "Climbing", "name": "Climbing gloves", "group": "Moving", "price": 100, "need": [], "text": "You pull yourself up twice as fast and reach edges half a metre higher."},
	{"id": "ms", "sub": "Climbing", "name": "Grappling hook", "group": "Moving", "price": 270, "need": ["mk"], "text": "Pulls you to any firm spot within 20 m."},
	{"id": "ma", "sub": "Lifts and ropes", "name": "Goods lift", "group": "Moving", "price": 240, "need": [], "shared": true, "text": "A lift at each scaffold takes you up without stairs."},
	{"id": "mz", "sub": "Lifts and ropes", "name": "Zip line", "group": "Moving", "price": 410, "need": ["ms"], "shared": true, "text": "A rope between two points of your choice. Everybody can ride it."},
	{"id": "mr", "sub": "Lifts and ropes", "name": "Recall button", "group": "Moving", "price": 340, "need": ["ma"], "text": "Takes you to the workbench and back again, once every 10 minutes."},
	{"id": "mj", "sub": "Jetpack", "name": "Jetpack", "group": "Moving", "price": 410, "need": [], "text": "Hold {jump} in the air: short bursts, about one storey high."},
	{"id": "mt", "sub": "Jetpack", "name": "Large tank", "group": "Moving", "price": 560, "need": ["mj"], "text": "The jetpack flies twice as long."},
	{"id": "mh", "sub": "Jetpack", "name": "Hover jets", "group": "Moving", "price": 1050, "need": ["mt"], "text": "Let go of {jump} and you stay in the air, with both hands free to work. {down} brings you down."},
	{"id": "mn", "sub": "Jetpack", "name": "Afterburner", "group": "Moving", "price": 800, "need": ["mj"], "text": "{sprint} in the air: a fast push forward."},
	{"id": "mu", "sub": "Jetpack", "name": "Endless flight", "group": "Moving", "price": 1960, "need": ["mh"], "text": "The jetpack never runs out."},
	{"id": "ik", "sub": "Finding work", "name": "Blueprint map", "group": "Insight", "price": 80, "need": [], "shared": true, "text": "Press {map}: roll out a blueprint on the ground. It shows what is finished in every section, and everyone nearby can read it."},
	{"id": "is", "sub": "Finding work", "name": "Scanner", "group": "Insight", "price": 60, "need": [], "text": "Press {scan}: spots where your current tool is needed light up within 10 m, even through walls."},
	{"id": "ig", "sub": "Finding work", "name": "Far sight", "group": "Insight", "price": 190, "need": ["is"], "text": "The scanner reaches 30 m instead of 10."},
	{"id": "iw", "sub": "Finding work", "name": "Signpost", "group": "Insight", "price": 330, "need": ["ig"], "text": "The scanner also lays a trail of light to the next part for your tool."},
	{"id": "ir", "sub": "Finding work", "name": "Parts list", "group": "Insight", "price": 120, "need": ["is"], "text": "Shows how many parts of this section are left for each tool."},
	{"id": "ib", "sub": "Light", "name": "Wide beam", "group": "Insight", "price": 170, "need": [], "text": "The headlamp shines twice as wide and reaches further."},
	{"id": "ia", "sub": "Light", "name": "Work lamps", "group": "Insight", "price": 270, "need": [], "shared": true, "text": "Three lamps to set down. They come on by themselves at night, for everybody."},
	{"id": "im", "sub": "Light", "name": "Floodlight mast", "group": "Insight", "price": 560, "need": ["ia"], "shared": true, "text": "Lights up a whole side of the site at night."},
	{"id": "if", "sub": "Holograms", "name": "Colour filter", "group": "Insight", "price": 140, "need": ["is"], "text": "Shows only the holograms that fit the tool in your hand."},
	{"id": "iv", "sub": "Holograms", "name": "Preview", "group": "Insight", "price": 450, "need": ["ir"], "text": "Shows this section as it will look when it is finished."},
	{"id": "vm", "sub": "Team", "name": "Material radio", "group": "Insight", "price": 160, "need": ["vg"], "text": "See what your teammates carry and what they are running out of."},
	{"id": "r1", "sub": "Crew", "name": "Hammer robot", "group": "Robots", "price": 190, "need": [], "text": "Hammers on its own and fetches its own stone. Works at 10% of your speed."},
	{"id": "rs", "sub": "Crew", "name": "Saw robot", "group": "Robots", "price": 280, "need": ["r1"], "text": "Saws on its own and fetches its own wood. Works at 10% of your speed."},
	{"id": "rd", "sub": "Crew", "name": "Screw robot", "group": "Robots", "price": 280, "need": ["rs"], "text": "Drives screws on its own and fetches its own screws. Works at 10% of your speed."},
	{"id": "wr", "sub": "Crew", "name": "Welding robot", "group": "Robots", "price": 420, "need": ["wn", "rd"], "text": "Welds steel parts that are in place on its own, at any height. Works at 10% of your speed."},
	{"id": "rz", "sub": "Crew", "name": "Second crew", "group": "Robots", "price": 1220, "need": ["rd"], "text": "One more robot for each job."},
	{"id": "ra", "sub": "Speed", "name": "Quick motors I", "group": "Robots", "price": 330, "need": ["r1"], "text": "Your robots work at 14% of your speed instead of 10%."},
	{"id": "rb", "sub": "Speed", "name": "Quick motors II", "group": "Robots", "price": 750, "need": ["ra"], "text": "Your robots work at 18% of your speed instead of 14%."},
	{"id": "rc", "sub": "Speed", "name": "Quick motors III", "group": "Robots", "price": 1520, "need": ["rb"], "text": "Your robots work at 25% of your speed instead of 18%."},
	{"id": "rn", "sub": "Speed", "name": "Night shift", "group": "Robots", "price": 530, "need": ["ra"], "text": "Your robots work 50% faster at night."},
	{"id": "rk", "sub": "Reach", "name": "Climbing feet", "group": "Robots", "price": 410, "need": ["r1"], "text": "Robots also work high up on the walls."},
	{"id": "rh", "sub": "Reach", "name": "Hover module", "group": "Robots", "price": 950, "need": ["rk", "mj"], "text": "Robots also reach the roof."},
	{"id": "ro", "sub": "Orders", "name": "Work order", "group": "Robots", "price": 240, "need": ["r1"], "text": "Mark a spot and your robots work there first."},
	{"id": "rv", "sub": "Orders", "name": "Foreman", "group": "Robots", "price": 1810, "need": ["rz", "ro"], "text": "Your robots start with the parts that others are waiting for."},
	{"id": "sn", "sub": "Pranks", "name": "Sniper rifle", "group": "Fun", "price": 69, "was": 100, "need": [], "shared": true, "text": "Shoots foam balls that shove your teammates around. Nobody gets hurt or loses anything. One shot every 4 seconds."},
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
