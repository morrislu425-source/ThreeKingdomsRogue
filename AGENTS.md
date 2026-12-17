# AGENTS.md — 乱世三国：英雄征途（ThreeKingdomsRogue）

> 本文件是给 AI Agent 与协作者的项目公约。任何开发动作前必须先读完本文件与 `README.md`。

## 1. 项目基本信息

- 项目代号：`ThreeKingdomsRogue`
- 游戏名：乱世三国：英雄征途
- 引擎：Godot 4.x（当前校验版本见 `README.md`）
- 语言：GDScript
- 目标平台：Windows PC（优先），未来移植 Android
- 类型：2D 俯视角动作 Roguelike

## 2. 开发原则

1. 优先保证项目「能跑起来」，再叠加功能。
2. 所有代码必须模块化：数据、输入、表现、逻辑分层，不写巨型脚本。
3. 角色、技能、敌人、装备、升级尽量使用 `Resource` 数据配置（`src/data/`）。
4. 输入系统必须与具体设备解耦：业务代码只读语义动作名，不直接判断按键。
5. 随机生成必须支持 Seed，可复现问题（统一走 `GameRNG`）。
6. 不允许未经分析就大规模重写现有模块。
7. 新功能必须评估与已有系统的兼容性。
8. 不允许用空函数、假数据伪装功能完成。
9. 不允许隐藏、忽略或关闭错误检查来获得虚假的成功结果。

## 3. Agent 执行规则

1. 开始任务前先读 `README.md` 与 `AGENTS.md`。
2. 先检查当前项目结构与相关代码，再动手。
3. 复杂任务先给出实施计划。
4. 每次只推进一个明确的开发阶段。
5. 修改前检查现有接口与依赖。
6. 修改后运行 Godot 检查（见第 5 节命令）。
7. 发现错误必须定位并修复；无法修复时报告真实错误。
8. 每个阶段结束时输出：修改文件清单 + 测试报告。
9. 不允许未经确认删除文件或修改系统配置。

## 4. Git 规则

1. 重大修改前检查 `git status`。
2. 不覆盖用户已有提交。
3. 不自动推送远程仓库。
4. 不提交 `.godot/` 缓存目录（已在 `.gitignore` 中）。
5. 阶段完成后给出清晰的提交说明建议。

## 5. 校验命令（Windows）

引擎为便携版，路径不写进仓库，由环境变量或命令行指定：

```powershell
# 语法/资源校验（不启动游戏）
& $env:GODOT_BIN --headless --path . --quit

# 空跑 300 帧后退出（跑通主场景，能暴露运行时错误）
& $env:GODOT_BIN --headless --path . --quit-after 300

# 自动化冒烟测试（必须全绿才算阶段完成）
& $env:GODOT_BIN --headless --path . res://tests/combat_smoke.tscn
& $env:GODOT_BIN --headless --path . res://tests/run_flow_smoke.tscn
& $env:GODOT_BIN --headless --path . res://tests/upgrade_smoke.tscn
& $env:GODOT_BIN --headless --path . res://tests/skill_smoke.tscn
```

新增脚本类后需先让编辑器注册全局类（否则 `class_name` 解析失败）：

```powershell
& $env:GODOT_BIN --headless --path . --editor --quit
```

若无 `GODOT_BIN`，使用本机实际路径，例如仓库外层的 `tools/godot/Godot_v4.8-stable_win64.exe`。

## 6. 美术规则

1. 初期允许使用简单几何图形占位。
2. 不要把占位素材描述为正式美术资源。
3. 不使用未经授权的商业游戏素材。
4. 资源保持清晰目录分类：`src/`（代码）、`art/`（正式美术）、`audio/`。

## 7. 质量要求：测试报告口径

所有测试报告必须区分四类，逐条列出：

- `已实际执行并通过`
- `已执行但失败`
- `尚未执行`
- `需要人工验证`

**严禁声明没有执行过的测试已经通过。**
