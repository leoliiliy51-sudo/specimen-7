extends DialogicBackgroundTransition
## Default background transition for The Specimen's Diary (set as Dialogic's
## default_transition at boot): drift + ink dissolve + violet dip.
## Instant changes (fade 0) stay instant.

const SHADER := preload("res://scenes/fx/scene_change.gdshader")


func _fade() -> void:
	if bg_holder == null:
		transition_finished.emit()
		return
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	bg_holder.material = mat
	mat.set_shader_parameter("previous_background", prev_texture)
	mat.set_shader_parameter("next_background", next_texture)
	mat.set_shader_parameter("progress", 0.0)
	var t := create_tween()
	t.tween_property(bg_holder, "material:shader_parameter/progress", 1.0, maxf(time, 0.01)) \
		.from(0.0).set_trans(Tween.TRANS_LINEAR)
	t.tween_callback(transition_finished.emit)
