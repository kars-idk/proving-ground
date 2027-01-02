class_name WeaponData


const WEAPONS: Array = [
	{
		"name": "HK416", "kind": "14.5 in quad rail", "caliber": "5.56x45", "sound": "hk416",
		"rpm": 850, "velocity": 880.0, "bc": 0.151, "moa": 1.7, "damage": 43.0,
		"climb": 0.42, "side": 0.19, "drift": 0.062, "kick": 0.017, "flip": 1.3,
		"ergonomics": 58, "weight": 3.5, "reload": 2.35, "reload_empty": 3.05,
		"handguard_end": -0.362, "barrel_end": -0.47, "furniture": "33342f", "quad_rail": true,
	},
	{
		"name": "VK-4 Kestrel", "kind": "14.5 in carbine", "caliber": "5.6 mm", "sound": "kestrel",
		"rpm": 780, "velocity": 880.0, "bc": 0.15, "moa": 1.8, "damage": 42.0,
		"climb": 0.4, "side": 0.17, "drift": 0.055, "kick": 0.016, "flip": 1.2,
		"ergonomics": 62, "weight": 3.0, "reload": 2.35, "reload_empty": 3.05,
		"handguard_end": -0.352, "barrel_end": -0.475, "furniture": "33342f",
	},
	{
		"name": "VK-10 Shrike", "kind": "10.3 in short carbine", "caliber": "5.6 mm", "sound": "shrike",
		"rpm": 860, "velocity": 790.0, "bc": 0.15, "moa": 2.6, "damage": 40.0,
		"climb": 0.47, "side": 0.23, "drift": -0.05, "kick": 0.018, "flip": 1.45,
		"ergonomics": 74, "weight": 2.6, "reload": 2.25, "reload_empty": 2.9,
		"handguard_end": -0.292, "barrel_end": -0.372, "furniture": "8c7656",
	},
	{
		"name": "VK-8 Osprey", "kind": "heavy-calibre carbine", "caliber": "7.6 mm short", "sound": "osprey",
		"rpm": 700, "velocity": 680.0, "bc": 0.138, "moa": 2.4, "damage": 55.0,
		"climb": 0.56, "side": 0.25, "drift": 0.075, "kick": 0.022, "flip": 1.65,
		"ergonomics": 60, "weight": 3.1, "reload": 2.4, "reload_empty": 3.1,
		"handguard_end": -0.322, "barrel_end": -0.418, "furniture": "4b4f36",
	},
	{
		# a finished build by a friend of the player: its attachments come with it
		"name": "416 A5", "kind": "SpacetrekPMC build by SPMK2", "caliber": "5.56x45", "sound": "hk416",
		"rpm": 850, "velocity": 880.0, "bc": 0.151, "moa": 1.7, "damage": 43.0,
		"climb": 0.42, "side": 0.19, "drift": 0.062, "kick": 0.017, "flip": 1.3,
		"ergonomics": 58, "weight": 3.5, "reload": 2.35, "reload_empty": 3.05,
		"model": "friend_416",
		# per slot: [as built, taken off]. Its own parts can be removed, not swapped.
		"build": { "optic": [3, 0, 5], "muzzle": [2, 0], "grip": [1, 0], "stock": [0, 1], "magazine": [0], "laser": [0] },
		"labels": { "optic": ["ACOG 4x", "Removed: iron sights", "Reflex (4 reticles)"], "muzzle": ["Suppressor", "Removed: flash hider"],
				"grip": ["B-25 tilted grip", "Removed"], "stock": ["Fitted", "Removed"],
				"magazine": ["30-round"], "laser": ["No laser"] },
	},
	]

const OPTICS: Array = ["Iron sights", "Kiki red dot", "Holographic", "4x prism", "1-6x variable", "Reflex (4 reticles)",
		"2x prism", "3.5x prism", "1-4x variable", "1-4-8x variable", "3-9x scope", "3-12x scope", "5-25x long range",
		"7-35x long range", "1x / 3x hybrid holo", "Thermal 1.75-7x"]
