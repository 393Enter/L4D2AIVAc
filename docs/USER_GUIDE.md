# Bot Brain - 更聪明的 L4D2 机器人

版本 1.8.3

> **说明**：本项目部分代码由 AI 生成，本项目优化了AIbot的行为逻辑,因安装或使用引发的游戏崩溃、插件冲突等风险由使用者自行承担。

1.8.3 的主要改动：

- **恢复“不捡某些狙击枪/草叉”的过滤**：新增 `AvoidUnwantedWeapons=true`（独立于 `VanillaAIMode`）。机器人不再主动捡地上的 15 发猎枪、AWP、Scout 和草叉，世界里的这些武器会被标记为机器人不可用；已经拿在手里的会自动丢弃并清除。30 发军用狙击不在此列，仍可被机器人捡起。
- 这次只恢复了 unwanted 武器过滤；1.8.0 停用的坦克、土雷、跟随、压制、换弹和安全屋自疗逻辑仍然交还原版 AI。

1.8.2 已包含的改动：

- **关闭运输途中的受击丢桶**：背包上的油桶运输时，机器人受到伤害不再把威胁检测半径从 190 扩大到 550，因此不会一挨打就丢掉油桶。`GasDropOnHurt` 是新增开关，默认 `false`；改成 `true` 可以恢复旧行为。
- 正常的近身威胁反应仍然保留：感染者贴到 190 单位内时，机器人仍会先放下油桶、推开/清理附近感染者，再捡回继续运输。

1.8.1 已包含的改动：

- **修复 AI 放下油桶后悬空、没有物理模拟**：旧流程直接 `ClearParent` 后再 `SetOrigin`，被挂在背包上的 `weapon_gascan` 会停在原地（`movetype=0`）。现在改为让机器人执行游戏原生的取桶/丢桶流程（`Use` → `DropItem`），由引擎恢复物理模拟，油桶会正常落到地面。搬运仍使用背包挂点，放下过程只短暂冻结机器人。

1.8.0 已包含的改动：

- 修复 **G 键完全没反应**。旧版在地图加载时、玩家实体还没生成就执行 `bind g "+alt1"`，游戏报 `Cannot execute "bind g "+alt1"", no player`，但模组已经把这个绑定标记为完成，之后不再重试，所以整张图 G 都未生效。现在会等人类幸存者出现后才绑定。
- 在人类幸存者处于可操作状态时，G 键轮盘现在**始终会打开**；没对准可标记物时也会显示轮盘，标题提示“没有可标记物 松开取消”，默认项改成取消，不再像“没反应”一样。目标搜索距离也从 700 增加到 1200，角度放宽到约 26°。
- **普通机器人行为改回原版 AI**：默认停用坦克撤离/集火、土雷躲避/转火、跟随、目标压制/转火、换弹切近战/手枪、避栓狙/草叉和安全屋自疗。机器人平时自带原版 AI；模组只在下面列出的任务里临时接管。
- 保留 1.7.1 的手动搬油/放桶流程：机器人只把油桶送到目标旁或标记点后放下，**不会自动灌油**；仍需幸存者自己捡起油桶对发电机/汽车使用。
- 1.7.0 的实验性自动倒油代码仍保留在源码里，但默认 `GasAutoPour = false`。

## 安装（简述）

游戏实际加载的散装文件只有两个：

```text
Left 4 Dead 2\left4dead2\scripts\vscripts\mapspawn_addon.nut
Left 4 Dead 2\left4dead2\scripts\vscripts\bot_brain.nut
```

或者只用 VPK：

```text
Left 4 Dead 2\left4dead2\addons\BotBrain.vpk
```

不要同时安装散装脚本和 VPK。`addoninfo.txt` 只在打包 VPK 时使用，散装安装不需要复制到游戏里；散装脚本也不需要去 Add-ons 菜单勾选。

