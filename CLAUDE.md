# Bunbun Magical School — Claude instructions

## Project
Godot 4 roguelike. Source lives entirely under `src/`.

## Rules
- **Never call `mcp__godot__launch_editor`, `mcp__godot__run_project`, or any other Godot MCP tool that opens or starts Godot** unless the user explicitly asks. The editor is already open; launching extra instances is disruptive.
- Do not auto-commit. Only commit when the user asks.
- Prefer editing existing files over creating new ones.
