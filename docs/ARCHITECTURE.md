# Architecture
- `core/`     autoloads: Settings (input, graphics), Game (state, data, save), Audio (synthesis).
- `data/`     factions, vehicles, missions, manuscripts, radio (JSON).
- `world/`    MapData (districts, roads, places, height), Backdrop (distant view), Vault, Studio, Lab, Archive and Lattice (interiors, far off the map), Endings, SkyWar (gates and drones), BodyData (converted bodies), Chunk, Streamer, Landmarks, Wonders (landmarks), SkyCycle.
- `gfx/`      procedural textures, batched mesh builder, shaders.
- `actors/`   Looks (appearance presets), Humanoid (skinned mesh and skeleton), Player, NPC, MinHapi.  `vehicles/`  Vehicle physics (vehicle.gd) and meshes (vehicle_mesh.gd); wall compositions are in gfx/walls.gd; the look is set by gfx/shaders/dream, paint and grade.
- `systems/`  Population, Wanted, Territory, Missions, Activities, Arsenal, Pickups, Stunts, Sigils, Phone, Minigames.
- `ui/`       Hud, MapView, Menus.  `main.gd` wires it together.

New mission: append to `data/missions.json`. Step types: talk, choice, enter_vehicle, goto,
meditate, collect, defeat, capture. New district: add to `MapData.DISTRICTS`.
Multiplayer has no layer yet; game state is centred in `Game`, a starting point for replication.

Rule learned the hard way: check `is_instance_valid()` before touching anything kept in a list.
A call on a freed object crashes a release build.
