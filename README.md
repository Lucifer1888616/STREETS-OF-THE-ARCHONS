# Pleiadian Wars: Streets of the Archons

*Four gangs. Three cities. One imprisoned world.*

A cel-shaded, retro 3D open-world action-adventure built in Godot 4.4 (Compatibility renderer, GDScript).
This is version 0.27: a playable first slice, not the finished game. See `docs/PROGRESS.md`.

## Run
- Release builds: run `PleiadianWars.x86_64` (Linux) or `PleiadianWars.exe` (Windows).
- From source: open this folder in Godot 4.4.1 and press Play.

## Controls
| Action | Keyboard / mouse | Controller |
|---|---|---|
| Move / steer | WASD or arrows | left stick |
| Camera | mouse | right stick |
| Walk | hold Alt | push the stick gently |
| Retry a failed mission | Y | D-pad right |
| Sprint | Shift | A |
| Jump, handbrake, ascend | Space | X |
| Crouch, dive, descend | Ctrl or C | left stick press |
| Interact, talk, meditate | E | B |
| Enter / leave vehicle | F | Y |
| Attack / aim | left / right mouse | triggers |
| Lock on | Tab or middle mouse | right stick press |
| Next weapon (hold for wheel) | Q or mouse wheel, 1-6 | right bumper |
| Radio | R | left bumper |
| Lowrider hydraulics | H | D-pad up |
| Horn | B | D-pad left |
| Recruit / dismiss | G | D-pad down |
| Map | M | Back |
| Menu | Esc or P | Start |

Keys can be remapped in Settings. Controller input is mapped but has not been tried with a real pad.

## Things to try
- **Drive-by:** with a pistol or SMG, look where you want to shoot from the wheel and press Attack.
- **Slide:** hold Space while turning at speed.
- **Lose the heat:** drive into a "Quiet Respray" booth ($100, marked $ on the map).
- **Stunt ramps:** on the airstrip, near Last Water, on the Sun Coast and in the western forest.
- A burning car gives you a few seconds to get out.
- **Fight:** hold Aim to lock on, press Jump to dodge-roll, chain three blows to end with a kick (or attack at a sprint for a flying kick),
  and raise your guard by aiming with fists or bat. Parked cars are cover.
- **Paint over** rival sigils: hold Interact beside one (24 around New Amenti).
- **Mod garage:** drive to Sean's garage for nitrous (Shift), wheels, spoiler, underglow, hydraulics.
- **Bounce contest:** bring a car with hydraulics to Grove Court.
- **Skydive:** leave a helicopter or plane in mid-air, then press Jump to open the parachute.
- **The Amethyst** casino in Crown City: blackjack and slots.
- **Jobs:** Interact inside a VIGIL patrol car (vigilante) or the ambulance by the kitchen (medic).

## Reading the world
The sky is tinted with the colour of the gang that holds the ground you stand on.

**Driving:** handbrake in a turn to slide. Hold brake and accelerate from a stop to spin the
wheels, and steer for doughnuts. On a motorcycle, hold Crouch while accelerating for a wheelie
(long ones pay), and mind walls: a hard knock throws you off. In the air, accelerate or brake tilts you.

**Pleiadian craft:** ascend with Jump, descend with Crouch, and hold Attack to fire on drones.

**Failed a mission?** Press Y within 25 seconds, or use Mission log in the pause menu, to start again
beside it, healed and armed.

**Climbing:** jump at a wall or ledge while holding forward to catch it and pull yourself up.

## First steps
You start beside Reed House. Talk to Sir Jacob (green "J" on the minimap) to begin Chapter I. All eight chapters (49 missions), 21 side missions and five endings are playable. Side contacts show as
"?" on the minimap once the story reaches them.

## Develop
Character bodies are prebuilt in `data/bodies`; `tools/make_bodies.py` regenerates them.

    godot --headless --import
    godot --headless --fixed-fps 60 res://tests/test.tscn          # play tests
    godot --headless --fixed-fps 60 res://tests/soak.tscn -- 1     # random play, seed 1
    xvfb-run godot --rendering-driver opengl3 res://tests/shots.tscn -- /tmp/shots
    xvfb-run godot --rendering-driver opengl3 res://tests/poses.tscn -- /tmp/shots
    xvfb-run godot --rendering-driver opengl3 res://tests/tour.tscn -- /tmp/shots     # landmarks
    godot --headless --export-release Linux      # or Windows
