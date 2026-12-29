This package keeps SVG snapshots pre-generated to avoid expensive MoonBit pre-build steps.

Manual regeneration:
- `moon run scripts/generate_svg_snapshots.mbtx` (requires Graphviz `dot`; regenerates `tests/render/svg/*.svg` from `tests/render/svg/cases.txt`).
- `moon run scripts/generate_svg_renderer_snapshots.mbtx` (requires Graphviz `dot`; regenerates `tests/render/svg_snapshot/*.svg` from `tests/render/svg_snapshot/cases.txt`).
