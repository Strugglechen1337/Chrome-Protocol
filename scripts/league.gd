class_name League
## Straßenliga: Solo-Aufträge in drei Vierteln. Jeder bringt bis zu drei Sterne, am Ende wartet ein Boss.

const STAR_XP := 250
## need: Sterne, ab denen das Viertel offen ist
const CHAPTERS: Array[Dictionary] = [
	{"name": "Hafenviertel", "need": 0, "color": Color("2ad4ff"), "text": "Hier fängt jeder an. Zeig, dass du schießen kannst."},
	{"name": "Neonmeile", "need": 7, "color": Color("ff2e88"), "text": "Mehr Licht, mehr Publikum, bessere Gegner."},
	{"name": "Konzernhöhe", "need": 18, "color": Color("ffb02e"), "text": "Oben wird nicht verhandelt."},
]
## mates / foes: KI an deiner Seite und dagegen. goals: zwei Zusatzziele, sie zählen nur bei einem Sieg.
const CONTRACTS: Array[Dictionary] = [
	{"id": "h1", "chapter": 0, "name": "Eintrittskarte", "text": "Drei Anfänger, ein Dach. Hol dir die ersten zehn Abschüsse.",
		"mode": "dm", "arena": 0, "diff": 0, "foes": 3, "limit": 10, "minutes": 5, "goals": [["heads", 2], ["deaths", 4]]},
	{"id": "h2", "chapter": 0, "name": "Containerkrieg", "text": "Zwei Banden streiten um den Kai. Du stehst auf der richtigen Seite.",
		"mode": "team", "arena": 2, "diff": 0, "mates": 2, "foes": 3, "limit": 20, "minutes": 6, "goals": [["kills", 8], ["shotgun", 3]]},
	{"id": "h3", "chapter": 0, "name": "Drei Antennen", "text": "Wer die Funkmasten hält, hört das ganze Viertel ab.",
		"mode": "zones", "arena": 1, "diff": 0, "mates": 2, "foes": 3, "limit": 25, "minutes": 7, "goals": [["zones", 4], ["kills", 8]]},
	{"id": "h4", "chapter": 0, "name": "Nachtschicht", "text": "Das Stahlwerk wird überrannt. Fällst du, halten deine Partner bis zur nächsten Welle.",
		"mode": "survival", "arena": 6, "diff": 0, "mates": 2, "foes": 2, "limit": 25, "minutes": 9, "waves": 4, "goals": [["granate", 1], ["heads", 2]]},
	{"id": "h5", "chapter": 0, "name": "Der Kranführer", "text": "Ihm gehört der Hafen. Er hält doppelt so viel aus wie du und bringt zwei Freunde mit.",
		"mode": "team", "arena": 2, "diff": 0, "mates": 2, "foes": 3, "limit": 12, "minutes": 7, "boss": {"name": "KRANFÜHRER", "skin": 2, "tough": 2.2, "move": "welle"}, "goals": [["boss", 2], ["deaths", 4]]},
	{"id": "n1", "chapter": 1, "name": "Ein Schuss reicht", "text": "Auf den Dächern ist jeder Treffer tödlich. Auch der gegen dich.",
		"mode": "oneshot", "arena": 5, "diff": 1, "foes": 4, "limit": 15, "minutes": 6, "goals": [["acc", 30], ["deaths", 9]]},
	{"id": "n2", "chapter": 1, "name": "Gassenjagd", "text": "Der Nachtmarkt ist eng. Genau richtig für einen schweren Revolver.",
		"mode": "dm", "arena": 4, "diff": 1, "foes": 5, "limit": 15, "minutes": 7, "goals": [["revolver", 5], ["best", 5]]},
	{"id": "n3", "chapter": 1, "name": "Bahnsteigkönig", "text": "Nur wer allein in der Zone steht, bekommt Zeit gutgeschrieben.",
		"mode": "hill", "arena": 3, "diff": 1, "foes": 2, "limit": 25, "minutes": 8, "goals": [["kills", 10], ["deaths", 8]]},
	{"id": "n4", "chapter": 1, "name": "Waffenprobe", "text": "Ein Händler will wissen, ob du mit allem umgehen kannst.",
		"mode": "gungame", "arena": 0, "diff": 1, "foes": 4, "limit": 25, "minutes": 9, "goals": [["heads", 3], ["deaths", 9]]},
	{"id": "n5", "chapter": 1, "name": "Lady Chrom", "text": "Die Königin der Neonmeile. Dicke Panzerung und drei Leibwächter.",
		"mode": "team", "arena": 4, "diff": 1, "mates": 3, "foes": 4, "limit": 15, "minutes": 8, "boss": {"name": "LADY CHROM", "skin": 1, "tough": 2.8, "move": "blink"}, "goals": [["boss", 2], ["deaths", 6]]},
	{"id": "k1", "chapter": 2, "name": "Dachgarten", "text": "Weite Sicht, keine Deckung, kein Geländer.",
		"mode": "team", "arena": 5, "diff": 2, "mates": 2, "foes": 3, "limit": 25, "minutes": 8, "goals": [["kills", 12], ["sniper", 4]]},
	{"id": "k2", "chapter": 2, "name": "Letzte Bastion", "text": "Fünf Wellen im Daten-Kern, und die letzte bringt einen Boss mit.",
		"mode": "survival", "arena": 1, "diff": 1, "mates": 3, "foes": 3, "limit": 25, "minutes": 9, "waves": 5, "goals": [["granate", 2], ["heads", 3]]},
	{"id": "k3", "chapter": 2, "name": "Endstation", "text": "Die Konzernwache will den Bahnhof zurück.",
		"mode": "zones", "arena": 3, "diff": 2, "mates": 2, "foes": 3, "limit": 25, "minutes": 8, "goals": [["zones", 6], ["best", 5]]},
	{"id": "k4", "chapter": 2, "name": "Freiwild", "text": "Sechs Kopfgeldjäger, und alle suchen dich.",
		"mode": "dm", "arena": 6, "diff": 2, "foes": 6, "limit": 20, "minutes": 8, "goals": [["heads", 5], ["mg", 6]]},
	{"id": "k5", "chapter": 2, "name": "Direktor Null", "text": "Er hat die Liga gekauft. Nimm sie ihm wieder weg.",
		"mode": "team", "arena": 0, "diff": 2, "mates": 3, "foes": 3, "limit": 20, "minutes": 9, "boss": {"name": "DIREKTOR NULL", "skin": 4, "tough": 3.0, "move": "orbit"}, "goals": [["boss", 3], ["deaths", 7]]},
]


