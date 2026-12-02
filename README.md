# Slotbound

一款以老虎机为核心机制的 Roguelike 游戏，使用 [LÖVE](https://love2d.org/)（Love2D）引擎与 Lua 开发。玩家通过转动老虎机决定出战单位与行动，在一波波战斗中构筑阵容、收集核心与道具、完成任务，挑战无尽模式与排行榜。

## 玩法概览

- **老虎机战斗**：转轮结果决定单位、技能与事件；幸运值与保底机制（`src/game/luck.lua`）影响出率，稀有度、连线与保底线均有独立规则（`src/game/slot.lua`）
- **单位与技能**：数百个单位能力、敌方技能与 Boss 技能（`src/game/unit_abilities.lua`、`src/game/enemy_skills.lua`、`src/game/bossSkill.lua`、`src/data/skill.lua`），投射物与战场系统驱动实时战斗（`src/game/projectiles.lua`、`src/game/battlefield.lua`、`src/game/combat.lua`）
- **成长系统**：核心（cores）、觉醒（awakening）、晋升（promotion）、印记（imprint）、命运石（stone）等多条构筑路线
- **模式与内容**：主线任务（quest）、无尽模式（endless）、成就（achievements）、收藏图鉴（collection）、排行榜（leaderboard / ranking）
- **教程**：内置分步新手教程状态机（`src/ui/tutorial.lua`）

## 运行

需要 LÖVE 11.5：

```bash
love .
```

入口与启动流程：

- `conf.lua` — 窗口与模块配置
- `@bootstrap` — 启动引导：完整性校验、运行时补丁与环境准备
- `real_main.lua` — 游戏主逻辑：主循环（`love.update` / `love.draw`）、输入处理、界面调度与全局状态

## 项目结构

```
conf.lua                  LÖVE 配置
@bootstrap                启动引导
real_main.lua             主逻辑与主循环
src/
├─ game/                  玩法系统
│  ├─ slot.lua            老虎机核心（转轮、连线、保底）
│  ├─ combat.lua          战斗结算
│  ├─ battlefield.lua     战场与波次
│  ├─ unit_abilities.lua  单位能力注册表
│  ├─ enemy_skills.lua    敌方技能
│  ├─ bossSkill.lua       Boss 技能
│  ├─ projectiles.lua     投射物
│  ├─ awakening.lua       觉醒系统
│  ├─ endless.lua         无尽模式
│  ├─ quest.lua           任务系统
│  ├─ item.lua            道具
│  ├─ cores.lua           核心系统
│  ├─ luck.lua            幸运/保底（原生库绑定）
│  ├─ sim.lua             概率模拟
│  └─ ...                 成就、晋升、命运石、存档报告等
├─ data/                  静态数据与定义
│  ├─ skill.lua           技能定义
│  ├─ awakening.lua       觉醒数据
│  ├─ constants.lua       全局常量
│  ├─ language.lua        多语言文本
│  ├─ assets.lua          资源清单
│  └─ ...
├─ ui/                    界面与渲染
│  ├─ mainmenu.lua        主菜单
│  ├─ render.lua/render2.lua  场景渲染
│  ├─ effects.lua         特效
│  ├─ flow.lua            界面流程
│  ├─ controller.lua      手柄/键鼠输入
│  ├─ collection.lua      收藏图鉴
│  ├─ ranking.lua         排行榜界面
│  └─ ...
├─ audio/                 音频路由与程序化音频合成
├─ save.lua               存档读写
├─ leaderboard.lua        排行榜逻辑
├─ steam_client.lua       Steam 平台接入
├─ stove_client.lua       Stove 平台接入
└─ ...                    窗口管理、帧率调度、运行时诊断等支撑模块
```

## 技术要点

- **多语言**：`src/data/language.lua` 提供多语言文本与回退规则，界面文本全部走本地化查询
- **程序化音频**：`src/audio/procedural_audio.lua` 以代码合成音效与采样，`device_router.lua` 负责输出设备路由
- **输入**：统一的控制器层（`src/ui/controller.lua`）抽象键鼠与手柄，支持按键绑定、字形皮肤与设置界面
- **性能**：帧呈现调度（`src/presentation_pacer.lua`）、CPU 核心数检测（`src/cpu_cores.lua`）与运行时诊断/看门狗（`src/runtime_diagnostics.lua`）
- **存档**：`src/save.lua` 与 `src/game/run_save.lua` 管理档案与单局进度，支持版本迁移

## 版权

游戏本体版权归原作者 Optima Arch 所有。
