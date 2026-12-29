# Strict Parity Guard

This repository keeps `dot`, `xdot`, and `svg` outputs byte-for-byte aligned
with Graphviz fixtures.

## 1) Full strict check

Run this before landing layout/rendering changes:

```bash
moon run scripts/check_strict_parity.mbtx -- --formats dot xdot svg
```

What it enforces:

- strict whole-file byte comparison (no fuzzy matching)
- fixture manifest coverage (no extra/missing fixture files)
- manifest alignment between `dot` / `xdot` / `svg`
- optional JSON report output via `--report-json`
- optional unified diff output via `--write-diff`

## 1.5) Local pre-commit guard (recommended)

Run the staged-snapshot guard before committing:

```bash
moon run scripts/run_local_guard.mbtx
```

This command runs:

- strict parity sentinel checks
- strict parity full-corpus checks

## 2) Fast sentinel check

For quick iteration on known fragile cases:

```bash
moon run scripts/check_strict_parity.mbtx -- --formats dot xdot svg --focus ldbxtried typeshar
```

## 3) History scan for regressions

To locate where regressions entered a commit chain:

```bash
moon run scripts/scan_strict_parity_history.mbtx -- \
  --good <known-good-commit> \
  --bad <range-end-commit> \
  --formats dot xdot svg
```

Optional fast mode:

```bash
moon run scripts/scan_strict_parity_history.mbtx -- \
  --good <known-good-commit> \
  --bad <range-end-commit> \
  --formats dot xdot svg \
  --focus ldbxtried typeshar
```

## 4) CI guard

- `.github/workflows/strict-parity.yml` runs on PR/push and enforces:
  - sentinel strict checks (`ldbxtried`, `typeshar`)
  - full strict corpus checks (`dot`/`xdot`/`svg`)
  - uploads a parity report artifact (mismatch outputs + unified diffs when present)
  - updates a sticky PR comment with per-format mismatch summary and diff file hints
- `.github/workflows/strict-parity-history.yml` is manual (`workflow_dispatch`)
  and runs commit-range scans using `scripts/scan_strict_parity_history.mbtx`
  (uploads JSON/log artifacts and writes a step summary table).
- `.github/workflows/strict-parity-bisect.yml` is manual (`workflow_dispatch`)
  and finds the first bad commit using
  `scripts/find_first_strict_parity_regression.mbtx`
  (uploads JSON/log artifacts and writes a first-bad summary).

## 5) First bad commit bisect (local)

```bash
moon run scripts/find_first_strict_parity_regression.mbtx -- \
  --good <known-good-commit> \
  --bad <known-bad-commit> \
  --formats dot xdot svg
```

Optional fast mode:

```bash
moon run scripts/find_first_strict_parity_regression.mbtx -- \
  --good <known-good-commit> \
  --bad <known-bad-commit> \
  --formats dot xdot svg \
  --focus ldbxtried typeshar
```
