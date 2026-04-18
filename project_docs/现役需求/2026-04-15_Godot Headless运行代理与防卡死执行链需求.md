# 2026-04-15 Godot Headless运行代理与防卡死执行链需求

## 文档元信息
- 文档标题：2026-04-15 Godot Headless运行代理与防卡死执行链需求
- 文档类型：旧需求说明
- 面向对象：项目内部参考
- 更新方式：none
- 最近更新时间：2026-04-15
- 当前状态：已失去现役身份

## 失效说明

本文件已被 `现役需求/2026-04-15_战斗5x5规格与常规攻击规则需求.md` 取代。

当前继续执行时，不再以本文件为准。

## 原文档状态

- 状态：现役
- 生效日期：2026-04-15
- 失效日期：2026-04-15
- 替代文档：`现役需求/2026-04-15_战斗5x5规格与常规攻击规则需求.md`

## 原需求摘要

- 建立统一 Godot headless 运行代理
- 为正式验证链补超时、heartbeat、日志归档和进程树回收
- 将 `BattleContext` 专项验证收口到统一 agent 入口

## 仍然有效的结构基础

- `tools/headless_runner/` 继续作为正式 Godot headless 运行入口
- `headless_run_agent.py`、`run_headless_agent.ps1`、`heartbeat_reporter.gd` 继续作为现役验证链基础
- `validate_battle_framework.gd` 继续作为战斗底层专项 headless 验证脚本

最后更新时间：2026-04-15
