class_name PolygonCutter
extends RefCounted
## Геометрическое ядро разрезания.
##
## Полигон режется бесконечной прямой через точки A и B. Для каждой половины
## используется отсечение Сазерленда — Ходжмана по знаку расстояния до прямой.
## Результат — выпуклые/невыпуклые полигоны в глобальных координатах.

const EPSILON := 0.001
const CLEAN_DISTANCE := 0.65
const MIN_AREA := 26.0


## Разбить полигон прямой A—B. Возвращает 0, 1 или 2 валидных куска.
static func split_polygon(polygon: PackedVector2Array, cut_a: Vector2, cut_b: Vector2) -> Array:
	var result: Array = []
	if polygon.size() < 3:
		return result

	var direction := cut_b - cut_a
	if direction.length_squared() < 0.0001:
		return result
	direction = direction.normalized()
	var normal := Vector2(-direction.y, direction.x)

	# Левая и правая полуплоскости. Умножение на сторону превращает
	# проверку в единый критерий "distance >= 0".
	var left := _clip_halfplane(polygon, cut_a, normal, 1.0)
	var right := _clip_halfplane(polygon, cut_a, normal, -1.0)
	left = _clean_points(left)
	right = _clean_points(right)

	if polygon_area(left) >= MIN_AREA:
		result.append(left)
	if polygon_area(right) >= MIN_AREA:
		result.append(right)
	return result


## Отсечь часть полигона, лежащую в положительной полуплоскости.
static func _clip_halfplane(
	polygon: PackedVector2Array,
	origin: Vector2,
	normal: Vector2,
	side: float
) -> PackedVector2Array:
	var output := PackedVector2Array()
	var count := polygon.size()
	for i in range(count):
		var current := polygon[i]
		var next := polygon[(i + 1) % count]
		var d_current := (current - origin).dot(normal) * side
		var d_next := (next - origin).dot(normal) * side

		if d_current >= -EPSILON:
			output.append(current)

		# Пересечение ребра с линией разреза.
		if (d_current > EPSILON and d_next < -EPSILON) or (d_current < -EPSILON and d_next > EPSILON):
			var t := d_current / (d_current - d_next)
			output.append(current.lerp(next, t))
	return output


## Убрать дубликаты и почти нулевые рёбра, включая замыкающее.
static func _clean_points(points: PackedVector2Array) -> PackedVector2Array:
	var cleaned := PackedVector2Array()
	for point in points:
		if cleaned.is_empty() or cleaned[cleaned.size() - 1].distance_to(point) > CLEAN_DISTANCE:
			cleaned.append(point)

	while cleaned.size() > 1 and cleaned[0].distance_to(cleaned[cleaned.size() - 1]) <= CLEAN_DISTANCE:
		cleaned.remove_at(cleaned.size() - 1)
	return cleaned


## Geometry2D.intersect_polyline_with_polygon возвращает массив отрезков.
## Берём начало первого и конец последнего отрезка — это и есть линия реза.
static func intersection_edge(segments: Array) -> PackedVector2Array:
	if segments.is_empty():
		return PackedVector2Array()
	var first: PackedVector2Array = segments[0]
	var last: PackedVector2Array = segments[segments.size() - 1]
	if first.is_empty() or last.is_empty():
		return PackedVector2Array()
	return PackedVector2Array([first[0], last[last.size() - 1]])


## Площадь полигона (абсолютная, в px²).
static func polygon_area(polygon: PackedVector2Array) -> float:
	if polygon.size() < 3:
		return 0.0
	var twice_area := 0.0
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		twice_area += a.cross(b)
	return absf(twice_area) * 0.5


## Центр масс полигона, а не просто среднее вершин.
static func centroid_of(polygon: PackedVector2Array) -> Vector2:
	if polygon.size() < 3:
		if polygon.is_empty():
			return Vector2.ZERO
		var sum := Vector2.ZERO
		for point in polygon:
			sum += point
		return sum / float(polygon.size())

	var cross_sum := 0.0
	var weighted := Vector2.ZERO
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var cross := a.cross(b)
		cross_sum += cross
		weighted += (a + b) * cross

	if absf(cross_sum) < 0.0001:
		var average := Vector2.ZERO
		for point in polygon:
			average += point
		return average / float(polygon.size())

	# integral-формула: C = sum((a+b)*cross) / (3 * sum(cross)).
	return weighted / (3.0 * cross_sum)
