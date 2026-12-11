<p align="center">
  <img src="assets/AppIcon.png" width="128" height="128" alt="SquirrelMate Icon" />
</p>

<h1 align="center">鼠须管伴侣 · SquirrelMate</h1>

<p align="center">
  <strong>零 YAML 焦虑的 macOS 鼠须管（Rime Squirrel）可视化伴侣</strong>
</p>





<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.0%2B-black?logo=apple" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-2BB673" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-blue" alt="MIT License" />
</p>

一键安装/卸载雾凇与白霜词库、万象离线语法模型、实时候选栏皮肤预览、社区皮肤 YAML 导入分享、按软件自动切换英文，以及 iCloud Drive 备份同步。

> 纯原生 Swift 6 + SwiftUI 打造（零第三方依赖），不修改你的词库源码，严格遵循 Rime `*.custom.yaml` 无损补丁机制。


https://github.com/user-attachments/assets/ea1bb9b9-0c3e-40a6-aeb7-162c04a5262b


---

## 核心特性

- **开箱即用的词库与离线模型**：
  - 自动检测本机已安装词库（雾凇拼音 / 白霜拼音 / Lufs / 自定义词库），支持一键安装、更新与切换；
  - 支持 **万象离线语法模型（`wanxiang-lts-zh-hans.gram`）** 一键下载与**一键卸载**（100% 本地离线只读，绝不上传隐私）；
  - 内置国内南京大学镜像加速、GitHub 官方源及本地 `.zip` / `.gram` 文件导入；
  - 可视化管理常用置顶短语（`custom_phrase.txt`），并提供「鼠须管隐藏小技巧（换一批）」卡片与一键跳转 macOS 系统输入法设置。
- **所见即所得皮肤与字体中心**：
  - 内置 6 套精选浅/暗成对皮肤（高仿微信、macOS 14、冷漠、文文、灵梦、素雅），实时预览浅色/深色、横排/竖排、圆角与字号；
  - 一键切换**霞鹜文楷**、**苹方**或系统默认（完美支持彩色 Emoji），也可搜索任意本机已装字体；
  - **社区皮肤 YAML 一键粘贴导入 & 复制分享**，轻松把 V2EX / 小红书 / `rime-pifu` 的皮肤配色变成你的主题。
- **小白友好的打字习惯与自动切英文**：
  - 每页候选词数量（4–9）、动态宽度伸缩、逗号句号翻页、8 组双向模糊音与常见按键纠错（均附大白话示例）；
  - 自动扫描本机终端与开发工具（Terminal、iTerm2、VS Code、Cursor、Antigravity、Xcode 等），一键勾选切过去自动变英文；
  - 支持可选的 **「自动生效」** 模式以及退出前未保存提醒。
- **无损备份、多套偏好预设与 iCloud Drive 同步**：
  - 可保存多套个人配置预设（如“日常微信风”、“暗黑编码风”）随时一键切换，也支持一键恢复初始默认配置；
  - 支持开启 **iCloud Drive 同步**，多台 Mac 无缝共享备份快照与偏好预设；
  - 提供安全沙盒隔离测试模式与完整 YAML / Diff 预览。

---

## 安装与使用

### 方式一：下载 Release `.dmg`
1. 前往 [Releases](../../releases) 下载最新的 `SquirrelMate-*.dmg`，将 `SquirrelMate.app` 拖入「应用程序」。
2. 由于个人开源项目未购买苹果开发者公证证书，首次打开如遇到 macOS 提示“无法验证开发者”或“已损坏”，在终端运行一行命令解除隔离标记即可：
   ```bash
   xattr -cr /Applications/SquirrelMate.app
   ```

### 方式二：源码一键编译打包（需 macOS 14+ 与 Swift 6）
```bash
git clone https://github.com/zy150/squirrel-mate.git
cd squirrel-mate

# 运行全部单元测试
./scripts/run_tests.sh

# 编译并打包 dist/SquirrelMate.app（加 --dmg 可同时生成安装包）
./scripts/build_app.sh --dmg

# 使用自定义 1024x1024 PNG 替换应用图标
./scripts/build_app.sh --icon /path/to/your-icon.png

# 启动应用
open dist/SquirrelMate.app
```

---

## 路线图 (Roadmap)

- [x] **V1.0（macOS 鼠须管原生版）**：零 YAML 一键装卸词库与万象离线模型、60fps 皮肤预览、社区皮肤 YAML 导入分享、自动切英文、iCloud Drive 同步与沙盒隔离。
- [ ] **V1.1**：Homebrew Cask 一键安装源、更多社区精选皮肤预设与双语界面。
- [ ] **V2.0（跨平台）**：支持 **Windows 小狼毫（Rime Weasel）**，打通 macOS 与 Windows 的 Rime 图形化配置与配置迁移。

---

## 致谢与协议

- 客户端代码采用 **MIT License** 开源。
- 词库与模型遵循各自上游项目协议：[rime/squirrel](https://github.com/rime/squirrel)、[iDvel/rime-ice](https://github.com/iDvel/rime-ice)、[gaboolic/rime-frost](https://github.com/gaboolic/rime-frost)、[amzxyz/RIME-LMDG](https://github.com/amzxyz/RIME-LMDG)。
