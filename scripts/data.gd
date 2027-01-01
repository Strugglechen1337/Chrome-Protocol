class_name Data
## Zentrale Daten für Chrome Protocol: Waffenarsenal (Deathmatch & Gun Game), Runner-Skins, Arenen und Modi.

const MODES := {
	"dm": "Deathmatch",
	"oneshot": "One Shot",
	"team": "Team Deathmatch",
	"zones": "Domination",
	"hill": "King of the Hill",
	"infection": "Cyber Infection",
	"survival": "Survival",
	"gungame": "Gun Game",
}
const MODE_TEXT := {
	"dm": "Jeder gegen jeden. Wer das Kill-Limit erreicht, gewinnt.",
	"oneshot": "Jeder Treffer ist tödlich.",
	"team": "Cyan gegen Magenta, die Abschüsse des Teams zählen zusammen.",
	"zones": "Zwei Teams, drei Zonen. Jede gehaltene Zone bringt Punkte, 200 gewinnen.",
	"hill": "Halte die leuchtende Zone allein. 60 Sekunden gewinnen.",
	"infection": "Ein Infizierter jagt mit der Klinge, wer fällt, wechselt die Seite.",
	"survival": "Alle gemeinsam gegen immer stärkere Wellen. Jede fünfte bringt einen Boss.",
	"gungame": "Jeder Abschuss bringt die nächste Waffe, die Klinge entscheidet.",
}


## Wurfkörper: einer davon wird im Profil gewählt
const NADES: Array[Dictionary] = [
	{"id": "splitter", "name": "Splittergranate", "text": "Prallt ab und reißt alles im Umkreis mit", "damage": 105.0, "radius": 6.0, "fuse": 1.5, "color": Color("ff8a2a")},
	{"id": "emp", "name": "EMP-Granate", "text": "Löscht Schilde, stört Radar und Dash", "damage": 22.0, "radius": 8.0, "fuse": 1.0, "color": Color("4ad8ff")},
	{"id": "brand", "name": "Brandladung", "text": "Zerplatzt beim Aufprall und lässt den Boden brennen", "damage": 30.0, "radius": 3.4, "fuse": 3.0, "color": Color("ff5a1a")},
]
## Kerne erscheinen mitten im Match an einem Ort, um den sich alle streiten
const CORES: Array[Dictionary] = [
	{},
	{"id": "kern_kraft", "name": "Überladung", "text": "60 % MEHR SCHADEN", "color": Color("ff3a5c")},
	{"id": "kern_turbo", "name": "Turbo", "text": "SCHNELLER LAUFEN, DASH LÄDT SOFORT NACH", "color": Color("ffd21f")},
	{"id": "kern_phantom", "name": "Phantom", "text": "FAST UNSICHTBAR", "color": Color("a86bff")},
	{"id": "kern_panzer", "name": "Panzerung", "text": "DREIFACHER SCHILD", "color": Color("3aa8ff")},
]


## Implantat: eines davon trägt jeder Runner, gewählt in der Waffenschmiede
const IMPLANTS: Array[Dictionary] = [
	{"id": "sprung", "name": "Doppelsprung", "text": "In der Luft ein zweites Mal springen"},
	{"id": "reflex", "name": "Reflexe", "text": "Lädt, zieht und zielt deutlich schneller"},
	{"id": "adrenalin", "name": "Adrenalin", "text": "Jeder Abschuss heilt 35 HP"},
	{"id": "panzer", "name": "Panzerhaut", "text": "Der Schild lädt früher und schneller nach"},
	{"id": "spreng", "name": "Sprengsatz", "text": "Drei Granaten statt zwei, eigene Explosionen schaden kaum"},
]
## Belohnungen für Abschüsse in Folge. Nach acht beginnt die Reihe von vorn.
const STREAKS: Array[Dictionary] = [
	{"at": 3, "id": "scan", "name": "Aufklärer", "text": "ALLE GEGNER SIND MARKIERT", "color": Color("ffb833")},
	{"at": 5, "id": "drohne", "name": "Kampfdrohne", "text": "SIE FOLGT DIR UND SCHIESST MIT", "color": Color("5ff0ff")},
	{"at": 8, "id": "orbit", "name": "Orbitalschlag", "text": "DREI STRAHLEN SUCHEN SICH IHR ZIEL", "color": Color("ff3a5c")},
]
const STREAK_ROUND := 8


static func has_streaks(mode: String) -> bool:
	return mode in ["dm", "team", "zones", "hill", "survival"]


