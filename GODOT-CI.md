# Godot Windows CI

The workflow uses a GitHub-hosted Windows runner and the official Godot 4.8 stable Windows console editor and export templates.

- Engine: Godot 4.8 stable
- Export: Windows Desktop x86_64
- PCK: embedded in the executable
- Output: build/HighwayDuel.exe
- Cache: Godot export templates and the editor download under the runner temp directory

No Unity license or external account secret is required. The workflow downloads the official editor and templates, performs a headless import/GDScript parse check, runs a short headless scene smoke test and exports the Windows player.
