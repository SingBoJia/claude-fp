# claude-fp — Firefox 双配置指纹隔离 + 存档

给同一台机器上的两个 Claude 账号各配一套独立的 Firefox 配置，并保存/校验每套的指纹基线。

## 目录

```
E:\5_Tools\claude-fp
├─ scripts\setup-claude2.ps1   创建 claude2 配置（user.js + profiles.ini）
├─ scripts\switch.ps1          启动 claude1 / claude2（可同时开）
├─ scripts\fp.mjs              用 WebDriver BiDi 实测某配置的指纹
├─ scripts\snapshot.ps1        把配置打包存档（含 cookies / 登录态 / prefs）
├─ scripts\compare.ps1         汇总报告，算稳定指纹并分组
├─ web\fp.html                 指纹采集页（UA/时区/屏幕/Canvas/WebGL/字体/WebRTC）
├─ reports\                    每次实测的 JSON + index.json
└─ backups\                    claude1-<时间>.zip + manifest(sha256)
```

## 常用命令

```powershell
# 启动账号 1 / 账号 2（两个窗口互不共享 cookie）
& E:\5_Tools\claude-fp\scripts\switch.ps1 -Name claude1
& E:\5_Tools\claude-fp\scripts\switch.ps1 -Name claude2

# 实测某个配置的指纹（需要先关掉该配置的 Firefox）
node E:\5_Tools\claude-fp\scripts\fp.mjs --profile "$env:APPDATA\Mozilla\Firefox\Profiles\fgaoqntp.default-release" --label claude1 --port 9333
node E:\5_Tools\claude-fp\scripts\fp.mjs --profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude2"                          --label claude2 --port 9334

# 对比 + 看稳定指纹分组
& E:\5_Tools\claude-fp\scripts\compare.ps1

# 重新存档（例如退出登录前）
& E:\5_Tools\claude-fp\scripts\snapshot.ps1 -Name claude1
```

## 两套配置的差异（实测）

| 维度 | claude1（原配置） | claude2（新建） |
| --- | --- | --- |
| 稳定指纹 | `a1d23158…7186b6` | `303ab755…87760e` |
| navigator.languages | `en-CA,en-US,en` | `en-US,en` |
| hardwareConcurrency | 32 | 8 |
| WebRTC API | absent（整体禁用） | present，但 host/srflx 候选为 0（只走代理） |
| 时区 / DoH | America/Los_Angeles / 关 | 同 |
| 存储 | 独立 profile（cookie/localStorage/IndexedDB 全隔离） | 同 |

同一配置连续两次实测的稳定指纹一致；从备份 zip 还原后再次实测同样一致。

## 已验证的行为

1. `claude1` 连续测两次 → `a1d23158…`（一致）。
2. 打包 `claude1-20261128-060219.zip`（140.4 MB，2374 个文件，含 cookies.sqlite / key4.db / logins.json / places.sqlite）。
3. 解包到临时目录再测 → 仍是 `a1d23158…`（存档可还原）。
4. `claude2` 连续测两次 → `303ab755…`（一致，且与 claude1 不同）。

## 必须知道的限制

- **Canvas 哈希每次会话都不同**（本机实测：同一配置两次分别是 `172c42…` / `d14025…`）。这是浏览器侧的抗追踪随机化，不是我改坏的；所以“稳定指纹”刻意排除了 canvas/窗口尺寸。
- 两套配置仍共享：同一块 GPU（ANGLE/NVIDIA GTX 980）、同一批系统字体、同一台机器、同一个公网出口。硬件层面的共性没法靠配置抹掉。
- 真正的关联不靠指纹：同一手机号/邮箱/支付方式、同一出口 IP、同一时间段的登录行为，比 canvas 更容易把两个号连起来。
- 因此：**同引擎双配置适合“账号分开、互不串 cookie”，不适合“让平台认为是两台不同设备”**。要做到后者，用不同浏览器引擎（Firefox vs Chrome/Edge）或专业指纹浏览器（AdsPower / 比特等）配合独立代理出口，效果远好于改 Firefox 的 prefs。
- 多账号使用可能违反服务条款，风险自担。

## 回滚

```powershell
# 还原 claude1（先关掉 Firefox）
Expand-Archive -Path "E:\5_Tools\claude-fp\backups\claude1-20261128-060219.zip" -DestinationPath "$env:TEMP\restore_claude1" -Force
# 再把 $env:TEMP\restore_claude1\* 拷回
# %APPDATA%\Mozilla\Firefox\Profiles\fgaoqntp.default-release
```

`backups\*.manifest.json` 里记录了归档的 sha256，可用于校验。
