# 安装与导入游戏

适用版本：1.7.1

## 游戏需要加载的文件

本模组支持两种安装方式，二选一。不要同时使用。

### 散装 VScript

需要以下两个文件，放在游戏目录的 `scripts\vscripts\` 下：

```text
<Left 4 Dead 2>\left4dead2\scripts\vscripts\mapspawn_addon.nut
<Left 4 Dead 2>\left4dead2\scripts\vscripts\bot_brain.nut
```

- `mapspawn_addon.nut`：入口文件。游戏会调用它，它内部执行 `IncludeScript("bot_brain")`。
- `bot_brain.nut`：全部功能逻辑。

仓库中的对应位置：

```text
scripts/vscripts/mapspawn_addon.nut
scripts/vscripts/bot_brain.nut
```

版本归档中的对应位置：

```text
releases/v1.7.1/scripts/vscripts/mapspawn_addon.nut
releases/v1.7.1/scripts/vscripts/bot_brain.nut
```

### VPK

只需要一个文件：

```text
<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk
```

VPK 内部包含：

```text
addoninfo.txt
scripts/vscripts/mapspawn_addon.nut
scripts/vscripts/bot_brain.nut
```

仓库根目录的 [`BotBrain.vpk`](../BotBrain.vpk) 就是当前版本的 VPK。

> `addoninfo.txt` 是 VPK 的插件信息。散装安装不需要把它复制到游戏目录里；它也单独保存在仓库根目录，方便重新打包。

### 路径示例

通用路径：

```text
<Steam 库>\steamapps\common\Left 4 Dead 2\left4dead2\
```

本机当前安装位置示例：

```text
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\
```

## 方法 A：散装 VScript 安装

适合直接使用/查看 `.nut` 文件，或和本仓库根目录的文件一一对应。

1. 从仓库 [`scripts/vscripts/`](../scripts/vscripts) 下载：
   - `mapspawn_addon.nut`
   - `bot_brain.nut`
2. 把两个文件复制到 `<Left 4 Dead 2>\left4dead2\scripts\vscripts\`，文件名保持不变。
3. 确认 `left4dead2\addons\` 里没有启用的 `BotBrain.vpk`。
4. 直接正常启动游戏。散装脚本会自动加载，不需要在 Add-ons 列表里勾选。

本模组当前在游戏中的散装路径示例：

```text
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\scripts\vscripts\mapspawn_addon.nut
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\scripts\vscripts\bot_brain.nut
```

## 方法 B：VPK 安装

1. 从仓库根目录下载 [`BotBrain.vpk`](../BotBrain.vpk)。
2. 复制到 `<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk`。
3. 如果之前装过本模组的散装版本，请删除或移走：
   - `left4dead2\scripts\vscripts\mapspawn_addon.nut`
   - `left4dead2\scripts\vscripts\bot_brain.nut`
4. 启动游戏，在 Add-ons 列表中确认 Bot Brain 已启用（本地 VPK 一般会自动出现，不需要手动解压）。

本机当前 VPK 路径示例：

```text
D:\SteamLibrary\steamapps\common\Left 4 Dead 2\left4dead2\addons\BotBrain.vpk
```

## 验证是否加载成功

- 在 Steam 启动选项中加入 `-condebug` 后启动游戏；游戏目录的 `left4dead2\console.log` 里应能看到：

  ```text
  [Bot Brain] script loaded
  ```

- 或者进入一个地图，由人类玩家控制幸存者时**按住 G**，应出现 G 键轮盘（需要模组自动绑定成功）。如果你在 Scavenge 模式下位于感染者/旁观队，轮盘不会出现，先成为幸存者。

## 更新

- 下载新版本后，直接覆盖旧文件（散装覆盖两个 `.nut`，VPK 覆盖 `BotBrain.vpk`）。
- 切换到 VPK 安装时，记得删除旧的散装文件；切换到散装安装时，记得移走/删除 VPK。
- 旧版本文件保存在仓库 `releases/` 下，每个版本独立。

## 卸载

散装卸载：删除

```text
<Left 4 Dead 2>\left4dead2\scripts\vscripts\mapspawn_addon.nut
<Left 4 Dead 2>\left4dead2\scripts\vscripts\bot_brain.nut
```

VPK 卸载：删除

```text
<Left 4 Dead 2>\left4dead2\addons\BotBrain.vpk
```

## 兼容与注意事项

- 入口使用 `mapspawn_addon.nut`，不会覆盖其他 Add-on 常用的 `director_base_addon.nut`。但如果有另一个模组也使用 `mapspawn_addon.nut`，只能有一个入口生效，可能需要合并。
- 模组在地图加载时会自动执行 `bind g "+alt1"`，会覆盖你原来的 G 键绑定。
- G 键轮盘只对由人类控制的幸存者生效。
- 1.7.1 的机器人会把油桶送到加油点旁后直接放下，**不会自动使用加油点灌油**；灌油仍需幸存者自己捡起油桶，对着发电机/汽车按使用键。
- 1.7.0 的实验性自动倒油代码仍在源码里，但默认关闭（`GasAutoPour = false`）。普通使用不需要修改。
- 完整的玩法和功能说明见 [`USER_GUIDE.md`](USER_GUIDE.md)。
