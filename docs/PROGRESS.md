# Progress (version 0.27)

## New in 0.27: cheaper to draw
- Paint tints are baked into vertex colours and street furniture shares its block's mesh; captured
  frames match the old ones. Measured street views went from about 910-1050 draw calls to 670-810.
- Wheels stop drawing beyond 120 m.
- Frame rate on real hardware is still unmeasured; `tests/perf.tscn` reports draw costs.


## New in 0.26
- Retry a failed or lost mission with one key (Y), or from the new Mission log in the pause menu.
- Mission log: current objective, chapter, progress and where side contacts are.
- `tests/stress.tscn` interrupts every mission at every step with failure, save and load; no errors.


## New in 0.25: side stories
- Seven contacts with three missions each, unlocked as the main story advances: 70 missions in all.
- Races against a rival driver, and deliveries that fail if the vehicle is battered.
- Every side mission is completed by an automated player that skips the travelling; no person has
  played them, so timers, rival speeds and fight sizes are untuned.


## New in 0.24: Chapter VIII, "The Seven-Armed Revelation", and the endings
- Six missions (m44-m49): a seven-site pilgrimage, AION-7, three anchors, the seven thrones, a
  dialogue with Min-Hapi and a final confrontation with NEXUS-PRIME.
- Five endings, decided by the final choice, discernment, bystanders saved and the peace accord;
  the epilogue also recalls earlier choices. The Temple lets you revisit the last question.
- The campaign is complete from start to finish in automated play. No person has played it through.

## What is still missing against the brief
- Testing on real hardware, frame rate included, and difficulty tuning by a person.
- A canon review of the game's own story inventions (docs/CANON.md).


## New in 0.23: Chapter VII, "War of the Four Banners"
- Six missions (m38-m43): gangs that fight each other, a street evacuation, the paymasters, a food
  convoy through ambushes, a defence against three banners and a meeting with all the leaders.
- Choices about Vane and Marant change later dialogue. Bystanders saved and the peace accord are
  recorded for the endings.
- Fixed: a vehicle's own body stopped gunfire from ever damaging it on foot.
- Not judged by a person: difficulty of the battles, evacuation timer and convoy.


## New in 0.22: Chapter VI, "Beyond the Terran Veil"
- Six missions (m32-m37): the sanctuary, helicopter and saucer gate courses, the Pleiadian archive.
- Saucers have a weapon; watcher drones and a VIGIL-9 relay shoot back.
- The sky turns to stars as you climb.
- Fixed: flying a saucer above 270 m was treated as being indoors.
- Not judged by a person: difficulty of the flying and the sky combat.


## New in 0.21: Chapter V, "Children of the Mantid"
- Six missions (m26-m31): a timed gate run into Ironhaven, a defence, and the Mantid Laboratory.
- Phantoms: harmless, shadowless figures that stutter and burst at a touch.
- "Which is real" and a lamp memory sequence; boss that hides among its own doubles.
- The Ashlands and Ironworks pass to the Brotherhood.
- Not judged by a person: difficulty, or whether the shadow clue is easy enough to spot.


## New in 0.20: sitting and riding
- Hands and feet are placed on the grips, steering wheel, pegs and pedals by solving each limb.
- A foot comes down when a motorcycle stops; pedals turn; passengers sit properly.
- Leg swing when mounting a motorcycle. Fixed benches being drawn sideways through their sitters.


## New in 0.19: driving
- Cars squat, dive, roll, bounce on landing and tilt with the ground.
- Tyre smoke and skid marks; burnouts, launch and doughnuts.
- Bikes: paid wheelies, stoppies, leaning rider, thrown off in hard crashes. Mid-air tilt.
- The tilt and weight are visual; collision shapes stay level. Grass grips like road.


## New in 0.18: movement
- Walk (Alt), jog and sprint with momentum; sprints turn in arcs and reversals plant and turn.
- Committed jumps with landing recovery, landing rolls, mid-air ledge grabs, hang then pull-up.
- Alternating punches, kick finisher, flying kick at a run; sidestep and backpedal legs when locked.
- Camera drifts behind you and widens at speed; you are seen stepping out of cars.
- Poses are code-driven, not motion captured. How it feels has not been judged by a person.


## New in 0.17: Chapter IV, "The Violet Crown"
- Six missions (m20-m25): the drive to Crown City, Marant's limousine, the studio under the Black Cube.
- Stealth: watchers patrol and see in front of them; screens and crouching hide you. Being seen
  raises an alarm and brings guards rather than failing the mission.
