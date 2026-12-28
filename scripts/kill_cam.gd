class_name KillCam
extends Node3D
## Zeichnet die letzten Sekunden auf und zeigt nach dem eigenen Aus, wie es dazu kam: über die Schulter des Gegners.
## Läuft auf jedem Gerät für sich, übers Netz geht dafür nichts Zusätzliches.

static var enabled := true

const KEEP := 6.0  # Sekunden Aufzeichnung
const LEAD := 0.4  # Pause vor der Wiederholung
const SPAN := 1.8  # So weit geht sie zurück
const TAIL := 0.3  # und so lange läuft sie danach weiter

var game: Node3D
var active := false
var killer: Fighter
var victim: Fighter

var _now := 0.0
var _skip := false
var _frames: Array[Array] = []  # [Zeit, {Figur: [Ort, Blick quer, Blick hoch, Waffe]}]
var _shots: Array[Dictionary] = []  # {t, fid, weapon, to: Punkte, pid, from}
var _wait := 0.0
var _died := 0.0
var _head := 0.0
var _at := 0
var _push := Vector3.ZERO
var _force := 1.0
var _fell := false
var _ghosts := {}  # Figur -> {node, weapon, pos}
var _cam: Camera3D
var _look := Vector2.ZERO


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Jeden zweiten Physikschritt ein Bild, das reicht mit Zwischenwerten für eine weiche Wiederholung
func record(dt: float) -> void:
	_now += dt
	_skip = not _skip
	if _skip:
		return
	var row := {}
	for f: Fighter in game.fighters:
		if f.alive:
			row[f.fid] = [f.global_position, f.yaw, f.pitch, f.weapon_idx]
	_frames.append([_now, row])
	while _frames.size() > 2 and _frames[0][0] < _now - KEEP:
		_frames.pop_front()
		_at = maxi(0, _at - 1)
	while not _shots.is_empty() and _shots[0].t < _now - KEEP:
		_shots.pop_front()


func shot(fid: int, weapon: int, to: Array) -> void:
	_shots.append({"t": _now, "fid": fid, "weapon": weapon, "to": to, "pid": 0})


func bolt(pid: int, fid: int, weapon: int) -> void:
	_shots.append({"t": _now, "fid": fid, "weapon": weapon, "to": [], "pid": pid})


func boom(pid: int, pos: Vector3) -> void:
	for s in _shots:
		if s.pid == pid:
			s.to = [pos]
			s.fly = maxf(0.03, _now - s.t)


func arm(who: Fighter, by: Fighter, push: Vector3, force: float) -> void:
	stop()
	if not enabled:
		return
	victim = who
	killer = by
	_push = push
	_force = force
	_died = _now
	_wait = LEAD


func stop() -> void:
	if active:
		if is_instance_valid(killer):
			killer.replayed = false
			if is_instance_valid(killer.body_mesh):
				killer.body_mesh.visible = true
		if is_instance_valid(victim) and is_instance_valid(victim.cam):
			victim.cam.make_current()
	active = false
	_wait = 0.0
	for g: Dictionary in _ghosts.values():
		g.node.queue_free()
	_ghosts.clear()


