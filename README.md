# L4D2AIVAc / Bot Brain

用于《Left 4 Dead 2》的幸存者机器人增强 VScript 模组。当前版本：**1.8.6**。

> **说明**：本项目部分代码由 AI 生成，本项目优化了AIbot的行为逻辑,因安装或使用引发的游戏崩溃、插件冲突等风险由使用者自行承担。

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

当前版本的完整归档：[`releases/v1.8.6/`](releases/v1.8.6/)

## 导入游戏（二选一）

不要同时安装 VPK 和散装脚本。

### 方式 1：VPK

1. 下载根目录的 [`BotBrain.vpk`](BotBrain.vpk)。
2. 放到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`。
3. 如果游戏里已有本模组的散装脚本（`left4dead2\scripts\vscripts\mapspawn_addon.nut` / `bot_brain.nut`），请删除或移走。
4. 启动游戏，在 Add-ons 列表确认 Bot Brain 已启用。

VPK 内已经包含 `addoninfo.txt`、`scripts/vscripts/mapspawn_addon.nut` 和 `scripts/vscripts/bot_brain.nut`。

### 方式 2：散装 VScript

1. 从 [`scripts/vscripts/`](scripts/vscripts) 下载 `mapspawn_addon.nut` 和 `bot_brain.nut`。
2. 复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`，文件名保持不变。
3. 确认 `left4dead2\addons\` 里没有启用的 `BotBrain.vpk`。
4. 直接启动游戏；散装安装不需要在 Add-ons 列表勾选。

真正会被游戏加载的散装文件只有两个：

- `left4dead2\scripts\vscripts\mapspawn_addon.nut`：入口，内部执行 `IncludeScript("bot_brain")`
- `left4dead2\scripts\vscripts\bot_brain.nut`：主体逻辑

`addoninfo.txt` 只在打包 VPK 时作为插件信息使用，散装安装不需要复制到游戏里。详细安装和卸载步骤见 [`docs/INSTALL.md`](docs/INSTALL.md)。

本机当前示例路径：`D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\...`

## 1.8.6 改动

- **修复投掷物被障碍物反弹**：投掷前不再只检查从眼睛到目标的直线，而是按与瞄准相同的 `player_throwforce` 和重力（800）计算并分段检查实际抛射弧线。墙、天花板、道具或其他幸存者出现在弧线上都会拒绝该目标。
- 只接受距离目标落点 30 单位以内的最终碰撞作为预期落地；旧的 120 单位“目标附近有墙也算可以”容差已移除。感染者/坦克/特感被弧线打中仍视为有效目标。
- 该路径检测对所有投掷物生效；1.8.5 的友伤距离检查仍然只针对燃烧瓶和土雷。
- 参数：`ThrowGravity`（默认 800）、`ThrowPathStep`（默认 0.04 秒）、`ThrowPathLandingTolerance`（默认 30）、`ThrowPathMaxTime`（默认 4 秒）。

## 1.8.5 改动

- **投掷物友伤检查**：只检查燃烧瓶和土雷。投掷前检查目标落点周围是否有存活幸存者（包括投掷者自己）；燃烧瓶使用服务器的 `inferno_max_range`（默认 500，最大火焰扩散距离），土雷使用 450（400 爆炸半径 + 50 余量）。
- 目标选择阶段会为燃烧瓶/土雷使用同样的安全半径；真正按下投掷键前再检查一次，准备期间队友进入范围时会取消投掷。胆汁罐不经过这项检查。
- 新增开关：`ThrowFriendlyFireCheck`（默认 `true`，设为 `false` 关闭并恢复原来的目标选择距离）、`MolotovFriendlyFallbackRadius`（默认 500）、`PipeBombFriendlyRadius`（默认 450）。
- 这项检查会比较保守：只要存活幸存者在最大伤害/扩散范围内就跳过投掷；队友通常较近时，机器人使用燃烧瓶和土雷的频率会降低。

## 1.8.4 改动

- **副武器优先级**：新增副武器优先级管理器。机器人只会在 600 单位内、有视线的地面副武器中，寻找**严格更高档**的武器切换；同档（=）不换，低档也不换。优先级从高到低：马格南手枪 > 消防斧 > 吉他 = 铲子 = 武士刀 > 双持普通手枪 > 普通手枪 > 撬棍 = 电锯 > 高尔夫球杆 = 平底锅 = 棒球棒 = 警棍 > 砍刀 = 板球拍 = 小刀。
- 原版机器人不再自行捡地面副武器，避免绕过优先级；人类玩家仍可正常拾取。机器人已有单持普通手枪时，捡第二把会变成双持；已双持时不会再拿普通手枪。
- 砍刀、板球拍、小刀按确认结果放入最低档；草叉仍然禁止拾取。主武器规则不变：15 发猎枪、AWP、Scout 仍被过滤，30 发军用狙击仍允许。
- 这是副武器管理，不接管普通移动、开火和目标选择；也不会为超出范围的地面武器额外跑动。相关参数：`SecondaryPriorityEnabled`（默认 `true`）、`SecondaryPriorityRadius`（默认 600）、`SecondaryPriorityCheckInterval`（0.2 秒）、`SecondaryPriorityBlockInterval`（0.1 秒）。

## 1.8.3 改动

- **恢复 unwanted 武器过滤**：新增 `AvoidUnwantedWeapons=true`，独立于 `VanillaAIMode`。机器人不再主动捡地上的 15 发猎枪、AWP、Scout 和草叉；若已经持有会自动丢弃并清除。30 发军用狙击不在此列。
- 这次只恢复了 unwanted 武器过滤；1.8.0 停用的坦克、土雷、跟随、压制、换弹和安全屋自疗逻辑仍交还原版 AI。

## 1.8.2 改动

- **运输途中受击不再触发丢桶**：油桶背在背上时，机器人受到伤害不再把威胁检测半径从 190 扩大到 550，不会再因为挨打而丢下油桶。新增 `GasDropOnHurt` 开关，默认 `false`；改成 `true` 可恢复旧行为。
- 近身威胁反应保留：感染者贴到 190 单位内时仍会先放下油桶、推开/清理，再捡回继续运输。

## 1.8.1 改动

- **修复 AI 放下油桶后悬空、没有物理模拟**：旧流程直接 `ClearParent` 后改坐标，被挂在背包上的 `weapon_gascan` 会停在原地（`movetype=0`）。现在改为通过游戏原生的机器人取桶/丢桶流程（`Use` → `DropItem`）放下，引擎会恢复物理模拟，油桶正常落地。机器人短暂进入持桶状态后立即丢下，原有主武器不会丢失。
- 搬运方式仍是背包挂点；放下过程只短暂冻结机器人，不会重新启用此前停用的 AI 接管逻辑。

## 1.8.0 改动

- **修复 G 键完全没反应**：旧版在地图加载时、玩家实体还没生成就执行 `bind g "+alt1"`，游戏返回 `no player`，但绑定标志已经置位，之后不再重试。现在会等人类幸存者出现后才绑定 G。
- G 轮盘现在在人类幸存者可操作时始终打开；没有可标记物时标题显示“没有可标记物 松开取消”，默认项是取消。目标搜索距离改为 1200，角度放宽到约 26°。
- **默认改用原版 AI**：坦克撤离/集火、土雷撤离/转火、跟随、目标压制/转火、换弹切近战/手枪、避栓狙/草叉、安全屋自愈全部停用，交还原生机器人 AI。模组只在 G /油桶、投掷物、近战拾取这些任务里临时接管。
- 保留 1.7.1 的“到点直接放桶”流程；机器人不会自动灌油，仍需幸存者捡起油桶使用发电机/汽车。
- 1.7.0 的实验性自动倒油仍由 `GasAutoPour = false` 默认关闭。

## G 键轮盘

- 模组检测到人类幸存者存在后执行 `bind g "+alt1"`，会覆盖原来的 G 键绑定。控制台输入 `bind g` 应显示 `"g" = "+alt1"`。
- **按住 G** 打开轮盘，**松开 G** 确认；以按下时的视角为准，向上/右/左移动鼠标选择上/右/左，不动鼠标使用默认项；按住约 8 秒自动取消。
- 没有油桶任务时：上方 `标记油桶`，右侧 `标记投掷物`，左侧 `取消`。
- 已有油桶任务时：上方 `标记放置点`，右侧 `默认目标`（最近的发电机/汽车），左侧 `取消油桶`。
- 准星附近没有可标记物时轮盘仍会显示“没有可标记物 松开取消”；请对准目标后再按一次 G。
- 轮盘只对由人类控制、处于可操作状态的幸存者生效。Scavenge 中如果宿主当前在感染者/旁观队，需要先成为幸存者。
- 1.7.1 起，机器人把油桶送到目标旁或标记点后会直接放下；L4D2 不会自动灌油，仍需幸存者捡起油桶并对发电机/汽车按使用键。
- 1.8.1 起，放桶使用游戏原生 `Use` → `DropItem` 流程恢复物理模拟，油桶会落到地面而不再悬空。
- 1.8.2 起，运输途中受击不会自动丢桶；只有感染者进入常规近身范围（190 单位）时才会放下清理。

更完整的操作、功能和故障排查见 [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md)。

## 当前实际会接管的操作

- G 轮盘标记的油桶任务（取桶、背包携带、跟随玩家、近身感染者（190 单位）时放下/推开/清理/重捡、到点通过原生取桶/丢桶流程放下并恢复物理）
- 自动捡投掷物并投掷、G 手动标记投掷物；投掷前会检查实际抛射路径上的障碍物/队友，燃烧瓶和土雷还会检查队友是否在伤害范围内（胆汁罐不检查友伤范围）
- 副武器优先级（1.8.4）：只会在附近出现严格更高档的地面副武器时切换；同档/低档不换。原版 AI 不能自行捡地面副武器。
- 近战武器：`sb_max_team_melee_weapons` 仍设为 4，让原生 AI 正常使用已经装备的近战武器；地面近战武器的拾取由上面的副武器优先级管理。
- 不捡/清除 unwanted 武器：15 发猎枪、AWP、Scout 和草叉；30 发军用狙击仍允许

除此之外，普通移动、战斗、坦克、土雷、跟随、目标选择、换弹武器选择和安全屋自疗均由原版 AI 处理。源码里的这些旧实现仍在，可通过把 `bot_brain.nut` 顶部 `VanillaAIMode` 改为 `false` 恢复，但不建议和其他 AI 插件同时使用。unwanted 武器过滤由独立的 `AvoidUnwantedWeapons` 开关控制，副武器优先级由 `SecondaryPriorityEnabled` 开关控制。

## 注意事项

- 本模组是 VScript，不包含模型、材质、粒子或贴图。控制台里的 `Particles: Missing`、`KeyValues Error`、`missmatched parent bones` 等报错来自其他自定义内容/武器/角色插件，与 Bot Brain 无关。
- 入口文件使用 `mapspawn_addon.nut`。如果启用了另一个也使用 `mapspawn_addon.nut` 的插件（例如 3100078837 Melee Frenzy），可能只有一个入口生效；如果控制台没有 `[Bot Brain] script loaded`，请检查入口冲突。Melee Frenzy 的脚本本身也包含 bot 控制逻辑；若停用本模组接管后机器人仍异常，可临时禁用它对照测试。
- 详细说明见 [`CHANGELOG.md`](CHANGELOG.md) 和 [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md)。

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
releases/v1.7.1/...
releases/v1.8.0/...
releases/v1.8.1/...
releases/v1.8.2/...
releases/v1.8.3/...
releases/v1.8.4/BotBrain.vpk
releases/v1.8.4/addoninfo.txt
releases/v1.8.4/scripts/vscripts/bot_brain.nut
releases/v1.8.4/...
releases/v1.8.5/BotBrain.vpk
releases/v1.8.5/addoninfo.txt
releases/v1.8.5/scripts/vscripts/bot_brain.nut
releases/v1.8.5/...
releases/v1.8.6/BotBrain.vpk
releases/v1.8.6/addoninfo.txt
releases/v1.8.6/scripts/vscripts/bot_brain.nut
releases/v1.8.6/scripts/vscripts/mapspawn_addon.nut
releases/v1.8.6/README.md
```

- 根目录文件 = 当前最新版 1.8.6
- `releases/v<版本>/` = 该版本的归档副本，不再修改
- 每次新功能/修复都会同步根目录、新增 `releases/` 副本，并更新 `CHANGELOG.md` 和版本 tag（见 [`docs/RELEASING.md`](docs/RELEASING.md)）
