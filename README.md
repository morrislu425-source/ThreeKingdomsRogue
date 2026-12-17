# 乱世三国：英雄征途（ThreeKingdomsRogue）

三国题材 **2D 俯视角动作 Roguelike**。当前处在「主动技能」阶段：一局 = 12 个房间，清空后先三选一升级词条再推进，难度按楼层递增，末间为 BOSS；战斗部分包含走位 / 普攻 / 冲刺 / 受击，以及两个带冷却的数据化主动技能。

- 引擎：Godot **4.8-stable**（GL Compatibility 渲染，Windows 便携版，不写入系统）
- 语言：GDScript
- 目标平台：Windows PC；结构上为 Android 预留（输入经服务层解耦）
- 美术：**全部为几何图形占位素材，不是正式美术资源**

## 快速开始

1. 取得引擎（便携版，放在仓库外，避免提交进 Git）：

```
<工作区>/tools/godot/Godot_v4.8-stable_win64.exe
```

2. 用编辑器打开本目录（`project.godot` 所在目录），或直接命令行运行：

```powershell
$env:GODOT_BIN = "..\tools\godot\Godot_v4.8-stable_win64.exe"
& $env:GODOT_BIN --path .
```

3. 指定 Seed 复现同一局：

```powershell
& $env:GODOT_BIN --path . -- --seed=12345
```

## 操作

| 动作 | 键鼠 |
| --- | --- |
| 移动 | `W A S D` / 方向键 |
| 普攻 | `J` / 鼠标左键（朝当前朝向的扇形范围） |
| 冲刺 | `K` / `空格`（冲刺期间有短暂无敌，有冷却） |
| 主动技能 1 | `Q` 旋风斩（以自身为中心的范围伤害，冷却 6 秒） |
| 主动技能 2 | `E` 破阵突刺（朝当前朝向的前方范围伤害，冷却 8 秒） |
| 词条选择 | 清场后弹出：`←` `→` 切换、`Enter` 确认，或直接鼠标/触屏点击卡片 |
| 重开 | `R` |

## 目录结构

```
src/
  autoload/          # 全局单例：GameRNG（Seed 随机）、InputService（输入解耦）
  data/              # Resource 数据层：CombatStats / PlayerStats / EnemyStats / RoomPlan
                     #   UpgradeDef / UpgradeEffect / UpgradePool（升级词条）
                     #   SkillDef（主动技能）
    resources/       # 具体数值配置 .tres
      upgrades/      # 每一条词条一个 .tres
      skills/        # 每一个主动技能一个 .tres
  actors/player/     # 玩家场景与脚本
  actors/enemy/      # 敌人场景与脚本（IDLE/CHASE/WINDUP/RECOVER 状态机）
  world/             # main（流程装配）、room（按计划刷怪与清场判定）
  ui/                # HUD（含技能冷却栏）、UpgradePicker（清场三选一界面）
  systems/           # CombatQuery（命中与伤害）、RunDirector（房间序列生成）
                     #   UpgradeRoller（词条抽取）、UpgradeApplier（词条结算）
tests/               # 自动化冒烟测试（headless 可跑）
```

## 设计要点

- **数值外置**：角色与敌人的血量、移速、攻击力、冷却、击退都写在 `src/data/resources/*.tres`，改数值不需要动代码。
- **输入解耦**：业务层只调用 `InputService.get_move_vector()` 等语义接口；`InputService` 预留了 `virtual_move` 等字段，接触屏摇杆时不需要改玩家逻辑。
- **Seed 可复现**：所有随机走 `GameRNG`，`--seed=` 可复现同一局刷怪分布；HUD 常驻显示当前 Seed。
- **命中判定**：使用同一帧内的同步 `intersect_shape` 查询（`CombatQuery`），结果确定、便于测试，不依赖 Area2D 信号时序。
- **词条即数据**：每条升级是 `src/data/resources/upgrades/*.tres`，文案由 `effects` 自动生成，不会出现「描述写 +15%、实际改别的字段」；结算只改 `PlayerStats` 副本，不污染共享的 `.tres`。
- **词条可复现**：抽取走 `GameRNG.fork(5000 + 房间序号)`，只与 Seed 和房间有关，重开同 Seed 同房间选到的三张卡完全一致。
- **技能即数据**：主动技能配置在 `src/data/resources/skills/*.tres`（`SkillDef`），冷却、伤害倍率、范围、前移距离、击退、配色都是字段；技能伤害按「当前攻击伤害 × 倍率」结算，攻击力类词条会同步提升技能伤害。

## 当前已实现 / 未实现

已实现：
- 玩家移动、方向性扇形普攻、冲刺（带无敌帧）、受击无敌与击退
- 敌人追击、前摇预警（变黄）、出招、收招，受击打断前摇
- 一局 12 间房：`RunDirector` 按 Seed 生成房间表（每 4 间一层），精英房加深色场地，末间为 BOSS 房
- 清空自动推进下一间（1.1s），跨房间保留玩家血量并恢复 20% 上限
- 每间清空后三选一升级词条（17 条，分普通/稀有/史诗三档），选择期间暂停战斗，已获得词条在 HUD 常驻显示
- 词条池覆盖基础数值与技能：战意 / 聚气 / 连环 / 天威，通过 `skill_damage_multiplier` 与 `skill_cooldown_multiplier` 改变技能伤害与冷却
- 两个主动技能：旋风斩（自身范围 + 向外击退）、破阵突刺（朝向前方），独立冷却与 HUD 冷却条，`Q` / `E` 触发，触屏虚拟注入位已预留
- 血条 / 房间进度 / 敌军数 / Seed / 已有词条 / 技能冷却的 HUD，胜败与通关横幅，`R` 重开

未实现（后续阶段）：
- 房间地图可视化、分支路线
- 装备系统、存档、局外成长、音效、正式美术、Android 触屏 UI

## 已知限制

- HUD 中文依赖系统中文字体（`C:/Windows/Fonts/msyh.ttc` 等），找不到时会 `push_warning` 并可能显示为方块。
- 没有碰撞墙体，玩家可以走出场地圆之外（原型阶段允许）。
- 仅供开发验证，未做性能与边界打磨。

## 校验

```powershell
$env:GODOT_BIN = "..\tools\godot\Godot_v4.8-stable_win64_console.exe"

# 资源/脚本加载校验
& $env:GODOT_BIN --headless --path . --quit

# 空跑 300 帧，暴露运行时错误
& $env:GODOT_BIN --headless --path . --quit-after 300

# 自动化冒烟测试（伤害结算 / 无敌帧 / 死亡链路 / Seed 复现）
& $env:GODOT_BIN --headless --path . res://tests/combat_smoke.tscn

# 房间流程测试（房间序列可复现 / 难度递增 / 清场推进 / 跨房间保留玩家）
& $env:GODOT_BIN --headless --path . res://tests/run_flow_smoke.tscn

# 升级词条测试（数据合法性 / Seed 复现 / 稀有度权重 / 数值结算 / 界面接入）
& $env:GODOT_BIN --headless --path . res://tests/upgrade_smoke.tscn

# 主动技能测试（数据合法性 / 输入动作 / 冷却 / 范围与朝向 / 击退 / HUD 接入）
& $env:GODOT_BIN --headless --path . res://tests/skill_smoke.tscn
# 退出码 0 = 全部通过，1 = 有失败
```

更多工程约定见 [AGENTS.md](AGENTS.md)。