static func has_nades(mode: String) -> bool:
	return mode in ["dm", "team", "zones", "hill", "infection", "survival", "range"]


## Zwei Teams, Cyan gegen Magenta
static func teams(mode: String) -> bool:
	return mode in ["team", "zones"]


## Modi, in denen man seine Waffen frei wechselt und Rail-V8 und Hydra-RL aufsammelt
static func free_arms(mode: String) -> bool:
	return mode in ["dm", "oneshot", "team", "zones", "hill", "infection", "survival"]


## Bots tragen nur Skins, die jeder hat; Prestige und Liga bleiben verdient
static func bot_skin() -> int:
	var free := range(SKINS.size()).filter(func(i: int) -> bool: return not SKINS[i].has("prestige") and not SKINS[i].has("stars"))
	return free.pick_random()


const DURATIONS := {
	3: "3 Min.",
	5: "5 Min.",
	8: "8 Min.",
}

const KILL_LIMITS := [10, 15, 25]

const ARENAS: Array[Dictionary] = [
	{
		"id": "neon_sector",
		"name": "Neon-Sektor 07",
		"desc": "Regennasse Dachplattformen, Holoturm und Sprungfelder.",
		"rain": true,
		"accent": Color("00f0ff"),
		"accent2": Color("ff2a85"),
	},
	{
		"id": "data_core",
		"name": "Daten-Kern",
		"desc": "Symmetrischer Server-Reaktor mit Scharfschützen-Brücken.",
		"accent": Color("33ffaa"),
		"accent2": Color("ff7a2a"),
	},
	{
		"id": "hafen",
		"name": "Containerhafen",
		"desc": "Weite Bahnen zwischen Containern, Verladekran und Hochstände für Scharfschützen.",
		"accent": Color("ffa02e"),
		"accent2": Color("2ad4ff"),
		"sky": "abend",
		"dusk": {"horizon": Color("c8662e"), "middle": Color("4a3350"), "zenith": Color("0c1428"), "sun_dir": Vector3(-0.85, 0.07, -0.5), "sun_color": Color("ff9a4a"), "clouds": 0.85, "power": 0.8},
		"fog": Color("5a3a30"), "fog_density": 0.0065,
		"light": Color("ffb27a"), "ambient": 2.4, "light_energy": 1.6, "light_rot": Vector3(-30, -122, 0),
		"skyline": 74.0,
	},
	{
		"id": "metro",
		"name": "U-Bahnhof Null",
		"desc": "Enge Halle unter der Stadt: zwei Bahnsteige, offene Züge, Galerie darüber.",
		"accent": Color("2ee6ff"),
		"accent2": Color("ff3d6e"),
		"sky": "innen",
		"fog": Color("16202c"), "fog_density": 0.008,
	},
	{
		"id": "markt",
		"name": "Nachtmarkt",
		"desc": "Gassen voller Neonreklame und Stände, Brücken über den Dächern der Läden.",
		"accent": Color("ff2e88"),
		"accent2": Color("ffb02e"),
		"rain": true,
		"sky": "abend",
		"dusk": {"horizon": Color("4a2a5c"), "middle": Color("1a1a3e"), "zenith": Color("060814"), "sun_dir": Vector3(0.4, -0.1, -0.9), "sun_color": Color("8a3a7a"), "clouds": 0.9, "power": 0.9},
		"fog": Color("2a1838"), "fog_density": 0.009,
		"light": Color("9fb4ea"), "light_energy": 1.3, "ambient": 4.2,
		"skyline": 58.0,
	},
	{
		"id": "dach",
		"name": "Skyline 88",
		"desc": "Hochhausdächer im Abendrot. Wer fällt, ist raus.",
		"accent": Color("ff4fa0"),
		"accent2": Color("29e0ff"),
		"sky": "abend",
		"dusk": {"horizon": Color("ff7038"), "middle": Color("9a2a6a"), "zenith": Color("150e38"), "sun_dir": Vector3(0.55, 0.1, -0.83), "sun_color": Color("ffb066"), "clouds": 0.7, "power": 0.8},
		"fog": Color("6a2c50"), "fog_density": 0.0045,
		"light": Color("ffa070"), "light_energy": 1.9, "light_rot": Vector3(-22, 147, 0),
		"skyline": 72.0,
	},
	{
		"id": "fabrik",
		"name": "Neon-Fabrik",
		"desc": "Stahlwerk mit Glutrinnen, Pressen und Galerien rund um einen Reaktor.",
		"accent": Color("00e5ff"),
		"accent2": Color("ff992a"),
		"sky": "innen",
		"fog": Color("2c2a30"), "fog_density": 0.006, "ambient": 2.1,
	},
]

