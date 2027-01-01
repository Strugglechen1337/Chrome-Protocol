class_name Profile
## Dauerhafter Fortschritt des Spielers: XP und Stufe, Waffenschmiede und Sticker der eigenen Figur.

const FILE := "user://profil.cfg"
const MAX_STICKERS := 8
const EFFECTS := [{"name": "Standard", "level": 1}, {"name": "Ionenblitz", "level": 5}, {"name": "Goldsplitter", "level": 10}, {"name": "Kronenregen", "level": 1, "stars": 8}]

## Lacke für alle Metallteile. pattern: 0 einfarbig, 1 Tarn, 2 Tiger, 3 Waben, 4 Digital, 5 Leiterbahnen, 6 Verlauf
const PAINTS: Array[Dictionary] = [
	{"name": "Werk", "level": 1, "a": Color.WHITE, "b": Color.WHITE, "pattern": 0, "gloss": 0.0},
	{"name": "Nachtblau", "level": 2, "a": Color("1d3f78"), "b": Color("1d3f78"), "pattern": 0, "gloss": 0.35},
	{"name": "Wüste", "level": 3, "a": Color("a88654"), "b": Color("6b5335"), "pattern": 1, "gloss": 0.0},
	{"name": "Signalrot", "level": 4, "a": Color("b3161c"), "b": Color("b3161c"), "pattern": 0, "gloss": 0.5},
	{"name": "Waldtarn", "level": 5, "a": Color("3d5230"), "b": Color("1c2418"), "pattern": 1, "gloss": 0.0},
	{"name": "Stadt-Digital", "level": 6, "a": Color("8d96a3"), "b": Color("2b323d"), "pattern": 4, "gloss": 0.1},
	{"name": "Schneeweiß", "level": 7, "a": Color("dfe6ee"), "b": Color("dfe6ee"), "pattern": 0, "gloss": 0.4},
	{"name": "Neontiger", "level": 8, "a": Color("ff7a14"), "b": Color("120f14"), "pattern": 2, "gloss": 0.35},
	{"name": "Magenta-Waben", "level": 10, "a": Color("2a1030"), "b": Color("ff2a85"), "pattern": 3, "gloss": 0.5},
	{"name": "Violett-Digital", "level": 12, "a": Color("7b3dff"), "b": Color("1a1038"), "pattern": 4, "gloss": 0.3},
	{"name": "Schaltkreis", "level": 14, "a": Color("0c1a1c"), "b": Color("1de9c4"), "pattern": 5, "gloss": 0.4},
	{"name": "Sonnenuntergang", "level": 16, "a": Color("5b1fd6"), "b": Color("ff5a2c"), "pattern": 6, "gloss": 0.6},
	{"name": "Eistiger", "level": 18, "a": Color("bff2ff"), "b": Color("14527a"), "pattern": 2, "gloss": 0.55},
	{"name": "Gold", "level": 20, "a": Color("ffb52e"), "b": Color("ffb52e"), "pattern": 0, "gloss": 1.0},
	{"name": "Meisterchrom", "level": 1, "mastery": 100, "a": Color("cbd9ee"), "b": Color("4d81a8"), "pattern": 5, "gloss": 1.0},
	{"name": "Ligagold", "level": 1, "stars": 18, "a": Color("17130f"), "b": Color("ffb02e"), "pattern": 3, "gloss": 0.9},
]
const GLOWS: Array[Dictionary] = [
	{"name": "Werk", "level": 1, "color": Color.WHITE},
	{"name": "Cyan", "level": 2, "color": Color("19e6ff")},
	{"name": "Magenta", "level": 3, "color": Color("ff2a85")},
	{"name": "Giftgrün", "level": 5, "color": Color("4dff3d")},
	{"name": "Bernstein", "level": 7, "color": Color("ffae1a")},
	{"name": "Blutrot", "level": 9, "color": Color("ff1e1e")},
	{"name": "Ultraviolett", "level": 11, "color": Color("8a4dff")},
	{"name": "Weißglut", "level": 13, "color": Color("fff3dc")},
]
## Module tauschen immer einen Vorteil gegen einen Nachteil, damit Stufen kein Match entscheiden.
const MODS: Array[Dictionary] = [
	{"name": "Standard", "level": 1, "text": "Unverändert", "f": {}},
	{"name": "Präzisionslauf", "level": 2, "text": "40 % weniger Streuung, etwas langsamer", "f": {"spread": 0.6, "ads_spread": 0.6, "range": 1.2, "fire_rate": 1.08}},
	{"name": "Großes Magazin", "level": 4, "text": "35 % mehr Schuss, lädt langsamer", "f": {"mag": 1.35, "reload": 1.22}},
	{"name": "Schnelllader", "level": 6, "text": "30 % schneller laden, kleineres Magazin", "f": {"reload": 0.7, "mag": 0.8}},
	{"name": "Rückstoßdämpfer", "level": 8, "text": "Halber Rückstoß, etwas weniger Schaden", "f": {"recoil": 0.5, "climb": 0.5, "damage": 0.95}},
	{"name": "Überladung", "level": 11, "text": "10 % mehr Schaden, mehr Streuung und Rückstoß", "f": {"damage": 1.1, "spread": 1.35, "ads_spread": 1.35, "recoil": 1.35, "climb": 1.35}},
]
## Visiere sind von Anfang an frei. fov: Blickwinkel beim Zielen
const SIGHTS: Array[Dictionary] = [
	{"id": "kimme", "name": "Kimme & Korn", "text": "Freie Sicht, wenig Vergrößerung", "fov": 58.0},
	{"id": "mini", "name": "Mini-Visier", "text": "Klein und schnell, mit Leuchtpunkt", "fov": 54.0},
	{"id": "holo", "name": "Holo-Visier", "text": "Großes Fenster, holt Gegner näher heran", "fov": 47.0},
]
## Waffen mit wechselbarem Visier und was sie ab Werk tragen
const SIGHT_OF := {"smg": 0, "shotgun": 0, "rifle": 2, "plasma": 1, "revolver": 0, "mg": 2, "rocket": 2}
const STICKERS: Array[Dictionary] = [
	{"id": "blitz", "name": "Blitz", "level": 1}, {"id": "smiley", "name": "Smiley", "level": 1},
	{"id": "stern", "name": "Stern", "level": 1}, {"id": "herz", "name": "Herz", "level": 1},
	{"id": "eins", "name": "Nummer 1", "level": 2}, {"id": "warnung", "name": "Achtung", "level": 2},
	{"id": "katze", "name": "Katze", "level": 3}, {"id": "rakete", "name": "Rakete", "level": 3},
	{"id": "totenkopf", "name": "Totenkopf", "level": 4}, {"id": "flamme", "name": "Flamme", "level": 5},
	{"id": "strahlung", "name": "Strahlung", "level": 6}, {"id": "auge", "name": "Auge", "level": 7},
	{"id": "krone", "name": "Krone", "level": 9}, {"id": "gg", "name": "GG", "level": 10},
	{"id": "ziel", "name": "Fadenkreuz", "level": 12}, {"id": "chip", "name": "Chip", "level": 14},
]

