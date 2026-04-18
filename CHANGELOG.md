# Changelog

All notable public repository changes are recorded in this file.

## [0.1.0] - 2026-04-19

### Added

- Established the first public GitHub baseline for the project.
- Added root-level version tracking via `VERSION`.
- Added a governed `CHANGELOG.md` entry for release tracking.
- Defined the first public upload scope and local-only exclusion rules in `README.md` and `.gitignore`.

### Included In This Baseline

- Godot project files, scenes, scripts, UI, fonts, automation tools, and formal project documentation under `project_docs/`.
- Current battle framework implementation, unified status chain, and the formal `chaoshi` water-card expansion already present in the working project state.

### Excluded From This Baseline

- Local Godot cache data under `.godot/`
- Runtime logs under `logs/`
- Recycled files under `trash/`
- Local editor and agent working directories such as `.vscode/` and `.agent/`
- Temporary validation artifacts matching `__tmp_*`