const SKINS: Array[Dictionary] = [
	{"name": "Cyan Ghost", "crew": "Netrunner", "body": Color("172233"), "armor": Color("2a3c54"), "visor": Color("00f0ff"), "trim": Color("00c8ff")},
	{"name": "Magenta Viper", "crew": "Street Samurai", "body": Color("21152b"), "armor": Color("3c244d"), "visor": Color("ff2a85"), "trim": Color("ff4da6")},
	{"name": "Chrome Ronin", "crew": "Solo", "body": Color("252b34"), "armor": Color("7d8b9e"), "visor": Color("ffb833"), "trim": Color("ffd166")},
	{"name": "Volt Hacker", "crew": "Ghost Ops", "body": Color("122623"), "armor": Color("204740"), "visor": Color("33ff99"), "trim": Color("00e68a")},
	{"name": "Crimson Proxy", "crew": "Ex-Konzern", "body": Color("261217"), "armor": Color("4a1e28"), "visor": Color("ff3b3b"), "trim": Color("ff6644")},
	{"name": "Ultraviolet", "crew": "Syndikat", "body": Color("181430"), "armor": Color("2f2559"), "visor": Color("a855ff"), "trim": Color("00f0ff")},
	{"name": "Prestige Chrome", "crew": "Prestige 1", "prestige": 1, "body": Color("252c34"), "armor": Color("d5e0ec"), "visor": Color("60f5ff"), "trim": Color("f9ffff")},
	{"name": "Prestige Nova", "crew": "Prestige 2", "prestige": 2, "body": Color("2b1820"), "armor": Color("a97521"), "visor": Color("ffed85"), "trim": Color("ffab2e")},
	{"name": "Straßenkönig", "crew": "Straßenliga", "stars": 30, "body": Color("141216"), "armor": Color("2a2228"), "visor": Color("ff4a1c"), "trim": Color("ffb02e")},
]

