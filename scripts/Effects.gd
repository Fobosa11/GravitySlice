class_name GameEffects
extends Node2D
## Лёгкая процедурная система частиц без внешних текстур.
## Рисует круги/конфетти и ударные волны через CanvasItem._draw().

const MAX_PARTICLES := 220
const MAX_RINGS := 10

var _particles: Array = []
var _rings: Array = []
var gravity_vector: Vector2 = Vector2(0.0, 420.0)


func _ready() -> void:
	z_index = 20
	add_to_group("effects")
	set_process(false)


## Брызги сока/льда.
func juice(position: Vector2, color: Color, amount: int = 18, energy: float = 430.0) -> void:
	for i in range(amount):
		var angle := randf_range(0.0, TAU)
		var speed := randf_range(energy * 0.25, energy)
		var life := randf_range(0.35, 0.9)
		_particles.append({
			"pos": position + _random_offset(7.0),
			"vel": Vector2.from_angle(angle) * speed + Vector2(0.0, -70.0),
			"col": color.lerp(Color.WHITE, randf_range(0.0, 0.35)),
			"life": life,
			"max_life": life,
			"size": randf_range(2.0, 7.0),
			"drag": randf_range(1.1, 2.4),
			"gravity": randf_range(0.25, 0.8),
			"shape": 0,
			"rot": 0.0,
			"spin": 0.0,
		})
	_start()


## Короткие искры для камня/дерева.
func sparks(position: Vector2, color: Color, amount: int = 12) -> void:
	for i in range(amount):
		var angle := randf_range(-PI, 0.0)
		var speed := randf_range(180.0, 620.0)
		var life := randf_range(0.15, 0.42)
		_particles.append({
			"pos": position,
			"vel": Vector2.from_angle(angle) * speed,
			"col": color.lerp(Color.WHITE, 0.4),
			"life": life,
			"max_life": life,
			"size": randf_range(1.0, 3.2),
			"drag": 0.8,
			"gravity": 1.0,
			"shape": 1,
			"rot": angle,
			"spin": randf_range(-8.0, 8.0),
		})
	_start()


## Конфетти для звезды.
func confetti(position: Vector2, amount: int = 34) -> void:
	var palette := [
		Color("ffe66d"), Color("ff5fd2"), Color("59f5ff"),
		Color("9dff6a"), Color("ffffff"),
	]
	for i in range(amount):
		var angle := randf_range(-PI, 0.0)
		var speed := randf_range(150.0, 560.0)
		var life := randf_range(0.7, 1.5)
		_particles.append({
			"pos": position,
			"vel": Vector2.from_angle(angle) * speed,
			"col": palette[randi() % palette.size()],
			"life": life,
			"max_life": life,
			"size": randf_range(3.0, 7.0),
			"drag": 0.9,
			"gravity": 0.45,
			"shape": 2,
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-12.0, 12.0),
		})
	_start()


func shockwave(position: Vector2, color: Color, start_radius: float = 12.0, end_radius: float = 150.0, duration: float = 0.5) -> void:
	_rings.append({
		"pos": position,
		"col": color,
		"life": duration,
		"max_life": duration,
		"start": start_radius,
		"end": end_radius,
	})
	_start()


func explosion(position: Vector2) -> void:
	shockwave(position, Color("ff3355"), 10.0, 270.0, 0.7)
	shockwave(position, Color("ffb15c"), 4.0, 190.0, 0.5)
	juice(position, Color("ff5b37"), 46, 900.0)
	sparks(position, Color("ffd166"), 30)
	_start()


## Показать одиночный спрайт (взрыв бомбы, вспышку разреза) и растворить его.
func sprite_burst(sheet: String, sprite_name: String, world_position: Vector2, target_size: float, duration: float = 0.3) -> void:
	var texture: Texture2D = AssetLibrary.get_tex(sheet, sprite_name)
	if texture == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.global_position = world_position
	sprite.z_index = 25
	var width := maxf(1.0, float(texture.get_width()))
	var base_scale := target_size / width
	sprite.scale = Vector2.ONE * base_scale
	add_child(sprite)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "scale", Vector2.ONE * base_scale * 1.35, duration)
	tween.tween_property(sprite, "modulate:a", 0.0, duration)
	tween.set_parallel(false)
	tween.tween_callback(sprite.queue_free)


func clear_all() -> void:
	_particles.clear()
	_rings.clear()
	queue_redraw()


func _start() -> void:
	# Ограничиваем число частиц, отбрасывая самые старые.
	if _particles.size() > MAX_PARTICLES:
		_particles = _particles.slice(_particles.size() - MAX_PARTICLES)
	if _rings.size() > MAX_RINGS:
		_rings.pop_front()
	set_process(true)


func _process(delta: float) -> void:
	var alive: Array = []
	for particle in _particles:
		particle.life -= delta
		if particle.life <= 0.0:
			continue
		particle.vel += gravity_vector * particle.gravity * delta
		particle.vel *= maxf(0.0, 1.0 - particle.drag * delta)
		particle.pos += particle.vel * delta
		particle.rot += particle.spin * delta
		alive.append(particle)
	_particles = alive

	var alive_rings: Array = []
	for ring in _rings:
		ring.life -= delta
		if ring.life > 0.0:
			alive_rings.append(ring)
	_rings = alive_rings

	queue_redraw()
	if _particles.is_empty() and _rings.is_empty():
		set_process(false)


func _draw() -> void:
	for ring in _rings:
		var t: float = 1.0 - ring.life / ring.max_life
		var radius: float = lerpf(ring.start, ring.end, ease(t, 0.35))
		var color: Color = ring.col
		color.a = (1.0 - t) * 0.7
		draw_arc(ring.pos, radius, 0.0, TAU, 48, color, maxf(1.0, 6.0 * (1.0 - t)), true)

	for particle in _particles:
		var alpha: float = clampf(particle.life / particle.max_life, 0.0, 1.0)
		var color: Color = particle.col
		color.a = alpha
		var size: float = particle.size * (0.35 + 0.65 * alpha)
		match int(particle.shape):
			0:
				var glow := color
				glow.a = alpha * 0.18
				draw_circle(particle.pos, size * 2.2, glow)
				draw_circle(particle.pos, size, color)
			1:
				var tail: Vector2 = particle.pos - particle.vel.normalized() * size * 3.0
				draw_line(tail, particle.pos, color, maxf(1.0, size * 0.65), true)
			2:
				draw_set_transform(particle.pos, particle.rot, Vector2.ONE)
				draw_rect(Rect2(-size * 0.5, -size * 0.3, size, size * 0.6), color, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _random_offset(radius: float) -> Vector2:
	return Vector2.from_angle(randf_range(0.0, TAU)) * randf_range(0.0, radius)
