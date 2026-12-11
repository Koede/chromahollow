# Web export

Preset: `godot/export_presets.cfg` ("Web", single-thread, no extensions).

1. Godot 4.7.2 editor + export templates from github.com/godotengine/godot-builds releases.
2. `cd godot && godot --headless --import && godot --headless --export-release Web` writes `build/web/`.
3. For the claude.ai artifact host (no `.pck`, 32 MiB file cap): gzip `index.wasm` to `index.wasm.gz.txt`, rename `index.pck` to `index.pck.txt`, and add a `fetch()` shim in `index.html` that remaps both (the wasm is inflated with `DecompressionStream`).

## Touch controls

`godot/touch.gd` draws a floating stick (left) and buttons (right) over the 320x180 view: jump, sword (J), axe (K), shield (L), dodge, the four color keys (U I O P), gray, pause and restart. Each control presses and releases the key it stands for (`Input.parse_input_event`), so the rules and `main.gd` see ordinary key input. They show on a touch device, or on the first touch anywhere; `?touch` on the web address shows them at once. `emulate_mouse_from_touch` is off in `project.godot`, so a finger never also strikes as a mouse click. Test: `godot --headless --path godot -s tests/test_touch.gd`.
