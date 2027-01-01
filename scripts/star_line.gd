class_name StarLine
extends Control
## Reihe aus Sternen, geholte leuchten. bits: je Stern ein Bit

var count := 3
var bits := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := minf(size.y * 0.46, size.x / count * 0.46)
	for i in count:
		var mid := Vector2(size.x / count * (i + 0.5), size.y * 0.52)
		var pts := PackedVector2Array()
		for k in 10:
			pts.append(mid + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * (r if k % 2 == 0 else r * 0.45))
		if bits & (1 << i):
			draw_colored_polygon(pts, Ui.AMBER)
		pts.append(pts[0])
		draw_polyline(pts, Color("ffe0a0") if bits & (1 << i) else Color(0.5, 0.6, 0.7, 0.7), 1.6, true)
