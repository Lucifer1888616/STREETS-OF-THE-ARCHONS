# Progress (version 0.1)

## Working, and exercised by `tests/run_tests.gd`
- Streaming of a 10 x 10 km map: chunks load and unload, ground holds in all three cities and the wilds.
- On foot: walk, sprint, jump, swim, dive, melee, pistol, lock-on.
- 65 vehicle definitions build. Driving tested for one car, motorbike, bicycle, bus and hover car;
  flight for one helicopter, plane and saucer; sailing for one boat. Destruction.
- Traffic that moves, pedestrians, day/night, temple precinct closed to traffic.
- Six-level wanted system: witnesses, dispatch, escape, detention.
- Turf: capture, defence, negotiation, income. Recruiting a companion.
- Chapter I: six missions, start to finish, including the nonlethal route and a dialogue choice.
- Save / load. Buying a business and clothes, gym training, manuscripts, garage, hydraulics,
  fishing, street race, taxi and delivery jobs, key remapping, CRT toggle, menus, world map.

The tests call game functions and teleport between objectives. They do not replace a human playthrough.

## Built but not verified
- Feel and balance: handling, combat difficulty, pursuit pressure, prices.
- Jumping onto ledges (climb), free aim, vehicle repaint and suspension upgrade, temple meditation
  menu and vision, pit fight, Pleiadian craft request, rival counter-attack timer.
- What the audio sounds like. It is synthesised; only its generation is tested.
- Controller support. Frame rate on real hardware (screenshots were software-rendered).
- The Windows build (exported, never run). The Linux build was only smoke-tested.

## Placeholders
- Crown City, Ironhaven, the spaceport and the countryside use generic procedural blocks.
- Rural life, forests and mountains are sparse. Rivers, railways, underground networks: absent.
- Vehicle "models" are parametric box silhouettes, not 65 hand-modelled meshes.
- Characters are jointed rigid parts with code-driven animation, not skinned skeletons.
- Water has moving texture and sheen, not true reflections. Lighting is per-vertex with
  darkening at wall bases, not baked lightmaps.
- Radio is short synthesised loops and text bulletins. There is no voice acting.
- Companion loyalty is stored but has no effect. Ambient NPCs do not have daily routines
  beyond density by hour. Gangs do not fight each other on their own.
- Three gang leaders are named only in the faction screen.

## Not implemented
- Chapters II-VIII (about 64 of the roughly 70 missions) and the multiple endings.
- Multiplayer. Barber hairstyles, body customisation. Arcade minigames, lowrider competitions,
  emergency missions, property other than three businesses. Stealth takedowns.
- Original-console filter other than CRT and lowered 3D resolution.

## Known issues
- Godot prints "leaked at exit" messages on quitting (cached meshes and materials).
- A loaded game restarts the active mission from its first step.
- The GPS line follows the street grid roughly and is straight across country.

## Suggested next steps
1. A human playthrough on the target PC; tune handling, combat and frame rate.
2. Chapter II (temple restoration, recruitment, three districts).
3. Loyalty, gang-versus-gang conflict, pedestrian routines.
4. Hand-designed Redwater and Crown City landmarks ahead of Chapters III and IV.
