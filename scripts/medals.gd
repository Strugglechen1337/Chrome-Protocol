class_name Medals
extends RefCounted
## Kill-Ansagen für den eigenen Spieler: Mehrfach-Abschüsse, Serien und besondere Treffer.

const CHAIN := 4.0  # Sekunden bis zum nächsten Abschuss, damit er zur selben Reihe zählt
const CHAINS := ["DOUBLE KILL", "TRIPLE KILL", "QUAD KILL", "PENTA CRUSH", "OBLITERATED"]
const SPREES := {5: "KILLSTREAK", 10: "RAMPAGE", 15: "UNSTOPPABLE", 20: "GODLIKE"}

var _last := -99.0
var _chain := 0
var _spree := 0
var _sharp := 0  # Präzisionsabschüsse in Folge


func died() -> void:
	_chain = 0
	_spree = 0
	_sharp = 0
	_last = -99.0


## Liefert {} oder {title, sub, say, col, sound, big}; die wichtigste Ansage steht oben, der Rest darunter
func kill(now: float, head: bool, weapon_id: String, first: bool, revenge := false) -> Dictionary:
	_chain = _chain + 1 if now - _last <= CHAIN else 1
	_last = now
	_spree += 1
	_sharp = _sharp + 1 if weapon_id in ["sniper", "railgun"] else 0
	var got: Array = []  # [Titel, Farbe, Klang, groß]
	if _chain >= 2:
		var tier := mini(_chain - 2, CHAINS.size() - 1)
		got.append([CHAINS[tier], Color("ff2a1f") if tier >= 2 else Color("ff8c1a"), "medal_3" if tier >= 2 else "medal_2", true])
	if weapon_id == "blade":
		got.append(["HUMILIATED", Color("c04bff"), "medal_low", true])
	if SPREES.has(_spree):
		got.append([SPREES[_spree], Color("ffd21f"), "medal_3", true])
	if first:
		got.append(["FIRST BLOOD", Color("ff2a1f"), "medal_2", true])
	if revenge:
		got.append(["REVENGE", Color("ff8c1a"), "medal_2", true])
	if _sharp >= 2:
		got.append(["EPIC", Color("39d5ff"), "medal_1", false])
	if head:
		got.append(["HEADSHOT", Color("ffd21f"), "medal_1", false])
	if got.is_empty():
		return {}
	# Gesprochen werden höchstens zwei, sonst redet die Stimme in den nächsten Abschuss hinein.
	# Für den Kopftreffer hat die Stimme keinen Ruf, er bleibt Schrift und Fanfare.
	var spoken := got.map(func(g: Array) -> String: return g[0]).filter(func(t: String) -> bool: return t != "HEADSHOT")
	return {"say": spoken.slice(0, 2), "title": got[0][0], "col": got[0][1], "sound": got[0][2], "big": got[0][3],
		"sub": "  ·  ".join(got.slice(1).map(func(g: Array) -> String: return g[0]))}
