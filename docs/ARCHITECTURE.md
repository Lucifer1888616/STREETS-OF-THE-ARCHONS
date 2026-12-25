# Architecture
- `core/`     autoloads: Settings (input, graphics), Game (state, data, save), Audio (synthesis).
- `data/`     factions, vehicles, missions, manuscripts, radio (JSON).
- `world/`    MapData (districts, roads, places, height), Chunk, Streamer, Landmarks, SkyCycle.
- `gfx/`      procedural textures, batched mesh builder, shaders.
- `actors/`   Humanoid rig, Player, NPC, MinHapi.  `vehicles/`  Vehicle physics and models.
- `systems/`  Population, Wanted, Territory, Missions, Activities.
- `ui/`       Hud, MapView, Menus.  `main.gd` wires it together.

New mission: append to `data/missions.json`. Step types: talk, choice, enter_vehicle, goto,
meditate, collect, defeat, capture. New district: add to `MapData.DISTRICTS`.
Multiplayer has no layer yet; game state is centred in `Game`, a starting point for replication.

Rule learned the hard way: check `is_instance_valid()` before touching anything kept in a list.
A call on a freed object crashes a release build.
