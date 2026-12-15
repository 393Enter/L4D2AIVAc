# Bot Brain v1.8.0

这是 **Bot Brain 1.8.0** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 修复 G 键绑定：等人类幸存者出现后再执行 `bind g "+alt1"`，解决旧版 `no player` 导致 G 全程无反应的问题。
- G 轮盘在没有目标时也会打开，标题提示没有可标记物，默认项为取消；目标搜索距离提高到 1200。
- 默认启用 `VanillaAIMode`：坦克、土雷、跟随、压制/转火、换弹切枪、避栓狙/草叉和安全屋自愈全部停用，交还原版 AI。
- 保留 G 轮盘手动搬油/放桶、投掷物拾取/投掷和近战武器拾取。手动油桶仍然只放到目标旁，不会自动灌油。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

快速步骤：

- VPK：把本目录的 `BotBrain.vpk` 复制到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`；不要同时保留散装脚本。
- 散装：把本目录的 `scripts/vscripts/mapspawn_addon.nut` 和 `bot_brain.nut` 复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`；不要同时启用 VPK。

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.0`。
