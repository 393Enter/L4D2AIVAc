# Bot Brain v1.8.4

> **说明**：本项目部分代码由 AI 生成，本项目优化了AIbot的行为逻辑,因安装或使用引发的游戏崩溃、插件冲突等风险由使用者自行承担。

这是 **Bot Brain 1.8.4** 的版本归档副本。

## 文件

- `BotBrain.vpk`：VPK 安装包，包含 `addoninfo.txt` 和两个 VScript 文件
- `addoninfo.txt`：VPK 插件信息
- `scripts/vscripts/mapspawn_addon.nut`：游戏入口文件
- `scripts/vscripts/bot_brain.nut`：主逻辑

## 本版改动

- 新增副武器优先级管理器：马格南手枪 > 消防斧 > 吉他 = 铲子 = 武士刀 > 双持普通手枪 > 普通手枪 > 撬棍 = 电锯 > 高尔夫球杆 = 平底锅 = 棒球棒 = 警棍 > 砍刀 = 板球拍 = 小刀。
- 只有严格更高档才切换；同档（=）不换，低档也不换。普通手枪单持时捡第二把会变为双持；已双持时不会再拿普通手枪。
- 原版机器人不再自行捡地面副武器，避免绕过优先级；人类玩家仍可正常拾取。模组只通过武器的 `Use` 输入把选中的副武器交给机器人，不接管普通移动、开火或目标选择。
- 只处理未冻结、没有正在执行油桶/投掷物任务、且位于 600 单位内并有视线的机器人；不会为较远武器额外跑动。
- 砍刀、板球拍、小刀按确认结果放在最低档；草叉仍然禁止拾取。15 发猎枪、AWP、Scout 仍然过滤，30 发军用狙击仍允许；G 轮盘、油桶任务和旧版行为保持不变。
- 新增参数：`SecondaryPriorityEnabled`（默认 `true`）、`SecondaryPriorityRadius`（默认 600）、`SecondaryPriorityCheckInterval`（0.2 秒）、`SecondaryPriorityBlockInterval`（0.1 秒）。

## 验证

- `check_squirrel.py`：8017 行、157 个函数，无编译错误。
- 冻结机器人时，地面 Magnum/普通手枪会被标记为 `botbrain_unwanted_owner`。
- 当前高尔夫球杆（20）看到 Magnum（80）会换，看到同档棒球棒（20）不换，看到武士刀（60）会换。
- 单持普通手枪（40）捡到第二把后变为双持（50），`m_isDualWielding=1`、`m_hasDualWeapons=1`；切到主武器后仍能识别为双持。
- `c1m4_atrium` 正常启动出现 `[Bot Brain] script loaded`，测试日志无 `[Bot Brain] ERROR` 或 `AN ERROR HAS OCCURED`。

## 安装

完整说明见仓库根目录：

- [README.md](../../README.md)
- [docs/INSTALL.md](../../docs/INSTALL.md)
- [docs/USER_GUIDE.md](../../docs/USER_GUIDE.md)

版本校验：`bot_brain.nut` 的 `Version` 和 `addoninfo.txt` 的 `AddonVersion` 都应为 `1.8.4`。