## Tagesaufgaben: Jeden Tag kommen drei davon dran. best = es zählt der beste Wert eines Matches, nicht die Summe
const TASKS: Array[Dictionary] = [
	{"id": "kills", "text": "%d Eliminierungen", "n": 15, "xp": 400},
	{"id": "heads", "text": "%d Kopftreffer-Kills", "n": 5, "xp": 400},
	{"id": "matches", "text": "%d Matches beenden", "n": 3, "xp": 350},
	{"id": "wins", "text": "%d Siege", "n": 2, "xp": 500},
	{"id": "best", "text": "%d Abschüsse in Folge", "n": 5, "xp": 500, "best": true},
	{"id": "granate", "text": "%d Abschüsse mit Granaten", "n": 3, "xp": 400},
	{"id": "nahkampf", "text": "%d Abschüsse im Nahkampf", "n": 3, "xp": 400},
	{"id": "revolver", "text": "%d Abschüsse mit dem Revolver", "n": 5, "xp": 400},
	{"id": "mg", "text": "%d Abschüsse mit dem Maschinengewehr", "n": 6, "xp": 400},
	{"id": "shotgun", "text": "%d Abschüsse mit der Schrotflinte", "n": 5, "xp": 400},
	{"id": "sniper", "text": "%d Abschüsse mit dem Scharfschützengewehr", "n": 4, "xp": 450},
	{"id": "zones", "text": "%d Zonen in Domination erobern", "n": 5, "xp": 450},
	{"id": "stars", "text": "%d neuer Stern in der Straßenliga", "n": 1, "xp": 500},
]
const TASKS_A_DAY := 3

