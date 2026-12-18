# River Strike

Fish from a gravel point where Cedar Creek meets the lake. Turn left for river timber, cast straight ahead into the current seam, or turn right for open lake water. The title screen runs a live fishing demo; **Start Fishing** hands you the rod.

Cast a little upstream in the river: the current carries your lure past cover, then slows as it reaches the lake. The cast limit varies from 8 m near the timber to 14 m at the seam and 24 m on the lake. Watch the line and the ripples to follow your lure.

On the lake, aim beside the mossy stumps about 15 m out. Timber-loving fish feed here too. Only minnows swim in the very shallow water around your feet. If **Too shallow** appears, reel in and cast farther out.

Listen in stereo to hear the upstream channel and the riffles by the rocks as you turn. Birds call from the trees, frogs answer near the bank, and water striders leave small ripples. An occasional bass may jump for an insect on the lake. These wild rises are separate from strikes on your line.

## Play

**Desktop:** Import `project.godot` in Godot 4.7.2 and press **F5**. The models, textures and sounds are included; no asset downloads or modeling tools are required.

**Browser:** [Play River Strike](https://rwrife.github.io/fishing-game/). To play this branch locally, install the matching Godot export templates and run these commands from the project root with Godot on your PATH:

```sh
godot --headless --import
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
python -m http.server 8000 --bind 127.0.0.1 --directory build/web
```

Open [the local game](http://127.0.0.1:8000/) in a WebGL 2 browser. The single-threaded build needs an HTTP server, not a direct file open.

## Controls

| Action | Keyboard / mouse | Touch |
| --- | --- | --- |
| Aim or counter a run | Point at the water; move to either side to pan. A / D or arrows also turn. | Swipe the water |
| Choose a lure before casting | 1–3, Q / E or mouse wheel | Tap the lure |
| Change weather | W | Tap the weather |
| Cast | Click to cast at the target, or hold and drag to adjust before release. Hold Space for a distance-based cast. | Hold **Cast**, aim with another finger, release |
| Hook, reel or release a catch | Space or left click | Tap **Strike**, hold **Reel**, or tap to release |
| Pause or mute | Esc / P or M | Tap the pause or speaker icon |

Press **F** for fullscreen or **H** to hide the HUD.

When **Strike** flashes, press again to set the hook. Reel in short bursts to keep tension in the green. Ease off before the line snaps, then press again as the marker falls into the gold band for a **Power Reel** burst. Steer against a run to keep the fish from taking line. Heavier fish, time in the safe zone and consecutive catches increase your score.

| Target | Length | Lure | Cover | Conditions |
| --- | --- | --- | --- | --- |
| Largemouth bass | 23–56 cm | Craw jig | River timber | Clear or golden hour |
| Smallmouth bass | 21–49 cm | Silver minnow | Current seam | Morning mist |
| Spotted bass | 20–44 cm | Firetail spinner | Open lake | Rain |
| Yellow perch | 16–36 cm | Silver minnow | Open lake | Clear |
| Bluegill | 14–29 cm | Firetail spinner | River timber | Clear |
| Rainbow trout | 25–61 cm | Firetail spinner | Current seam | Morning mist or rain |
| Black crappie | 18–39 cm | Silver minnow | River timber | Golden hour |

These combinations improve the odds but don't guarantee a bite. Weather also cycles between casts.

## Development

`river.tscn` is the entry point. `fishing.gd` runs the simulation, `river.gd` handles input and the demo, and `tackle.gd` drives the rod, reel and skinned hands. The four arm poses in `art/` are `grasp.glb` (rod), `wind.glb` (crank), `pinch.glb` (lip) and `support.glb` (belly). `fish.gd` animates the species rigs in `art/fish/`. `creek.gdshader` renders the water surface; `splash.gdshader` handles the airborne spray. The reference footage in `media/` is not part of the game.

The Blender generators include their rebuild commands at the top of each script. Run `blender -b --factory-startup --python-exit-code 1 -P art/fish/build.py` for all seven fish, or append `-- trout perch` to rebuild selected species. `art/blender/` contains the arm and tackle generators. `art/floodplain.py` builds the wooded banks; `blender/` contains the gravel point, lake timber, minnow and wildlife generators.

After importing, run:

```sh
godot --headless --script tests/fishing_test.gd
godot --headless --script tests/controls_test.gd --quit-after 200
```

The rocks, roots, dead trunk, ferns, shrubs, willow bark, forest floor and river pebbles use [Poly Haven CC0 assets](https://polyhaven.com/license). The arm rigs and textures are adapted from the supplied right-arm model, mirrored for the left. Barlow and Barlow Condensed are distributed under the [SIL Open Font License](fonts/OFL.txt).
