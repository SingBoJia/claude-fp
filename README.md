# claude-fp

Firefox 多配置隔离 + 指纹基线 + 存档/还原。2026-11-28 本机排查与落地的完整产物。

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

## 这是什么

在 Windows 上把 N 个账号拆进 N 个独立的 Firefox 配置（profile）：每套配置有独立的 cookie / localStorage / IndexedDB，有独立且**可复现**的指纹面，能打包存档、按哈希校验、随时还原。

**能解决**

- 多个 Claude 账号共用一个浏览器导致的 cookie 互相顶掉；
- 所有账号指纹完全一致、一眼看穿是同一台机器；
- 配置改坏 / 误删后回不去。

**不能解决**

- 同一出口 IP、同一台机器、同一手机号或支付方式带来的关联；
- Claude Code / Desktop 的出口与遥测（那部分不走浏览器）。

## 快速开始

```powershell
# 1) 建 10 套配置（已建过会自动跳过 ini 项）
& E:\5_Tools\claude-fp\scripts\setup-ten.ps1

# 2) 启动第 N 套
& E:\5_Tools\claude-fp\scripts\launch.ps1 -Index 1

# 3) 看全部指纹基线
& E:\5_Tools\claude-fp\scripts\compare.ps1
```

## 十套配置与启动命令

```powershell
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude01"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude02"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude03"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude04"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude05"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude06"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude07"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude08"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude09"
& "C:\Program Files\Mozilla Firefox\firefox.exe" -no-remote -profile "$env:APPDATA\Mozilla\Firefox\Profiles\claude10"
```

原有两个（账号 1 / 账号 2）：

```powershell
& E:\5_Tools\claude-fp\scripts\switch.ps1 -Name claude1
& E:\5_Tools\claude-fp\scripts\switch.ps1 -Name claude2
```

## 指纹基线

| 配置 | 稳定指纹 | 语言 | 核心数 | WebRTC |
| --- | --- | --- | --- | --- |
| claude01 | `a092fa1b4d2ff7fa…` | en-US,en | 4 | proxy |
| claude02 | `dae2d31844eb5443…` | en-GB,en | 6 | proxy |
| claude03 | `e6d8d5e089c7dc9e…` | en-CA,en-US,en | 10 | off |
| claude04 | `6981248c31c9ca89…` | en-US,en | 12 | proxy |
| claude05 | `c35cb6cdb57a54c6…` | en-AU,en | 14 | proxy |
| claude06 | `3a96c78d1e3f64c8…` | en-US,en | 16 | off |
| claude07 | `6b19675d7d23d19e…` | en-IE,en | 20 | proxy |
| claude08 | `4b579a105d97cc16…` | en-NZ,en | 24 | proxy |
| claude09 | `4ddf62bc73d12be5…` | en-US,en | 28 | off |
| claude10 | `a5d5fc9257e14b86…` | en-GB,en | 32 | proxy |

「稳定指纹」= UA + 语言 + 核心数 + 时区 + 屏幕 + WebGL + 字体 + WebRTC 的 SHA-256。
**不含 canvas**：本机实测 canvas 每次会话都在变，不能当身份标识。

## 命令参考

| 命令 | 作用 |
| --- | --- |
| `setup-ten.ps1` | 创建 claude01..claude10（写入 user.js + profiles.ini） |
| `launch.ps1 -Index N` | 启动第 N 套 |
| `switch.ps1 -Name claude1\|claude2` | 启动最初两套 |
| `fp.mjs --profile <dir> --label <name>` | 实测某配置指纹，输出 JSON + 哈希 |
| `compare.ps1` | 汇总报告、按稳定指纹分组 |
| `snapshot.ps1 -Name claude1` | 打包配置（含 cookie / 登录态）为 zip + sha256 |

## 机器名不外泄

- 网页 JS 读不到操作系统主机名（没有这个 API），Claude 网页端拿不到；
- 会泄露的是 Mozilla 账号设备名 → 所有配置已改为 `Firefox`；
- WebRTC 用 `no_host` / `default_address_only` / `proxy_only`，部分配置整体关闭；
- `network.dns.disablePrefetch=true`、`network.prefetch-next=false`；
- 已注册到 Mozilla 账号的旧设备名，需要去账号设置里手动改名。

## 同步边界

| 内容 | 是否随 Firefox Sync 同步 |
| --- | --- |
| 书签 / 密码 / 历史 / 标签页 | 会 |
| Cookie / localStorage / IndexedDB | 不会 |
| Claude 登录态 | 不会（跟着 cookie 走） |

所以：一号一配置一 Mozilla 账号 = 互不干扰；同一个账号登多个配置 = 历史会合并。

## 排查记录（2026-11-28）

| 阶段 | 发现 | 证据 |
| --- | --- | --- |
| Chrome 历史被清 | 扩展 Easy Clean 每次启动/关窗清空 | `runtime.onStartup` + `windows.onRemoved` → `cleanCache()`，`since:0` |
| 数据侧证 | 只剩本次会话 | 2814 urls / 2 visits / 0 downloads |
| 旧历史 | 5 月 3 日快照可恢复 | `History_temp` 13.4 MB，11049 urls |
| 泄漏体检 | 45/100 F | 27 域名判为物理网卡 —— 实为 sing-tun，工具误判 |
| 出口 | 一小时换过节点 | 64.205.\* (AYIT) → 217.28.\* (G-Core) |
| claude.ai | Cloudflare 挑战 | 403 + `Cf-Mitigated: challenge` |
| Edge | SwitchyOmega 默认模板直连 | `auto switch → direct`，0 条 claude 痕迹 |
| Firefox | 干净 | 无代理覆盖、DoH 关、WebRTC 关、0 第三方扩展 |
| 整机 | 中转站环境 | `ANTHROPIC_BASE_URL=127.0.0.1:8046` + 5 套中转配置 |
| 内置 VPN | IP Protection 已开 | `enabled=true`，US 出口，50 GB/月 |

## 限制

1. 十个配置共享同一 GPU、同一批字体、同一台机器、同一出口 IP。
2. 账号关联主要靠 IP、手机号/邮箱、支付方式、登录规律，换指纹收益小于换出口。
3. 同引擎多配置适合「账号分开、cookie 不串」，不适合「伪装成不同设备」。
4. 多账号使用可能违反服务条款，风险自担。

## 回滚

```powershell
Expand-Archive -Path "E:\5_Tools\claude-fp\backups\claude1-20261128-060219.zip" `
  -DestinationPath "$env:TEMP\restore_claude1" -Force
```

拷回 `%APPDATA%\Mozilla\Firefox\Profiles\fgaoqntp.default-release`。校验 sha256 `0C1DA190…4A5B3E`。

## 目录

```
claude-fp\
├─ scripts\   setup-ten / launch / switch / fp.mjs / compare / snapshot
├─ web\       fp.html 指纹采集页
├─ reports\   实测 JSON（仅本地，不入库）
├─ backups\   claude1 完整存档（zip 已 gitignore）
└─ docs\      manual-v1.md 旧版技术手册
```

## 许可证

MIT License，见 [LICENSE](LICENSE)。Copyright (c) 2026 SingBoJia。
