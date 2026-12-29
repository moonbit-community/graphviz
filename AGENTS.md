# Agent Instructions

This repository aims for strict Graphviz parity (`dot` / `xdot` / `svg`) using byte-for-byte fixtures.

## Fixture Source of Truth (Mandatory)

Strict parity fixtures are reference artifacts, not self-generated expectations.

- The fixture reference version is upstream Graphviz `14.1.1`.
- Generate or refresh `dot` / `xdot` / `svg` fixtures with an external Graphviz `14.1.1` binary, preferably a Homebrew-installed `graphviz@14.1.1` binary such as `/opt/homebrew/opt/graphviz@14.1.1/bin/dot` or `/usr/local/opt/graphviz@14.1.1/bin/dot`.
- Treat `refs/graphviz` primarily as source/input corpus and upstream code reference, not as the default fixture-authoring binary. Its checked-out revision may drift for other repository needs and must not silently redefine fixture expectations.
- Do **not** generate or refresh parity fixtures with this repository's own `dot.exe`. Using the implementation under test to author its own expected outputs makes the parity check meaningless.
- The repository `dot.exe` remains the subject of `scripts/check_strict_parity.mbtx`; the fixture corpus must come from upstream Graphviz outputs.
- If the fixture reference version is intentionally changed in the future, treat that as a reference-version migration: regenerate the affected fixtures from upstream, rerun parity checks, and validate the broader corpus before committing.

## Commit Guard Rules (Mandatory)

Before pushing a no-regression milestone, run the full local guard and ensure it passes:

```bash
moon run scripts/run_local_guard.mbtx
```

For long-running refactors, once the current slice passes local validation, you may create a checkpoint commit before the full guard finishes and begin the next slice while the guard runs. The minimum local validation for such a checkpoint is:

```bash
moon check --target native --deny-warn
moon test <affected packages> --target native --release --deny-warn
```

Do not push a checkpoint commit until `moon run scripts/run_local_guard.mbtx` passes for that checkpoint.

`scripts/run_local_guard.mbtx` validates:

- full release MoonBit test suite via `scripts/run_moon_test_full.mbtx`
  - runs `moon test --target native --release --deny-warn`
  - default parallelism auto-detects CPU count (override via `MOON_TEST_JOBS`)
  - runs strict full-corpus parity via `scripts/check_strict_parity.mbtx` (`dot` / `xdot` / `svg`) against the release `dot.exe`
- snapshot-input candidate alignment (`scripts/check_snapshot_input_candidates.mbtx`)
- strict parity case-list invariants (`scripts/check_strict_parity_case_lists.mbtx`)
- `DOT_CAPTURE_ORDERING_INPUTS` env-invariance (`dot` / `xdot` / `svg`) on `tests/capture_env_invariant_cases.txt`

Performance/reliability mode:

- guard reuses `_build/local_guard/worktree/_build`, `.mooncakes`, and `refs/graphviz` between runs for faster iterative refactors
- set `LOCAL_GUARD_PRISTINE=1` to force a fully clean worktree build when needed
- set `LOCAL_GUARD_TIMING=1` to print per-step guard timing breakdown
- guard caches last successful result by staged tree hash + `moon --version`; use `LOCAL_GUARD_FORCE=1` to bypass cache
- cache auto-bypasses when `LOCAL_GUARD_PRISTINE=1` or `LOCAL_GUARD_TIMING=1`; set `LOCAL_GUARD_CACHE=0` to disable cache globally
- cache key also includes guard tuning env overrides (`LOCAL_GUARD_FROZEN`, `LOCAL_GUARD_SUBMODULE_CHECK`, `LOCAL_GUARD_SUPPRESS_CLANG_EXIT_WARNING`, `LOCAL_GUARD_SANITIZE_DOT_ENV`, `MOON_TEST_JOBS`, `STRICT_PARITY_JOBS`, `CAPTURE_ENV_INVARIANCE_JOBS`, `DOT_WRITE_PARITY_ARTIFACTS`)
- guard skips `git submodule update` when worktree `refs/graphviz` already matches staged gitlink (set `LOCAL_GUARD_SUBMODULE_CHECK=0` to always sync)
- guard defaults to `--frozen` for moon commands and auto-falls back to non-frozen on failure (set `LOCAL_GUARD_FROZEN=0` to disable)
- guard clears ambient `DOT_*` env vars before running checks (except `DOT_WRITE_PARITY_ARTIFACTS`; set `LOCAL_GUARD_SANITIZE_DOT_ENV=0` to keep caller DOT env)
- parity tests only persist snapshot artifacts for mismatches by default; set `DOT_WRITE_PARITY_ARTIFACTS=1` to force writing all parity outputs under `target/render/*`
- set `STRICT_PARITY_JOBS` to tune full-corpus strict parity checker parallelism (defaults to `MOON_TEST_JOBS`)
- set `CAPTURE_ENV_INVARIANCE_JOBS` to tune env-invariance checker parallelism (defaults to `MOON_TEST_JOBS`)
- guard uses `git -c core.hooksPath=/dev/null` for worktree sync to avoid local hook noise/interference
- guard defaults to `scripts/moon_cc_wrapper.sh` to suppress known generated-C `exit` redeclaration noise (disable via `LOCAL_GUARD_SUPPRESS_CLANG_EXIT_WARNING=0`)
- `scripts/run_local_guard.mbtx` is intentionally argument-free; tune behavior via `LOCAL_GUARD_*` env vars

If the guard fails:

- do **not** push the failing checkpoint or milestone commit
- stash or shelve any later WIP based on top of that checkpoint
- return to the failing commit, fix regressions first, and rerun the guard until it passes
- resume later queued work only after the checkpoint is green again

## Guard Changes

When changing guard scripts/workflows (`scripts/run_local_guard.mbtx`, `scripts/run_moon_test_full.mbtx`, `scripts/check_capture_env_invariance.mbtx`, `scripts/check_strict_parity.mbtx`, `scripts/check_strict_parity_case_lists.mbtx`, `scripts/scan_strict_parity_history.mbtx`, `scripts/find_first_strict_parity_regression.mbtx`, `.github/workflows/*strict-parity*`), also run at least one local smoke command for the changed path.

History/bisect workflow defaults:

- `tests/strict_parity_history_focus_cases.txt` is the default focus file for strict parity history and bisect workflows.
- `tests/strict_parity_known_regression_cases_f9bfd00.txt` is the required known-regression cluster; history focus list must cover it.
- `tests/strict_parity_uncovered_input_cases.txt` lists input-corpus cases intentionally excluded from strict parity manifests.
- keep this list aligned with known high-signal regression clusters.
