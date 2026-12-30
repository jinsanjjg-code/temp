# Development Rules — Godot Edition

1. Work only in this repository; it is the single source of truth.
2. Use Godot 4.8 stable and GDScript for the current game implementation.
3. Build Windows x86_64 only. Do not add Linux or macOS exports.
4. Use Godot's built-in 3D scene system and fixed-step _physics_process for vehicle and AI simulation.
5. Keep the player's driving model, traffic/rival/police AI, world generation, weather/time, HUD and screenshot handling in separate scripts.
6. Use the Godot Compatibility renderer for broad OpenGL support.
7. Keep real-time directional shadows enabled and use a second SubViewport camera for the live rear-view mirror.
8. Cache the Godot 4.8 editor and Windows export templates in GitHub Actions. Avoid unnecessary downloads and project imports.
9. Use GitHub-hosted windows-latest runners. No self-hosted or non-Windows build jobs.
10. Export the Windows x86_64 player with the PCK embedded, producing a single HighwayDuel.exe.
11. Validate GDScript parsing, a headless scene smoke test and the PE AMD64 machine type before uploading artifacts.
12. Never claim a game feature or runtime test succeeded unless the corresponding code/test exists and the logs support the claim.