const MUZZLES: Array = ["Flash hider", "Compensator", "Suppressor"]
const GRIPS: Array = ["No foregrip", "Vertical grip", "Angled grip"]
const STOCKS: Array = ["Standard stock", "Heavy stock", "Light stock"]
const MAGAZINES: Array = ["30-round", "40-round", "60-round drum", "30-round see-through"]
const LASERS: Array = ["No laser", "Laser module"]
const CAPACITY: Array = [30, 40, 60, 30]

const SLOTS: Array = ["weapon", "optic", "muzzle", "grip", "stock", "magazine", "laser"]
const SLOT_TITLES: Dictionary = { "weapon": "Rifle", "optic": "Sight", "muzzle": "Muzzle", "grip": "Foregrip",
		"stock": "Stock", "magazine": "Magazine", "laser": "Laser" }

const IRONS: = 0
const RED_DOT: = 1
const HOLO: = 2
const PRISM: = 3
const VARIABLE: = 4
const REFLEX: = 5
const SUPPRESSOR: = 2

# sights you look through with their own picture: zoom steps, reticle (see shaders/scope.gdshader),
# model family and size
const SCOPES: Dictionary = {
	3: { "zooms": [4.0], "reticle": 2, "body": "prism", "size": 1.0 },
	4: { "zooms": [1.0, 6.0], "reticle": 3, "body": "tube", "size": 1.0, "start": 1 },
	6: { "zooms": [2.0], "reticle": 4, "body": "prism", "size": 0.88 },
	7: { "zooms": [3.5], "reticle": 5, "body": "prism", "size": 1.08 },
	8: { "zooms": [1.0, 4.0], "reticle": 4, "body": "tube", "size": 0.93, "start": 1 },
	9: { "zooms": [1.0, 4.0, 8.0], "reticle": 8, "body": "tube", "size": 1.02, "start": 1 },
	10: { "zooms": [3.0, 6.0, 9.0], "reticle": 6, "body": "tube", "size": 1.06 },
	11: { "zooms": [3.0, 6.0, 12.0], "reticle": 8, "body": "tube", "size": 1.12 },
	12: { "zooms": [5.0, 12.0, 25.0], "reticle": 6, "body": "tube", "size": 1.2 },
	13: { "zooms": [7.0, 16.0, 35.0], "reticle": 6, "body": "tube", "size": 1.26 },
	14: { "zooms": [1.0, 3.0], "reticle": 5, "body": "hybrid", "size": 1.0, "start": 1 },
	15: { "zooms": [1.75, 3.5, 7.0], "reticle": 7, "body": "thermal", "size": 1.0 },
	}
const THERMAL: = 15
const CLEAR_MAG: = 3


static func options(slot: String) -> Array:
	match slot:
		"optic":
			return OPTICS
		"muzzle":
			return MUZZLES
		"grip":
			return GRIPS
		"stock":
			return STOCKS
		"magazine":
			return MAGAZINES
		"laser":
			return LASERS
		_:
			return WEAPONS.map(func(w): return w["name"])


static func count(slot: String) -> int:
	return options(slot).size()


static func label(slot: String, index: int) -> String:
	return options(slot)[index]


# loadout["parts"]: which of a finished build's own parts have been taken off
const PART_BITS: Dictionary = { "optic": 1, "muzzle": 2, "grip": 4, "stock": 8 }
const REFLEX_SWAP: = 16   # the build's scope swapped for the reflex sight


static func clean(loadout: Dictionary) -> Dictionary:
	var out: = { }
	for slot in SLOTS:
		out[slot] = clampi(int(loadout.get(slot, 0)), 0, count(slot) - 1)
	out["parts"] = clampi(int(loadout.get("parts", 0)), 0, 31)
	return out


static func is_build(loadout: Dictionary) -> bool:
	return WEAPONS[clean(loadout)["weapon"]].has("build")


static func removed(loadout: Dictionary, slot: String) -> bool:
	return int(loadout.get("parts", 0)) & int(PART_BITS.get(slot, 0)) != 0


# which of a build's choices for this slot is on: as built, taken off, or swapped
static func _choice(loadout: Dictionary, slot: String, total: int) -> int:
	if total > 1 and removed(loadout, slot):
		return 1
	if total > 2 and slot == "optic" and int(loadout.get("parts", 0)) & REFLEX_SWAP:
		# swapped for another sight: the choice is kept in the loadout
		return 2
	return 0