static func find(id: String) -> Dictionary:
	for job in CONTRACTS:
		if job.id == id:
			return job
	return {}


static func of_chapter(chapter: int) -> Array:
	return CONTRACTS.filter(func(job: Dictionary) -> bool: return int(job.chapter) == chapter)


static func bits(id: String) -> int:
	return int(Profile.league.get(id, 0))


static func won(id: String) -> bool:
	return bits(id) & 1 > 0


static func chapter_open(chapter: int) -> bool:
	return Profile.stars() >= int(CHAPTERS[chapter].need)


## Der Boss stellt sich erst, wenn drei andere Aufträge im Viertel gewonnen sind
static func open(job: Dictionary) -> bool:
	if not chapter_open(int(job.chapter)):
		return false
	return not job.has("boss") or of_chapter(int(job.chapter)).filter(func(j: Dictionary) -> bool: return not j.has("boss") and won(j.id)).size() >= 3


## Der nächste offene Auftrag ohne Sieg, sonst der erste, dem noch Sterne fehlen
static func next() -> Dictionary:
	for mask: int in [1, 7]:
		for job in CONTRACTS:
			if open(job) and bits(job.id) & mask != mask:
				return job
	return CONTRACTS[0]


static func goal_text(goal: Array) -> String:
	var n := int(goal[1])
	match str(goal[0]):
		"heads": return "%d Kopftreffer-Kills" % n
		"deaths": return "Höchstens %d Tode" % n
		"kills": return "%d Abschüsse" % n
		"acc": return "%d %% Trefferquote" % n
		"zones": return "%d Zonen erobern" % n
		"best": return "%d Abschüsse in Folge" % n
		"boss": return "Den Boss %d-mal besiegen" % n
		"granate": return "%d Abschüsse mit Granaten" % n
		"orbit": return "Ein Abschuss mit dem Orbitalschlag" if n == 1 else "%d Abschüsse mit dem Orbitalschlag" % n
	return "%d Abschüsse: %s" % [n, Data.weapon(str(goal[0])).name]


