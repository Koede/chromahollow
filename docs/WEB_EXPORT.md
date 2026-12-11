# Web export

Preset: `godot/export_presets.cfg` ("Web", single-thread, no extensions).

1. Godot 4.7.2 editor + export templates from github.com/godotengine/godot-builds releases.
2. `cd godot && godot --headless --import && godot --headless --export-release Web` writes `build/web/`.
3. For the claude.ai artifact host (no `.pck`, 32 MiB file cap): gzip `index.wasm` to `index.wasm.gz.txt`, rename `index.pck` to `index.pck.txt`, and add a `fetch()` shim in `index.html` that remaps both (the wasm is inflated with `DecompressionStream`).
