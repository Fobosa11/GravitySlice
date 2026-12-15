class_name Fragment
extends ObjectBase
## Осколок — это тот же ObjectBase, но с флагом is_fragment.
##
## Полигон, цвет и глубина задаются через setup_fragment() до добавления в дерево.
## Благодаря этому осколок можно снова разрезать тем же SliceSystem.

func _init() -> void:
	is_fragment = true
	can_slice_again = true
	max_slice_depth = 12
	min_area_to_slice = 90.0