static var prestige := 0
static var unlock_floor := 1
static var effect := 0
static var nade := 0
static var implant := 0
static var trained := false  # Grundkurs bestanden
static var league := {}  # Auftrag -> geholte Sterne als Bits (1 Sieg, 2 und 4 Zusatzziele)
static var mastery := {}
static var challenges := {}
static var stats := {"matches": 0, "wins": 0, "kills": 0, "deaths": 0, "heads": 0, "shots": 0, "hit_shots": 0, "best_wave": 0}
static var xp := 0
static var loadout := {}  # Waffen-ID -> {"paint", "glow", "mod"}
static var stickers: Array = []  # [Motiv, Knochen, Position, Drehung (Quaternion), Größe]
static var file := FILE


static func load_all() -> void:
	var c := ConfigFile.new()
	if c.load(file) != OK:
		return
	xp = maxi(0, int(c.get_value("profil", "xp", 0)))
	prestige = maxi(0, int(c.get_value("profil", "prestige", 0)))
	unlock_floor = clampi(int(c.get_value("profil", "freigabe_stufe", 1)), 1, 99)
	effect = clampi(int(c.get_value("profil", "effekt", 0)), 0, EFFECTS.size() - 1)
	nade = clampi(int(c.get_value("profil", "granate", 0)), 0, Data.NADES.size() - 1)
	implant = clampi(int(c.get_value("profil", "implantat", 0)), 0, Data.IMPLANTS.size() - 1)
	trained = bool(c.get_value("profil", "grundkurs", false))
	var saved_league: Variant = c.get_value("profil", "liga", {})
	league = {}
	if saved_league is Dictionary:
		for job in League.CONTRACTS:
			league[job.id] = _int(saved_league.get(job.id, 0)) & 7
	if not owned(EFFECTS[effect]):
		effect = 0
	var saved_mastery: Variant = c.get_value("profil", "waffen_kills", {})
	mastery = {}
	if saved_mastery is Dictionary:
		for w in Data.WEAPONS:
			mastery[w.id] = maxi(0, _int(saved_mastery.get(w.id, 0)))
	var saved_challenges: Variant = c.get_value("profil", "aufgaben", {})
	challenges = saved_challenges if saved_challenges is Dictionary else {}
	var saved_stats: Variant = c.get_value("profil", "statistik", {})
	for key in stats:
		stats[key] = maxi(0, int(saved_stats.get(key, 0))) if saved_stats is Dictionary else 0
	loadout = clean_loadout(c.get_value("profil", "waffen", {}))
	stickers = clean_stickers(c.get_value("profil", "sticker", []))


static func save_all() -> void:
	var c := ConfigFile.new()
	c.set_value("profil", "xp", xp)
	c.set_value("profil", "prestige", prestige)
	c.set_value("profil", "freigabe_stufe", unlock_floor)
	c.set_value("profil", "effekt", effect)
	c.set_value("profil", "granate", nade)
	c.set_value("profil", "implantat", implant)
	c.set_value("profil", "liga", league)
	c.set_value("profil", "grundkurs", trained)
	c.set_value("profil", "statistik", stats)
	c.set_value("profil", "aufgaben", challenges)
	c.set_value("profil", "waffen_kills", mastery)
	c.set_value("profil", "waffen", loadout)
	c.set_value("profil", "sticker", stickers)
	c.save(file)


