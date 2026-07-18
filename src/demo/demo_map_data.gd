extends RefCounted
## Map definition — the data FED INTO the map view (demo_map.gd today; a generic
## map.gd later). The view renders whatever build() returns: positions, edges and
## encounters are DATA, not hardcoded in the view.
##
## Node: { id:int, type:String (display category), pos:Vector2, encounters:Array }
## Encounter table: Array of { weight:float, enc:Dictionary }. The view rolls one
## on arrival — TODAY every table is a single 100%-weight entry, but the shape is
## ready for weighted odds (just add more entries).
##
## An encounter `enc` is a Dictionary tagged by `kind`:
##   { kind="combat", battle=<CombatManager.test_mode String> }
##   { kind="rest",   text=<String> }
##   { kind="event",  text=<String> }
##   { kind="boss",   text=<String> }   # stub: shows text; future: a boss battle
##   { kind="start",  text=<String> }

# ── Encounter + table constructors ────────────────────────────────────────────
static func always(enc: Dictionary) -> Array:
	return [{ weight = 100.0, enc = enc }]

static func combat(battle := "") -> Dictionary:
	return { kind = "combat", battle = battle }

static func rest(text: String) -> Dictionary:
	return { kind = "rest", text = text }

static func event(text: String) -> Dictionary:
	return { kind = "event", text = text }

static func boss(text: String) -> Dictionary:
	return { kind = "boss", text = text }

static func start(text: String) -> Dictionary:
	return { kind = "start", text = text }

static func node_def(id: int, type: String, pos: Vector2, encounters: Array) -> Dictionary:
	return { id = id, type = type, pos = pos, encounters = encounters }

# ── The map ───────────────────────────────────────────────────────────────────
## Full map definition consumed by the view. Swap this out (or generate it) to
## change the map without touching rendering/interaction logic.
static func build() -> Dictionary:
	return {
		start = 10,
		# rest node -> the previous rest (or start) it can tunnel back to
		rest_prev = { 5: 10, 0: 5 },
		nodes = [
			node_def(0,  "rest",   Vector2(720, 190), always(rest("Moonlight pools through the window. A safe place to rest and mend."))),
			node_def(1,  "combat", Vector2(600, 300), always(combat())),
			node_def(2,  "combat", Vector2(840, 300), always(combat())),
			node_def(3,  "combat", Vector2(600, 410), always(combat())),
			node_def(4,  "combat", Vector2(840, 410), always(combat())),
			node_def(5,  "rest",   Vector2(720, 520), always(rest("The hollow under the coffee table — quiet and defensible. Rest here."))),
			node_def(6,  "combat", Vector2(600, 630), always(combat())),
			node_def(7,  "combat", Vector2(840, 630), always(combat())),
			node_def(8,  "combat", Vector2(600, 730), always(combat())),
			node_def(9,  "combat", Vector2(840, 730), always(combat())),
			node_def(10, "start",  Vector2(720, 830), always(start("The party slips out of the burrow. The dark house yawns huge around you."))),
			node_def(11, "boss",   Vector2(720, 90),  always(boss("The Vacuum Overlord looms at the top of the stairs, cord coiled to strike. (BOSS)"))),
		],
		edges = [
			Vector2i(11, 0),
			Vector2i(0, 1), Vector2i(0, 2),
			Vector2i(1, 3), Vector2i(2, 4),
			Vector2i(3, 5), Vector2i(4, 5),
			Vector2i(5, 6), Vector2i(5, 7),
			Vector2i(6, 8), Vector2i(7, 9),
			Vector2i(8, 10), Vector2i(9, 10),
		],
	}
