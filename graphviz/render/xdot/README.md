This package keeps xdot snapshots pre-generated to avoid expensive MoonBit pre-build steps.

Manual regeneration:
- `moon run scripts/generate_xdot_snapshots.mbtx` (requires Graphviz `dot`; regenerates `tests/render/xdot/*.xdot` from `tests/render/xdot/cases.txt`).
