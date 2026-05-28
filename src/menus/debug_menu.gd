extends Control

func _ready() -> void:
	$VBox/Title.text = "✨ Bunbun Magical School ✨"
	$VBox/Subtitle.text = "Debug Menu"

func _on_test_combat_pressed() -> void:
	CombatManager.quick_mode = false
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")

func _on_quick_test_pressed() -> void:
	# Quick mode: 4HP enemies, counter 1, fast ticks — good for testing card/mana logic
	CombatManager.quick_mode = true
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")
