# River Strike

Fish from a gravel point where Cedar Creek meets the lake. Turn left for river timber, cast straight ahead into the current seam, or turn right for open lake water. The title screen runs a live fishing demo; **Start Fishing** hands you the rod.

## From reference to game

The original comparison follows a cast from start to catch: reference footage on the left, the earlier boat-based Godot build on the right. [Play the current shore version](https://rwrife.github.io/fishing-game/) to see what's changed since.

![Reference footage on the left and the original River Strike gameplay on the right, from cast to catch](media/comparison.webp)

[Reference video](media/reference.mp4) · [Full Godot gameplay](media/gameplay.mp4) · [Side-by-side video](media/comparison.mp4)

## Fishing the point

Cast a little upstream in the river: the current carries your lure past cover, then slows as it reaches the lake. The power meter shows the predicted landing distance and the local limit: about 26 ft near the timber, 39 ft straight upriver, 46 ft at the seam and 79 ft on the lake. An orange meter indicates shallow water.

With a mouse, point at the water and hold the left button. The ring marks your target and the white marker sweeps back and forth. **Release in the gold band** to hit the ring. Less power lands short; more power casts beyond it. You can adjust your aim while charging. At either camera stop, point at the water beyond the center of the view to cast out to the edge. On touchscreens, tap there with your aiming finger.

On the lake, aim beside the mossy stumps about 49 ft out. Timber-loving fish feed here too. Only minnows swim in the very shallow water around your feet. If **Too shallow** appears, reel in and cast farther out.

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
| Aim or counter a run | Point at the water; move to either side to pan. A / D or arrows also turn. | Swipe the water, drag **Reel** sideways, or tilt during a fight |
| Choose a lure before casting | 1–3, Q / E or mouse wheel | Tap the lure |
| Change weather | W | Tap the weather |
| Cast | Hold left click and release in gold, or hold Space for a distance-based cast | Hold **Cast**, aim with another finger, release |
| Hook, reel or release a catch | Space or left click | Tap **Strike**, hold **Reel**, or tap to release |
| Pause or mute | Esc / P or M | Tap the pause or speaker icon |

Press **F** for fullscreen or **H** to hide the HUD.

When **Strike** flashes, press again to set the hook. Reel in short bursts to keep tension in the green. Ease off before the line snaps, then press again as the marker falls into the gold band for a **Power Reel** burst. Steer against a run to keep the fish from taking line. Heavier fish, time in the safe zone and consecutive catches increase your score.

Fish farther out pull harder, run more frequently and take more line if you don't counter. Resistance eases as you reel them closer. On a phone, hold **Reel** and slide your thumb left or right, or turn on **Pause → Tilt steering** and lean the phone to counter a run. Allow motion access if prompted. Touch stays available if the sensor is unavailable or permission is denied.

Each cast gets **one chance at a bite** after the lure spends enough time in fishable water. Odds range from 30% for a poor match to 50% for an ideal one. The lure panel suggests a bait or target species as you aim. The fish respond to where the lure has drifted and the weather at the time of the bite. A blank cast doesn't break your streak. Once a fish strikes, you have 1.7 seconds to set the hook.

| Target | Length | Lure | Preferred water and range | Conditions |
| --- | --- | --- | --- | --- |
| Largemouth bass | 9.1–22.0 in | Craw jig | River timber or mossy stumps, 20–52 ft | Clear or golden hour |
| Smallmouth bass | 8.3–19.3 in | Silver minnow | Current seam, 20–33 ft | Morning mist |
| Spotted bass | 7.9–17.3 in | Firetail spinner | Open lake, 52–79 ft | Rain |
| Yellow perch | 6.3–14.2 in | Silver minnow | Open lake, 23–43 ft | Clear |
| Bluegill | 5.5–11.4 in | Firetail spinner | River timber, 15–20 ft | Clear |
| Rainbow trout | 9.8–24.0 in | Firetail spinner | Current seam, 33–46 ft | Morning mist or rain |
| Black crappie | 7.1–15.4 in | Silver minnow | Mossy stumps, 39–59 ft | Golden hour |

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
