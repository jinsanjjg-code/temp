# Highway Duel '89 — Godot Edition

A fresh Godot-based rebuild of an original late-1980s-inspired highway racing game. The project takes broad inspiration from cockpit racers such as The Duel: Test Drive II, but all game code, vehicles, meshes, environment, interface and effects are original.

## Engine

- Godot 4.8 stable
- GDScript
- Godot 3D scene system and built-in CharacterBody3D physics
- Real-time DirectionalLight3D shadows
- Godot Compatibility renderer (OpenGL)
- Windows x86_64 standalone export
- Embedded PCK: one HighwayDuel.exe

## Game systems

1. Detailed fictional GT body, glass, bumpers, grille, lamps, mirrors, wheels and cockpit bonnet.
2. Cockpit and chase cameras, instrument panel and live rear-view mirror using a separate SubViewport.
3. Rival AI with traffic awareness, lane selection, passing and return-to-lane behaviour.
4. Civilian traffic with braking, overtaking and oncoming traffic.
5. Police pursuit triggered by sustained speeding, vehicle interception and flashing lightbar.
6. Road debris, discarded tyres, oil slicks, cones and gravel with handling/damage effects.
7. Fuel consumption, three-stage 24 km race, service stops, refuelling and vehicle repair.
8. Vehicle damage affects acceleration, steering, grip and top speed.
9. Mountain, desert and forest scenery.
10. Clear, overcast, rain, dusk and night weather with day/night lighting, fog, headlights, rain particles and real-time shadows.
11. Top toolbar screenshot button and F12 PNG capture.

## Controls

- Up / W: accelerate
- Down / S: brake
- Left / Right: steer (Left is left, Right is right)
- Space: handbrake
- A / Z: manual upshift / downshift
- F1: automatic / manual transmission
- V: cockpit / chase view
- N: cycle route scenery
- F2: cycle weather
- F3: pause / resume day-night cycle
- Hold E: refuel and repair while stopped in the service bay
- F12 or top-menu SCREENSHOT: exported game saves PNG files directly beside HighwayDuel.exe; when running inside the Godot editor, captures go to user://screenshots
- Enter: start race
- R: restart race
- Escape: return to title / quit

## Open in Godot

Open this repository as a project in Godot 4.8 stable.

## Windows build

GitHub Actions runs on windows-latest, caches Godot export templates, imports and parses the project headlessly, runs a short scene smoke test and exports a Windows x86_64 executable with the PCK embedded.

The resulting single-file executable is build/HighwayDuel.exe.

Run scripts/build-windows.ps1 from a Windows PowerShell session to reproduce the export locally after installing Godot 4.8 stable and Windows export templates.
