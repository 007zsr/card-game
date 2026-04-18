# AGENTS

## Project Entry Rule

This repository uses a docs-first workflow.

Before doing feature work, debugging, refactoring, or report updates, read:

- `E:\working_VSCODE\2026_4_14_newgame\project_docs`

Start with these files in order:

1. `project_docs/项目文档总览.md`
2. `project_docs/文档索引.md`
3. `project_docs/规范/文档真值表.md`
4. `project_docs/规范/长期开发指南_卡牌扩展与自动化治理.md`
5. The current active requirement in `project_docs/现役需求/`

## Runtime Evidence

If runtime evidence is needed, then inspect:

- `E:\working_VSCODE\2026_4_14_newgame\logs`

Use logs only after reading `project_docs`, unless the task is explicitly only log triage.

## Godot Runtime Rule

For this repository, the real Godot installation path is:

- `E:\godot`

When running Godot validation, headless checks, editor launch, or other engine commands:

1. Prefer `E:\godot\Godot_v4.6.2-stable_win64_console.exe`
2. If a GUI editor is needed, prefer `E:\godot\Godot_v4.6.2-stable_win64.exe`
3. Do not search old fallback locations first if `E:\godot` is available
4. Do not treat recycle bin results or other scanned legacy paths as the active engine source

## Headless Agent Rule

For this repository, formal Godot headless validation must go through the monitored wrapper under:

- `tools/headless_runner/run_headless_agent.ps1`

Preferred dedicated entry for the current battle framework validation:

- `tools/headless_runner/run_battle_framework_validation.ps1`

Rules:

1. Do not use raw `godot --headless ...` as the formal validation entry.
2. Use the headless agent so runs have timeout control, heartbeat monitoring, process-tree cleanup, and per-run logs.
3. Treat `logs/headless_runs/` result files as the execution truth for monitored headless runs.

## Retention Rule

High-growth directories use bounded retention and must be maintained by automation.

Participating categories:

- `project_docs/现役需求`
- `project_docs/变更记录`
- `project_docs/回归测试`
- `logs/headless_runs` grouped by run label
- timestamped `logs/godot20*.log` files

Rules:

1. `project_docs/现役需求`、`project_docs/变更记录`、`project_docs/回归测试` keep at most 10 entries per category.
2. `logs/headless_runs` grouped by run label and timestamped `logs/godot20*.log` files keep at most 10 entries per category.
3. Retention uses `copy -> verify -> delete source` as the normal path; do not use direct move as the default policy.
4. Failed copy, verify, or delete stages must be logged; do not fail silently.
5. `project_docs/总报告/` seven long-lived summary reports do not rotate.
6. `project_docs/规范/` does not rotate.
7. `trash/` is the only active recycle bin. Do not keep or revive retired alternate trash directories.
8. After adding files under the managed `project_docs` categories, run `tools/automation/run_repo_retention.ps1`.
9. Formal headless runs enforce retention automatically after each monitored run finishes.

## Repository Architecture

The repository is organized around `project_docs/` as the formal project memory.

- `project_docs/规范/` contains stable operating rules.
- `project_docs/现役需求/` contains the current execution basis.
- `project_docs/开发报告/` contains detailed internal progress reports.
- `project_docs/变更记录/` contains scope and rule changes.
- `project_docs/回归测试/` contains checklists and regression results.
- `project_docs/总报告/` contains external-facing summary documents.
- `project_docs/历史/` contains retired but still useful documents.

## Document Update Rule

Follow the update strategy defined in:

- `project_docs/文档索引.md`
- `project_docs/规范/文档更新机制.md`

Key rules:

- `auto` documents may be updated after relevant task completion.
- `manual` documents must not be updated unless their trigger condition is met.
- Unregistered documents default to `none`.

## Summary Report Trigger

The seven summary reports under `project_docs/总报告/` are manual-only.

Their fixed refresh command is:

`DOC_REFRESH_ALL_SUMMARIES`

When that command is executed, first check `logs/headless_runs` against the 10-entry cap, then refresh all seven summary reports, then run the governed document retention check for `project_docs/现役需求`、`project_docs/变更记录`、`project_docs/回归测试` with the 10-entry cap and oldest-first recycle into `trash/`.
Use `tools/automation/run_doc_refresh_all_summaries.ps1` as the governed automation hook for that command.
Do not update those seven summary reports during ordinary task completion.

## Truth Source Rule

When documentation conflicts:

1. Current project state comes first.
2. Active detailed reports come second.
3. External summary reports are output summaries, not the detail-layer source of truth.

## Practical Working Order

1. Read `project_docs/`
2. Identify the active requirement and update policy
3. Do the task
4. Update only the relevant managed documents
5. Check `logs/` if runtime verification is needed
