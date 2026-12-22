extends Node
## Renders the end-of-demo report for a visual check.
## env: DE_LOCALE (ko), DE_OUT (/tmp/demo_end.png)

func _ready() -> void:
	var loc := OS.get_environment("DE_LOCALE")
	Locale.set_locale(loc if loc != "" else "ko")
	Dialogic.VAR.set_variable("affection_rete", 11)
	Dialogic.VAR.set_variable("suspicion", 4)
	Dialogic.VAR.set_variable("truth", 9)
	Dialogic.VAR.set_variable("research", 7)
	Dialogic.VAR.set_variable("seth_trust", 3)
	Dialogic.VAR.set_variable("d2.hand", 1)
	Dialogic.VAR.set_variable("d2.signed", 0)
	Dialogic.VAR.set_variable("d2.box", 1)
	Stage.demo_end()
	await get_tree().create_timer(4.5).timeout
	var out := OS.get_environment("DE_OUT")
	get_viewport().get_texture().get_image().save_png(out if out != "" else "/tmp/demo_end.png")
	get_tree().quit()
