extends Control

func _ready() -> void:
	$VBox/Title.text = "✨ Bunbun Magical School ✨"
	$VBox/Subtitle.text = "Debug Menu"

func _on_test_combat_pressed() -> void:
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")
