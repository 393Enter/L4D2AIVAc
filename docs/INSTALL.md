# 安装与导入游戏

适用版本：1.8.7

## 游戏需要加载的文件

本模组支持两种安装方式，二选一。不要同时使用。

### 散装 VScript

需要以下两个文件，放在游戏目录的 `scripts\vscripts\` 下：

```text
<Left 4 Dead 2>\left4dead2\scripts\vscripts\mapspawn_addon.nut
<Left 4 Dead 2>\left4dead2\scripts\vscripts\bot_brain.nut
```

- `mapspawn_addon.nut`：入口文件。游戏会调用它，它内部执行 `IncludeScript("bot_brain")`。
- `bot_brain.nut`：全部功能逻辑。

仓库中的对应位置：

```text
scripts/vscripts/mapspawn_addon.nut
scripts/vscripts/bot_brain.nut
```

版本归档中的对应位置：

```text
releases/v1.8.7/scripts/vscripts/mapspawn_addon.nut
releases/v1.8.7/scripts/vscripts/bot_brain.nut
```

### VPK

只需要一个文件：

```text
<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk
```

VPK 内部包含：

```text
addoninfo.txt
scripts/vscripts/mapspawn_addon.nut
scripts/vscripts/bot_brain.nut
```

仓库根目录的 [`BotBrain.vpk`](../BotBrain.vpk) 就是当前版本的 VPK。

> `addoninfo.txt` 是 VPK 的插件信息。散装安装不需要把它复制到游戏目录里；它也单独保存在仓库根目录，方便重新打包。

### 路径示例

通用路径：

```text
<Steam 库>\steamapps\common\Left 4 Dead 2\left4dead2\
```

本机当前安装位置示例：

```text
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\
```

## 方法 A：散装 VScript 安装

适合直接使用/查看 `.nut` 文件，或和本仓库根目录的文件一一对应。

1. 从仓库 [`scripts/vscripts/`](../scripts/vscripts) 下载：
   - `mapspawn_addon.nut`
   - `bot_brain.nut`
2. 把两个文件复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`，文件名保持不变。
3. 确认 `left4dead2\addons\` 里没有启用的 `BotBrain.vpk`。
4. 直接正常启动游戏。散装脚本会自动加载，不需要在 Add-ons 列表里勾选。

本模组当前在游戏中的散装路径示例：

```text
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\scripts\vscripts\mapspawn_addon.nut
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\scripts\vscripts\bot_brain.nut
```

## 方法 B：VPK 安装

1. 从仓库根目录下载 [`BotBrain.vpk`](../BotBrain.vpk)。
2. 复制到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`。
3. 如果之前装过本模组的散装版本，请删除或移走：
   - `left4dead2\scripts\vscripts\mapspawn_addon.nut`
   - `left4dead2\scripts\vscripts\bot_brain.nut`
4. 启动游戏，在 Add-ons 列表中确认 Bot Brain 已启用（本地 VPK 一般会自动出现，不需要手动解压）。

本机当前 VPK 路径示例：

```text
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\addons\BotBrain.vpk
```

## 验证是否加载成功

- 在 Steam 启动选项中加入 `-condebug` 后启动游戏；游戏目录的 `left4dead2\console.log` 里应能看到：

  ```text
  [Bot Brain] script loaded
  ```

- 或者进入一个地图，由人类玩家控制幸存者时**按住 G**，应出现 G 键轮盘；没有对准可标记物时也会出现轮盘，并提示“没有可标记物 松开取消”。1.8.0 起模组会等人类幸存者出现后才执行 G 的绑定；旧版在地图加载时执行会报 `no player` 并导致 G 全程失效。
- 控制台输入 `bind g` 应显示 `"g" = "+alt1"`。如果你在 Scavenge 模式下位于感染者/旁观队，轮盘不会出现，先成为幸存者。

## 更新

- 下载新版本后，直接覆盖旧文件（散装覆盖两个 `.nut`，VPK 覆盖 `BotBrain.vpk`）。
- 切换到 VPK 安装时，记得删除旧的散装文件；切换到散装安装时，记得移走/删除 VPK。
- 旧版本文件保存在仓库 `releases/` 下，每个版本独立。

## 卸载

散装卸载：删除

```text
<Left 4 Dead 2>\left4dead2\scripts\vscripts\mapspawn_addon.nut
<Left 4 Dead 2>\left4dead2\scripts\vscripts\bot_brain.nut
```

VPK 卸载：删除

```text
<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk
```

## 兼容与注意事项

