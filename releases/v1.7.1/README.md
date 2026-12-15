# Bot Brain v1.7.1

这是 **Bot Brain 1.7.1** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 机器人把油桶送到发电机/汽车旁或标记放置点后直接放下，不再自动使用加油点，也不再换站位重试倒油。
- 自动倒油逻辑保留在源码中，但默认 `GasAutoPour = false`。
- 保留 1.7.0 的 G 键轮盘、背包搬油、运输遇敌放下/推开/清理/重捡、手动标记投掷物等功能。

**注意**：机器人只负责把油桶送到加油点旁，游戏不会因此自动灌油；仍需幸存者捡起油桶并对发电机/汽车使用。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

快速步骤：

- VPK：把本目录的 `BotBrain.vpk` 复制到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`；不要同时保留散装脚本。
- 散装：把本目录的 `scripts/vscripts/mapspawn_addon.nut` 和 `bot_brain.nut` 复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`；不要同时启用 VPK。

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.7.1`。
