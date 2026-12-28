class_name Maps
## Aufbau der Arenen ab der dritten: Containerhafen, U-Bahnhof, Nachtmarkt und Hochhausdächer.
## Alle sind punktsymmetrisch, damit beide Seiten gleich gute Plätze haben.

const TURN := Basis.IDENTITY


static func _y(deg: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(deg))


static func _paint(tex: String, col: String, uv := 0.28, rough := 1.0, metal := 0.3) -> StandardMaterial3D:
	return Arena.pbr_mat(tex, Color(col), Vector3(uv, uv, uv), rough, metal)


# --- Containerhafen --------------------------------------------------------------

static func hafen(a: Arena, c1: Color, c2: Color, mode: String) -> void:
	a.bounds = Rect2(-42, -24, 84, 48)
	var ground := Arena.wet_asphalt_mat(Color(0.62, 0.58, 0.55), 0.7)
	var steel := _paint("metal_plate", "5a6068", 0.26, 0.8, 0.4)
	var crane := _paint("metal_plate", "d08a1c", 0.3, 0.75, 0.5)
	var hull := _paint("metal_plate", "3a1a1c", 0.12, 0.8, 0.5)
	var upper := _paint("metal_plate", "b8bcc0", 0.14, 0.7, 0.3)
	var wall := _paint("concrete_wall", "6a6560", 0.18)
	var tones: Array[StandardMaterial3D] = []
	for t: String in ["4a8ab8", "b8443e", "d8962e", "55905e", "8c97a8", "b06a3c"]:
		tones.append(_paint("container", t))
	a.block(Vector3(0, -0.5, 0), Vector3(90, 1, 54), ground)

	# Fahrspuren
	var line := _paint("concrete_floor", "d8c060", 0.5)
	for x in range(-40, 41, 5):
		for z: float in [-3.6, 3.6]:
			a.put(Vector3(x, 0.006, z), Vector3(2.4, 0.012, 0.16), line)

	# Schiff im Norden: Rumpf, Reling, Aufbauten mit Licht
	a.block(Vector3(0, 4.0, -26.2), Vector3(90, 8.0, 2.4), hull)
	a.put(Vector3(0, 7.4, -24.95), Vector3(90, 0.3, 0.12), upper)
	a.put(Vector3(0, 1.2, -24.95), Vector3(90, 0.14, 0.08), Arena.neon_mat(c2, 1.6))
	a.block(Vector3(24, 14, -34), Vector3(16, 14, 10), upper, TURN, false)
	a.block(Vector3(24, 22.4, -34), Vector3(22, 2.8, 8), upper, TURN, false)
	for i in 9:
		a.put(Vector3(15.5 + i * 2.1, 22.5, -29.9), Vector3(1.5, 1.1, 0.1), Arena.neon_mat(Color("ffd9a0"), 1.5))
	for y: float in [11.0, 14.0, 17.0]:
		for i in 6:
			a.put(Vector3(18 + i * 2.4, y, -28.95), Vector3(0.9, 0.7, 0.1), Arena.neon_mat(Color("ffc98a"), 1.2))
	for i in 7:
		for k in 1 + (i * 5) % 3:
			a.put(Vector3(-36 + i * 6.6, 9.3 + k * 2.6, -31), Vector3(6.0, 2.55, 7.0), tones[(i * 2 + k) % 6])
	a.sign_text(Vector3(-20, 4.6, -24.96), 0, "MS NACHTFALTER", Color("d8dde2") * 0.35, 1.7)

	# Containerwall im Süden, Mauern an den Enden
	for i in 14:
		for k in 3:
			a.put(Vector3(-42.2 + i * 6.5, 1.3 + k * 2.6, 26.4), Vector3(6.1, 2.55, 2.44), tones[(i * 3 + k * 2) % 6])
	a.block(Vector3(0, 6, 26.3), Vector3(90, 12, 2.4), null)
	a.block(Vector3(0, 12, -25.2), Vector3(90, 9, 0.4), null)
	for s: float in [-1.0, 1.0]:
		a.block(Vector3(s * 44.6, 4.5, 0), Vector3(1.2, 9, 54), wall)
		a.block(Vector3(s * 44.6, 12, 0), Vector3(1.2, 9, 54), null)
		a.put(Vector3(s * 43.94, 8.3, 0), Vector3(0.1, 0.14, 50), Arena.neon_mat(c1, 2.0))
		a._add_billboard(Vector3(s * 43.8, 5.9, s * 15), -90.0 * s, 1 if s > 0 else 2, c1 if s > 0 else c2, Vector2(7.6, 3.6))

	# Verladekran über der Mitte mit hängendem Container
	for x: float in [-13.0, 13.0]:
		for z: float in [-19.0, 19.0]:
			a.block(Vector3(x, 8, z), Vector3(1.2, 16, 1.2), crane)
			a.block(Vector3(x, 0.5, z), Vector3(3.2, 1.0, 1.6), steel)
		a.put(Vector3(x, 15.4, 0), Vector3(1.1, 1.4, 40), crane)
	for z: float in [-19.0, 19.0]:
		a.put(Vector3(0, 13.4, z), Vector3(26, 0.9, 0.4), crane)
		a.put(Vector3(0, 15.6, z), Vector3(26, 0.6, 0.6), crane)
		for i in 7:
			a.put(Vector3(-10.5 + i * 3.5, 14.5, z), Vector3(0.22, 2.6, 0.22), crane, Basis(Vector3.BACK, 0.75 if i % 2 == 0 else -0.75))
	a.put(Vector3(0, 16.2, 0), Vector3(29, 0.7, 5.4), crane)
	a.put(Vector3(0, 15.3, 0), Vector3(4.0, 1.1, 5.0), steel)
	for x: float in [-1.1, 1.1]:
		for z: float in [-2.6, 2.6]:
			a.put(Vector3(x, 10.2, z), Vector3(0.05, 9.6, 0.05), steel)
	a.container(Vector3(0, 2.3, 0), 0, tones[1])
	a.block(Vector3(0, 4.95, 0), Vector3(2.9, 0.2, 6.6), crane)
	for z: float in [-2.2, 0.0, 2.2]:
		a.waypoints.append(Vector3(0, 5.05, z))

	# Containerreihen, je Seite gespiegelt
	for s: float in [-1.0, 1.0]:
		var n := 0
		for c: Array in [[-29.0, 8.0, 90.0, 1], [-22.6, 8.0, 90.0, 1], [-9.0, 8.6, 90.0, 2], [9.5, 8.0, 90.0, 1], [18.0, 9.5, 0.0, 2], [29.5, 8.0, 90.0, 2],
				[-33.5, 16.5, 0.0, 2], [-19.0, 16.2, 0.0, 1], [-3.0, 15.4, 90.0, 1], [22.0, 17.6, 90.0, 1], [32.5, 17.6, 90.0, 1], [-18.5, 0.6, 0.0, 1], [31.0, 1.4, 0.0, 1]]:
			for k in int(c[3]):
				a.container(Vector3(c[0] * s, k * 2.6, c[1] * s), float(c[2]) + (180.0 if s < 0 else 0.0) + (2.5 if k > 0 else 0.0), tones[(n * 5 + k * 2 + (3 if s > 0 else 0)) % 6])
			n += 1
		# Aufstieg auf die Containerreihe
		a.slope(Vector3(-39.5 * s, 0, 8 * s), Vector3(-32.1 * s, 2.6, 8 * s), 2.3, steel, c1)
		for x: float in [-30.0, -27.0, -24.0, -21.0]:
			a.waypoints.append(Vector3(x * s, 2.6, 8 * s))
		a.block(Vector3(-25.8 * s, 2.5, 8 * s), Vector3(0.5, 0.2, 2.4), steel)
		# Hochstand an der Stirnseite
		a.block(Vector3(40.4 * s, 4.15, -2 * s), Vector3(6.2, 0.5, 13), steel)
		for z: float in [-8.0, 4.0]:
			a.block(Vector3(38.2 * s, 1.95, z * s), Vector3(0.5, 3.9, 0.5), crane)
		a.slope(Vector3(41 * s, 0, 14.5 * s), Vector3(41 * s, 4.4, 4.5 * s), 3.0, steel, c2)
		a.rail(Vector3(37.4 * s, 4.4, -8.4 * s), Vector3(37.4 * s, 4.4, 4.4 * s), steel, c2, 1.0)
		a.rail(Vector3(37.4 * s, 4.4, -8.4 * s), Vector3(43.4 * s, 4.4, -8.4 * s), steel, c2, 1.0)
		for z: float in [-6.5, -3.5, -0.5, 2.5]:
			a.waypoints.append(Vector3(40.2 * s, 4.4, z * s))
		a._add_prop("crate", Vector3(38.6 * s, 4.4, -2 * s), 90, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		a._add_prop("barrier", Vector3(-12.5 * s, 0, 0.4), 90, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
		a._add_prop("barrier", Vector3(24.5 * s, 0, 3.2 * s), 80, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
		a._add_prop("barrel", Vector3(5.2 * s, 0, 5.6 * s), 20, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))
		a._add_prop("barrel", Vector3(6.0 * s, 0, 6.0 * s), 70, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))
		a._add_prop("generator", Vector3(-26.0 * s, 0, 18.5 * s), 30, Vector3(1.4, 1.1, 1.0), Vector3(0, 0.55, 0))
		a._add_prop("crate", Vector3(4.6 * s, 0, 20.0 * s), 12, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		a._add_jump_pad(Vector3(0, 0, 6.2 * s), Vector3(0, 16.2, -13.0 * s), c1)
		a._add_jump_pad(Vector3(34.6 * s, 0, -3.0 * s), Vector3(9.0 * s, 15.2, 0), c2)
		# Flutlichtmasten
		for m: Array in [[-38.0, 21.5, -26.0, 10.0], [14.5, 22.0, 14.0, 9.0]]:
			a.block(Vector3(m[0] * s, 6, m[1] * s), Vector3(0.4, 12, 0.4), steel)
			a.put(Vector3(m[0] * s, 12, m[1] * s), Vector3(2.2, 0.7, 0.5), steel)
			a.put(Vector3(m[0] * s, 11.95, (m[1] - 0.28) * s), Vector3(1.9, 0.45, 0.06), Arena.neon_mat(Color("ffd9a8"), 4.0))
			a.flood(Vector3(m[0] * s, 11.8, (m[1] - 0.5) * s), Vector3(m[2] * s, 0, m[3] * s * 0.4), Color("ffc58a"), 11.0, 40.0, 50.0)
		a._add_pickup(Vector3(-14.0 * s, 0, 13.0 * s), "health")
		a._add_pickup(Vector3(26.0 * s, 0, 12.6 * s), "shield")
		a.start(Vector3(-38 * s, 0, 20 * s))
		a.start(Vector3(38 * s, 0, 21 * s))
		a.start(Vector3(-8 * s, 0, 21.5 * s))
		a.start(Vector3(41 * s, 4.4, -5 * s))
	a.flood(Vector3(0, 14.6, 0), Vector3(0, 0, 0.1), Color("fff0d8"), 9.0, 22.0, 55.0)
	a._add_pickup(Vector3(0, 5.05, 0), "railgun" if Data.free_arms(mode) else "shield")
	a._add_pickup(Vector3(0, 0, 0), "rocket" if Data.free_arms(mode) else "health")


# --- U-Bahnhof -------------------------------------------------------------------

static func metro(a: Arena, c1: Color, c2: Color, mode: String) -> void:
	a.bounds = Rect2(-33, -18, 66, 36)
	var tile := Arena.tile_mat(Color("8fa0a6"), Color("0b4a58"))
	var floor_t := Arena.tile_mat(Color("3a4149"), Color("3a4149"), 0.16)
	var conc := _paint("concrete_wall", "565c64", 0.2)
	var bed := _paint("concrete_floor", "33363a", 0.3)
	var steel := _paint("metal_plate", "4c5560", 0.28, 0.75, 0.4)
	var dark := _paint("metal_plate", "1c2026", 0.5, 0.8, 0.35)
	var warn := _paint("concrete_floor", "d6a81c", 0.6)
	var pale := _paint("concrete_wall", "a9b4bf", 0.25)
	var cold := Color("cfe8ff")

	# Halle: Gleisbett tiefer, Bahnsteige auf Null
	a.block(Vector3(0, -1.7, 0), Vector3(70, 1.0, 10.8), bed)
	for s: float in [-1.0, 1.0]:
		a.block(Vector3(0, -1.0, 12.2 * s), Vector3(70, 2.0, 14.0), floor_t)
		a.put(Vector3(0, 0.012, 5.62 * s), Vector3(68, 0.024, 0.5), warn)
		a.put(Vector3(0, -0.12, 5.19 * s), Vector3(68, 0.07, 0.03), Arena.neon_mat(c1 if s > 0 else c2, 2.4))
		a.block(Vector3(0, 4, 19.4 * s), Vector3(70, 10, 1.0), tile)
		a.block(Vector3(34.6 * s, 4, 0), Vector3(1.0, 12, 40), tile)
		# Tunnelportale
		for z: float in [-3.6, 3.6]:
			a.put(Vector3(34.05 * s, 1.0, z), Vector3(0.12, 4.4, 3.9), dark)
			for k in 3:
				a.put(Vector3(33.95 * s, 1.0, z), Vector3(0.05, 4.5 - k * 0.02, 0.1), dark)
			a.put(Vector3(33.96 * s, 3.25, z), Vector3(0.08, 0.1, 3.9), Arena.neon_mat(Color("ff3020"), 2.2))
	a.block(Vector3(0, 8.9, 0), Vector3(70, 0.6, 40), conc)
	for i in 9:
		a.put(Vector3(-32 + i * 8, 8.35, 0), Vector3(0.6, 0.7, 39), conc)
	for z: float in [-3.6, 3.6]:
		for r: float in [-0.72, 0.72]:
			a.put(Vector3(0, -1.08, z + r), Vector3(69, 0.14, 0.08), steel)
		for i in 58:
			a.put(Vector3(-34 + i * 1.2, -1.17, z), Vector3(0.26, 0.08, 2.4), dark)

	# Züge: offene Wagen mit Türen auf beiden Seiten
	_wagon(a, Vector3(-15.2, 0, 3.55), c1)
	_wagon(a, Vector3(-32.6, 0, 3.55), c1, true)
	_wagon(a, Vector3(15.2, 0, -3.55), c2)
	_wagon(a, Vector3(32.6, 0, -3.55), c2, true)

	for s: float in [-1.0, 1.0]:
		var col := c1 if s > 0 else c2
		# Säulen mit Lichtband
		for x: float in [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]:
			a.block(Vector3(x, 4.2, 8.6 * s), Vector3(0.9, 8.6, 0.4), tile)
			a.put(Vector3(x, 2.5, 8.6 * s), Vector3(0.96, 0.08, 0.96), Arena.neon_mat(col, 2.2))
			a.put(Vector3(x, 0.15, 8.6 * s), Vector3(1.02, 0.3, 1.02), dark)
		# Galerie an der Wand und Brücken darüber
		a.block(Vector3(0, 4.05, 17.0 * s), Vector3(68, 0.4, 3.8), steel)
		# Helle Unterseite, sonst hängt über dem Bahnsteig nur Schwarz
		a.block(Vector3(0, 3.82, 17.0 * s), Vector3(68, 0.06, 3.6), pale, Basis.IDENTITY, false)
		a.block(Vector3(25 * s, 3.82, 0), Vector3(4.0, 0.06, 30.2), pale, Basis.IDENTITY, false)
		a.put(Vector3(0, 3.8, 15.2 * s), Vector3(68, 0.3, 0.2), dark)
		a.put(Vector3(0, 3.62, 15.2 * s), Vector3(66, 0.06, 0.1), Arena.neon_mat(col, 2.2))
		for x: float in [-26.0, -13.0, 13.0, 26.0]:
			a.block(Vector3(x, 1.9, 15.4 * s), Vector3(0.35, 3.9, 0.35), dark)
		a.block(Vector3(25 * s, 4.05, 0), Vector3(4.2, 0.4, 30.4), steel)
		for e: float in [-2.05, 2.05]:
			a.rail(Vector3(25 * s + e, 4.25, -15.0), Vector3(25 * s + e, 4.25, 15.0), steel, c2 if s > 0 else c1)
		for r: Array in [[-33.5, -27.1], [-22.9, -13.2], [-7.0, 22.9], [27.1, 33.5]]:
			var u := float(r[0])
			var v := float(r[1])
			if s > 0:
				a.rail(Vector3(u, 4.25, 15.1), Vector3(v, 4.25, 15.1), steel, col)
			else:
				a.rail(Vector3(-u, 4.25, -15.1), Vector3(-v, 4.25, -15.1), steel, col)
		# Treppe zur Galerie
		a.slope(Vector3(-2.5 * s, 0, 13.6 * s), Vector3(-10.0 * s, 4.25, 13.6 * s), 2.8, steel, col, pale)
		a.block(Vector3(-11.6 * s, 4.05, 13.8 * s), Vector3(3.2, 0.4, 3.2), steel)
		a.waypoints.append(Vector3(-11.4 * s, 4.25, 13.8 * s))
		a.waypoints.append(Vector3(-11.4 * s, 4.25, 16.4 * s))
		for x in range(-30, 31, 4):
			a.waypoints.append(Vector3(x, 4.25, 16.9 * s))
		for z: float in [-12.0, -8.0, -4.0, 0.0]:
			a.waypoints.append(Vector3(25 * s, 4.25, z))
			a.waypoints.append(Vector3(25 * s, 4.25, -z))
		# Bahnsteig: Kiosk, Automaten, Bänke
		a.block(Vector3(8.5 * s, 1.35, 12.6 * s), Vector3(5.0, 2.7, 2.6), dark)
		a.put(Vector3(8.5 * s, 1.65, 11.24 * s), Vector3(4.2, 1.1, 0.08), Arena.shop_mat(Color("ffd09a"), col))
		a.put(Vector3(8.5 * s, 2.86, 12.4 * s), Vector3(5.3, 0.3, 3.2), steel)
		a.put(Vector3(8.5 * s, 0.85, 11.1 * s), Vector3(4.6, 0.1, 0.5), steel)
		a.sign_text(Vector3(8.5 * s, 2.36, 11.2 * s), 180 if s > 0 else 0, "NOODLES 24H" if s > 0 else "KAFFEE & CHROM", col, 0.42)
		for k in 3:
			a.block(Vector3((25.5 + k * 1.15) * s, 1.0, 18.3 * s), Vector3(1.05, 2.0, 0.4), dark)
			a.put(Vector3((25.5 + k * 1.15) * s, 1.15, 17.83 * s), Vector3(0.8, 1.3, 0.04), Arena.neon_mat([c1, c2, Color("8dff5a")][k], 1.5))
		for x: float in [-25.0, -15.0, 15.0, 25.0]:
			a.block(Vector3(x, 0.45, 8.6 * s), Vector3(2.6, 0.12, 0.6), steel)
			a.block(Vector3(x, 0.2, 8.6 * s), Vector3(2.2, 0.4, 0.1), dark)
		a.block(Vector3(-22 * s, 0.6, 12.2 * s), Vector3(3.0, 1.2, 0.5), conc)
		a.block(Vector3(16 * s, 0.6, 14.2 * s), Vector3(0.5, 1.2, 2.6), conc)
		a._add_prop("crate", Vector3(-28 * s, 0, 14 * s), 25, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		a._add_prop("barrier", Vector3(11 * s, -1.2, 0), 90, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
		a._add_prop("hvac", Vector3(-3 * s, 4.25, 17.9 * s), 0 if s > 0 else 180, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
		# Anzeigen und Reklame
		for x: float in [-15.0, 5.0]:
			a.put(Vector3(x * s, 6.3, 9.9 * s), Vector3(5.2, 1.1, 0.24), dark)
			a.put(Vector3(x * s, 7.5, 9.9 * s), Vector3(0.08, 1.6, 0.08), dark)
			for f: float in [0.0, 180.0]:
				a.sign_text(Vector3(x * s, 6.3, 9.9 * s + (0.13 if f == 0.0 else -0.13)), f, "LINIE 9  >  KERNSTADT  2 MIN" if s > 0 else "LINIE 4  >  HAFEN  FÄLLT AUS", Color("ffb040"), 0.34)
		a._add_billboard(Vector3(-20 * s, 6.4, 18.75 * s), 180 if s > 0 else 0, 0 if s > 0 else 1, col, Vector2(5.6, 2.6))
		a._add_billboard(Vector3(15 * s, 6.4, 18.75 * s), 180 if s > 0 else 0, 2, c2 if s > 0 else c1, Vector2(5.6, 2.6))
		a.sign_text(Vector3(0, 2.5, 18.86 * s), 180 if s > 0 else 0, "BAHNHOF NULL", cold * 0.45, 0.8)
		# Licht: Leuchtröhren unter der Decke
		for x: float in [-24.0, -8.0, 8.0, 24.0]:
			a.put(Vector3(x, 8.2, 11.5 * s), Vector3(7.0, 0.1, 0.22), Arena.neon_mat(cold, 3.2))
			a.lamp(Vector3(x, 7.0, 11.0 * s), cold, 3.4, 15.0)
			a.put(Vector3(x, 3.8, 17.0 * s), Vector3(4.0, 0.06, 0.16), Arena.neon_mat(cold, 2.4))
		a._add_jump_pad(Vector3(29.5 * s, 0, 12.0 * s), Vector3(0, 15.0, 6.0 * s), col)
		a._add_pickup(Vector3(-31 * s, 0, 11 * s), "health")
		a._add_pickup(Vector3(20 * s, 0, 11.5 * s), "shield")
		a.start(Vector3(-31.5 * s, 0, 16.8 * s))
		a.start(Vector3(31.5 * s, 0, 16.5 * s))
		a.start(Vector3(2.0 * s, 4.25, 17.0 * s))
		a.start(Vector3(-31 * s, 0, 7.0 * s))
	a.lamp(Vector3(0, 2.0, 0), Color("ffb070"), 2.2, 11.0)
	a._add_pickup(Vector3(0, -1.2, 0), "rocket" if Data.free_arms(mode) else "health")
	a._add_pickup(Vector3(25, 4.25, 0), "railgun" if Data.free_arms(mode) else "shield")
	a._add_pickup(Vector3(-25, 4.25, 0), "health")


static func _wagon(a: Arena, at: Vector3, col: Color, short := false) -> void:
	var body := _paint("metal_plate", "8a939c", 0.35, 0.5, 0.55)
	var dark := _paint("metal_plate", "1c2026", 0.5, 0.8, 0.35)
	var seat := _paint("concrete_floor", "23555f" if col.b > col.r else "6a2536", 0.7)
	var half := 8.6
	var wide := 1.5
	a.block(at + Vector3(0, -0.12, 0), Vector3(half * 2, 0.24, wide * 2), dark)
	a.block(at + Vector3(0, -0.7, 0), Vector3(half * 2 - 2.0, 0.9, 2.2), dark)
	a.block(at + Vector3(0, 2.62, 0), Vector3(half * 2, 0.26, wide * 2), body)
	a.put(at + Vector3(0, 2.8, 0), Vector3(half * 2 - 1.0, 0.16, 2.0), dark)
	a.put(at + Vector3(0, 2.46, 0), Vector3(half * 2 - 1.2, 0.05, 0.3), Arena.neon_mat(Color("e6f4ff"), 2.6))
	for z: float in [-1.0, 1.0]:
		# Wandstücke zwischen drei Türen
		for w: Array in [[-7.75, 1.7], [-3.0, 4.0], [3.0, 4.0], [7.75, 1.7]]:
			a.block(at + Vector3(w[0], 0.5, z * (wide - 0.06)), Vector3(w[1], 1.0, 0.12), body)
			a.block(at + Vector3(w[0], 2.28, z * (wide - 0.06)), Vector3(w[1], 0.44, 0.12), body)
			a.put(at + Vector3(w[0], 0.72, z * (wide + 0.01)), Vector3(w[1], 0.1, 0.03), Arena.neon_mat(col, 2.0))
			for e: float in [-0.5, 0.5]:
				a.block(at + Vector3(w[0] + e * (w[1] - 0.16), 1.5, z * (wide - 0.06)), Vector3(0.16, 1.2, 0.12), body)
			if w[1] > 2.0:
				a.block(at + Vector3(w[0], 0.42, z * (wide - 0.36)), Vector3(w[1] - 0.6, 0.12, 0.5), seat)
				a.put(at + Vector3(w[0], 0.8, z * (wide - 0.16)), Vector3(w[1] - 0.6, 0.6, 0.08), seat)
		for x: float in [-6.0, 0.0, 6.0]:
			a.block(at + Vector3(x, 2.36, z * (wide - 0.06)), Vector3(2.0, 0.28, 0.12), body)
			a.put(at + Vector3(x, 2.3, z * (wide + 0.01)), Vector3(1.6, 0.06, 0.03), Arena.neon_mat(Color("7dff8a"), 2.0))
	for x: float in [-6.0, 0.0, 6.0]:
		a.waypoints.append(at + Vector3(x, 0, 0))
		if x != 0.0:
			a.put(at + Vector3(x * 0.72, 1.3, 0), Vector3(0.05, 2.4, 0.05), _paint("metal_plate", "d8b040", 0.5, 0.4, 0.4))
	for x: float in [-1.0, 1.0]:
		a.block(at + Vector3(x * (half - 0.08), 1.25, 0), Vector3(0.16, 2.5, wide * 2 - 0.1), body)
	if not short:
		var nose := 1.0 if at.x < 0 else -1.0
		a.put(at + Vector3(nose * (half + 0.03), 1.75, 0), Vector3(0.1, 0.9, 2.2), Arena.neon_mat(Color("0a1a22"), 0.6))
		for z: float in [-1.0, 1.0]:
			a.put(at + Vector3(nose * (half + 0.05), 0.55, z), Vector3(0.1, 0.16, 0.5), Arena.neon_mat(Color("fff2d8"), 5.0))
		a.put(at + Vector3(nose * (half + 0.05), 1.05, 0), Vector3(0.08, 0.08, 2.6), Arena.neon_mat(col, 2.6))
		a.lamp(at + Vector3(0, 1.9, 0), Color("dff0ff"), 1.7, 7.5)


# --- Nachtmarkt --------------------------------------------------------------------

static func markt(a: Arena, c1: Color, c2: Color, mode: String) -> void:
	a.bounds = Rect2(-28, -28, 56, 56)
	var ground := Arena.wet_asphalt_mat(Color(0.5, 0.5, 0.56), 0.95)
	var conc := _paint("concrete_wall", "4e525c", 0.18)
	var steel := _paint("metal_plate", "4a525e", 0.28, 0.75, 0.4)
	var shutter := _paint("corrugated", "5a4c50", 0.45)
	var dark := _paint("metal_plate", "1a1d24", 0.5, 0.8, 0.6)
	var tiles := Arena.tile_mat(Color("51606a"), Color("7a1f3e"), 0.25, Vector2(0.4, 0.2))
	var house := Arena.window_mat()
	var c3 := Color("3dffb0")
	var c4 := Color("7a5cff")
	var neon: Array[Color] = [c1, c2, c3, c4, Color("35c8ff")]
	a.block(Vector3(0, -0.5, 0), Vector3(62, 1, 62), ground)

	# Häuserzeile rundum: unten Läden, oben Fenster
	var names := ["BAR", "SUSHI", "PFANDHAUS", "CHROM & CO", "HOTEL", "IMPLANTATE", "KARAOKE", "TATTOO", "RAMEN", "ARCADE", "TEE", "DROHNEN"]
	for side in 4:
		var t := _y(side * 90.0)
		a.block(t * Vector3(0, 2.2, -30.4), (Vector3(62, 4.4, 1.2) if side % 2 == 0 else Vector3(1.2, 4.4, 62)), tiles)
		a.block(t * Vector3(0, 12, -31.2), (Vector3(62, 15.4, 2.4) if side % 2 == 0 else Vector3(2.4, 15.4, 62)), house)
		a.put(t * Vector3(0, 4.45, -29.7), Vector3(58, 0.22, 0.5), dark, t)
		for i in 7:
			var x := -24.0 + i * 8.0
			var col := neon[(i + side * 2) % 5]
			a.put(t * Vector3(x, 1.5, -29.75), Vector3(4.6, 3.0, 0.14), shutter if (i + side) % 3 == 0 else Arena.shop_mat(Color("ffd2a0").lerp(col, 0.25), col), t)
			a.put(t * Vector3(x, 3.75, -29.6), Vector3(5.2, 0.9, 0.26), dark, t)
			a.put(t * Vector3(x, 3.26, -29.5), Vector3(5.2, 0.06, 0.1), Arena.neon_mat(col, 2.6), t)
			a.sign_text(t * Vector3(x, 3.75, -29.45), side * 90.0, names[(i + side * 5) % 12], col, 0.72)
			if i % 2 == 0:
				# Balkone und Klimageräte
				a.put(t * Vector3(x + 3.6, 7.0, -29.6), Vector3(3.0, 0.16, 1.0), conc, t)
				a.put(t * Vector3(x + 3.6, 7.5, -29.15), Vector3(3.0, 0.9, 0.06), steel, t)
				a.put(t * Vector3(x + 0.8, 6.2, -29.7), Vector3(0.9, 0.7, 0.5), steel, t)

	# Vier Wohnblocks
	var words := ["HOTEL", "KLINIK", "CASINO", "SAUNA"]
	for i in 4:
		var t := _y(i * 90.0)
		var at := t * Vector3(16, 0, 16)
		var col := neon[i]
		a.block(at + Vector3(0, 1.9, 0), Vector3(11, 3.8, 11), tiles)
		a.block(at + Vector3(0, 11, 0), Vector3(11.6, 14.4, 11.6), house)
		a.put(at + Vector3(0, 3.95, 0), Vector3(12.4, 0.3, 12.4), dark)
		a.put(at + Vector3(0, 3.76, 0), Vector3(12.44, 0.06, 12.44), Arena.neon_mat(col, 2.3))
		for k in 4:
			var u := _y(k * 90.0)
			a.put(at + u * Vector3(-2.6, 1.35, -5.55), Vector3(3.4, 2.7, 0.12), shutter if (k + i) % 3 == 0 else Arena.shop_mat(Color("ffcf9a").lerp(col, 0.2), neon[(k + i) % 5]), u)
			a.put(at + u * Vector3(2.4, 1.2, -5.55), Vector3(1.3, 2.4, 0.1), dark, u)
			a.put(at + u * Vector3(-2.6, 2.95, -6.0), Vector3(3.8, 0.12, 1.2), _paint("corrugated", ["8a2a4a", "2a6a7a", "8a6a20", "4a3a8a"][(i + k) % 4], 0.5), u * Basis(Vector3.RIGHT, -0.25))
		# Hochkant-Leuchtreklame an der Ecke zum Platz
		var corner := t * Vector3(9.3, 0, 12.2)
		a.put(corner + Vector3(0, 8.2, 0), (Vector3(1.3, 6.8, 0.3) if i % 2 == 1 else Vector3(1.3, 6.8, 0.3)), dark, t)
		for f: float in [0.0, 180.0]:
			a.sign_text(corner + _y(i * 90.0 + f) * Vector3(0, 0, 0.17) + Vector3(0, 8.2, 0), i * 90.0 + f, words[i], neon[(i + 1) % 5], 1.05, true)
		a.lamp(corner + Vector3(0, 6.0, 0) - corner.normalized() * 1.5, neon[(i + 1) % 5], 3.0, 13.0)

	# Niedrige Läden mit begehbarem Dach, Rampen von außen, Brücken zur Mitte
	for i in 4:
		var t := _y(i * 90.0)
		var col := neon[(i + 2) % 5]
		var flip := i % 2 == 1
		a.block(t * Vector3(16, 1.75, 0), Vector3(7, 3.5, 8) if flip else Vector3(8, 3.5, 7), conc)
		a.block(t * Vector3(16, 3.6, 0), Vector3(7.6, 0.2, 8.6) if flip else Vector3(8.6, 0.2, 7.6), steel)
		for z: float in [-1.0, 1.0]:
			a.put(t * Vector3(16, 1.3, 3.55 * z), Vector3(6.6, 2.2, 0.1), Arena.shop_mat(Color("ffdcb0").lerp(col, 0.15), col), t)
			a.put(t * Vector3(16, 2.85, 3.62 * z), Vector3(7.4, 0.6, 0.2), dark, t)
			a.sign_text(t * Vector3(16, 2.85, 3.74 * z), i * 90.0 + (0.0 if z > 0 else 180.0), ["RAMEN", "BYTE BAR", "TOFU", "E-GARAGE"][i], col, 0.5)
			a.put(t * Vector3(16, 3.4, 3.85 * z), Vector3(8.6, 0.06, 0.08), Arena.neon_mat(col, 2.4), t)
			# Stufenlose Theke als Deckung
			a.block(t * Vector3(16, 0.5, 4.6 * z), Vector3(0.7, 1.0, 5.0) if flip else Vector3(5.0, 1.0, 0.7), dark)
		a.slope(t * Vector3(27.2, 0, 0), t * Vector3(20.1, 3.7, 0), 3.0, steel, col)
		a.block(t * Vector3(7.7, 3.55, 0), Vector3(2.8, 0.3, 9.0) if flip else Vector3(9.0, 0.3, 2.8), steel)
		for z: float in [-1.3, 1.3]:
			a.rail(t * Vector3(3.6, 3.7, z), t * Vector3(11.8, 3.7, z), steel, col, 0.4)
		for x: float in [3.2, 6.0, 9.0, 12.5, 16.0, 19.0]:
			a.waypoints.append(t * Vector3(x, 3.7, 0))
		a._add_prop("hvac", t * Vector3(17.6, 3.7, 2.2), i * 90.0, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
		a._add_prop("crate", t * Vector3(14.0, 3.7, -2.6), i * 90.0 + 15, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		# Marktstände auf dem Platz und in den Gassen
		_stall(a, t * Vector3(6.6, 0, 7.4), i * 90.0 + 45.0, neon[i])
		_stall(a, t * Vector3(25.6, 0, 12.0), i * 90.0 + 90.0, neon[(i + 3) % 5])
		_stall(a, t * Vector3(24.6, 0, -13.5), i * 90.0 + 90.0, neon[(i + 1) % 5])
		a._add_prop("barrel", t * Vector3(21.4, 0, 6.2), 40.0 * i, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))
		# Lampions über den Gassen
		for k in 6:
			var p := t * Vector3(-7.5 + k * 3.0, 6.3 - 0.9 * sin(PI * (k + 0.5) / 6.0), 9.6)
			a.put(p, Vector3(0.34, 0.44, 0.34), Arena.neon_mat(Color("ff5a3a") if k % 2 else Color("ffb04a"), 2.2), _y(20.0 * k))
			a.put(p + Vector3(0, 0.3, 0), Vector3(0.12, 0.2, 0.12), dark)
			a.put(t * Vector3(-6.0 + k * 3.0, 6.62 - 0.8 * sin(PI * (k + 1.0) / 6.0), 9.6), Vector3(3.0, 0.025, 0.025), dark, t)
		a.lamp(t * Vector3(24.8, 4.0, 13.0), neon[(i + 3) % 5], 2.6, 12.0)
		a.lamp(t * Vector3(16, 2.6, 6.8), col.lerp(Color("ffcf9a"), 0.5), 2.4, 9.0)
		a._add_jump_pad(t * Vector3(9.4, 0, 3.6), t * Vector3(0, 14.4, -7.0), col)
		a.start(t * Vector3(26, 0, 26))
		a.start(t * Vector3(17, 3.7, -1.0))
		a._add_pickup(t * Vector3(26.0, 0, -5.5), ["health", "shield"][i % 2])

	# Mitte: Podest auf Stützen mit Hologramm darüber
	a.block(Vector3(0, 3.55, 0), Vector3(7.2, 0.3, 7.2), steel)
	for i in 4:
		var t := _y(i * 90.0)
		a.block(t * Vector3(3.0, 1.7, 3.0), Vector3(0.6, 3.4, 0.6), conc)
		a.put(t * Vector3(3.0, 1.7, 3.0), Vector3(0.66, 0.1, 0.66), Arena.neon_mat(c1, 2.4))
		a.put(t * Vector3(3.62, 3.55, 0), Vector3(0.06, 0.1, 7.2), Arena.neon_mat(c1, 2.2), t)
		a.waypoints.append(t * Vector3(2.4, 3.7, 2.4))
	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.7 + i * 0.7
		tm.outer_radius = tm.inner_radius + 0.09
		ring.mesh = tm
		ring.material_override = Arena.neon_mat(neon[i], 2.6)
		ring.position = Vector3(0, 9.0 + i * 0.7, 0)
		a.add_child(ring)
		a.holo_rings.append(ring)
	a.sign_text(Vector3(0, 7.2, 0.0), 0, "NACHTMARKT", c2, 1.3)
	a.sign_text(Vector3(0, 7.2, -0.02), 180, "NACHTMARKT", c2, 1.3)
	a.lamp(Vector3(0, 6.4, 0), c1, 3.4, 16.0)
	a.lamp(Vector3(0, 2.4, 0), Color("ffb878"), 2.4, 10.0)
	a._add_pickup(Vector3(0, 3.7, 0), "railgun" if Data.free_arms(mode) else "shield")
	a._add_pickup(Vector3(0, 0, 0), "rocket" if Data.free_arms(mode) else "health")


static func _stall(a: Arena, at: Vector3, yaw_deg: float, col: Color) -> void:
	var t := _y(yaw_deg)
	var wood := _paint("concrete_floor", "6a4a34", 0.6)
	var cloth := _paint("concrete_floor", col.lerp(Color("20202a"), 0.35).to_html(false), 0.6)
	var dark := _paint("metal_plate", "1a1d24", 0.5, 0.8, 0.6)
	a.block(at + Vector3(0, 0.5, 0), Vector3(3.0, 1.0, 1.1), wood, t)
	a.put(at + Vector3(0, 1.04, 0), Vector3(3.2, 0.08, 1.3), dark, t)
	for x: float in [-1.5, 1.5]:
		for z: float in [-0.9, 0.9]:
			a.put(at + t * Vector3(x, 1.3, z), Vector3(0.07, 2.6, 0.07), dark)
	for k in 6:
		a.put(at + t * Vector3(-1.5 + k * 0.6, 2.66, 0), Vector3(0.6, 0.06, 2.5), cloth if k % 2 else _paint("concrete_floor", "c8c4bc", 0.6), t * Basis(Vector3.RIGHT, 0.16))
	a.put(at + t * Vector3(0, 2.36, 0.95), Vector3(2.9, 0.06, 0.06), Arena.neon_mat(col, 2.8), t)
	a.put(at + t * Vector3(0, 2.36, -0.95), Vector3(2.9, 0.06, 0.06), Arena.neon_mat(col, 2.8), t)
	for k in 5:
		var h := 0.16 + 0.07 * ((k * 3) % 4)
		a.put(at + t * Vector3(-1.2 + k * 0.6, 1.08 + h * 0.5, 0.15 * ((k % 3) - 1)), Vector3(0.4, h, 0.5), [wood, cloth, dark, _paint("container", "9a6a22", 0.5), Arena.neon_mat(col, 1.2)][k], t * _y(k * 9.0))


# --- Hochhausdächer ------------------------------------------------------------------

static func dach(a: Arena, c1: Color, c2: Color, mode: String) -> void:
	a.deadly = true
	a.bounds = Rect2(-36, -36, 72, 72)
	var conc := _paint("concrete_floor", "6e6a72", 0.2)
	var edge := _paint("concrete_wall", "5a5660", 0.25)
	var steel := _paint("metal_plate", "5a5f6c", 0.28, 0.75, 0.4)
	var dark := _paint("metal_plate", "20222a", 0.5, 0.8, 0.35)
	var white := _paint("concrete_floor", "d8d4cc", 0.4)
	var tank := _paint("corrugated", "7a4a34", 0.35)

	_roof(a, Vector3(0, 0, 0), Vector2(24, 24), conc, edge, c1, [[0, -6, 4.2], [0, 6, 4.2], [1, 0, 4.2], [2, -6, 4.2], [2, 6, 4.2], [3, 0, 4.2]])
	# Landeplatz in der Mitte
	for k in 24:
		var t := _y(k * 15.0)
		a.put(t * Vector3(4.6, 0.012, 0), Vector3(0.22, 0.024, 1.24), Arena.neon_mat(c2, 1.5), t)
	for x: float in [-1.3, 1.3]:
		a.put(Vector3(x, 0.012, 0), Vector3(0.55, 0.024, 3.6), white)
	a.put(Vector3(0, 0.012, 0), Vector3(2.1, 0.024, 0.55), white)

	for s: float in [-1.0, 1.0]:
		var col := c1 if s > 0 else c2
		var other := c2 if s > 0 else c1
		# Nord- und Süddach liegen höher, Ost und West tiefer
		var north := Vector3(0, 2.4, 28 * s)
		_roof(a, north, Vector2(26, 14), conc, edge, col, [[2 if s > 0 else 0, -6, 4.2], [2 if s > 0 else 0, 6, 4.2], [1 if s > 0 else 3, 0, 4.4]])
		for x: float in [-6.0, 6.0]:
			a.slope(Vector3(x, 0, 11.9 * s), Vector3(x, 2.4, 21.1 * s), 3.4, steel, col)
		var east := Vector3(30 * s, -2.0, 0)
		_roof(a, east, Vector2(14, 24), conc, edge, other, [[3 if s > 0 else 1, 0, 4.4], [0 if s > 0 else 2, 0, 4.4]])
		a.slope(Vector3(11.9 * s, 0, 0), Vector3(23.1 * s, -2.0, 0), 3.8, steel, other)
		# Eckturm verbindet Hochdach und Tiefdach
		var tower := Vector3(30 * s, 4.6, 28 * s)
		_roof(a, tower, Vector2(11, 11), conc, edge, c2, [[3 if s > 0 else 1, 0, 4.4], [2 if s > 0 else 0, 0, 4.4]])
		a.slope(Vector3(12.9 * s, 2.4, 28 * s), Vector3(24.6 * s, 4.6, 28 * s), 3.4, steel, c2)
		a.slope(Vector3(30 * s, -2.0, 11.9 * s), Vector3(30 * s, 4.6, 22.6 * s), 3.4, steel, col)

		# Deckung: Klimageräte, Aufbauten, Wassertank
		a.block(Vector3(8.2 * s, 1.3, 8.4 * s), Vector3(3.6, 2.6, 3.0), edge)
		a.put(Vector3(8.2 * s, 2.7, 8.4 * s), Vector3(4.0, 0.2, 3.4), dark)
		a.put(Vector3(8.2 * s, 1.1, 6.86 * s), Vector3(1.1, 2.2, 0.08), dark)
		a.put(Vector3(8.2 * s, 2.36, 6.84 * s), Vector3(1.2, 0.08, 0.1), Arena.neon_mat(col, 2.6))
		a._add_prop("hvac", Vector3(-6.8 * s, 0, 4.6 * s), 0, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
		a._add_prop("hvac", Vector3(-8.6 * s, 0, 8.8 * s), 90, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
		a._add_prop("barrier", Vector3(1.0 * s, 0, 7.6 * s), 10, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
		a._add_prop("crate", Vector3(6.8 * s, 0, -4.6 * s), 25, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		a._add_prop("hvac", north + Vector3(-1.0 * s, 0, -1.0 * s), 0, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
		a._add_prop("barrier", north + Vector3(7.5 * s, 0, 0), 90, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
		a._add_prop("generator", north + Vector3(-9.5 * s, 0, 3.6 * s), 20, Vector3(1.4, 1.1, 1.0), Vector3(0, 0.55, 0))
		_tank(a, north + Vector3(-9.6 * s, 0, -2.2 * s), tank, dark)
		a._add_prop("hvac", east + Vector3(0, 0, -5.0 * s), 90, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))
		a._add_prop("crate", east + Vector3(-3.6 * s, 0, 5.4 * s), 70, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		a.block(east + Vector3(2.6 * s, 0.7, 2.0 * s), Vector3(0.5, 1.4, 4.4), edge)
		for k in 3:
			# Solarpaneele als niedrige Deckung
			a.block(east + Vector3((-3.0 + k * 3.0) * s, 0.75, -9.2 * s), Vector3(2.6, 0.1, 1.9), Arena.neon_mat(Color("10224a"), 0.35), Basis(Vector3.RIGHT, 0.55 * s))
			a.put(east + Vector3((-3.0 + k * 3.0) * s, 0.35, -9.2 * s), Vector3(0.12, 0.7, 0.12), dark)
		a._add_prop("crate", tower + Vector3(2.4 * s, 0, 2.2 * s), 40, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		# Antenne und große Leuchtreklame
		a.block(tower + Vector3(-3.6 * s, 6.0, 3.6 * s), Vector3(0.35, 12, 0.35), dark)
		for k in 3:
			a.put(tower + Vector3(-3.6 * s, 6.0 + k * 2.4, 3.6 * s), Vector3(2.0 - k * 0.5, 0.08, 0.08), dark, _y(45.0 * k))
		a.put(tower + Vector3(-3.6 * s, 12.1, 3.6 * s), Vector3(0.3, 0.3, 0.3), Arena.neon_mat(Color("ff2020"), 5.0))
		a._add_billboard(north + Vector3(0, 4.6, 6.4 * s), 180 if s > 0 else 0, 0 if s > 0 else 2, col, Vector2(11.0, 5.0))
		for x: float in [-4.0, 4.0]:
			a.block(north + Vector3(x, 1.1, 6.5 * s), Vector3(0.3, 2.2, 0.3), dark)
		a._add_streetlamp(Vector3(-10.4 * s, 0, -10.4 * s), 45.0 if s > 0 else -135.0, Color("ffd2a0"), 4.6)
		a.lamp(east + Vector3(0, 3.6, 3.0 * s), other, 2.4, 12.0)
		a.lamp(tower + Vector3(0, 3.4, 0), c2, 2.2, 10.0)
		a._add_jump_pad(Vector3(-10.0 * s, 0, 10.2 * s), Vector3(0, 13.6, 0), col)
		a._add_jump_pad(east + Vector3(4.6 * s, 0, 8.8 * s), Vector3(0, 13.6, 0), other)

		a._add_pickup(north + Vector3(3.6 * s, 0, 2.6 * s), "health")
		a._add_pickup(east + Vector3(-4.6 * s, 0, -5.6 * s), "shield")
		a._add_pickup(tower + Vector3(0, 0, 0), ("railgun" if s > 0 else "rocket") if Data.free_arms(mode) else "shield")
		a.start(north + Vector3(-7.0 * s, 0, 3.4 * s))
		a.start(east + Vector3(4.6 * s, 0, 5.4 * s))
		a.start(Vector3(-9.8 * s, 0, 1.8 * s))
		a.start(tower + Vector3(3.4 * s, 0, -2.6 * s))
	a._add_pickup(Vector3(0, 0, 3.0), "health")


## Dach mit Brüstung ringsum. gaps: [Seite, Stelle, Breite]; Seite 0 = +z, 1 = +x, 2 = -z, 3 = -x
static func _roof(a: Arena, at: Vector3, size: Vector2, top: Material, edge: Material, glow: Color, gaps: Array) -> void:
	a.block(at + Vector3(0, -0.3, 0), Vector3(size.x, 0.6, size.y), top)
	a.block(at + Vector3(0, -30.6, 0), Vector3(size.x - 0.5, 60, size.y - 0.5), Arena.window_mat())
	a.put(at + Vector3(0, -0.62, 0), Vector3(size.x + 0.12, 0.1, size.y + 0.12), Arena.neon_mat(glow, 2.4))
	for side in 4:
		var along := size.x if side % 2 == 0 else size.y
		var out := (size.y if side % 2 == 0 else size.x) * 0.5 - 0.15
		var cuts := []
		for g: Array in gaps:
			if int(g[0]) == side:
				cuts.append([float(g[1]) - float(g[2]) * 0.5, float(g[1]) + float(g[2]) * 0.5])
		cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var from := -along * 0.5
		cuts.append([along * 0.5, along * 0.5])
		for c: Array in cuts:
			var length := float(c[0]) - from
			if length > 0.2:
				var m := from + length * 0.5
				var p := Vector3(m, 0.35, out) if side == 0 else (Vector3(out, 0.35, m) if side == 1 else (Vector3(m, 0.35, -out) if side == 2 else Vector3(-out, 0.35, m)))
				var sz := Vector3(length, 0.7, 0.3) if side % 2 == 0 else Vector3(0.3, 0.7, length)
				a.block(at + p, sz, edge)
				a.put(at + p + Vector3(0, 0.37, 0), sz * Vector3(1, 0, 1) + (Vector3(0, 0.05, -0.2) if side % 2 == 0 else Vector3(-0.2, 0.05, 0)), Arena.neon_mat(glow, 1.8))
			from = float(c[1])


static func _tank(a: Arena, at: Vector3, mat: Material, dark: Material) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			a.put(at + Vector3(x, 0.8, z), Vector3(0.16, 1.6, 0.16), dark)
	a.block(at + Vector3(0, 0.8, 0), Vector3(2.2, 1.6, 2.2), null)
	for k in 3:
		a.block(at + Vector3(0, 2.9, 0), Vector3(2.75, 2.6, 1.6), mat, _y(k * 60.0), k == 0)
		a.put(at + Vector3(0, 4.3, 0), Vector3(2.3, 0.3, 1.3), dark, _y(k * 60.0))


## Industriehalle mit umlaufenden Wegen und mehreren Deckungen.
static func fabrik(a: Arena, c1: Color, c2: Color, mode: String) -> void:
	a.bounds = Rect2(-32, -21, 64, 42)
	var ground := _paint("concrete_floor", "a4a9b0", 0.16, 0.8, 0.0)
	var wall := _paint("corrugated", "94a4b2", 0.3, 0.85, 0.1)
	var plinth := _paint("concrete_wall", "6c727a", 0.2)
	var conc := _paint("concrete_wall", "474d56", 0.2)
	var steel := _paint("metal_plate", "8d99a5", 0.28, 0.8, 0.12)
	var dark := _paint("metal_plate", "454c56", 0.5, 0.85, 0.12)
	var paint := _paint("metal_plate", "ff9a2c", 0.3, 0.75, 0.05)
	var teal := _paint("metal_plate", "52b0c4", 0.3, 0.75, 0.05)
	var pale := _paint("concrete_wall", "a9b4bf", 0.25)
	var warn := _paint("concrete_floor", "f0c02a", 0.6, 1.0, 0.0)
	var melt := Color("ff6a1a")
	var cold := Color("d8ebff")

	# Halle
	a.block(Vector3(0, -0.5, 0), Vector3(66, 1, 44), ground)
	a.block(Vector3(0, 10.5, 0), Vector3(66, 1, 44), conc)
	for i in 9:
		a.put(Vector3(-32 + i * 8, 9.7, 0), Vector3(0.5, 0.7, 42), dark)
	for z: float in [-7.0, 7.0]:
		a.put(Vector3(0, 9.45, z), Vector3(64, 0.35, 0.35), paint)

	# Reaktor in der Mitte, geht bis unters Dach
	for turn: float in [0.0, 45.0]:
		a.block(Vector3(0, 0.3, 0), Vector3(6.0, 0.6, 6.0), steel, _y(turn))
		a.block(Vector3(0, 5.0, 0), Vector3(3.6, 10.0, 3.6), dark, _y(turn))
		for y: float in [1.5, 3.3, 5.8, 7.6]:
			a.put(Vector3(0, y, 0), Vector3(3.76, 0.16, 3.76), Arena.neon_mat(c1, 2.4), _y(turn))
		for y: float in [2.4, 6.7]:
			a.put(Vector3(0, y, 0), Vector3(3.9, 0.9, 1.5), teal, _y(turn))
			a.put(Vector3(0, y, 0), Vector3(1.5, 0.9, 3.9), teal, _y(turn))
		a.put(Vector3(0, 9.0, 0), Vector3(4.6, 1.2, 4.6), steel, _y(turn))
		a.put(Vector3(0, 0.62, 0), Vector3(6.05, 0.05, 6.05), Arena.neon_mat(c1, 1.4), _y(turn))
		a.put(Vector3(0, 0.66, 0), Vector3(5.8, 0.05, 5.8), steel, _y(turn))

	for s: float in [-1.0, 1.0]:
		var col := c1 if s > 0 else c2
		# Wände mit Sockel, Stützen und Rohren
		a.block(Vector3(0, 5, 21.5 * s), Vector3(66, 10, 1), wall)
		a.block(Vector3(32.5 * s, 5, 0), Vector3(1, 10, 44), wall)
		a.put(Vector3(0, 0.6, 20.96 * s), Vector3(64, 1.2, 0.12), plinth)
		a.put(Vector3(31.96 * s, 0.6, 0), Vector3(0.12, 1.2, 42), plinth)
		for i in 9:
			a.put(Vector3(-32 + i * 8, 5, 20.9 * s), Vector3(0.5, 10, 0.3), dark)
		for p: Array in [[7.9, 0.36, paint], [8.45, 0.26, teal], [8.85, 0.2, steel]]:
			a.put(Vector3(0, p[0], 20.7 * s), Vector3(64, p[1], p[1]), p[2])
			a.put(Vector3(31.7 * s, p[0], 0), Vector3(p[1], p[1], 42), p[2])

		# Hochofen an der Stirnwand
		a.put(Vector3(31.9 * s, 3.0, 0), Vector3(0.5, 5.2, 9.0), dark)
		a.put(Vector3(31.62 * s, 2.9, 0), Vector3(0.1, 3.4, 7.2), Arena.neon_mat(melt, 1.7))
		for k in 9:
			a.put(Vector3(31.5 * s, 2.9, -3.6 + k * 0.9), Vector3(0.16, 3.5, 0.2), dark)
		for y: float in [1.1, 2.9, 4.7]:
			a.put(Vector3(31.48 * s, y, 0), Vector3(0.2, 0.22, 7.6), dark)
		a.sign_text(Vector3(31.6 * s, 6.3, 0), -90.0 * s, "OFEN 1" if s > 0 else "OFEN 2", melt, 1.0)
		a.lamp(Vector3(29.6 * s, 2.8, 0), melt, 3.2, 12.0)

		# Glutrinne unter der Brücke, bündig im Boden
		a.put(Vector3(12 * s, 0.015, 0), Vector3(2.0, 0.03, 27.0), dark)
		a.put(Vector3(12 * s, 0.03, 0), Vector3(1.1, 0.03, 26.4), Arena.neon_mat(melt, 1.5))
		for k in 14:
			a.put(Vector3(12 * s, 0.05, -13 + k * 2.0), Vector3(1.9, 0.05, 0.14), dark)
		for e: float in [-1.25, 1.25]:
			a.put(Vector3(12 * s + e, 0.012, 0), Vector3(0.3, 0.024, 27.0), warn)
		a.lamp(Vector3(12 * s, 1.6, 7.5 * s), melt, 2.0, 9.0)

		# Galerie, Brücke und Steg am Reaktor
		a.block(Vector3(0, 4.0, 19.1 * s), Vector3(64, 0.4, 3.8), steel)
		a.block(Vector3(12 * s, 4.0, 0), Vector3(3.4, 0.4, 34.4), steel)
		a.block(Vector3(0, 4.0, 4.4 * s), Vector3(20.6, 0.4, 2.6), steel)
		a.put(Vector3(0, 3.77, 19.1 * s), Vector3(64, 0.06, 3.6), pale)
		a.put(Vector3(12 * s, 3.77, 0), Vector3(3.2, 0.06, 34), pale)
		a.put(Vector3(0, 3.77, 4.4 * s), Vector3(20.4, 0.06, 2.4), pale)
		a.put(Vector3(0, 3.86, 17.14 * s), Vector3(64, 0.34, 0.14), paint)
		for x: float in [-28.0, -8.0, 8.0, 28.0]:
			a.block(Vector3(x, 1.9, 17.5 * s), Vector3(0.4, 3.8, 0.4), paint)
			a.put(Vector3(x, 3.4, 18.3 * s), Vector3(0.24, 0.24, 2.0), paint, Basis(Vector3.RIGHT, -0.5 * s))
		for r: Array in [[-32.0, -21.5], [-18.3, -13.7], [-10.3, 10.3], [13.7, 32.0]]:
			a.rail(Vector3(float(r[0]) * s, 4.2, 17.25 * s), Vector3(float(r[1]) * s, 4.2, 17.25 * s), steel, col)
		for r: Array in [[-17.2, -5.7], [-3.1, 3.1], [5.7, 17.2]]:
			a.rail(Vector3(10.35 * s, 4.2, float(r[0])), Vector3(10.35 * s, 4.2, float(r[1])), steel, col)
		a.rail(Vector3(13.65 * s, 4.2, -17.2), Vector3(13.65 * s, 4.2, 17.2), steel, col)
		a.rail(Vector3(-10.3, 4.2, 5.65 * s), Vector3(10.3, 4.2, 5.65 * s), steel, col)
		# Rampe zur Galerie
		a.slope(Vector3(-30.0 * s, 0, 15.4 * s), Vector3(-21.5 * s, 4.2, 15.4 * s), 2.8, steel, col, pale)
		a.block(Vector3(-19.9 * s, 4.0, 15.6 * s), Vector3(3.2, 0.4, 3.3), steel)
		a.put(Vector3(-18.35 * s, 2.0, 14.3 * s), Vector3(0.3, 3.8, 0.3), paint)
		a.waypoints.append(Vector3(-19.9 * s, 4.2, 15.6 * s))
		a.waypoints.append(Vector3(-19.9 * s, 4.2, 18.6 * s))
		for x in range(-30, 31, 4):
			a.waypoints.append(Vector3(x, 4.2, 19.0 * s))
		for z in range(-16, 17, 4):
			a.waypoints.append(Vector3(12 * s, 4.2, z))
		for x: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
			a.waypoints.append(Vector3(x, 4.2, 4.4 * s))

		# Förderband mit Fracht und Prüfbogen
		a.block(Vector3(-21 * s, 0.5, 5.5 * s), Vector3(14, 1.0, 2.0), dark)
		a.put(Vector3(-21 * s, 1.02, 5.5 * s), Vector3(13.8, 0.06, 1.6), conc)
		for e: float in [-0.95, 0.95]:
			a.put(Vector3(-21 * s, 1.05, 5.5 * s + e), Vector3(14.1, 0.16, 0.14), paint)
			a.put(Vector3(-21 * s, 0.55, 5.5 * s + e * 1.07), Vector3(13.6, 0.07, 0.04), Arena.neon_mat(col, 2.0))
			a.block(Vector3(-20 * s, 1.6, 5.5 * s + e * 1.45), Vector3(0.7, 3.2, 0.35), teal)
		for k in 15:
			a.put(Vector3((-27.6 + k * 0.94) * s, 1.06, 5.5 * s), Vector3(0.1, 0.05, 1.5), steel)
		a.put(Vector3(-20 * s, 3.3, 5.5 * s), Vector3(1.0, 0.5, 3.4), teal)
		a.put(Vector3(-20 * s, 3.03, 5.5 * s), Vector3(0.5, 0.06, 2.2), Arena.neon_mat(col, 3.0))
		for b: Array in [[-26.2, 0.95, paint], [-23.4, 0.8, steel], [-17.0, 1.05, teal]]:
			var d: float = b[1]
			a.block(Vector3(float(b[0]) * s, 1.05 + d * 0.5, 5.5 * s), Vector3(d, d, d), b[2], _y(12.0 * d))
			a.put(Vector3(float(b[0]) * s, 1.05 + d * 0.5, 5.5 * s), Vector3(d + 0.03, 0.1, d + 0.03), dark, _y(12.0 * d))

		# Presse mit leuchtendem Werkstück
		var m := Vector3(21.5 * s, 0, 10.0 * s)
		a.block(m + Vector3(0, 0.6, 0), Vector3(5.2, 1.2, 3.6), dark)
		a.block(m + Vector3(0, 3.3, 0), Vector3(5.2, 1.4, 3.6), teal)
		for x: float in [-2.2, 2.2]:
			a.block(m + Vector3(x, 1.95, 0), Vector3(0.8, 1.5, 3.4), teal)
		a.put(m + Vector3(0, 2.35, 0), Vector3(2.2, 0.6, 2.2), steel)
		a.put(m + Vector3(0, 1.32, 0), Vector3(1.8, 0.24, 1.8), Arena.neon_mat(melt, 2.6))
		for e: float in [-1.82, 1.82]:
			a.put(m + Vector3(0, 3.3, e), Vector3(4.4, 0.12, 0.04), Arena.neon_mat(col, 2.2))
			a.put(m + Vector3(0, 0.3, e), Vector3(5.0, 0.22, 0.04), warn)
		for x: float in [-1.4, 1.4]:
			a.put(m + Vector3(x, 6.6, 0), Vector3(0.5, 5.4, 0.5), steel)
		a.sign_text(m + Vector3(0, 3.62, -1.84 * s), 180 if s > 0 else 0, "PRESSE 0%d" % (3 if s > 0 else 7), Color("ffd9a0") * 0.6, 0.4)

		# Deckung am Boden
		_tank(a, Vector3(-5.5 * s, 0, 11.0 * s), teal, dark)
		a.block(Vector3(5.6 * s, 0.6, 9.6 * s), Vector3(3.2, 1.2, 0.5), plinth)
		a.block(Vector3(17.5 * s, 0.6, 1.8 * s), Vector3(0.5, 1.2, 3.0), plinth)
		a._add_prop("server_rack", Vector3(3.2 * s, 0, 20.3 * s), 180 if s > 0 else 0, Vector3(1.0, 2.1, 1.0), Vector3(0, 1.05, 0))
		a._add_prop("generator", Vector3(-13.6 * s, 0, 19.4 * s), 20, Vector3(1.4, 1.1, 1.0), Vector3(0, 0.55, 0))
		a._add_prop("crate", Vector3(-7.6 * s, 0, 5.0 * s), 35, Vector3(1.5, 0.9, 1.0), Vector3(0, 0.45, 0))
		a._add_prop("barrel", Vector3(25.4 * s, 0, 11.4 * s), 10, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))
		a._add_prop("barrel", Vector3(25.9 * s, 0, 10.5 * s), 60, Vector3(0.7, 1.1, 0.7), Vector3(0, 0.55, 0))
		a._add_prop("barrier", Vector3(-25.0 * s, 0, 10.6 * s), 12, Vector3(2.4, 1.05, 0.7), Vector3(0, 0.52, 0))
		a._add_prop("hvac", Vector3(20.0 * s, 4.2, 20.0 * s), 0 if s > 0 else 180, Vector3(2.5, 1.4, 1.5), Vector3(0, 0.7, 0))

		# Laufwege auf dem Boden, Reklame, Schrift
		for z: float in [8.0, 13.4]:
			a.put(Vector3(-0.0, 0.012, z * s), Vector3(20.0, 0.024, 0.14), warn)
		a._add_billboard(Vector3(-16 * s, 6.5, 20.75 * s), 180 if s > 0 else 0, 1 if s > 0 else 2, col, Vector2(5.0, 2.4))
		a.sign_text(Vector3(6 * s, 6.6, 20.85 * s), 180 if s > 0 else 0, "CHROMWERK 7", cold * 0.6, 1.3)

		# Licht
		for x: float in [-24.0, -8.0, 8.0, 24.0]:
			a.put(Vector3(x, 9.2, 11.0 * s), Vector3(6.0, 0.12, 0.3), Arena.neon_mat(cold, 3.2))
			a.lamp(Vector3(x, 7.4, 11.0 * s), cold, 5.6, 19.0)
			a.put(Vector3(x, 3.7, 19.1 * s), Vector3(3.6, 0.06, 0.16), Arena.neon_mat(cold, 2.4))
		a.lamp(Vector3(3.6 * s, 2.2, 3.6 * s), c1, 2.6, 10.0)

		a._add_jump_pad(Vector3(-1.0 * s, 0, 14.8 * s), Vector3(0, 15.0, 5.0 * s), col)
		a._add_pickup(Vector3(-22.0 * s, 0, -4.0 * s), "health")
		a._add_pickup(Vector3(17.5 * s, 0, 15.0 * s), "shield")
		a.start(Vector3(-29.0 * s, 0, 19.2 * s))
		a.start(Vector3(29.0 * s, 0, 17.6 * s))
		a.start(Vector3(-29.0 * s, 0, -2.5 * s))
		a.start(Vector3(4.0 * s, 4.2, 19.0 * s))
	a._add_pickup(Vector3(0, 4.2, 4.4), "railgun" if Data.free_arms(mode) else "shield")
	a._add_pickup(Vector3(0, 0, -10.8), "rocket" if Data.free_arms(mode) else "health")
	a._add_pickup(Vector3(0, 4.2, -4.4), "health")
