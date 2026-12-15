# Bot Brain v1.8.2

这是 **Bot Brain 1.8.2** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 运输油桶时关闭“受击扔桶”：新增 `GasDropOnHurt` 开关，默认 `false`。机器人背着油桶受到伤害时不再把威胁检测半径从 190 扩大到 550，也不会因为受击而丢下油桶。
- 保留近身威胁反应：感染者进入 190 范围时仍会放下油桶、推开清理，再捡回继续运输。
- 旧版自动 gas 路径中的受击取消/丢桶分支也按同样的开关做了保护。
- 1.8.1 的原生 `Use` → `DropItem` 放桶流程、1.8.0 的 G 键和原版 AI 模式均保持不变。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

快速步骤：

- VPK：把本目录的 `BotBrain.vpk` 复制到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`；不要同时保留散装脚本。
- 散装：把本目录的 `scripts/vscripts/mapspawn_addon.nut` 和 `bot_brain.nut` 复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`；不要同时启用 VPK。

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.2`。