# what is actually on the rifle: a finished build has its own parts, each on or off
static func fitted(loadout: Dictionary) -> Dictionary:
	var out: = clean(loadout)
	var build: Dictionary = WEAPONS[out["weapon"]].get("build", { })
	for slot in build:
		var choice: int = _choice(out, slot, build[slot].size())
		if slot == "optic" and choice == 2:
			out[slot] = swapped_sight(loadout)
		else:
			out[slot] = build[slot][choice]
	return out


static func swapped_sight(loadout: Dictionary) -> int:
	var picked: int = clampi(int(loadout.get("optic", REFLEX)), 0, OPTICS.size() - 1)
	return REFLEX if picked == IRONS else picked


# the words the menu shows for one slot
static func shown(loadout: Dictionary, slot: String) -> String:
	var l: = clean(loadout)
	var weapon: Dictionary = WEAPONS[l["weapon"]]
	if slot != "weapon" and weapon.has("labels"):
		var words: Array = weapon["labels"][slot]
		var choice: int = _choice(l, slot, words.size())
		if slot == "optic" and choice == 2:
			return OPTICS[swapped_sight(loadout)]
		return words[choice]
	return label(slot, l[slot])


static func stats(loadout: Dictionary) -> Dictionary:
	var l: = fitted(loadout)
	var s: Dictionary = WEAPONS[l["weapon"]].duplicate()
	var muzzle: int = l["muzzle"]
	var grip: int = l["grip"]
	var stock: int = l["stock"]
	var optic: int = l["optic"]
	var mag: int = l["magazine"]
	var laser: int = l["laser"]
	if s.has("build") and stock == 1:  # no stock at all: nothing to brace against
		s["climb"] *= 1.18
		s["kick"] *= 1.3
		s["flip"] *= 1.18
		s["ergonomics"] += 12
		s["weight"] -= 0.35
		stock = 0
	s["climb"] *= [1.0, 0.87, 0.84][muzzle] * [1.0, 0.93, 0.96][grip] * [1.0, 0.91, 1.07][stock] * [1.0, 0.98, 0.95, 1.0][mag]
	s["side"] *= [1.0, 0.9, 0.88][muzzle] * [1.0, 0.84, 0.95][grip]
	s["drift"] *= [1.0, 0.6, 0.8][muzzle]
	s["kick"] *= [1.0, 0.95, 0.85][muzzle] * [1.0, 0.82, 1.15][stock]
	s["flip"] *= [1.0, 0.8, 0.82][muzzle] * [1.0, 0.9, 1.08][stock]
	var ergo: int = s["ergonomics"] + [0, -1, -2, -6, -9, -1, -3, -5, -7, -10, -11, -12, -15, -17, -8, -10][optic] + [0, -2, -11][muzzle] + [0, 3, 10][grip] + [0, -6, 9][stock] + [0, -3, -13, 0][mag] - laser

	s["ergonomics"] = clampi(ergo, 10, 95)
	s["weight"] += [0.0, 0.12, 0.35, 0.45, 0.65, 0.12, 0.3, 0.42, 0.55, 0.68, 0.72, 0.8, 0.95, 1.05, 0.62, 0.75][optic] + [0.0, 0.05, 0.5][muzzle] + [0.0, 0.12, 0.08][grip] + [0.0, 0.3, -0.15][stock] + [0.0, 0.14, 0.75, 0.0][mag] + 0.12 * laser

	s["ads_time"] = 0.4 - s["ergonomics"] * 0.0026
	s["suppressed"] = muzzle == SUPPRESSOR
	if muzzle == SUPPRESSOR:
		s["velocity"] *= 1.012
	s["optic"] = optic
	s["grip_fitted"] = grip
	s["stock_fitted"] = l["stock"]
	s["mag"] = CAPACITY[mag]
	s["reload"] *= [1.0, 1.05, 1.22, 1.0][mag]
	s["reload_empty"] *= [1.0, 1.04, 1.18, 1.0][mag]
	s["laser"] = laser == 1
	return s
