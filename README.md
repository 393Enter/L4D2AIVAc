# L4D2AIVAc / Bot Brain

用于《Left 4 Dead 2》的幸存者机器人增强 VScript 模组。当前版本：**1.7.1**。

> **说明**：本项目部分代码由 AI 生成，部分实现思路或投掷物相关逻辑可能借鉴或贴近社区既有 Mod 的常见写法，但具体出处与原作者已难以考证。如涉及未声明的既有代码或版权/协议争议，请通过 Issue 联系核实、修改或移除。本项目按现状提供，本项目优化了AIbot的行为逻辑,因安装或使用引发的游戏崩溃、插件冲突等风险由使用者自行承担。


这个仓库保存：

- 根目录：当前最新版、可直接安装的文件
- `releases/v<版本>/`：每个版本的一份归档副本
- `docs/`：安装、玩法、发布流程说明
- `CHANGELOG.md`：版本更新记录

以后每次发布新版本，根目录会同步到最新版，并在 `releases/` 下新增该版本的副本。

## 当前版本直接下载

| 安装方式 | 仓库中的文件 | 复制到游戏的位置 |
| --- | --- | --- |
| VPK | [`BotBrain.vpk`](BotBrain.vpk) | `Left 4 Dead 2\left4dead2\addons\BotBrain.vpk` |
| 散装 VScript | [`scripts/vscripts/mapspawn_addon.nut`](scripts/vscripts/mapspawn_addon.nut) 和 [`scripts/vscripts/bot_brain.nut`](scripts/vscripts/bot_brain.nut) | `Left 4 Dead 2\left4dead2\scripts\vscripts\` |

当前版本的完整归档：[`releases/v1.7.1/`](releases/v1.7.1/)

## 导入游戏（二选一）

不要同时安装 VPK 和散装脚本。

### 方式 1：VPK

1. 下载根目录的 [`BotBrain.vpk`](BotBrain.vpk)。
2. 放到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`。
3. 如果游戏里已有本模组的散装脚本（`left4dead2\scripts\vscripts\mapspawn_addon.nut` / `bot_brain.nut`），请删除或移走，不要同时保留两种安装方式。
4. 启动游戏，在 Add-ons 列表确认 Bot Brain 已启用。

VPK 内已经包含：

- `addoninfo.txt`
- `scripts/vscripts/mapspawn_addon.nut`
- `scripts/vscripts/bot_brain.nut`

### 方式 2：散装 VScript

1. 从 [`scripts/vscripts/`](scripts/vscripts) 下载 `mapspawn_addon.nut` 和 `bot_brain.nut`（也可以到 `releases/v1.7.1/scripts/vscripts/` 下载同一份文件）。
2. 复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`，文件名保持不变。
3. 确认 `left4dead2\addons\` 里没有启用的 `BotBrain.vpk`。
4. 直接启动游戏；散装安装不需要在 Add-ons 列表勾选。

真正会被游戏加载的散装文件只有这两个：

- `left4dead2\scripts\vscripts\mapspawn_addon.nut`：入口，内部执行 `IncludeScript("bot_brain")`
- `left4dead2\scripts\vscripts\bot_brain.nut`：主体逻辑

`addoninfo.txt` 只在打包 VPK 时作为插件信息使用，散装安装不需要复制到游戏里。详细安装和卸载步骤见 [`docs/INSTALL.md`](docs/INSTALL.md)。

本机当前示例路径：`D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\...`

## G 键轮盘

- 模组在地图加载时自动执行 `bind g "+alt1"`，会覆盖你原来的 G 键绑定。
- **按住 G** 打开轮盘，以按下时的视角为基准：向上看、向右看、向左看分别选择上、右、左，**松开 G** 确认；不移动鼠标使用默认项；一直按住约 8 秒会自动关闭且不执行。
- 没有油桶任务时：上方 `标记油桶`，右侧 `标记投掷物`，左侧 `取消`。
- 已有油桶任务时：上方 `标记放置点`，右侧 `默认目标`（最近的发电机/汽车），左侧 `取消油桶`。
- 轮盘只对由人类控制的幸存者生效。Scavenge 里如果你当前在感染者/旁观队，需要先成为幸存者才会看到轮盘。
- 1.7.1：机器人把油桶送到目标旁或标记点后会直接放下；L4D2 不会因为油桶在发电机/汽车旁就自动灌油，仍需幸存者捡起油桶并对发电机/汽车按使用键。

更完整的操作和功能说明见 [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md)。

## 当前版本摘要

1.7.0 引入并保留：

- G 键轮盘手动标记油桶/投掷物，最近可用机器人去取
- 油桶挂在背包上携带，避免原版 AI 换枪时掉桶
- 运输途中遇敌会放下油桶、推开/清理感染者、回来重捡
- 自动捡油桶入口已移除
- 手动标记投掷物；轮盘打开期间暂缓自动拾取

1.7.1 改动：

- 机器人到达发电机/汽车旁或标记放置点后直接放下油桶，不再自动使用加油点或换站位重试倒油
- 自动倒油代码保留但默认为 `GasAutoPour = false`（仅开发用，默认不启用）

其余既有功能（安全屋自疗、避捡栓狙/猎枪/草叉、投掷物、土雷撤离、坦克应对、换弹切近战/手枪、近战拾取等）保持。详见 [`CHANGELOG.md`](CHANGELOG.md) 和 [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md)。

## 仓库结构

```text
README.md
CHANGELOG.md
BotBrain.vpk
addoninfo.txt
scripts/vscripts/bot_brain.nut
scripts/vscripts/mapspawn_addon.nut
docs/INSTALL.md
docs/USER_GUIDE.md
docs/RELEASING.md
releases/v1.7.1/BotBrain.vpk
releases/v1.7.1/addoninfo.txt
releases/v1.7.1/scripts/vscripts/bot_brain.nut
releases/v1.7.1/scripts/vscripts/mapspawn_addon.nut
releases/v1.7.1/README.md
```

- 根目录文件 = 当前最新版
- `releases/v<版本>/` = 该版本的归档副本，不再修改
- 每次新功能/修复都会同步根目录、新增 `releases/` 副本，并更新 `CHANGELOG.md` 和版本 tag（见 [`docs/RELEASING.md`](docs/RELEASING.md)）
