# Headless Runner

正式 Godot headless 验证入口统一放在本目录。

## 规则

- 正式验证不要再直接裸跑 `godot --headless ...`
- 统一先走 `run_headless_agent.ps1`
- 常用战斗底层专项验证可直接走 `run_battle_framework_validation.ps1`

## 示例

```powershell
.\tools\headless_runner\run_battle_framework_validation.ps1
```

```powershell
.\tools\headless_runner\run_headless_agent.ps1 `
  -Script "res://tools/headless_runner/scenarios/fault_total_timeout.gd" `
  -Label "fault_total_timeout" `
  -TotalTimeoutSec 5 `
  -IdleTimeoutSec 30 `
  -HeartbeatTimeoutSec 10
```

## Retention

- After each monitored run, the agent enforces retention automatically.
- `logs/headless_runs` keeps at most 10 run folders per run label.
- Timestamped `logs/godot20*.log` files also rotate with the same 10-file cap.
- Runtime retention uses `copy -> verify -> delete source` into `trash/logs/...`.
- The source entry must not be deleted until the copied trash entry is verified.
- The long-term governance rule source is `project_docs/规范/长期开发指南_卡牌扩展与自动化治理.md`.

每次运行都会在 `logs/headless_runs/` 下生成独立目录，并写出 `stdout.log`、`stderr.log`、`heartbeat.log`、`meta.json`、`result.json`。
