# Bot Brain v1.8.7

> **说明**：本项目部分代码由 AI 生成，本项目优化了AIbot的行为逻辑,因安装或使用引发的游戏崩溃、插件冲突等风险由使用者自行承担。

这是 **Bot Brain 1.8.7** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 新增普通感染者主动索敌 `UpdateAggressiveTargeting`：空闲机器人会锁定 1200 单位内、有视线的普通感染者并发送攻击目标；被胆汁瓶吸引/分心的普通感染者也会被攻击。
- 只接管普通感染者；正在瞄准特感、Tank 或 Witch、复活/使用物品、执行油桶/投掷物任务、被冻结或撤离土雷的机器人不会被打断。武器选择、瞄准和开火仍由原版 AI 负责。
- 主动索敌不会选择土雷爆炸半径（400 + 50 余量）内的感染者；土雷躲避 `UpdatePipeBombEvasion` 重新启用，机器人会中止当前动作并撤离。旧的 `UpdateSuppression` 由新的主动索敌取代。
- 新增参数：`AggressiveTargetingEnabled`（默认 `true`）、`PipeBombEvasionEnabled`（默认 `true`）、`AggressiveTargetRange`（默认 1200）、`AggressiveTargetRefreshInterval`（默认 0.75 秒）。两个开关独立于 `VanillaAIMode`。

## 验证

- `check_squirrel.py`：8486 行、165 个函数，无编译错误；`c1m4_atrium` 正常启动出现 `[Bot Brain] script loaded`，无 `[Bot Brain] ERROR` 或 `AN ERROR HAS OCCURED`。
- 5 个传送到机器人前方的普通感染者让 3 个机器人获得攻击目标；在同一位置生成半径为 450 的土雷后目标全部清空。
- 3 个机器人进入 `RetreatFromBomb` 并离开原位置；1.5 秒内 9 个普通感染者总血量保持 450，没有继续攻击土雷范围内的感染者。
- 胆汁罐落地后启用主动索敌，3 个机器人获得普通感染者目标；2 秒内普通感染者从 17 个变为 16 个，总血量从 810 降到 780。
- 1.8.6 的投掷路径检测、1.8.5 的投掷物友伤检查、1.8.4 的副武器优先级、1.8.3 的 unwanted 武器过滤以及 G 轮盘/油桶任务保持不变。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.7`。
