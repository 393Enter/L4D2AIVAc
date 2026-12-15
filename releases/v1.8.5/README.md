# Bot Brain v1.8.5

> **说明**：本项目部分代码由 AI 生成，本项目优化了AIbot的行为逻辑,因安装或使用引发的游戏崩溃、插件冲突等风险由使用者自行承担。

这是 **Bot Brain 1.8.5** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 新增投掷物友伤检查，只检查燃烧瓶和土雷。投掷前检查目标落点范围内是否有存活幸存者（包括投掷者自己）：燃烧瓶使用 `inferno_max_range`（默认 500），土雷使用 450（400 爆炸半径 + 50 余量）。
- 目标选择阶段使用同样的安全半径；真正按下投掷键前再次检查，准备期间队友进入范围会取消投掷。胆汁罐不经过这项检查，原行为不变。
- 新增 `ThrowFriendlyFireCheck`（默认 `true`）、`MolotovFriendlyFallbackRadius`（默认 500）和 `PipeBombFriendlyRadius`（默认 450）。
- 该检查比较保守，队友通常较近时燃烧瓶和土雷的使用频率会降低。

## 验证

- `check_squirrel.py`：8120 行、159 个函数，无编译错误；`c1m4_atrium` 正常启动出现 `[Bot Brain] script loaded`，无 `[Bot Brain] ERROR` 或 `AN ERROR HAS OCCURED`。
- `inferno_max_range=500`；燃烧瓶/土雷/胆汁罐的检查半径分别为 500/450/0；范围内/外判定正确，胆汁罐不受检查。
- 队友距目标约 60 单位时，燃烧瓶和土雷日志出现 `throw: cancel unsafe ...`，未按攻击键；胆汁罐仍正常出现 `pressing attack`。
- 所有幸存者都在范围外的远距离目标可以正常开始投掷；远距离土雷生成了 `pipe_bomb_projectile`。
- 1.8.4 的副武器优先级、1.8.3 的 unwanted 武器过滤、G 键轮盘和油桶任务保持不变。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.5`。
