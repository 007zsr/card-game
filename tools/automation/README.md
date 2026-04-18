# Repo Automation

This directory contains repo-level maintenance automation.

## Retention

Use `run_repo_retention.ps1` to enforce bounded retention for governed docs and runtime logs:

- `project_docs/现役需求`
- `project_docs/变更记录`
- `project_docs/回归测试`
- `logs/headless_runs` grouped by run label
- timestamped `logs/godot20*.log` files

Rules:

- Document categories keep at most 10 entries each.
- Runtime log categories keep at most 10 entries each.
- Overflow always goes through `copy -> verify -> delete source` into `trash/`.
- Never delete the source before the copied entry has been verified.
- Write retention logs for copy, verify, and delete outcomes.
- `project_docs/总报告/` seven long-lived summary reports do not rotate.
- `project_docs/规范/` does not rotate.
- Long-term governance baseline: `project_docs/规范/长期开发指南_卡牌扩展与自动化治理.md`

Manual entry:

```powershell
.\tools\automation\run_repo_retention.ps1
```

Summary-refresh postcheck:

```powershell
.\tools\automation\run_doc_refresh_all_summaries.ps1
```
