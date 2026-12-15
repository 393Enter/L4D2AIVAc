# Bot Brain v1.8.6

> **说明**：本项目部分代码由 AI 生成，本项目优化了AIbot的行为逻辑,因安装或使用引发的游戏崩溃、插件冲突等风险由使用者自行承担。

这是 **Bot Brain 1.8.6** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 修复投掷物因路径障碍反弹：`HasClearThrow` 从直线检测改为按实际抛射弧线分段检测，使用与 `ComputeThrowAim` 相同的 `player_throwforce` 和重力（默认 800）。
- 墙、天花板、道具或其他幸存者位于弧线上都会拒绝目标；弧线击中感染者、坦克、特感或女巫仍视为有效目标。
- 取消旧版距离目标 120 单位以内都算可接受落地的容差，改为只在目标落点 30 单位以内接受最终碰撞。
- 路径检测对所有投掷物（燃烧瓶、土雷、胆汁罐）生效；1.8.5 的友伤距离检查仍只针对燃烧瓶和土雷。
- 新增参数：`ThrowGravity`（默认 800）、`ThrowPathStep`（默认 0.04 秒）、`ThrowPathLandingTolerance`（默认 30）、`ThrowPathMaxTime`（默认 4 秒）。

## 验证

- `check_squirrel.py`：8196 行、159 个函数，无编译错误；`c1m4_atrium` 正常启动出现 `[Bot Brain] script loaded`，无 `[Bot Brain] ERROR` 或 `AN ERROR HAS OCCURED`。
- 对位于 315 单位远墙后 100 单位的目标：旧版直线检测 `oldClear=true`，新版弧线检测 `newClear=false`。
- 无遮挡的 60 单位空中目标和清晰的 100 单位地面目标，新路径检查均返回 true。
- 1.8.5 的投掷物友伤检查、1.8.4 的副武器优先级、1.8.3 的 unwanted 武器过滤以及 G 轮盘/油桶任务保持不变。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.6`。
