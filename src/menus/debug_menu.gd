extends Control

func _ready() -> void:
	$VBox/Title.text = "✨ Bunbun Magical School ✨"
	$VBox/Subtitle.text = "Debug Menu"

func _on_test_combat_pressed() -> void:
	CombatManager.test_mode = ""
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")

func _on_quick_test_pressed() -> void:
	# Quick mode: 8HP enemies, counter floored at 2, fast ticks — good for testing card/mana logic
	CombatManager.test_mode = "quick"
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")

func _on_bare_bones_pressed() -> void:
	# Bare bones: identical units (20HP/ctr3), Strike + Block cards only
	CombatManager.test_mode = "bare_bones"
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")

func _on_aoe_pressed() -> void:
	# AoE test: 9 weak enemies filling all grid slots, Sweep + Pierce deck
	CombatManager.test_mode = "aoe"
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")

func _on_starter_pressed() -> void:
	# Starter: 3 tanky/slow enemies, shared starter deck across all bunnies
	CombatManager.test_mode = "starter"
	get_tree().change_scene_to_file("res://src/combat/combat.tscn")

func _on_map_test_pressed() -> void:
	# Map layer POC: node-graph night exploration
	get_tree().change_scene_to_file("res://src/map/map_test.tscn")

func _on_play_demo_pressed() -> void:
	# Demo entry: the real 12-node campaign map
	get_tree().change_scene_to_file("res://src/demo/demo.tscn")
