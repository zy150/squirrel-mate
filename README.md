# SquirrelMate（鼠须管伴侣）

> **零 YAML 焦虑的 macOS 鼠须管可视化伴侣 —— 一键雾凇词库与万象离线语法模型、60fps 实时皮肤预览、100% 无损补丁配置。**  
> *The native macOS configurator for Rime Squirrel — zero YAML editing, live WYSIWYG skin preview, 1-click `rime-ice` & offline N-gram setup, and non-destructive `.custom.yaml` patching.*

![Platform](https://img.shields.io/badge/Platform-macOS%2014.0%2B-blue)
![Swift](https://img.shields.io/badge/Swift-6.0%20%2F%20SwiftUI-orange)
![Dependencies](https://img.shields.io/badge/Dependencies-Zero%20Third--Party-brightgreen)
![License](https://img.shields.io/badge/License-MIT-green)

---

## ✨ 核心亮点 (Why SquirrelMate?)

鼠须管（Rime Squirrel）是 macOS 上性能最强、100% 离线零隐私上传的开源输入法引擎，但手写 YAML 缩进、查找字体 PostScript 名与计算 `0xAABBGGRR` 反序十六进制颜色长期劝退普通用户。**SquirrelMate** 用纯原生 Swift 6 + SwiftUI 彻底解决这些痛点：

1. **所见即所得（WYSIWYG）实时候选栏预览**
   - 窗口顶部常驻真实鼠须管渲染舞台，支持 **浅色 / 深色双态预览**、横排 (`linear`) / 竖排 (`stacked`)、单行光标内嵌编码 (`inline_preedit`)、动态框宽、圆角、真实 macOS 字体与每页候选数（`4`～`9`）毫秒级联动。
2. **一键部署「雾凇拼音 (`rime-ice`)」+「万象离线语法大模型 (`wanxiang-lts-zh-hans.gram`)」**
   - 内置 **南京大学开源镜像加速**、GitHub 官方源、自定义加速直链及本地 `.zip` / `.gram` 文件离线导入，支持实时下载进度与随时取消。
   - **原子级用户资产保护**：更新词库前强制创建全量备份，100% 原样保留 `installation.yaml`、`user.yaml`、所有 `*.userdb` 个人词频库及 `custom_phrase*.txt`。
   - **彻底告别误入双拼**：清晰区分「全拼输入」与 7 种主流「双拼输入」（小鹤、自然码、微软、搜狗、智能 ABC、紫光、拼音加加），双拼模式下自动同步 `melt_eng` 与 `radical_pinyin` 派生规则。
3. **精选 6 套亮/暗成对现代皮肤 + 告别 PostScript 字体查询**
   - 内置高仿微信输入法 (`wechat`)、macOS 14 原生 (`macos14`)、极简冷漠 (`apathy`)、文文 (`ayaya`)、灵梦 (`reimu`)、纯粹的形式 (`purity_of_form`)，并无损保留用户原有的自定义皮肤。
   - 一键选用 **霞鹜文楷 (`LXGWWenKai-Regular`)**、**苹方-简** 或 **系统原生彩色 Emoji 模式 (`""`)**，支持搜索本机任意字体与 SwiftUI `ColorPicker` 双向转换 Rime ABGR 色值。
   - **双写优先级同步**：同时写入全局 `style/*` 与激活皮肤 `preset_color_schemes/<id>`，彻底根治鼠须管皮肤内部属性覆盖全局字号/横竖排的经典陷阱。
4. **切到终端与 IDE 自动英文 (`app_options`)**
   - 异步扫描 `/Applications`、`~/Applications`、`/System/Applications/Utilities` 真实应用图标与 `CFBundleIdentifier`，**一键勾选 Terminal、iTerm2、Warp、Ghostty、VS Code、Cursor、Antigravity、Xcode、JetBrains 等开发工具**。
5. **100% 无损 YAML 合并、Diff 透明对比与沙盒隔离调试**
   - 严格遵循 Rime `patch:` 斜杠键（Slash-Path Keys）规范，原封不动保留用户手写的未知配置项。
   - 内置待写入 YAML 预览、绿增红删 Diff 对比、时光机快照回滚，以及 `SQUIRREL_MATE_RIME_DIR` 沙盒隔离模式。

---

## 🚀 构建与运行 (Build & Package)

本项目采用 **纯原生 Swift 6 + SwiftUI + AppKit** 构建，**零第三方外部依赖**，离线/在线均可秒级编译：

```bash
# 1. 运行完整单元测试套件（全量在临时目录隔离运行，绝不触碰 ~/Library/Rime）
./scripts/run_tests.sh   # 自动兼容 Xcode 与纯 CommandLineTools 环境（或直接运行 swift test）

# 2. 一键编译 Release 并打包原生 macOS 应用程序 dist/SquirrelMate.app
./scripts/build_app.sh

# 3. 启动鼠须管伴侣
open dist/SquirrelMate.app
```

### 🧪 沙盒隔离调试模式 (Sandbox Mode)

如果你希望在不触碰真实 `~/Library/Rime`、不触发系统鼠须管重载的前提下体验或测试 SquirrelMate：

```bash
mkdir -p /tmp/rime-sandbox
SQUIRREL_MATE_RIME_DIR=/tmp/rime-sandbox open dist/SquirrelMate.app
```

（也可以直接在应用内「备份与补丁预览」面板点击 **「从当前配置克隆测试沙盒」** 一键切换。）

---

## 🙏 开源致谢 (Acknowledgements)

- [Rime / 鼠须管 (Squirrel)](https://github.com/rime/squirrel) — 佛振及 Rime 开源社区打造的跨平台输入法引擎
- [雾凇拼音 (iDvel/rime-ice)](https://github.com/iDvel/rime-ice) — 现代、鲜活、维护精良的 Rime 简体词库与配置集
- [万象语言模型 (amzxyz/RIME-LMDG)](https://github.com/amzxyz/RIME-LMDG) — 高质量中文离线 N-gram 语法统计模型
- [Lufs X Rime 皮肤配置](https://github.com/LufsX/rime) & [霞鹜文楷 (LXGW WenKai)](https://github.com/lxgw/LxgwWenKai) — 精美现代配色方案与开源中文字体