- Three transmitters that bullets destroy; a presenter to fetch and bring to the Temple.
- Boss: Madame Marant, who calls security at half health, then a choice. The Violet Strip and Black
  Cube Plaza pass to the Brotherhood.
- Not checked by a person: difficulty, and whether the stealth feels fair.


## New in 0.16: Dreamcast-style look (replaces the abstract look of 0.12-0.15)
- Back: the human character models, curved car bodies, painted textures and solid buildings of 0.11.
- New shading: soft two-tone cel light, saturated clean colour, glossy paint, fine ink outlines.
- Kept: a light gang tint in the sky. Removed: floating heads and solids, hovering roofs, sculptures.
- The 0.12-0.13 sections below describe the replaced look.


## New in 0.15: Chapter III polish
- Cistern guards attack on sight; some are armed. Turning a wheel brings two more.
- Water visibly rises while you work and drains when all three wheels are turned.
- Ilvenn's cell has bars and a gate. Followers stuck on scenery catch up with you.
- Fail underground and you can restart at the Refinery hatch instead of the mission giver.
- Floor-plan minimap inside the cistern; health bar and a distinct look for Cassius Vane.
- Difficulty has only been checked by automated play, not by a person.


## New in 0.14: Chapter III, "Blood of the Crimson Serpent"
- Six missions (m14-m19) with a new character, Ilvenn, and a new antagonist, Cassius Vane.
- The first interior: the Martian cistern under the Serpent Refinery in Redwater.
- New mission steps: descend and climb out, escort, turn three wheels against a timer, boss fight.
- Finishing the chapter gives Redwater to the Brotherhood. Vane's fate is the player's choice.
- A marker now shows over anyone who is attacking you.
- The interior is one room.


## New in 0.13: further into abstraction
- Floating heads with a shape per gang and one eye; limbs that do not touch.
- Cars with cabins and wheels standing off the body; hovering roofs; towers as twisting slabs.
- Giant solids drifting overhead (no collision), ruled lines and extra suns, painted ground.
- The sky takes the colour of whoever holds the district, and changes when you capture it.


## New in 0.12: abstract art style (replaces the realistic look)
- Flat colour lit in hard steps, ink outlines, a banded sky with a ringed sun and lozenge clouds.
- People are jointed figures of cones and faceted balls; vehicles are wedges, discs and prisms.
- Walls, ground and temple are geometric compositions; trees are solids; rooftop sculptures and
  floating shapes on the horizon.
- The realistic characters of 0.11 (and their MakeHuman data) were removed. They remain in the Git
  history at commit 6f9f331.
- Sections below about textures, car parts and human models describe earlier versions.

## New in 0.10: looks
- Distant mountains and city skylines on the horizon.
- 256 x 256 wall textures in three variants each: sash windows with curtains, blinds, air
  conditioners and bars; brick, render and concrete weathering; richer shopfronts.
- Finer pavements and lawns, raised kerbs, lane arrows, parking bays, bare patches.
- Weapon silhouette on the HUD; more parts on bikes, boats and aircraft; riders lean in.
- Settings > World detail: low removes grass and ground clutter.
- Software rendering draws up to ~430,000 triangles and ~1,400 draw calls in a shop street.
  Not measured on a GPU. If slow: World detail low, Draw distance near, 3D resolution 75%.


## New in 0.9
- **Chapter II, "Rise of the Brotherhood":** seven missions with tailing, chasing, painting,
  recruiting, timed deliveries, a drive-off and a three-wave defence. All played through by tests.
- Cutscene camera with letterbox, shot and reverse shot, gestures; Min-Hapi appears when speaking.
- Shop signboards, projecting signs, balconies, fire escapes, window boxes, shutters, shrubs,
  mailboxes, aerials, carports, grass tufts.
- Street life: people chatting, sitting and dancing; pigeons that scatter.
- Software rendering now draws up to ~370,000 triangles and ~1,100 draw calls in a shop street.
  Frame rate on a GPU is still unmeasured; lower Draw distance if it stutters.


## New in 0.8 (tested by the `signature` group)
- Mod garage with nitrous, wheels, spoiler, underglow and hydraulics, kept in storage.
- Lowrider bounce contest and bench press mini-games.
- Muscle and fat that change the player's build and sprint; weapon skill levels.
- Parachute from aircraft, incoming phone calls, blackjack and slots, rammed traffic is shoved.
- **Fixed:** since 0.6, high-speed crashes could go undetected (no damage, shake or thrown rider).


## New in 0.7: feel and things to do (tested by the `feel` group)
- Walking to a car door and climbing in, on foot carjacking, bailing out at speed.
- Aim snaps to a target with a health marker; dodge roll; punch combo; blocking; cover.
- Weapon wheel with slowed time, and number keys 1-6.
- 24 rival sigils to paint over, with rewards; police bribes; vigilante and medic shifts;
  drive-by ambushes from crews you have crossed; camera follows through turns.