## Aufgaben werden bei abgeschlossenen Matches gezählt und automatisch belohnt.
static func refresh_challenges() -> void:
	var day := Time.get_date_string_from_system()
	var local_unix := int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().bias) * 60
	var week := (local_unix + 259200) / 604800
	if str(challenges.get("day", "")) != day:
		challenges["day"] = day
		challenges["tasks"] = []
	# Fehlt etwas oder passt es nicht mehr, werden die Aufgaben des Tages neu gezogen
	var now: Variant = challenges.get("tasks")
	if not now is Array or now.size() != TASKS_A_DAY or not now.all(func(t: Variant) -> bool: return t is Array and t.size() == 3 and not task(str(t[0])).is_empty()):
		challenges["tasks"] = tasks_of(day).map(func(id: String) -> Array: return [id, 0, false])
	if int(challenges.get("week", -1)) != week:
		challenges["week"] = week
		challenges["weekly_matches"] = 0
		challenges["weekly_paid"] = false


static func task(id: String) -> Dictionary:
	for t in TASKS:
		if t.id == id:
			return t
	return {}


static func task_text(id: String) -> String:
	var t := task(id)
	return str(t.text) % int(t.n)


## Die drei Aufgaben eines Tages: überall dieselben, jeden Tag andere
static func tasks_of(day: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("chrome" + day)
	var left := TASKS.map(func(t: Dictionary) -> String: return t.id)
	var out := []
	for i in TASKS_A_DAY:
		out.append(left.pop_at(rng.randi() % left.size()))
	return out


## done: was im Match geschafft wurde, Aufgabe -> Anzahl
static func progress_challenges(done: Dictionary) -> Array:
	refresh_challenges()
	challenges.weekly_matches = int(challenges.weekly_matches) + 1
	var rewards := []
	for t: Array in challenges.tasks:
		var info := task(str(t[0]))
		var got := maxi(0, int(done.get(t[0], 0)))
		t[1] = mini(int(info.n), maxi(int(t[1]), got) if info.has("best") else int(t[1]) + got)
		if int(t[1]) >= int(info.n) and not bool(t[2]):
			t[2] = true
			rewards.append(["Tagesaufgabe: " + task_text(str(t[0])), int(info.xp)])
	if int(challenges.weekly_matches) >= 5 and not bool(challenges.weekly_paid):
		challenges.weekly_paid = true
		rewards.append(["Wochenaufgabe: 5 Matches", 1500])
	return rewards


## XP, die Stufe n insgesamt braucht
static func need(level_: int) -> int:
	var n := level_ - 1
	return n * 500 + n * (n - 1) * 90


static func level_of(points: int) -> int:
	var l := 1
	while l < 99 and points >= need(l + 1):
		l += 1
	return l


static func level() -> int:
	return level_of(xp)


static func access_level() -> int:
	return maxi(unlock_floor, level())


## Gesammelte Sterne der Straßenliga
static func stars() -> int:
	var n := 0
	for id in league:
		for bit in [1, 2, 4]:
			n += int(int(league[id]) & bit > 0)
	return n


## Ob ein Lack, Effekt oder Skin schon verdient ist. gun: für Lacke, die eine Waffe braucht
static func owned(it: Dictionary, gun := "") -> bool:
	return int(it.get("level", 1)) <= access_level() and int(it.get("stars", 0)) <= stars() and int(it.get("prestige", 0)) <= prestige and int(it.get("mastery", 0)) <= int(mastery.get(gun, 0))


static func advance_prestige() -> bool:
	if level() < 20:
		return false
	unlock_floor = maxi(unlock_floor, level())
	prestige += 1
	xp = 0
	return true


## Fortschritt innerhalb der Stufe, 0 bis 1
static func progress() -> float:
	var l := level()
	return clampf(float(xp - need(l)) / float(need(l + 1) - need(l)), 0.0, 1.0)


static func reward(kills: int, heads: int, won: bool, finished: bool) -> Array:
	var rows := [["%d Eliminierungen" % kills, kills * 100], ["%d Kopftreffer-Kills" % heads, heads * 50]]
	if finished:
		rows.append(["Match beendet", 150])
	if won:
		rows.append(["Sieg", 300])
	return rows.filter(func(r: Array) -> bool: return int(r[1]) > 0)


static func total(rows: Array) -> int:
	return rows.reduce(func(sum: int, r: Array) -> int: return sum + int(r[1]), 0)


## Alles, was zwischen zwei Stufen neu dazugekommen ist
static func unlocked(before: int, after: int) -> Array[String]:
	var out: Array[String] = []
	if unlock_floor > 1:
		before = maxi(before, unlock_floor)  # Nach einem Prestige ist das meiste längst frei
	for kind in [["Lack", PAINTS], ["Leuchtfarbe", GLOWS], ["Modul", MODS], ["Sticker", STICKERS]]:
		for e: Dictionary in kind[1]:
			if not e.has("mastery") and not e.has("stars") and int(e.level) > before and int(e.level) <= after:
				out.append("%s: %s" % [kind[0], e.name])
	return out


## Welches Visier auf der Waffe sitzt, -1 = fest eingebaut
static func sight(id: String, look_: Dictionary) -> int:
	return clampi(int(look_.get("sight", SIGHT_OF[id])), 0, SIGHTS.size() - 1) if SIGHT_OF.has(id) else -1


static func look(id: String) -> Dictionary:
	return loadout.get(id, {"paint": 0, "glow": 0, "mod": 0})


## Bots tragen eigene Lacke, aber keine Module
static func bot_look() -> Dictionary:
	var l := {"paint": randi() % PAINTS.size() if randf() < 0.6 else 0, "glow": randi() % GLOWS.size() if randf() < 0.5 else 0, "mod": 0}
	var out := {}
	for w in Data.WEAPONS:
		out[w.id] = l
	return out


## Fremde und gespeicherte Angaben prüfen, damit nichts Ungültiges im Match landet
static func clean_loadout(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for w in Data.WEAPONS:
			var d: Variant = v.get(w.id)
			if d is Dictionary:
				out[w.id] = {
					"paint": clampi(_int(d.get("paint")), 0, PAINTS.size() - 1),
					"glow": clampi(_int(d.get("glow")), 0, GLOWS.size() - 1),
					"mod": 0 if w.id == "blade" else clampi(_int(d.get("mod")), 0, MODS.size() - 1),
				}
				if SIGHT_OF.has(w.id) and d.has("sight"):
					out[w.id].sight = clampi(_int(d.sight), 0, SIGHTS.size() - 1)
	return out


static func clean_stickers(v: Variant) -> Array:
	var out := []
	if v is Array:
		for s: Variant in v:
			if out.size() >= MAX_STICKERS:
				break
			if s is Array and s.size() == 5 and s[2] is Vector3 and s[3] is Quaternion and s[2].is_finite() and s[3].is_finite() and s[3].length() > 0.1 and (s[4] is float or s[4] is int):
				out.append([clampi(_int(s[0]), 0, STICKERS.size() - 1), str(s[1]).substr(0, 32), s[2].limit_length(2.0), s[3].normalized(), clampf(float(s[4]), 0.04, 0.4)])
	return out


static func _int(v: Variant) -> int:
	return int(v) if v is int or v is float else 0


## Waffenwerte mit eingebautem Modul
static func tuned(w: Dictionary, look_: Dictionary) -> Dictionary:
	var out := w.duplicate()
	var f: Dictionary = MODS[clampi(int(look_.get("mod", 0)), 0, MODS.size() - 1)].f
	for k in f:
		out[k] = maxi(1, roundi(float(w[k]) * f[k])) if k == "mag" else float(w[k]) * float(f[k])
	return out