- 入口使用 `mapspawn_addon.nut`，不会覆盖其他 Add-on 常用的 `director_base_addon.nut`。但如果有另一个模组也使用 `mapspawn_addon.nut`（例如 3100078837 Melee Frenzy），入口可能冲突，需要合并；如果控制台里没有 `[Bot Brain] script loaded`，请优先检查这一点。Melee Frenzy 的脚本本身也包含 bot 控制逻辑。
- 模组在检测到人类幸存者后会执行 `bind g "+alt1"`，会覆盖你原来的 G 键绑定。
- G 键轮盘只对由人类控制的幸存者生效。
- 1.8.x 默认采用原版 AI 模式：普通移动、坦克处理、跟随、换弹和安全屋自疗仍交还原生 AI。1.8.7 起，普通感染者的主动索敌（包括被胆汁瓶吸引而分心的僵尸）和土雷躲避重新启用，并分别由 `AggressiveTargetingEnabled`/`PipeBombEvasionEnabled` 控制（默认 `true`，独立于 `VanillaAIMode`）；武器选择、瞄准和开火仍由原版 AI 负责。模组其余接管是 G 油桶任务、投掷物拾取/投掷（1.8.5 起含燃烧瓶/土雷友伤检查，1.8.6 起含抛射路径障碍检查）、副武器优先级（1.8.4）以及 unwanted 狙击/草叉过滤。详见 [`USER_GUIDE.md`](USER_GUIDE.md)。
- 1.7.1 的机器人会把油桶送到加油点旁后直接放下，**不会自动使用加油点灌油**；灌油仍需幸存者自己捡起油桶，对着发电机/汽车按使用键。
- 1.8.1 起，放桶改用游戏原生 `Use` → `DropItem` 流程，油桶会正常落地、不再悬空；机器人只会短暂把桶拿进武器槽然后丢下，不会丢失主武器。
- 1.8.2 起，运输途中受击不再触发丢桶（`GasDropOnHurt = false`）；只有近身 190 单位内的感染者仍会触发机器人放下油桶、推开清理。改成 `true` 可恢复旧版受击范围反应。
- 1.8.3 起恢复 unwanted 武器过滤（`AvoidUnwantedWeapons = true`）：机器人不捡 15 发猎枪、AWP、Scout 和草叉，已经持有的会被清除；30 发军用狙击仍允许。该开关独立于 `VanillaAIMode`。
- 1.8.4 起新增副武器优先级：原版机器人不再自行拾取地面副武器；模组只会在机器人 600 单位内、有视线时用严格更高档的武器替换当前副武器，同档或低档不换。优先级为马格南手枪 > 消防斧 > 吉他 = 铲子 = 武士刀 > 双持普通手枪 > 普通手枪 > 撬棍 = 电锯 > 高尔夫球杆 = 平底锅 = 棒球棒 = 警棍 > 砍刀 = 板球拍 = 小刀；草叉仍禁止。`SecondaryPriorityEnabled` 默认 `true`，设为 `false` 可关闭。细节见 [`USER_GUIDE.md`](USER_GUIDE.md)。
- 1.8.5 起新增投掷物友伤检查：燃烧瓶和土雷投掷前，目标落点半径内不能有存活幸存者（包括投掷者），燃烧瓶范围取 `inferno_max_range`（默认 500），土雷范围 450（400 爆炸半径 + 50 余量）；按下投掷键前会再次检查，胆汁罐不检查。`ThrowFriendlyFireCheck` 默认 `true`，设为 `false` 可关闭并恢复原来的目标选择距离。细节见 [`USER_GUIDE.md`](USER_GUIDE.md)。
- 1.8.6 起投掷物路径检测改为模拟实际抛射弧线（与瞄准相同的 `player_throwforce` 和重力 800，按 0.04 秒分段 trace）：路径上的墙、天花板、道具或其他幸存者都会拒绝目标；只接受目标落点 30 单位内的最终碰撞作为预期落地，旧版 120 单位容差已移除。该检查对所有投掷物生效；1.8.5 的友伤检查仍只针对燃烧瓶和土雷。
- 1.8.7 起新增普通感染者主动索敌：空闲机器人选择 1200 单位内、有视线的普通感染者作为攻击目标（包括被胆汁瓶吸引的僵尸）；正在瞄准特感、Tank 或 Witch 时不会被强行转火。土雷爆炸范围（400 + 50 余量）内的感染者不会被选为目标，土雷出现时机器人会撤离；旧的 `UpdateSuppression` 目标压制由新的主动索敌取代。相关开关为 `AggressiveTargetingEnabled`、`PipeBombEvasionEnabled`（默认均为 `true`），范围/刷新参数为 `AggressiveTargetRange`（默认 1200）和 `AggressiveTargetRefreshInterval`（默认 0.75 秒）。细节见 [`USER_GUIDE.md`](USER_GUIDE.md)。
- 1.7.0 的实验性自动倒油代码仍在源码里，但默认关闭（`GasAutoPour = false`）。普通使用不需要修改。把 `VanillaAIMode` 改成 `false` 可以恢复旧的坦克/跟随/换弹/自疗实现；旧的目标压制还需要同时把 `AggressiveTargetingEnabled` 设为 `false`，否则由新的主动索敌取代。1.8.7 的主动索敌和土雷躲避仍以各自开关为准（默认开启）；不建议和其他 AI 插件同时使用。
- 本模组是 VScript，不包含模型、材质、粒子或贴图。控制台里的 `Particles: Missing`、`KeyValues Error`、`missmatched parent bones` 等报错来自其他自定义内容/武器/角色插件，与 Bot Brain 无关。
- 完整的玩法和功能说明见 [`USER_GUIDE.md`](USER_GUIDE.md)。
