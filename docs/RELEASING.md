# 发布与版本归档流程

当前规则：**根目录永远对应当前最新版；每次发布新版本，都在 `releases/v<版本号>/` 保存一份完整副本。旧版本目录不再修改。**

## 每次更新时要做的事

1. 更新版本号
   - `scripts/vscripts/bot_brain.nut` 顶部的 `Version`
   - `addoninfo.txt` 的 `AddonVersion` 和 `AddonDescription`
2. 更新说明文档
   - `docs/USER_GUIDE.md`
   - `CHANGELOG.md`
   - 根目录 `README.md` 的当前版本摘要（如有变化）
3. 重新构建 `BotBrain.vpk`
   - VPK 中应包含：`addoninfo.txt`、`scripts/vscripts/mapspawn_addon.nut`、`scripts/vscripts/bot_brain.nut`
   - 不要把测试探针、日志、临时脚本打进 VPK
4. 同步根目录的当前版本文件
   - `BotBrain.vpk`
   - `addoninfo.txt`
   - `scripts/vscripts/mapspawn_addon.nut`
   - `scripts/vscripts/bot_brain.nut`
5. 新建版本归档目录 `releases/v<版本号>/`
   - 放入和根目录相同的四个文件
   - 放入一份 `README.md` 版本说明
   - 以后只读，不覆盖旧归档
6. 打版本 tag，例如 `v1.8.7`
7. 提交时不要带入 `build/` 下的测试探针、`console.log`、截图等临时文件。
8. 更新根目录 README 前先拉取仓库当前版本，保留用户后续新增的说明/免责声明（尤其是 README 顶部的 AI 说明）；不要整段覆盖掉。

## 目录约定

```text
BotBrain.vpk
addoninfo.txt
scripts/vscripts/mapspawn_addon.nut
scripts/vscripts/bot_brain.nut
releases/v<版本号>/
  BotBrain.vpk
  addoninfo.txt
  scripts/vscripts/mapspawn_addon.nut
  scripts/vscripts/bot_brain.nut
  README.md
```

- `releases/v1.7.1/`、`releases/v1.8.0/`、`releases/v1.8.1/`、`releases/v1.8.2/`、`releases/v1.8.3/`、`releases/v1.8.4/`、`releases/v1.8.5/`、`releases/v1.8.6/` 和 `releases/v1.8.7/` 是目前已有的归档。
- 以后发布 1.8.8、1.9.0 等新版本时，按同样结构新增目录。
- GitHub 上的 tag 与 `releases/` 目录同时保留：tag 方便按版本查看提交，目录方便直接下载文件。

## 当前版本校验点

- 1.8.7 根目录文件的 VPK 版本、`addoninfo.txt` 和 `bot_brain.nut` 的 `Version` 必须一致。
- 根目录与 `releases/v1.8.7/` 中对应的四个文件应完全相同；`releases/v1.8.6/`、`releases/v1.8.5/`、`releases/v1.8.4/`、`releases/v1.8.3/`、`releases/v1.8.2/`、`releases/v1.8.1/`、`releases/v1.8.0/` 和 `releases/v1.7.1/` 保持只读。
