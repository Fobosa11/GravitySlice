extends Node
## Небольшой пул объектов и осколков.
## Autoload: ObjectPool.
##
## Узел при освобождении не удаляется, а паркуется под PoolRoot и отключается.
## Это уменьшает аллокации в момент интенсивных разрезов на слабых устройствах.

const MAX_FREE_PER_KEY := 16

var _free_buckets: Dictionary = {}
var _pool_root: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pool_root = Node.new()
	_pool_root.name = "PoolRoot"
	add_child(_pool_root)


## Вернуть новый или переиспользованный экземпляр. Ключ обычно — путь к сцене.
func acquire(scene: PackedScene, key: String) -> Node:
	var bucket: Array = _free_buckets.get(key, [])
	var node: Node

	if bucket.is_empty():
		node = scene.instantiate()
		node.set_meta("pool_key", key)
	else:
		node = bucket.pop_back()
		_free_buckets[key] = bucket
		if node.get_parent() != null:
			node.get_parent().remove_child(node)

	node.process_mode = Node.PROCESS_MODE_INHERIT
	if node is CanvasItem:
		(node as CanvasItem).visible = true
	return node


## Аккуратно убрать объект со сцены в пул.
func release(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if not node.has_meta("pool_key"):
		node.queue_free()
		return

	var key := str(node.get_meta("pool_key"))
	if node.has_method("deactivate"):
		node.call("deactivate")
	if node.get_parent() != null:
		node.get_parent().remove_child(node)

	var bucket: Array = _free_buckets.get(key, [])
	if bucket.size() >= MAX_FREE_PER_KEY:
		node.queue_free()
		return

	bucket.append(node)
	_free_buckets[key] = bucket
	_pool_root.add_child(node)
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is CanvasItem:
		(node as CanvasItem).visible = false
	if node is CollisionObject2D:
		var body := node as CollisionObject2D
		body.collision_layer = 0
		body.collision_mask = 0
