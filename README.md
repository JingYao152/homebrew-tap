# JingYao152 Homebrew Tap

[![Homebrew Tap CI](https://github.com/JingYao152/homebrew-tap/actions/workflows/ci.yml/badge.svg)](https://github.com/JingYao152/homebrew-tap/actions/workflows/ci.yml)
![macOS 15+](https://img.shields.io/badge/macOS-15%20Sequoia%2B-000000?logo=apple)
![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue)

**简体中文** | [English](README.en.md)

[AuraCursor](https://github.com/JingYao152/AuraCursor) 官方 Homebrew Tap 仓库——零第三方依赖、100% 本地离线、零 TCC 隐私权限弹窗的 macOS 15+ 原生鼠标指针工作室（支持 Windows `.cur` / `.ani` / `Install.inf` / `.zip`、macOS `.cape`、Linux Xcursor、PNG / GIF 与 SVG 矢量光标，内置中英双语免重启实时切换）。

## 快速安装

```bash
# 1. 添加 Tap
brew tap JingYao152/tap

# 2. 信任第三方 Tap（Homebrew 6.0 / 7.0+ 首次加载第三方 Cask 时需要执行一次）
brew trust --tap JingYao152/tap

# 3. 安装 AuraCursor
brew install --cask JingYao152/tap/auracursor
```

### 未公证 Public Beta 首次启动说明

当前 Public Beta 构建采用 Ad-hoc + Hardened Runtime 签名（尚未经过 Apple Developer ID 公证；注意 Homebrew 5+/7+ 已移除旧版命令参数，请勿传入任何已废弃参数）。若首次打开被 macOS Gatekeeper 拦截，在终端执行一次以下命令即可解除隔离属性：

```bash
xattr -cr /Applications/AuraCursor.app
```

## 升级与卸载

```bash
# 升级至最新版本
brew update
brew upgrade --cask auracursor

# 卸载应用（保留本地素材库与配置）
brew uninstall --cask auracursor

# 彻底卸载并清理本地素材库、缓存与偏好文件
brew uninstall --zap --cask auracursor
```

## 收录列表

| Cask | 当前版本 | 系统要求 | 说明 |
| :--- | :--- | :--- | :--- |
| `auracursor` | `0.2,1`（`v0.2-b1`） | macOS 15.0 Sequoia+ | 原生离线 macOS 光标工作室（中英双语版） |

## 维护与自动化同步机制

1. **跨仓自动升版（`repository_dispatch`）**：当主仓 [`JingYao152/AuraCursor`](https://github.com/JingYao152/AuraCursor) 的发布流水线完成新版本归档与发布后，会自动向本仓库发送 `auracursor-release` 事件触发 [`.github/workflows/bump-auracursor.yml`](.github/workflows/bump-auracursor.yml)，经 `brew style` 与 `brew audit --cask --online` 校验通过后自动更新 [`Casks/auracursor.rb`](Casks/auracursor.rb)。
2. **本地确定性更新脚本**：维护者也可在本地运行 [`scripts/update-cask.sh`](scripts/update-cask.sh)：
   ```bash
   # 运行往返与防注入自检
   ./scripts/update-cask.sh --self-test

   # 更新版本号与 SHA-256（正式启用 Apple 公证后传 --notarized true 自动移除未公证 caveats）
   ./scripts/update-cask.sh --version "0.2,1" --sha256 "<64位纯小写SHA256>" --notarized false
   ```

## 开源协议

本仓库基于 [GNU General Public License v3.0](LICENSE) 开源。
