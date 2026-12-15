# Bot Brain v1.8.3

这是 **Bot Brain 1.8.3** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 恢复 unwanted 武器过滤，并把它做成独立开关 `AvoidUnwantedWeapons`，默认 `true`。
- 机器人会重新跳过世界中的 15 发猎枪、AWP、Scout 和草叉；若已经持有，会按旧逻辑丢弃并清除。
- 30 发军用狙击仍然允许；G 键、油桶任务、原版 AI 模式以及 1.8.2 的受击丢桶关闭都保持原样。

## 验证

- 在安全屋生成 Scout，确认其 owner 被设为 `botbrain_unwanted_owner`。
- 强制把 Scout 塞给 Ellis，确认日志出现 `strip blocked weapon weapon_sniper_scout from Ellis`，最终装备里没有 Scout。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.3`。