func step(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_begin()
		return
	if not active:
		return
	if not is_instance_valid(killer) or not is_instance_valid(victim) or victim.alive:
		stop()
		return
	var before := _head
	_head += dt
	if _head > _died + TAIL:
		stop()
		return
	var k := _sample(killer)
	if k.is_empty():
		stop()
		return
	_show(killer, k, dt)
	if not _fell:
		var v := _sample(victim)
		if not v.is_empty():
			_show(victim, v, dt)
	for s in _shots:
		if s.t > before and s.t <= _head and s.fid == killer.fid:
			_fire(s)
	if not _fell and _head >= _died:
		_fell = true
		if _ghosts.has(victim.fid):
			var g: Runner = _ghosts[victim.fid].node
			_ghosts.erase(victim.fid)
			remove_child(g)
			game.fx.topple(g, g.position, _push, _force, victim)
	_place_cam(k, dt)


func _begin() -> void:
	if not is_instance_valid(killer) or not is_instance_valid(victim) or victim.alive or game.fx == null:
		return
	_head = maxf(_died - SPAN, _frames[0][0] if not _frames.is_empty() else _died)
	_at = 0
	_fell = false
	var k := _sample(killer)
	if k.is_empty():
		return  # Der Gegner war da noch gar nicht im Spiel
	active = true
	killer.replayed = true
	if is_instance_valid(killer.body_mesh):
		killer.body_mesh.visible = false
	_cam = Camera3D.new() if not is_instance_valid(_cam) else _cam
	if not _cam.is_inside_tree():
		_cam.fov = 68.0
		_cam.far = 260.0
		add_child(_cam)
	_look = Vector2(k[1], k[2])
	_place_cam(k, 1.0)
	_cam.make_current()


## Ort und Blick einer Figur zum gezeigten Zeitpunkt
func _sample(f: Fighter) -> Array:
	while _at < _frames.size() - 2 and _frames[_at + 1][0] <= _head:
		_at += 1
	if _frames.size() < 2:
		return []
	var a: Array = _frames[_at][1].get(f.fid, [])
	var b: Array = _frames[_at + 1][1].get(f.fid, [])
	if a.is_empty() or b.is_empty():
		return a if b.is_empty() else b
	var k := clampf((_head - _frames[_at][0]) / maxf(0.001, _frames[_at + 1][0] - _frames[_at][0]), 0.0, 1.0)
	if a[0].distance_to(b[0]) > 4.0:
		k = roundf(k)  # Wiedereinstieg, nicht quer durch die Arena gleiten
	return [a[0].lerp(b[0], k), lerp_angle(a[1], b[1], k), lerpf(a[2], b[2], k), a[3]]


func _show(f: Fighter, s: Array, dt: float) -> void:
	if not _ghosts.has(f.fid):
		var r := Runner.create(f.skin_idx, f.stickers)
		add_child(r)
		if f.side_color().a > 0.0:
			r.tint(f.skin_idx, f.side_color())
		_ghosts[f.fid] = {"node": r, "weapon": -1, "pos": s[0]}
	var g: Dictionary = _ghosts[f.fid]
	var node: Runner = g.node
	if g.weapon != s[3]:
		g.weapon = s[3]
		node.hold(f.arsenal[s[3]], f.loadout.get(f.arsenal[s[3]].id, {}))
	var v: Vector3 = (s[0] - g.pos) / maxf(dt, 0.001)
	g.pos = s[0]
	node.position = s[0]
	node.rotation.y = s[1]
	node.aim(s[2], dt)
	node.move(node.basis.inverse() * v.limit_length(20.0), absf(v.y) < 2.0, dt)


func _fire(s: Dictionary) -> void:
	if not _ghosts.has(s.fid):
		return
	var node: Runner = _ghosts[s.fid].node
	var w: Dictionary = Data.WEAPONS[s.weapon]
	node.fire()
	var from := node.muzzle_point()
	Sfx.play_3d(str(w.sfx), from, -2.0)
	if w.id == "blade" or s.to.is_empty():
		return
	if s.pid != 0:
		var way: Vector3 = s.to[0] - from
		game.fx.sprite(1, from, w.color, 0.34, 0.3, float(s.fly), 2.6, way / float(s.fly))
		return
	for to: Vector3 in s.to:
		game.fx.tracer(from, to, w.color, w.id in ["sniper", "railgun"], 0.02)


## Über der rechten Schulter, vor Wänden rückt die Kamera heran
func _place_cam(k: Array, dt: float) -> void:
	var e := 1.0 - exp(-14.0 * dt)
	_look = Vector2(lerp_angle(_look.x, k[1], e), lerpf(_look.y, k[2], e))
	var turn := Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y)
	var eye: Vector3 = k[0] + Vector3(0, Fighter.EYE_HEIGHT + 0.12, 0)
	var want := eye + turn * Vector3(0.62, 0.22, 1.9)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, want, 1))
	if not hit.is_empty():
		want = eye.lerp(hit.position, 0.85)
	_cam.global_transform = Transform3D(turn, want)