static func win_text(job: Dictionary) -> String:
	match str(job.mode):
		"survival": return "%d Wellen überstehen" % int(job.waves)
		"team": return "Als Team zuerst %d Abschüsse" % int(job.limit)
		"zones": return "Domination gewinnen"
		"hill": return "King of the Hill gewinnen"
		"gungame": return "Gun Game gewinnen"
	return "Als Erster %d Abschüsse" % int(job.limit)


## Was im Match zusammenkam, als Zahl je Ziel
static func tally(row: Dictionary) -> Dictionary:
	var out := {"kills": int(row.get("kills", 0)), "heads": int(row.get("heads", 0)), "deaths": int(row.get("deaths", 0)), "best": int(row.get("best", 0)),
		"acc": roundi(100.0 * float(row.get("hit_shots", 0)) / float(maxi(1, int(row.get("shots", 0)))))}
	for part in ["weapon_kills", "extra"]:
		var counts: Variant = row.get(part, {})
		if counts is Dictionary:
			out.merge(counts, true)
	return out


static func reached(goal: Array, got: Dictionary) -> bool:
	var v := int(got.get(goal[0], 0))
	return v <= int(goal[1]) if str(goal[0]) == "deaths" else v >= int(goal[1])


## Sterne eines Matches als Bits. Ohne Sieg gibt es keine.
static func judge(job: Dictionary, row: Dictionary, victory: bool) -> int:
	if not victory or row.is_empty():
		return 0
	var got := tally(row)
	return 1 | (2 if reached(job.goals[0], got) else 0) | (4 if reached(job.goals[1], got) else 0)


## Sterne gutschreiben, liefert die Zahl der neuen
static func award(id: String, earned: int) -> int:
	var fresh := earned & ~bits(id)
	Profile.league[id] = bits(id) | earned
	return [0, 1, 1, 2, 1, 2, 2, 3][fresh & 7]


## Was es bei wie vielen Sternen gibt: [Sterne, Name]
static func prizes() -> Array:
	var out := []
	for kind: Array in [["Kill-Effekt", Profile.EFFECTS], ["Lack", Profile.PAINTS], ["Skin", Data.SKINS]]:
		for it: Dictionary in kind[1]:
			if it.has("stars"):
				out.append([int(it.stars), "%s „%s“" % [kind[0], it.name]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## Match zum Auftrag: erst du, dann Mitstreiter, dann Gegner
static func cfg(job: Dictionary, mine: Dictionary) -> Dictionary:
	var names := Data.BOT_NAMES.duplicate()
	names.shuffle()
	mine.team = 0
	var roster: Array[Dictionary] = [mine]
	var mates := int(job.get("mates", 0))
	for i in mates + int(job.foes):
		var e := {"fid": roster.size(), "peer": 0, "skin": Data.bot_skin(), "name": names[i % names.size()], "guns": Profile.bot_look(),
			"nade": randi() % Data.NADES.size(), "implant": randi() % Data.IMPLANTS.size(), "team": 0 if i < mates else 1}
		if i == mates and job.has("boss"):
			e.merge({"name": job.boss.name, "skin": job.boss.skin, "tough": job.boss.tough, "boss": true, "move": job.boss.move}, true)
		roster.append(e)
	return {"arena": job.arena, "mode": job.mode, "events": true, "diff": job.diff, "minutes": job.minutes, "kill_limit": job.limit,
		"waves": int(job.get("waves", 0)), "league": job.id, "seed": randi(), "roster": roster}
