class_name WatchCam
extends Camera3D
## Zuschauerkamera: folgt einem Runner von hinten. Für Zuschauer und für Ausgeschaltete im Survival.

var game: Node3D
var target: Fighter
var _look := Vector2.ZERO
var _held := false


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = 70.0
	far = 260.0


## Ausgeschaltete sehen nur die eigene Seite, Zuschauer alle
func choices() -> Array:
	var me: Fighter = game.me()
	return game.fighters.filter(func(f: Fighter) -> bool: return f != me and f.alive and (me == null or me.friend(f)))


func turn_to(by: int) -> void:
	var list := choices()
	if not list.is_empty():
		target = list[posmod(list.find(target) + by, list.size())]
		_look = Vector2(target.yaw, -0.2)


## Waffe wechseln, Feuern oder Springen schaltet weiter
func input(cmd: Dictionary) -> void:
	var press: bool = cmd.fire or cmd.jump
	if int(cmd.weapon_step) != 0:
		turn_to(signi(int(cmd.weapon_step)))
	elif press and not _held:
		turn_to(1)
	_held = press


func step(dt: float) -> void:
	if not is_instance_valid(target) or not target.alive:
		turn_to(1)
	if not is_instance_valid(target):
		if not current:
			look_at_from_position(Vector3(0, 9, 16), Vector3(0, 1, 0))
			make_current()
		return
	var e := 1.0 - exp(-5.0 * dt)
	_look = Vector2(lerp_angle(_look.x, target.yaw, e), lerpf(_look.y, clampf(target.pitch - 0.2, -0.7, 0.3), e))
	var turn := Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y)
	var eye := target.get_global_transform_interpolated().origin + Vector3(0, 1.7, 0)
	var want := eye + turn * Vector3(0.4, 0.3, 3.6)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, want, 1))
	if not hit.is_empty():
		want = eye.lerp(hit.position, 0.85)
	global_transform = Transform3D(turn, want)
	if not current:
		make_current()
