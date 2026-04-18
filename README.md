# 卡牌修仙传

一个基于 Godot 4 的卡牌修仙项目仓库。当前仓库采用 `project_docs/` 作为正式文档主入口，并从 `v0.1.0` 开始建立公开可持续的版本管理基线。

## 当前版本

- 当前版本：`0.1.0`
- 版本真值文件：[VERSION](VERSION)
- 版本标签格式：`v<semver>`，当前基线标签为 `v0.1.0`

## 主要入口

- [项目文档总览](project_docs/%E9%A1%B9%E7%9B%AE%E6%96%87%E6%A1%A3%E6%80%BB%E8%A7%88.md)
- [文档索引](project_docs/%E6%96%87%E6%A1%A3%E7%B4%A2%E5%BC%95.md)
- [变更记录](CHANGELOG.md)

## 当前总报告体系

- [项目总报告](project_docs/%E6%80%BB%E6%8A%A5%E5%91%8A/%E9%A1%B9%E7%9B%AE%E6%80%BB%E6%8A%A5%E5%91%8A.md)
- [功能图鉴](project_docs/%E6%80%BB%E6%8A%A5%E5%91%8A/%E5%8A%9F%E8%83%BD%E5%9B%BE%E9%89%B4.md)
- [人物图鉴](project_docs/%E6%80%BB%E6%8A%A5%E5%91%8A/%E4%BA%BA%E7%89%A9%E5%9B%BE%E9%89%B4.md)
- [卡牌图鉴](project_docs/%E6%80%BB%E6%8A%A5%E5%91%8A/%E5%8D%A1%E7%89%8C%E5%9B%BE%E9%89%B4.md)
- [地图图鉴](project_docs/%E6%80%BB%E6%8A%A5%E5%91%8A/%E5%9C%B0%E5%9B%BE%E5%9B%BE%E9%89%B4.md)
- [任务图鉴](project_docs/%E6%80%BB%E6%8A%A5%E5%91%8A/%E4%BB%BB%E5%8A%A1%E5%9B%BE%E9%89%B4.md)
- [装备图鉴](project_docs/%E6%80%BB%E6%8A%A5%E5%91%8A/%E8%A3%85%E5%A4%87%E5%9B%BE%E9%89%B4.md)

## 本次纳入版本控制的主要范围

以下内容默认纳入 Git 与 GitHub 仓库：

- 项目工程与配置：`project.godot`、`.editorconfig`、`.gitattributes`、资源导入配置文件
- 源码与场景：`autoload/`、`scripts/`、`scenes/`、`ui/`
- 必要资源：`fonts/`、`icon.svg`
- 工具链与自动化：`tools/`
- 正式项目文档：`project_docs/`、`AGENTS.md`、`README.md`、`CHANGELOG.md`、`VERSION`

以下内容默认不上传：

- 本地运行缓存：`.godot/`
- 运行日志与验证产物：`logs/`
- 回收站与回收副本：`trash/`
- 本地编辑器和代理工作目录：`.vscode/`、`.agent/`
- 临时验证残留与一次性文件：`__tmp_*`

## 版本管理规则

项目从 `0.1.0` 开始采用简化语义化版本规则：

- 日常小更新：`0.1.0 -> 0.1.1 -> 0.1.2`
- 成组功能更新：`0.1.x -> 0.2.0`
- 首个稳定大版本：后续再考虑 `1.0.0`

版本唯一真值保持三处一致：

1. `VERSION`
2. `README.md` 当前版本说明
3. Git tag，例如 `v0.1.0`

## 每日更新上传流程

后续每次正式上传时，统一按以下顺序执行：

1. 完成当天开发内容并检查本次改动范围
2. 更新 `CHANGELOG.md`
3. 更新 `VERSION`
4. 同步 `README.md` 中的当前版本号
5. 提交代码
6. 创建对应版本 tag，例如 `v0.1.1`
7. 推送提交与 tag 到远程仓库

建议提交说明格式：

- `release: v0.1.0 initial github baseline`
- `release: v0.1.1 daily update`

## 运行与验证说明

- 本地正式文档入口：`project_docs/`
- 当前仓库规则采用 docs-first 工作流
- Godot 正式 headless 校验统一走 `tools/headless_runner/` 下的包装脚本