## New in 0.6: action gameplay (tested by the `action` group)
- Bat, SMG, shotgun and rifle alongside fists and pistol; automatic fire; per-weapon ammunition.
- Drive-by shooting with pistol and SMG.
- Pickups: health, armour, weapons and cash; downed people drop cash and guns.
- Handbrake slides, ramp jumps with slow motion and payouts, burning cars, thrown from bikes,
  fall damage, camera shake.
- Carjacked drivers are dragged out and may fight; car doors swing; companions ride and shoot.
- Gunfire scatters civilians and speeds up traffic; horn.
- Respray booths clear the wanted level. Mission, FALLEN, DETAINED and stunt banners.

Not yet: swimming combat, aircraft weapons, vehicle flipping, two-handed aiming poses,
firefighter work, dual wielding, property interiors, traffic collisions between AI cars.
How it *feels* still needs a human playthrough: handling, weapon damage and prices are untuned.

## New in 0.5: car detail
- See-through glass with seats, dashboard, steering wheel; drivers visible in traffic and police cars.
- Painted grilles, headlamps, tail lamps, badges and number plates.
- Wipers, window trim, shut lines, arch lips, aerials and twin exhausts.
- Variety within a type: two-tone and vinyl roofs, racing stripes, roof racks, taxi sign, VIGIL livery.
- Below 60% health the windscreen cracks and the front bumper hangs loose.
- Traffic uses a palette of period factory colours.

Doors do not open, there are no dents, and boats, aircraft and bikes did not get this pass.

## New in 0.4: a closer sixth-generation console look (original art, no third-party assets)
- Painted 256 x 256 character textures: faces, stubble, tattoos, shirts, jeans, sneakers.
- Body variety: women and men, builds, heights, tank tops, jackets, hoodies, shorts, skirts.
  Crowds draw from a fixed pool of about 70 looks, painted in a background thread at startup.
- Smooth-shaded vehicle bodies with rounded noses, flared arches and curved windscreens.
- Warm haze and a soft-focus colour filter (Settings > Warm colour filter).

## New in 0.3: landmarks
26 hand-designed landmarks, marked on the map once found, each with a short note.
- Crown City: The Black Cube, The Amethyst Casino, Crown Spire, Neon Gardens Dome, Saturnian
  Ring Array, Marant Estate.
- Ironhaven: The Great Foundry, The Scrap Mantis, Central Station, Copper Hills Headframe,
  Mantid Laboratory.
- New Amenti: Old Pyramid, Monad Tower, Serpent Refinery, Shipyard and freighter, Sun Coast Light,
  Sun Coast Wheel, Launch Pad, Grove Court, Lotus Fountain.
- Countryside: Last Water Service Station, Martian Wreck, Listening Field, Windmill Farm,
  Stones of the Seven Hands, Lake Shrine.

They are scenery: no interiors, no missions or interactions yet, and the wheel cannot be ridden.
Collision is simplified, so some thin parts can be walked through.

## New in 0.2: graphics and models
- Skinned characters on an 11-bone skeleton with elbows, knees, faces, hands and clothing.
- Shaped vehicle bodies with wheel arches, glass, chrome, paint sheen and spoked wheels.
- Rebuilt Min-Hapi with seven jointed arms and hands.
- Cloud, sun and star sky; frond and leaf foliage; lamp pools and headlight beams.
- House porches and chimneys, rooftops, awnings, crossings, poles and wires, street furniture.
- Frame cost in software rendering: roughly 20-35% fewer draw calls than 0.1, two to five times the
  triangles (up to ~250,000). Not measured on a GPU.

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
- Away from landmarks, Crown City, Ironhaven and the countryside use generic procedural blocks.
- Rural life, forests and mountains are sparse. Rivers, railways, underground networks: absent.
- Vehicles are generated from parameters: variants in a category share a silhouette family.
- "World detail: low" now saves only a few percent of geometry.
- Characters share one set of proportions; animation is code-driven.
- Water has moving texture and sheen, not true reflections. Lighting is per-vertex with
  darkening at wall bases, not baked lightmaps.
- Radio is short synthesised loops and text bulletins. There is no voice acting.
- Companion loyalty is stored but has no effect. Ambient NPCs do not have daily routines
  beyond density by hour. Gangs do not fight each other on their own.
- Three gang leaders are named only in the faction screen.

## Not implemented
- About 21 of the roughly 70 missions.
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
