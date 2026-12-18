# River Strike

Fish Cedar Creek from the bow of a stationary bass boat. Turn through 180 degrees, cast under fallen timber or across open water, and fight the fish without snapping the line. The title screen runs a live fishing demo; **Start Fishing** hands you the rod.

[Reference video](media/reference.mp4) · [Full Godot gameplay](media/gameplay.mp4) · [Side-by-side video](media/comparison.mp4)

![Reference footage on the left and the rendered game on the right, from cast to catch](media/comparison.webp)

The creek, boat, tackle, hands and fish are rendered in 3D. The reference footage is for comparison only. Godot ignores the `media` directory.

## Play

**Desktop:** Import `project.godot` in Godot 4.7.2 and press **F5**. The models, textures and sounds are included; no asset downloads or modeling tools are required.

**Browser:** The [GitHub Pages play link](https://rwrife.github.io/fishing-game/) goes live after the first successful deployment from `main`. To play this branch locally, install the matching Godot export templates and run these commands from the project root with Godot on your PATH:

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
| Aim or counter a run | A / D, arrows or mouse | Swipe the water |
| Choose a lure before casting | 1–3, Q / E or mouse wheel | Tap the lure |
| Change weather | W | Tap the weather |
| Cast | Hold Space or left click, then release | Hold **Cast**, aim with another finger, release |
| Hook, reel or release a catch | Space or left click | Tap **Strike**, hold **Reel**, or tap to release |
| Pause or mute | Esc / P or M | Tap the pause or speaker icon |

Press **F** for fullscreen or **H** to hide the HUD.

When **Strike** flashes, press again to set the hook. Reel in short bursts to keep tension in the green. Ease off before the line snaps, but don't let it go slack. Steer against a run to keep the fish from taking line. Heavier fish, time in the green and consecutive catches increase your score.

| Target | Lure | Cover | Conditions |
| --- | --- | --- | --- |
| Largemouth bass | Craw jig | Fallen timber | Clear or golden hour |
| Smallmouth bass | Silver minnow | Rocky shallows | Morning mist |
| Spotted bass | Firetail spinner | Open pool | Rain |

These combinations improve the odds but don't guarantee a bite. Weather also cycles between casts.

## Development

`river.tscn` is the entry point. `fishing.gd` runs the simulation, `river.gd` handles input and the demo, and `tackle.gd` drives the rod, reel and skinned hands. The four editable arm rigs in `art/` are `grasp.glb` (rod), `wind.glb` (crank), `pinch.glb` (lip) and `support.glb` (belly). Each uses the same finger segment lengths and shares the `angler` textures. Hand contact and wrist transitions are still a work in progress.

After importing, run:

```sh
godot --headless --script tests/fishing_test.gd
godot --headless --script tests/controls_test.gd --quit-after 200
```

The rocks, roots, dead trunk, ferns, shrubs, willow bark, forest floor and river pebbles use [Poly Haven CC0 assets](https://polyhaven.com/license). The arm rigs and textures are adapted from the supplied right-arm model, mirrored for the left. Barlow and Barlow Condensed are distributed under the [SIL Open Font License](fonts/OFL.txt).