## Cyberpunk-Waffen: dienen gleichzeitig als komplette Leiter für Gun Game (die Klinge bleibt am Ende)
## und als auswählbares/aufsammelbares Arsenal im Deathmatch.
const WEAPONS: Array[Dictionary] = [
	{
		"id": "pistol",
		"name": "Chrome-9",
		"type": "Pistole",
		"damage": 26.0,
		"fire_rate": 0.24,
		"auto": false,
		"mag": 12,
		"reload": 1.15,
		"pellets": 1,
		"spread": 0.012,
		"ads_spread": 0.003,
		"range": 95.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.045,
		"climb": 1.0,
		"color": Color("00f0ff"),
		"sfx": "pistol",
		"dm_start": true,
		"shape": "pistol",
	},
	{
		"id": "smg",
		"name": "Vektor-X",
		"type": "Maschinenpistole",
		"damage": 16.0,
		"fire_rate": 0.085,
		"auto": true,
		"mag": 32,
		"reload": 1.35,
		"pellets": 1,
		"spread": 0.032,
		"ads_spread": 0.014,
		"range": 70.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.02,
		"climb": 0.34,
		"color": Color("ff3a2c"),
		"sfx": "smg",
		"dm_start": true,
		"shape": "smg",
	},
	{
		"id": "shotgun",
		"name": "Kinetik-12",
		"type": "Schrotflinte",
		"damage": 16.0,
		"fire_rate": 0.72,
		"auto": false,
		"mag": 6,
		"reload": 1.75,
		"pellets": 7,
		"spread": 0.072,
		"ads_spread": 0.048,
		"range": 38.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.12,
		"climb": 2.6,
		"color": Color("ff8c1a"),
		"sfx": "shotgun",
		"dm_start": true,
		"shape": "shotgun",
	},
	{
		"id": "rifle",
		"name": "Helix-AR",
		"type": "Sturmgewehr",
		"damage": 23.0,
		"fire_rate": 0.125,
		"auto": true,
		"mag": 28,
		"reload": 1.55,
		"pellets": 1,
		"spread": 0.020,
		"ads_spread": 0.007,
		"range": 115.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.03,
		"climb": 0.46,
		"color": Color("ffc31f"),
		"sfx": "rifle",
		"dm_start": true,
		"shape": "rifle",
	},
	{
		"id": "plasma",
		"name": "Hyper-Plasma",
		"type": "Plasmakarabiner",
		"damage": 34.0,
		"fire_rate": 0.24,
		"auto": true,
		"mag": 18,
		"reload": 1.65,
		"pellets": 1,
		"spread": 0.016,
		"ads_spread": 0.006,
		"range": 100.0,
		"projectile": "plasma",
		"speed": 58.0,
		"splash": 2.1,
		"recoil": 0.045,
		"climb": 0.75,
		"color": Color("ff1f7a"),
		"sfx": "plasma",
		"dm_start": true,
		"shape": "plasma",
	},
	{
		"id": "revolver",
		"name": "Donner K50",
		"type": "Schwerer Revolver",
		"damage": 58.0,
		"fire_rate": 0.46,
		"auto": false,
		"mag": 6,
		"reload": 1.9,
		"pellets": 1,
		"spread": 0.014,
		"ads_spread": 0.002,
		"range": 120.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.1,
		"climb": 2.7,
		"color": Color("ffd98a"),
		"sfx": "revolver",
		"dm_start": true,
		"shape": "revolver",
	},
	{
		"id": "mg",
		"name": "Goliath G60",
		"type": "Maschinengewehr",
		"damage": 20.0,
		"fire_rate": 0.1,
		"auto": true,
		"mag": 75,
		"reload": 3.3,
		"pellets": 1,
		"spread": 0.042,
		"ads_spread": 0.013,
		"range": 110.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.028,
		"climb": 0.36,
		"pace": 0.86,
		"color": Color("b6ff3a"),
		"sfx": "mg",
		"dm_start": true,
		"shape": "mg",
	},
	{
		"id": "sniper",
		"name": "Apex-09",
		"type": "Scharfschützengewehr",
		"damage": 84.0,
		"head": 2.0,
		"fire_rate": 1.3,
		"auto": false,
		"mag": 5,
		"reload": 2.3,
		"pellets": 1,
		"spread": 0.055,
		"ads_spread": 0.0,
		"range": 240.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.11,
		"climb": 3.2,
		"color": Color("2f9bff"),
		"sfx": "sniper",
		"dm_start": true,
		"shape": "sniper",
	},
	{
		"id": "railgun",
		"name": "Rail-V8",
		"type": "Railgun",
		"damage": 88.0,
		"fire_rate": 1.05,
		"auto": false,
		"mag": 4,
		"reload": 1.9,
		"pellets": 1,
		"spread": 0.004,
		"ads_spread": 0.0005,
		"range": 180.0,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.13,
		"climb": 3.0,
		"color": Color("a07bff"),
		"sfx": "railgun",
		"dm_start": false,
		"shape": "railgun",
	},
	{
		"id": "rocket",
		"name": "Hydra-RL",
		"type": "Raketenwerfer",
		"damage": 120.0,
		"fire_rate": 1.15,
		"auto": false,
		"mag": 3,
		"reload": 2.1,
		"pellets": 1,
		"spread": 0.010,
		"ads_spread": 0.004,
		"range": 130.0,
		"projectile": "rocket",
		"speed": 36.0,
		"splash": 7.0,
		"recoil": 0.14,
		"climb": 2.4,
		"color": Color("ff5a1f"),
		"sfx": "rocket",
		"dm_start": false,
		"shape": "rocket",
	},
	{
		"id": "blade",
		"name": "Overdrive-Klinge",
		"type": "Cyber-Klinge (Finale)",
		"damage": 85.0,
		"fire_rate": 0.42,
		"auto": false,
		"mag": 99,
		"reload": 0.5,
		"pellets": 1,
		"spread": 0.005,
		"ads_spread": 0.002,
		"range": 11.5,
		"projectile": "",
		"speed": 0.0,
		"splash": 0.0,
		"recoil": 0.03,
		"climb": 0.0,
		"color": Color("33ff99"),
		"sfx": "blade",
		"dm_start": false,
		"shape": "blade",
	},
]

static func index(id: String) -> int:
	for i in WEAPONS.size():
		if WEAPONS[i].id == id:
			return i
	return -1


static func weapon(id: String) -> Dictionary:
	return WEAPONS[maxi(0, index(id))]

const BOT_NAMES: Array[String] = [
	"VEX-01", "KIRA-9", "ZERO", "NYX", "RAZOR", "ECHO-7", "HEX", "GHOST", "PULSE", "CIPHER"
]

const QUICK_CHAT: Array[String] = [
	"Los geht's!", "Bereit!", "Guter Schuss!", "Bin auf der letzten Waffe!", "Noch eine Runde?", "GG!"
]
