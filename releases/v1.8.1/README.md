# Bot Brain v1.8.1

这是 **Bot Brain 1.8.1** 的版本归档副本。1.8.1 是一个纯修复版本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 修复 AI 放下油桶后悬空、没有物理模拟的问题。
- 旧版把油桶通过背包挂点挂在机器人身上；挂点状态下油桶的 `movetype` 是 0，单纯 `ClearParent` 再改坐标不会恢复物理。现在改为执行游戏原生的 `Use` → `DropItem` 流程，让引擎恢复物理模拟。
- 放下是异步任务，覆盖送到目标、运输遇敌放下、取消任务和清理状态等路径；最终放下会短暂冻结机器人。
- 机器人短暂把油桶拿进武器槽后会立即丢下；已验证其主武器仍在背包 `m_hMyWeapons` 中，放下后自动切回原武器且不会丢枪。
- 不会自动灌油，仍需幸存者捡起油桶使用发电机/汽车。G 键、原版 AI 模式和其他功能均未改动。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

快速步骤：

- VPK：把本目录的 `BotBrain.vpk` 复制到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`；不要同时保留散装脚本。
- 散装：把本目录的 `scripts/vscripts/mapspawn_addon.nut` 和 `bot_brain.nut` 复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`；不要同时启用 VPK。

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.1`。