详细路径、导入、验证、卸载和冲突说明见仓库的 [安装说明](https://github.com/393Enter/L4D2AIVAc/blob/main/docs/INSTALL.md) 和 [README](https://github.com/393Enter/L4D2AIVAc)。

本机当前路径示例：

```text
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\scripts\vscripts\
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\addons\
```

## G 键轮盘

- 模组检测到人类幸存者存在后执行 `bind g "+alt1"`；会覆盖原来的 G 键绑定。命令执行前若玩家没生成，游戏会拒绝绑定，这正是 1.7.1 出问题的原因。被击退、倒地、被控或不是幸存者时轮盘不会生效。
- **按住 G** 打开轮盘，**松开 G** 确认；以按下时的视角为基准：向上看向上、向右看向右、向左看向左；不动鼠标使用当前默认项。按住约 8 秒自动取消。
- 没有油桶任务时：上方 `标记油桶`，右侧 `标记投掷物`，左侧 `取消`。
- 已有油桶任务时：上方 `标记放置点`，右侧 `默认目标`，左侧 `取消油桶`。
- 如果准星附近没有可标记物，轮盘仍会打开，标题显示“没有可标记物 松开取消”，默认高亮“取消”。这时请先对准油桶或投掷物，松开关闭后再按一次 G。
- 轮盘只对由人类控制的幸存者生效。Scavenge 里如果宿主在感染者/旁观队，需要先成为幸存者；没有人类幸存者时也不会绑定 G。
- 在控制台输入 `bind g` 应能看到 `"g" = "+alt1"`。如果没看到，说明模组没有成功绑定或被其他脚本改掉了。

## 1.8.x 还会接管的行为

只有下面这些：

- **手动油桶任务**：G 标记油桶；最近的可用机器人取桶；油桶挂在背包上携带；跟随玩家；运输途中遇敌会放下油桶、推开并清理附近可见感染者，再捡回同一只桶；到标记点或默认发电机/汽车旁时把桶放下。**机器人不会自动灌油**，也不会自动去拿油桶。
  - 1.8.2 起，**受击不再触发丢桶**；只有感染者进入常规近身范围（190 单位）时才会触发放下油桶清理，清理完再捡回。
- **投掷物**：机器人仍会自动捡投掷物并找机会扔；G 轮盘也可以手动标记。轮盘打开期间会暂缓自动拾取准星附近的投掷物。
- **近战武器**：模组只把 `sb_max_team_melee_weapons` 设为 4，让原生机器人 AI 能捡近战武器，不额外下达移动/攻击命令。
- **不捡/清除 unwanted 武器**：15 发猎枪、AWP、Scout 和草叉会被标记为机器人不可用；已经持有的会被丢弃并清除（`AvoidUnwantedWeapons=true`）。30 发军用狙击仍允许。

除这些任务执行期间和清除 unwanted 武器时会调用 `DropItem`/切换武器外，模组不会给机器人发送移动、开火或目标选择指令。任务结束时仍会清理自己按下的强制按键并让原生 AI 接手。

## 1.8.x 停用的行为

以下旧逻辑默认全部停用，交还原版机器人 AI：

- TANK 刷新时的撤离、集火和优先清理周围感染者
- 土雷撤离、爆炸范围内目标转火、“不攻击被土雷吸引的僵尸”
- 近距离跟随指令
- 目标压制/转火（包括旧版对普通感染者目标的额外选择）
- 换弹被攻击时切近战/手枪
- 安全屋自愈（机器人不会再主动用多余医疗包）

如果需要临时恢复旧逻辑，可把 `bot_brain.nut` 顶部的 `VanillaAIMode` 从 `true` 改为 `false`；恢复后会重新启用上述坦克、土雷、跟随、压制、换弹和安全屋自疗代码，但不推荐和其他 AI 插件同时使用。unwanted 武器过滤由独立的 `AvoidUnwantedWeapons` 控制，默认 `true`，设为 `false` 可以让机器人恢复捡这些武器。`GasAutoPour` 仍默认 `false`；改成 `true` 会恢复 1.7.0 的实验性自动倒油/换站位重试。

## 油桶操作（1.7.1 起的行为）

- G 标记油桶后，最近可用机器人取桶，并把 `weapon_gascan` 挂在背包挂点上，避免原版 AI 切枪时把桶丢掉。
- 拿桶后（没有放置点时）跟随玩家。任意幸存者到目标/放置点 350 单位内后，机器人才去目标点。
- 没有标记放置点时，默认目标是离玩家最近的 `point_prop_use_target`（`spawnflags = 1`），例如 The Passing 的发电机或 Dead Center 的赛车。
- 已有油桶任务时按 G：标记放置点、默认目标或取消。
- 机器人到达后只把油桶放下，不按使用键；游戏不会因为桶在发电机/汽车旁就自动灌油，必须由幸存者捡起油桶并使用加油点。
- 1.8.1 起，放桶时不再手动 `ClearParent` 后强行改坐标，而是让机器人用游戏原生的取桶/丢桶流程把桶变回物理道具；放下后油桶会正常落到地面，不会再悬空。
- 1.8.2 起，运输途中被打不会改变这个放下逻辑的触发条件；受击不会再让机器人在远距离丢桶，只有近身感染者（190 单位）仍会触发放下清理。

## 测试记录（1.8.3）

本地 listen server，加载全部 37 个 addon，Debug 打开：

- **1.8.3 unwanted 武器过滤**：在安全屋生成一把 Scout，日志出现 `native avoid: tagged weapon_sniper_scout`；测试目标 Ellis 的 Scout 已被标记为 `botbrain_unwanted_owner`，无法再被机器人当作可用武器。随后强制给 Ellis 塞入 Scout，日志出现 `strip blocked weapon weapon_sniper_scout from Ellis`，他最终没有该武器；测试期间另一把猎枪也被自动清除。30 发军用狙击不在过滤列表里。
- **1.8.2 受击丢桶开关**：`GasDropOnHurt=false` 时，携带油桶状态只使用常规近身威胁半径（190），不再因 `LastBotHurtAt` 扩大到 550；改回 `true` 会恢复旧版受击反应。正常送桶流程回归通过。
- **放下油桶的物理**：旧版直接 `ClearParent` 后油桶 `movetype=0`、停在半空；改为原生 `Use` → `DropItem` 后，油桶正常下落并停在地面。对比测试中机器人拿桶/放桶期间主武器仍在 `m_hMyWeapons`，放下后自动切回原武器且没有新增掉落武器。`c6m3_port` 完整送桶测试出现 `native drop use sent` → `native drop item sent` → 订单清除，没有走 fallback/timeout。
- **G 绑定**：旧版在玩家生成前发送 `bind`，日志出现 `Cannot execute "bind g "+alt1"", no player`；现在改为等人类幸存者出现后再发送。测试中 `WheelBindSent=true`，执行 `host_writeconfig` 后配置文件里出现 `bind "g" "+alt1"`，不再出现 no player 错误。
- **无目标轮盘**：在安全屋、准星附近没有油桶/投掷物时模拟按下 `+alt1`，轮盘打开，`NoTarget=true`、默认项为取消；松开后关闭。
- **有目标轮盘**：在 `c6m3_port` 放置油桶、模拟 G 后，轮盘识别到油桶并创建油桶任务；机器人完成取桶、背包携带、运送到目标旁、放下油桶并结束任务。测试使用 `+alt1`（和绑定后的 G 键相同输入）模拟。
- **原版 AI 模式**：当前源码默认 `VanillaAIMode=true`，Tick 中不再调用坦克、土雷、跟随、压制和自动治疗逻辑；换弹逻辑只保留生命值/受击时间记录供油桶和拾取任务使用，不再切换武器。unwanted 武器过滤是例外，仍独立启用。
- 已知限制：自动测试没有物理按下 G 键，而是检查了绑定命令后的配置和等价的 `+alt1` 按钮输入。若你在游戏里仍遇到 G 无反应，请先看控制台是否出现 `[Bot Brain] script loaded` 和 `bind g` 是否为 `+alt1`。

## 其他说明

- 本模组是 VScript，不包含模型、材质、粒子或贴图。控制台中类似 `Particles: Missing`、`KeyValues Error`、`missmatched parent bones` 的报错来自其他自定义内容/武器/角色插件，与 Bot Brain 无关。
- 入口文件使用 `mapspawn_addon.nut`。如果同时启用了另一个也使用 `mapspawn_addon.nut` 的插件，可能只有一个入口生效；控制台看不到 `[Bot Brain] script loaded` 时请检查入口冲突。
- 你启用的 `3100078837`（Melee Frenzy）脚本里也包含 bot 相关控制逻辑（例如强制射击/武器处理）。如果 1.8.x 停用本模组的大部分接管后，机器人仍偶尔不集火或不开火，可以临时禁用该插件对照测试。
- 如果控制台出现 `[Bot Brain] ERROR` 或 `AN ERROR HAS OCCURED`，把 `left4dead2\console.log`（启动参数加 `-condebug`）发给我。

## 卸载

删除散装的两个文件：

```text
Left 4 Dead 2\left4dead2\scripts\vscripts\mapspawn_addon.nut
Left 4 Dead 2\left4dead2\scripts\vscripts\bot_brain.nut
```

如果使用 VPK，删除：

```text
Left 4 Dead 2\left4dead2\addons\BotBrain.vpk
```

## 版本归档

仓库：[https://github.com/393Enter/L4D2AIVAc](https://github.com/393Enter/L4D2AIVAc)

每个版本在 `releases/v<版本>/` 保存一份副本；当前版本为 1.8.3。历史改动见仓库的 [CHANGELOG](https://github.com/393Enter/L4D2AIVAc/blob/main/CHANGELOG.md)。
