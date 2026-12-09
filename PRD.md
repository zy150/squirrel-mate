# SquirrelMate（鼠须管伴侣）V1.0 产品需求与技术规范文档 (PRD)

- **文档版本**：V1.0.0（Engineering-Ready Freeze）
- **产品名称**：`SquirrelMate`（中文名：**鼠须管伴侣**）
- **目标平台**：macOS 14.0+ (Sonoma / Sequoia)，原生 Swift 6 + SwiftUI 桌面应用（Apple Silicon & Intel Universal）
- **开源协议建议**：MIT / GPL-3.0 兼容（客户端本身采用 MIT，远程下载的词库/模型遵循各自上游开源协议）
- **项目工作目录**：`/Users/yhz/Desktop/grad_new/squirrel-mate`

---

## 1. 产品定位与开源身份 (Product Positioning & Open-Source Identity)

### 1.1 一句话定位 (Tagline)
- **中文 Tagline**：**零 YAML 焦虑的 macOS 鼠须管可视化伴侣 —— 一键雾凇词库与万象离线语法模型、60fps 实时皮肤预览、100% 无损补丁配置。**
- **English Tagline**：*The native macOS configurator for Rime Squirrel — zero YAML editing, live WYSIWYG skin preview, 1-click `rime-ice` & offline N-gram setup, and non-destructive `.custom.yaml` patching.*

### 1.2 核心痛点与目标用户
鼠须管（Rime Squirrel）是 macOS 上性能最强、零隐私上传的开源输入法引擎，但长期被困在「极客专属」的高门槛中。基于真实用户迁移与日常高频痛点，我们的核心服务对象包括：

1. **逃离云输入法隐私焦虑的普通 macOS 用户 / 文字工作者**：希望获得媲美微信输入法、搜狗或 macOS 原生拼音的整句准确率与高颜值外观，但看到 YAML 缩进报错、PostScript 字体名（如 `LXGWWenKai-Regular`）和 `0xAABBGGRR` 反序色值就立刻劝退。
2. **追求极致效率的 macOS 开发者**：在 Terminal、VS Code、Antigravity、Cursor、Xcode、iTerm2 中频繁切换中英文，需要可视化的「按应用自动切英文（`app_options`）」以及一键安装「雾凇拼音（`rime-ice`）+ 万象离线语法模型（`wanxiang-lts-zh-hans.gram`）」。
3. **已有自定义配置的 Rime 进阶玩家**：害怕图形化配置工具暴力覆盖自己手写的快捷键、标点或自定义短语，需要严格遵守 Rime `*.custom.yaml` 补丁机制、保留未知字段、支持保存前 Diff 预览与一键时光机回滚的安全工具。

### 1.3 为什么 SquirrelMate 值得登上 GitHub Trending / 少数派 / V2EX？
| 维度 | 传统手工折腾 / 脚本配置 | SquirrelMate（鼠须管伴侣）V1.0 |
| :--- | :--- | :--- |
| **上手门槛** | 需懂 Git / `plum`、手改多个 YAML、查字体 PostScript 名、算 BGR 反序十六进制色值 | **全图形化原生 SwiftUI**，点击即生效，彻底告别 YAML 缩进错误导致的配置回退繁体朙月拼音 |
| **整句准确率** | 原生词库薄弱，出厂易误入双拼；手动下 364MB `.gram` 常因 GitHub 网络中断或漏写补丁不生效 | **一键部署雾凇拼音 + 万象离线大模型**，支持国内镜像加速与本地导入，自动保留 `installation.yaml` 与用户词频 `*.userdb` |
| **皮肤与字体** | 改一次 YAML → 点重新部署 → 切输入框打字试看，反复盲调 | **应用内所见即所得（WYSIWYG）实时候选栏预览**，支持亮/暗色切换、横竖排、圆角、字号、候选数实时联动 |
| **配置安全性** | 易误删 `userdb` 或用整块映射覆盖 `style` 导致默认属性丢失 | **自动快照备份 + 未知 YAML 键无损保留 + 写入前 Diff 预览 + 沙盒目录隔离调试模式** |

---

## 2. 信息架构与原生 macOS UX 设计 (Information Architecture & Native SwiftUI UX)

### 2.1 整体窗口布局
采用符合 Apple Human Interface Guidelines 的三段式原生桌面布局（最小窗口尺寸 `960 × 660`，默认窗口尺寸 `1080 × 740`）：

```mermaid
flowchart TD
    subgraph Window["SquirrelMate 主窗口 (NavigationSplitView)"]
        direction LR
        Sidebar["左侧导航栏 (Sidebar, 210pt)<br/>1. 词库与方案<br/>2. 外观与皮肤<br/>3. 打字习惯与模糊音<br/>4. 应用自动英文<br/>5. 备份与补丁预览"]
        subgraph MainPane["右侧主工作区 (Detail Area)"]
            direction TB
            PreviewHeader["顶部常驻：实时候选栏预览舞台 (Live Candidate Bar Preview)<br/>支持 ☀️浅色/🌙深色 预览切换 · 模拟壁纸底色 · 可编辑测试拼音串 (默认 hao shen qi)"]
            PanelContent["中部滚动设置区：当前选中模块的分组表单 (.formStyle(.grouped))"]
            StatusBar["底部常驻状态与操作栏 (Bottom Action Bar)<br/>鼠须管状态 · 当前主方案 · 沙盒指示器 | 备份快照 · Diff 预览 · [保存并重新部署 ⌘S]"]
            PreviewHeader --> PanelContent --> StatusBar
        end
        Sidebar --> MainPane
    end
```

### 2.2 顶部常驻组件：所见即所得实时候选栏预览 (`CandidateBarPreviewView`)
- **常驻策略**：在「外观与皮肤」「打字习惯与模糊音」页面默认完整展开（高度约 `150pt`）；在其他页面可一键折叠为紧凑迷你条或保持展开。
- **渲染真实度要求（100% 对齐鼠须管渲染逻辑）**：
  - **测试输入串与候选词**：默认展示预编辑拼音 `hao shen qi`（支持用户点击切换预设测试句或自定义测试拼音），对应候选词池：
    1. `好神奇`  2. `毫升`  3. `好生`  4. `耗神`  5. `好身材`  6. `豪绅`  7. `号声`  8. `好胜`  9. `好声音`
  - **动态截取数量**：严格按当前 `menu/page_size`（`4`～`9`）实时截取展示 `1 ... page_size` 个候选项。
  - **单双行模式联动（`inline_preedit`）**：
    - 当 `inline_preedit == true`（内嵌编码模式，主流现代皮肤默认）：上方模拟输入框光标处显示内嵌拼音 `hao shen qi|`，下方悬浮候选框仅渲染单行/单列候选词。
    - 当 `inline_preedit == false`（传统双行模式）：候选框内部第一行渲染拼音串（应用 `text_color` / `hilited_text_color` 与 `spacing` 间距），下方渲染候选词列表。
  - **横竖排联动（`candidate_list_layout`）**：
    - `linear`：水平单行排列候选项。
    - `stacked`：垂直列表堆叠候选项（使用 `line_spacing` 控制行距）。
  - **视觉属性实时响应**：外框背景色 `back_color`、边框 `border_color`、外圆角 `corner_radius`、第一候选高亮色块 `hilited_candidate_back_color`、高亮内圆角 `hilited_corner_radius`、第一候选字色 `hilited_candidate_text_color`、普通候选字色 `candidate_text_color`、序号字色 `label_color` / `hilited_candidate_label_color`、注解字色 `comment_text_color`、真实字体 `font_face`（按逗号回退链解析首个系统已安装字体）与字号 `font_point` / `label_font_point`、透明度 `alpha` 与毛玻璃 `translucency`。
  - **浅色 / 深色双态预览开关**：预览框右上角提供 `☀️ 浅色模式 (color_scheme)` / `🌙 深色模式 (color_scheme_dark)` 实时切换按钮，背景画布同步切换明亮桌面渐变与暗色桌面渐变。

### 2.3 五大核心功能面板详细交互设计

#### 模块一：词库与方案 (Engine & Schemas) — 图标 `sparkles.rectangle.stack`
解决新手「误入双拼」「原生词库难用」「不会装雾凇和万象语法模型」三大痛点：

1. **环境健康诊断卡片**：
   - 检测 `/Library/Input Methods/Squirrel.app` 是否存在并读取 `Info.plist` 版本号（如 `鼠须管 1.1.2 已安装`；若未安装则展示官方下载指引链接 `https://rime.im` 或 `brew install --cask squirrel` 复制按钮）。
   - 检测目标 Rime 配置目录状态、是否已安装 `rime_ice.schema.yaml`（读取 `schema/version`，如 `2026-03-08`）、是否已部署 `wanxiang-lts-zh-hans.gram`（校验文件存在且体积 `> 100MB`）。
2. **输入方案选择（根治全拼/双拼混淆）**：
   - 顶部显著分段选择：**「全拼输入（推荐：雾凇拼音）」** vs **「双拼输入」**。
   - 选择「全拼」时：将 `rime_ice`（若未装雾凇则回退 `luna_pinyin_simp` / `luna_pinyin`）置为 `schema_list` 第一顺位。
   - 选择「双拼」时：展开清晰的双拼方案单选卡片：
     - 小鹤双拼 (`double_pinyin_flypy`)
     - 自然码双拼 (`double_pinyin`)
     - 微软双拼 (`double_pinyin_mspy`)
     - 搜狗双拼 (`double_pinyin_sogou`)
     - 智能 ABC 双拼 (`double_pinyin_abc`)
     - 紫光双拼 (`double_pinyin_ziguang`)
     - 拼音加加双拼 (`double_pinyin_jiajia`)
   - **附加副方案勾选**（可多选并拖拽调整顺序）：允许双拼用户同时保留 `rime_ice` 作为副方案（方便他人借用电脑时按 `F4` 切全拼）。
   - **雾凇双拼贴心联动开关**：当主方案设为雾凇系双拼时，默认勾选 **「同步适配英文派生与部件拆字双拼编码」**（自动生成 `melt_eng.custom.yaml` 与 `radical_pinyin.custom.yaml` 补丁，详见 3.3 节）及可选 **「输入框保留双拼原始编码（不展开为全拼）」**（`translator/preedit_format: []`）。
3. **一键安装 / 更新「雾凇拼音 (`rime-ice`)」向导**：
   - 下载源选择器：
     - **国内镜像加速（推荐，南京大学开源镜像站）**：`https://mirror.nju.edu.cn/github-release/iDvel/rime-ice/LatestRelease/full.zip`
     - **GitHub 官方源**：`https://github.com/iDvel/rime-ice/releases/latest/download/full.zip`
     - **本地压缩包导入**：通过 `NSOpenPanel` 选择已下载的 `full.zip`。
   - 展示实时下载进度条（已下载 MB / 总大小、网速）、解压校验状态、**随时取消**按钮。
   - **安全承诺提示**：安装前强制自动创建完整目录备份，且**无损保留原有的 `installation.yaml`、`user.yaml`、所有 `*.userdb` 用户个人词频目录及 `*.custom.yaml`**（提供可选项：「保留现有个性化皮肤与习惯补丁（推荐）」vs「重置为雾凇全新默认配置」）。
4. **一键安装「万象离线语法大模型 (`wanxiang-lts-zh-hans.gram`)」**：
   - **零隐私顾虑科普说明框**：用通俗中文阐明：*「该文件（约 364 MB）是纯本地只读的中文 N-gram 统计语言模型（八股文语法插件格式），仅用于在本地计算词语搭配概率，显著提升长句盲打准确率。100% 离线运行，绝不联网上传任何击键内容。」*
   - 下载源选择器：
     - **GitHub 官方源**：`https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/wanxiang-lts-zh-hans.gram`
     - **国内镜像加速 1（南京大学镜像）**：`https://mirror.nju.edu.cn/github-release/amzxyz/RIME-LMDG/LTS/wanxiang-lts-zh-hans.gram`
     - **国内镜像加速 2（自定义 GitHub 加速前缀 / URL）**：默认预填可编辑加速模板，并支持直接粘贴任意可用下载直链。
     - **本地 `.gram` 文件导入**：通过 `NSOpenPanel` 选择本地已下载的 `wanxiang-lts-zh-hans.gram`，秒级复制部署。
   - **启用开关**：文件就绪后，提供独立开关 **「为当前主方案启用万象语法模型重排」**，控制 `<active_schema>.custom.yaml` 中的 `grammar` 与 `translator` 上下文参数写入或移除。

#### 模块二：外观与皮肤 (Appearance & Skins) — 图标 `paintpalette`
1. **精选现代预设皮肤画廊（6 套高质量亮/暗成对预设 + 保留用户自定义皮肤）**：
   每张卡片展示亮/暗双色块缩略图、主题名称与设计风格标签，点击即刻在顶部预览栏生效：
   - **高仿微信输入法**（亮色 `wechat` / 暗色 `wechat_dark`）—— 微信标志性绿底白字高亮，清爽圆润
   - **macOS 14 原生风格**（亮色 `macos14` / 暗色 `macos14_dark`）—— 还原 Sonoma 系统级灰底与强调蓝
   - **极简冷漠 Apathy**（亮色 `apathy` / 暗色 `mojave_dark`）—— 经典浅蓝微底高亮与沙漠夜暗色搭档
   - **文文 Ayaya**（亮色 `ayaya` / 暗色 `ayaya_dark`）—— 柔和樱粉紫高对比度二次元现代风
   - **灵梦 Reimu**（亮色 `reimu` / 暗色 `reimu_dark`）—— 纯净白底配绯红文字高亮（无色块极简风）
   - **纯粹的形式 Rime 经典**（亮色 `purity_of_essence` / 暗色 `purity_of_form_custom`）—— 佛振经典黑白灰质感
   - *注*：若读取到用户现有 `squirrel.custom.yaml` 中定义了不在上述列表中的自定义皮肤 ID，自动在画廊显示 **「当前自定义皮肤 (<scheme_id>)」** 卡片，绝不强行覆盖！
   - 支持分别独立指定「浅色系统下使用的皮肤」与「深色系统下使用的皮肤」（默认成对联动，也可手动拆开混搭）。
2. **字体与排版可视化调节（告别 PostScript 字体名查询）**：
   - **字体选择器**：通过 `NSFontManager` / CoreText 扫描系统及 `~/Library/Fonts` 已安装字体，展示中文友好名称：
     - 置顶推荐区：
       - **霞鹜文楷 (`LXGWWenKai-Regular`)**（自动检测系统是否已安装，若已安装显示「已安装 · 推荐」，未安装则置灰并附带开源字体说明；选中时自动拼装回退链 `"LXGWWenKai-Regular, PingFangSC-Regular"`）
       - **苹方-简 (`PingFangSC-Regular`)**
       - **系统默认 (`""` 留空，完美保留 🈶🈚️🉑 等彩色 Emoji 渲染)**
     - 全部系统字体可搜索下拉菜单（自动提取选中字体的准确 PostScript Name，并自动附加 `, PingFangSC-Regular` 中文回退）。
   - **字号滑块 + 步进器**：候选词字号 `font_point`（`12`～`24` pt，步长 `0.5` 或 `1`）、序号字号 `label_font_point`（`8`～`18` pt）、注解字号 `comment_font_point`（`10`～`18` pt）。
   - **排列与圆角**：
     - 候选排列方向：**横排单行 (`linear`)** vs **竖排列表 (`stacked`)**
     - 拼音显示方式：**单行内嵌到光标处 (`inline_preedit: true`)** vs **候选框内双行显示 (`inline_preedit: false`)**
     - 外框圆角 `corner_radius`（`0`～`16` pt）与高亮候选块圆角 `hilited_corner_radius`（`0`～`16` pt）
     - 毛玻璃磨砂背景 `translucency` 开关
3. **高级微调色板（可选展开 DisclosureGroup）**：
   - 提供原生 SwiftUI `ColorPicker`（支持透明度）微调当前激活皮肤的 5 个核心颜色：窗口背景色 `back_color`、第一候选高亮底色 `hilited_candidate_back_color`、第一候选文字色 `hilited_candidate_text_color`、普通候选文字色 `candidate_text_color`、序号颜色 `label_color`，底层自动完成 SwiftUI `Color` ↔ Rime `0x(AA)BBGGRR` 双向无损转换。

#### 模块三：打字习惯与模糊音 (Typing Habits & Fuzzy Pinyin) — 图标 `keyboard`
所有技术术语全部转化为直观的大白话与真实例句：

1. **基础候选与窗口习惯**：
   - **每页候选词数量 (`menu/page_size`)**：分段按钮 `4` `5` `6` `7` `8` `9`（标注：`5` 紧凑经典，`7` 减少翻页，`9` 单页满载），修改时顶部预览栏同步增减候选词！
   - **候选窗口宽度策略 (`style/memorize_size`)**：
     - **跟随候选词长短自然伸缩**（`memorize_size: false`，推荐横排皮肤使用，框体紧凑不留大块空白）
     - **贴边时记忆窗口尺寸减少跳动**（`memorize_size: true`，适合屏幕边缘打字减少视觉闪烁）
   - **左 Shift 键中英切换行为 (`ascii_composer/switch_key/Shift_L`)**：
     - `commit_code`：打字中途按左 Shift，直接上屏已输入的英文字母并切换为英文模式（雾凇默认）
     - `commit_text`：打字中途按左 Shift，上屏第一候选汉字并切换为英文模式
     - `inline_ascii`：临时输入一段英文，按回车上屏后自动回到中文模式
     - `clear`：清空未上屏拼音并切换为英文模式
     - `noop`：禁用左 Shift 切换中英（仅用 Caps Lock 或系统快捷键，防误触）
   - **翻页按键扩展**：默认启用 `- / =` 翻页；提供独立开关 **「同时启用逗号 `,` / 句号 `.` 翻页」**。
2. **模糊音开关（声母 5 组 + 韵母 3 组，双向成对启用）**：
   - **声母模糊音**：
     - `zh ↔ z`：平翘舌不分（例：输入 `zong` 也能打出「中」，输入 `zhong` 也能打出「总」）
     - `ch ↔ c`：平翘舌不分（例：输入 `ceng` 也能打出「成」，输入 `cheng` 也能打出「层」）
     - `sh ↔ s`：平翘舌不分（例：输入 `si` 也能打出「是」，输入 `shi` 也能打出「四」）
     - `n ↔ l`：鼻边音不分（例：输入 `nai` 也能打出「来」，输入 `lai` 也能打出「奶」）
     - `f ↔ h`：唇齿/舌根音不分（例：输入 `fu` 也能打出「湖」，输入 `hu` 也能打出「福」）
   - **韵母模糊音（前后鼻音）**：
     - `an ↔ ang`（例：输入 `ban` 也能打出「帮」，输入 `bang` 也能打出「班」）
     - `en ↔ eng`（例：输入 `fen` 也能打出「风」，输入 `feng` 也能打出「分」）
     - `in ↔ ing`（例：输入 `xin` 也能打出「星」，输入 `xing` 也能打出「心」）
3. **常见拼写手滑纠错（Typo Auto-Correction）**：
   - 清晰区分「雾凇默认已内置」与「进阶扩展纠错」，所有开关真实读写 `rime_ice.custom.yaml`：
     - **基础高频手滑纠错（雾凇默认开启）**：
       - `hoa → hao`（`-ao` 误打成 `-oa`，如输入 `hoa` 自动出「好」）
       - `dagn / dnag → dang`（`-ang / -eng / -ing / -ong` 末尾字母顺序打反，如 `dagn` 自动出「当」、`xign` 出「行」）
       - `shiu → shui` / `jei → jie`（`-ui/-iu`、`-ei/-ie`、`-uan/-aun` 顺序颠倒）
     - **进阶容错纠错（默认关闭，开启后在简拼混输时偶有重码，按需独立勾选）**：
       - `tain → tian`（`-ian` 误打成 `-ain`，如输入 `tain` 自动出「天」）
       - `dna → dan`（`-an` 误打成 `-na`，如输入 `dna` 自动出「但」）
       - `rne → ren` & `qni → qin`（`-en / -in` 误打成 `-ne / -ni`，如输入 `rne` 出「人」）
       - `qai → qia` & `qnu → qun`（`-ia / -un` 误打成 `-ai / -nu`，如输入 `qai` 出「恰」）

#### 模块四：应用自动英文 (Per-App Auto-English) — 图标 `app.badge.checkmark`
> [!NOTE]
> **真实环境关键发现**：鼠须管内置包 `/Library/Input Methods/Squirrel.app/Contents/SharedSupport/squirrel.yaml` 原本预设了 Terminal / VSCode / Xcode 默认英文，但用户安装雾凇拼音（`rime-ice`）或第三方皮肤包后，用户目录 `~/Library/Rime/squirrel.yaml` 中的高版本号 `config_version: '2026-01-31'` 及空的 `app_options:` 会**覆盖清空**内置的 `app_options`，导致开发者切到终端和 IDE 时总是中文状态！SquirrelMate 通过写入 `squirrel.custom.yaml` 彻底解决这一痛点。

1. **本机应用自动扫描列表**：
   - 自动扫描 `/Applications`、`~/Applications`、`/System/Applications/Utilities`（含系统 `Terminal.app`）下的 `.app` 包，解析真实应用图标（`NSWorkspace.shared.icon(forFile:)`）、本地化应用显示名与 `CFBundleIdentifier`。
   - 将常见开发者工具智能置顶分组（若本机已安装）：
     - `Terminal` (`com.apple.Terminal`)、`iTerm2` (`com.googlecode.iterm2`)、`Warp` (`dev.warp.Warp-Stable`)、`Ghostty` (`com.mitchellh.ghostty`)、`Alacritty` (`org.alacritty`)、`Kitty` (`net.kovidgoyal.kitty`)
     - `Antigravity` (`com.google.antigravity`)、`Cursor` (`com.todesktop.230313mzl4w4u92`)、`Visual Studio Code` (`com.microsoft.VSCode`)、`Xcode` (`com.apple.dt.Xcode`)、`Zed` (`dev.zed.Zed`)、JetBrains 系列 (`com.jetbrains.*`)
     - 效率启动器：`Spotlight` (`com.apple.Spotlight`)、`Raycast` (`com.raycast.macos`)、`Alfred` (`com.alfredapp.Alfred`)
2. **快捷操作**：
   - **「一键勾选已安装的开发与终端工具」** 按钮：秒级勾选本机检测到的所有终端与代码编辑器。
   - **实时搜索过滤框**：支持按应用名或 Bundle ID 搜索。
   - **「选择其他应用... / 手动输入 Bundle ID」**：支持添加任意非标准目录 `.app`（如 Homebrew Cask / Nix / Setapp 目录应用），以及展示 `squirrel.custom.yaml` 中已配置但当前未扫描到的 Bundle ID 条目。
   - 终端类应用提供可选附属小开关：**「禁用行内预编辑 (`no_inline: true`)」**（解决部分传统终端或 Vim 光标错位问题，默认不强开，仅按需勾选）。

#### 模块五：备份、补丁预览与沙盒 (Backups, YAML Diff & Sandbox) — 图标 `clock.arrow.circlepath`
1. **待写入 YAML 补丁透明预览 & Diff 对比**：
   - 顶部切换标签：`default.custom.yaml` | `squirrel.custom.yaml` | `<active_schema>.custom.yaml`（如 `rime_ice.custom.yaml`）。
   - 支持 **「生成文件预览」** 与 **「与磁盘现有文件 Diff 对比（绿增红删）」** 两种视图，并提供「复制 YAML 内容」按钮。让进阶用户对 SquirrelMate 写入的每一行配置拥有 100% 掌控感与信任感。
2. **时光机备份中心 (Snapshot Manager)**：
   - 展示 `~/Library/Application Support/SquirrelMate/Backups/` 下所有备份快照列表（时间戳、触发原因标签、文件大小、包含文件概览）。
   - 支持 **「立即创建手动备份」**、**「一键恢复此备份」**（恢复前自动为当前状态再建一个防悔快照！）、**「在 Finder 中打开备份目录」** 与删除旧快照。
3. **目标目录与安全沙盒模式 (Target Directory & Sandbox Mode)**：
   - 默认目标目录为 `~/Library/Rime`。
   - 支持两种沙盒覆盖机制（优先级：环境变量 `SQUIRREL_MATE_RIME_DIR` > 应用内沙盒路径设置 > 默认 `~/Library/Rime`）：
     1. **CLI / 自动化测试环境变量**：启动时若检测到 `SQUIRREL_MATE_RIME_DIR=/path/to/sandbox`，自动锁定操作该沙盒目录。
     2. **界面一键开启沙盒实验模式**：提供 **「从当前配置克隆测试沙盒」** / **「选择自定义沙盒目录」** 按钮与 **「切回正式目录 (`~/Library/Rime`)」** 按钮。
   - **沙盒安全铁律**：当目标目录不是正式 `~/Library/Rime` 时，窗口底部显示醒目的 `🧪 沙盒隔离模式` 徽标，点击保存时**仅写入沙盒目录文件，绝不调用 `/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel --reload`**！

---

## 3. 精确技术数据与 YAML 补丁契约 (Exact Technical Data & YAML Patch Contracts)

> [!CAUTION]
> **Rime `*.custom.yaml` 铁律（工程师必读）**：
> 在 Rime 的 `patch:` 节点下，**严禁直接写嵌套顶层字典**（例如写 `style: { color_scheme: wechat }` 会将 `squirrel.yaml` 中整个 `style` 字典彻底替换清空，导致所有未列出的默认属性丢失！）。
> **必须统一使用斜杠路径键（Slash-Path Keys）** 修改叶子属性或特定命名子节点，例如 `style/color_scheme: wechat`、`menu/page_size: 7`、`preset_color_schemes/wechat: { ... }`、`app_options/com.microsoft.VSCode/ascii_mode: true`。

### 3.1 目标文件路径清单
设目标 Rime 目录为 `$RIME_DIR`（正式环境为 `/Users/<username>/Library/Rime`，沙盒环境为 `$SQUIRREL_MATE_RIME_DIR`）：

| 文件路径 | 读写权限 | 职责说明 |
| :--- | :--- | :--- |
| `$RIME_DIR/default.yaml` | **只读** | 读取基础方案列表、默认 `menu/page_size`、`ascii_composer` 等基准值 |
| `$RIME_DIR/default.custom.yaml` | **读写（无损合并）** | 写入 `schema_list`、`menu/page_size`、`ascii_composer/switch_key/Shift_L`、翻页键补丁 |
| `$RIME_DIR/squirrel.yaml` | **只读** | 读取已有内置皮肤、字体与基础 `style` 默认值 |
| `$RIME_DIR/squirrel.custom.yaml` | **读写（无损合并）** | 写入 `style/*`、`preset_color_schemes/<id>`、`app_options/<bundle_id>/*` |
| `$RIME_DIR/rime_ice.schema.yaml` | **只读** | 检测雾凇拼音是否已安装、读取版本号与内置默认 `speller/algebra` 规则 |
| `$RIME_DIR/<schema>.custom.yaml` | **读写（无损合并）** | 主方案补丁（全拼为 `rime_ice.custom.yaml`，双拼为对应 `double_pinyin_*.custom.yaml`）：写入万象 `grammar` 块及全拼模糊音/纠错 `speller/algebra` |
| `$RIME_DIR/melt_eng.custom.yaml` | **按需读写** | 仅当主方案切换为雾凇双拼且开启双拼派生同步时写入英文派生规则 |
| `$RIME_DIR/radical_pinyin.custom.yaml` | **按需读写** | 仅当主方案切换为雾凇双拼且开启双拼派生同步时写入部件拆字双拼规则 |
| `$RIME_DIR/installation.yaml` | **严格保护（只读/迁移保留）** | 记录 `installation_id` 与同步元数据，安装雾凇时必须原样保留 |
| `$RIME_DIR/*.userdb/` & `user.yaml` | **严格保护（迁移保留）** | 用户长期积累的个人词频与自造词数据库，安装/更新词库时严禁删除 |

---

### 3.2 Rime ABGR 十六进制颜色编码与解码规范

鼠须管所有颜色值均采用 **`0xBBGGRR`（24 位不透明）** 或 **`0xAABBGGRR`（32 位含 Alpha 通道）** 的反序 BGR 十六进制字面量（YAML 中不加引号，如 `0x7BAE4F`、`0xD8000000`）。

#### 3.2.1 精确解析规则（YAML Scalar String → RGBA）
> [!IMPORTANT]
> **零值陷阱警告**：在 YAML 中，`0x000000`（纯黑，100% 不透明）与 `0x00000000`（完全透明）若直接按整数解析均为 `0`！因此**必须先提取原始十六进制字符串字面量**（剥离 `0x` / `0X` 前缀后检查十六进制字符长度 `len`）再做位运算：

1. 剥离前缀 `0x` 或 `0X`，保留十六进制数字串 `hexStr`（长度 `len = hexStr.count`），解析为 `UInt64` 数值 `v`：
   - **当 `len <= 6` 时**（例如 `0x000000`、`0xFFFFFF`、`0x7BAE4F`）：
     - `A = 255`（即 `alpha = 1.0`，完全不透明）
     - `B = (v >> 16) & 0xFF`
     - `G = (v >> 8)  & 0xFF`
     - `R =  v         & 0xFF`
   - **当 `len == 7` 或 `len == 8` 时**（例如 `0xD8000000`、`0x00000000`、`0xEEECEEEE`、`0x3F000000`）：
     - `A = (v >> 24) & 0xFF`（即 `alpha = Double(A) / 255.0`）
     - `B = (v >> 16) & 0xFF`
     - `G = (v >> 8)  & 0xFF`
     - `R =  v         & 0xFF`
2. **色彩空间映射**：若当前皮肤指定 `color_space: display_p3`，使用 `Color(.displayP3, red: R/255, green: G/255, blue: B/255, opacity: A/255)`；若为 `srgb` 或未指定，使用 `.sRGB`。

#### 3.2.2 精确序列化规则（RGBA → YAML Scalar）
- 当 `A == 255`（不透明）时：输出 6 位大写十六进制无引号字面量 `String(format: "0x%02X%02X%02X", B, G, R)`（例如纯黑必须输出 `0x000000`）。
- 当 `A < 255`（半透明或全透明）时：输出 8 位大写十六进制无引号字面量 `String(format: "0x%02X%02X%02X%02X", A, B, G, R)`（例如全透明必须输出 `0x00000000`）。

#### 3.2.3 单元测试强制校验向量表（来自真实鼠须管皮肤）
| Rime YAML 字面量 | 真实语义 | 期望解码 `(R, G, B, A)` | 对应常规 CSS `#RRGGBB` |
| :--- | :--- | :--- | :--- |
| `0x7BAE4F` | 微信亮色选中绿底 | `(79, 174, 123, 255)` | `#4FAE7B` |
| `0x74A54B` | 微信暗色选中绿底 | `(75, 165, 116, 255)` | `#4BA574` |
| `0xD05925` | macOS 14 亮色选中蓝底 | `(37, 89, 208, 255)` | `#2559D0` |
| `0xEE6E00` | Apathy 选中蓝字 | `(0, 110, 238, 255)` | `#006EEE` |
| `0xFFF0E4` | Apathy 选中浅蓝底 | `(228, 240, 255, 255)` | `#E4F0FF` |
| `0x7A40EC` | Ayaya 选中樱粉字 | `(236, 64, 122, 255)` | `#EC407A` |
| `0xD8000000` | 84.7% 不透明黑字 | `(0, 0, 0, 216)` | `rgba(0, 0, 0, 0.847)` |
| `0x000000` | 100% 不透明纯黑 | `(0, 0, 0, 255)` | `#000000` |
| `0x00000000` | 0% 全透明背景 | `(0, 0, 0, 0)` | `rgba(0, 0, 0, 0.0)` |

---

### 3.3 各配置文件的精确 YAML `patch:` 结构契约

#### 契约 A：`default.custom.yaml`（输入方案优先级、候选词数量、按键习惯）
```yaml
patch:
  # 1. 启用方案列表（第一项即为默认主方案，彻底解决误入双拼问题）
  schema_list:
    - schema: rime_ice               # 示例：全拼主方案（若选小鹤双拼则为 double_pinyin_flypy）
    # 用户勾选的其他副方案依次排列在后，例如：
    # - schema: double_pinyin_flypy

  # 2. 每页候选词个数 (取值范围 4..9)
  menu/page_size: 7

  # 3. 左 Shift 中英切换行为 (commit_code | commit_text | inline_ascii | clear | noop)
  ascii_composer/switch_key/Shift_L: commit_code
```
- **逗号/句号翻页可选开关**：当用户开启「逗号/句号翻页」时，在 `default.custom.yaml` 中通过 `key_binder/bindings/+:` 追加：
  ```yaml
  patch:
    key_binder/bindings/+:
      - { when: has_menu, accept: comma, send: Page_Up }
      - { when: has_menu, accept: period, send: Page_Down }
  ```
  关闭该开关时移除上述两条追加项（保留用户自己在 `key_binder/bindings/+` 中写的其他快捷键）。
- **雾凇双拼联动补丁**（当主方案为 `double_pinyin*` 且勾选「同步适配英文与拆字双拼」时）：
  - 写入 `melt_eng.custom.yaml`：
    ```yaml
    patch:
      speller/algebra:
        __include: melt_eng.schema.yaml:/algebra_<selected_double_pinyin_schema>
    ```
  - 写入 `radical_pinyin.custom.yaml`：
    ```yaml
    patch:
      speller/algebra:
        __include: radical_pinyin.schema.yaml:/algebra_<selected_double_pinyin_schema>
    ```
    *（注：`rime-ice` 中对应的节点名精确为：`algebra_double_pinyin`、`algebra_double_pinyin_flypy`、`algebra_double_pinyin_mspy`、`algebra_double_pinyin_sogou`、`algebra_double_pinyin_abc`、`algebra_double_pinyin_ziguang`、`algebra_double_pinyin_jiajia`；切回全拼 `rime_ice` 时对应使用 `algebra_rime_ice` 或移除这两个补丁键。）*

---

#### 契约 B：`rime_ice.custom.yaml`（万象离线语法模型 + 模糊音与纠错拼写运算）

##### B.1 万象语法模型补丁块（当 `$RIME_DIR/wanxiang-lts-zh-hans.gram` 存在且开关开启时写入 `<active_schema>.custom.yaml`）
```yaml
patch:
  grammar:
    language: wanxiang-lts-zh-hans
    collocation_max_length: 5
    collocation_min_length: 2
    collocation_penalty: -12
    non_collocation_penalty: -12
    weak_collocation_penalty: -24
    rear_penalty: -18
  translator/contextual_suggestions: true
  translator/max_homophones: 7
  translator/max_homographs: 7
```
*（无损兼容细节：若读取已有 `<active_schema>.custom.yaml` 时发现用户已经配置了 `grammar/language: wanxiang-lts-zh-hans` 且自定义了微调惩罚值，除非用户点击重置语法参数，否则保留用户已有的数值；若用户关闭语法模型开关，则从 `patch:` 中移除 `grammar` 与上述三个 `translator/*` 键。）*

##### B.2 模糊音与手滑纠错 `speller/algebra` 补丁策略
> [!IMPORTANT]
> **为什么优先使用 `speller/algebra/+:`？**
> 雾凇拼音 `rime_ice.schema.yaml` 的 `speller/algebra` 包含超级简拼（`abbrev`）、`v/u` 转换及内置安全纠错。由于 Rime 的 `abbrev` 运算是在音节映射表中**新增**简拼条目而不会销毁原始全拼音节，通过 `speller/algebra/+:` 追加 `derive/...` 派生规则，既能让模糊音和扩展纠错 100% 生效（若开启声母模糊音，末尾再补一条 `- abbrev/^([a-z]).+$/$1/` 即可让模糊声母也支持简拼），又**不会写死覆盖 `rime_ice.schema.yaml` 未来更新的规则**！
> 仅当用户主动**关闭**了雾凇默认已内置开启的基础手滑纠错组（`hoa->hao`、`dagn->dang` 等）时，SquirrelMate 才从 `$RIME_DIR/rime_ice.schema.yaml` 读取基准 `speller/algebra` 列表，剔除对应内置纠错规则后合并用户勾选的规则写入 `speller/algebra:`。

各模糊音与扩展纠错开关对应的精确正则派生规则表：

| 类别 | UI 开关名称 | 写入 `speller/algebra/+` 的精确 Rime 规则列表 |
| :--- | :--- | :--- |
| **声母模糊** | `zh ↔ z` | `- derive/^zh/z/`<br/>`- derive/^z([^h])/zh$1/` |
| **声母模糊** | `ch ↔ c` | `- derive/^ch/c/`<br/>`- derive/^c([^h])/ch$1/` |
| **声母模糊** | `sh ↔ s` | `- derive/^sh/s/`<br/>`- derive/^s([^h])/sh$1/` |
| **声母模糊** | `n ↔ l` | `- derive/^n/l/`<br/>`- derive/^l/n/` |
| **声母模糊** | `f ↔ h` | `- derive/^f/h/`<br/>`- derive/^h/f/` |
| *（声母简拼补齐）* | *任意声母模糊开启时自动附加* | `- abbrev/^([a-z]).+$/$1/` |
| **韵母模糊** | `an ↔ ang` | `- derive/ang$/an/`<br/>`- derive/an$/ang/` |
| **韵母模糊** | `en ↔ eng` | `- derive/eng$/en/`<br/>`- derive/en$/eng/` |
| **韵母模糊** | `in ↔ ing` | `- derive/ing$/in/`<br/>`- derive/in$/ing/` |
| **扩展纠错** | `tain → tian` (`-ian` 误打 `-ain`) | `- derive/([qtpdjlxbnm])ian$/$1ain/` |
| **扩展纠错** | `dna → dan` (`-an` 误打 `-na`) | `- derive/([wrtypsdfghklzcbnm])an$/$1na/` |
| **扩展纠错** | `rne → ren` / `qni → qin` | `- derive/([wrpsdfghklzcbnm])en$/$1ne/`<br/>`- derive/([qypjlxbnm])in$/$1ni/` |
| **扩展纠错** | `qai → qia` / `qnu → qun` | `- derive/([qjx])ia$/$1ai/`<br/>`- derive/([qrtysdghjklzxc])un$/$1nu/` |

---

#### 契约 C：`squirrel.custom.yaml`（外观皮肤、字体字号、窗口吸附、应用自动英文）

> [!WARNING]
> **鼠须管皮肤优先级陷阱（必须双写同步）**：
> 在鼠须管中，**`preset_color_schemes/<scheme_id>` 内部的属性优先级高于全局 `style/*`**！
> 例如 `preset_color_schemes/wechat` 内置定义了 `font_face`、`font_point`、`candidate_list_layout`、`corner_radius`。如果用户在 UI 中把字号改成 `18` 或切换为竖排 `stacked`，只写 `style/font_point: 18` 和 `style/candidate_list_layout: stacked` 会被具体皮肤里的同名字段覆盖而失效！
> **强制实现规范**：当用户在 UI 修改字体（`font_face`）、字号（`font_point` / `label_font_point` / `comment_font_point`）、横竖排（`candidate_list_layout`）、内嵌编码（`inline_preedit`）、圆角（`corner_radius` / `hilited_corner_radius`）时，**必须同时更新全局 `style/*` 斜杠键以及当前激活的亮/暗皮肤 `preset_color_schemes/<light_id>` 与 `preset_color_schemes/<dark_id>` 字典内的对应字段**，确保实际部署效果与顶部实时预览 100% 分毫不差！

`squirrel.custom.yaml` 标准输出结构示例：
```yaml
patch:
  style/color_scheme: wechat
  style/color_scheme_dark: wechat_dark
  style/translucency: true
  style/memorize_size: false
  style/mutual_exclusive: true
  style/show_paging: false
  style/candidate_list_layout: linear
  style/text_orientation: horizontal
  style/inline_preedit: true
  style/corner_radius: 7
  style/hilited_corner_radius: 7
  style/line_spacing: 5
  style/spacing: 8
  style/shadow_size: 0
  style/surrounding_extra_expansion: 0
  style/font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
  style/font_point: 16

  # 当前选中的亮色与暗色皮肤完整定义（合并用户字体/字号/圆角/布局/自定义颜色覆盖）
  preset_color_schemes/wechat:
    name: "高仿微信输入法"
    author: "Lufs X <i@isteed.cc>"
    font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
    font_point: 16
    label_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
    label_font_point: 12
    comment_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
    comment_font_point: 12
    candidate_format: "[label]\u2005[candidate] [comment]"
    candidate_list_layout: linear
    text_orientation: horizontal
    inline_preedit: true
    corner_radius: 7
    hilited_corner_radius: 7
    border_height: -2
    color_space: display_p3
    back_color: 0xFFFFFF
    border_color: 0xFFFFFF
    candidate_text_color: 0x444444
    comment_text_color: 0x8E8E8E
    label_color: 0x888785
    hilited_candidate_back_color: 0x7BAE4F
    hilited_candidate_text_color: 0xFFFFFF
    hilited_comment_text_color: 0xF0F0F0
    hilited_candidate_label_color: 0xFFFFFF
    text_color: 0xFFFFFF
    hilited_text_color: 0xD8000000

  preset_color_schemes/wechat_dark:
    name: "高仿暗色微信输入法"
    author: "Lufs X <i@isteed.cc>"
    font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
    font_point: 16
    label_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
    label_font_point: 12
    comment_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
    comment_font_point: 12
    candidate_format: "[label]\u2005[candidate] [comment]"
    candidate_list_layout: linear
    text_orientation: horizontal
    inline_preedit: true
    corner_radius: 7
    hilited_corner_radius: 7
    border_height: -2
    color_space: display_p3
    back_color: 0x151515
    border_color: 0x151515
    candidate_text_color: 0xB9B9B9
    comment_text_color: 0x8E8E8E
    label_color: 0x888785
    hilited_candidate_back_color: 0x74A54B
    hilited_candidate_text_color: 0xFFFFFF
    hilited_comment_text_color: 0xF0F0F0
    hilited_candidate_label_color: 0xFFFFFF
    text_color: 0xFFFFFF
    hilited_text_color: 0x777777

  # 按应用自动切英文（斜杠路径写入，绝不破坏 Chrome/Telegram 的 inline: true 等既有项）
  app_options/com.apple.Terminal/ascii_mode: true
  app_options/com.googlecode.iterm2/ascii_mode: true
  app_options/com.microsoft.VSCode/ascii_mode: true
  app_options/com.google.antigravity/ascii_mode: true
  app_options/com.todesktop.230313mzl4w4u92/ascii_mode: true
  app_options/com.apple.dt.Xcode/ascii_mode: true
```

##### 内置 6 套精选亮/暗预设皮肤精确参数基准表
工程师内置在 `ThemePresets.swift` 中的 6 组亮/暗预设参数必须严格使用以下经过真机验证的色值（均采用 Rime ABGR 格式）：

1. **高仿微信输入法 (`wechat` / `wechat_dark`)**：见上方代码块示例（`color_space: display_p3`, `corner_radius: 7`, `hilited_corner_radius: 7`, `border_height: -2`, 亮色选中底 `0x7BAE4F` / 暗色选中底 `0x74A54B`）。
2. **macOS 14 原生 (`macos14` / `macos14_dark`)**：
   - 通用：`color_space: display_p3`, `candidate_format: "[label]\u2004[candidate] [comment]"`, `corner_radius: 7`, `hilited_corner_radius: 6`, `border_width: 2`, `border_height: -2`
   - `macos14`（亮）：`back_color: 0xE7E8EA`, `border_color: 0xE7E8EA`, `candidate_text_color: 0x464647`, `comment_text_color: 0x3F000000`, `label_color: 0x7F7F7F`, `hilited_candidate_back_color: 0xD05925`, `hilited_candidate_text_color: 0xFFFFFF`, `hilited_comment_text_color: 0xDCDCDC`, `hilited_candidate_label_color: 0xFFFFFF`, `text_color: 0x3F000000`, `hilited_text_color: 0xD8000000`
   - `macos14_dark`（暗）：`back_color: 0x555557`, `border_color: 0x0C0C0C`, `candidate_text_color: 0xEEEEEE`, `comment_text_color: 0x80FFFFFF`, `label_color: 0x7C7C7C`, `hilited_candidate_back_color: 0xCA5824`, `hilited_candidate_text_color: 0xFFFFFF`, `hilited_comment_text_color: 0xF0F0F0`, `hilited_candidate_label_color: 0xFFFFFF`, `text_color: 0x3F000000`, `hilited_text_color: 0xD8000000`
3. **极简冷漠 (`apathy` / `mojave_dark`)**：
   - `apathy`（亮）：`color_space: srgb`, `alpha: 0.95`, `corner_radius: 5`, `hilited_corner_radius: 4`, `back_color: 0xFFFFFF`, `candidate_text_color: 0xD8000000`, `comment_text_color: 0x999999`, `label_color: 0xE5555555`, `hilited_candidate_back_color: 0xFFF0E4`, `hilited_candidate_text_color: 0xEE6E00`, `hilited_comment_text_color: 0x999999`, `hilited_candidate_label_color: 0xF4994C`, `text_color: 0x424242`, `hilited_text_color: 0xD8000000`
   - `mojave_dark`（暗）：`color_space: srgb`, `corner_radius: 5`, `hilited_corner_radius: 3`, `border_height: 6`, `border_width: 6`, `back_color: 0x252320`, `border_color: 0x020202`, `candidate_text_color: 0xDEDDDD`, `comment_text_color: 0x888785`, `label_color: 0x888785`, `hilited_candidate_back_color: 0xCB5D00`, `hilited_candidate_text_color: 0xFFFFFF`, `hilited_comment_text_color: 0xDEDDDD`, `hilited_candidate_label_color: 0xFFFFFF`, `text_color: 0xDEDDDD`, `hilited_text_color: 0xDEDDDD`
4. **文文 Ayaya (`ayaya` / `ayaya_dark`)**：
   - 通用：`color_space: display_p3`, `alpha: 0.95`, `corner_radius: 5`, `hilited_corner_radius: 4`, `candidate_format: "[label]\u2005[candidate] [comment]"`
   - `ayaya`（亮）：`back_color: 0xFFFFFF`, `border_color: 0xECE4FC`, `candidate_text_color: 0x121212`, `comment_text_color: 0x8E8E8E`, `label_color: 0x888785`, `hilited_candidate_back_color: 0xECE4FC`, `hilited_candidate_text_color: 0x7A40EC`, `hilited_comment_text_color: 0x8E8E8E`, `hilited_candidate_label_color: 0xB18FF4`, `text_color: 0x8100EB`, `hilited_text_color: 0xD8000000`
   - `ayaya_dark`（暗）：`back_color: 0x161618`, `border_color: 0x2C1E3C`, `candidate_text_color: 0xD2D2D2`, `comment_text_color: 0x8E8E8E`, `label_color: 0x888785`, `hilited_candidate_back_color: 0x2C1E3C`, `hilited_candidate_text_color: 0x9E6BFF`, `hilited_comment_text_color: 0x8E8E8E`, `hilited_candidate_label_color: 0x9E6BFF`, `text_color: 0x8100EB`, `hilited_text_color: 0xFFFFFF`
5. **灵梦 Reimu (`reimu` / `reimu_dark`)**：
   - 通用：`color_space: display_p3`, `alpha: 0.95`, `corner_radius: 7`, `hilited_corner_radius: 6`, `border_height: 1`, `border_width: 1`, `shadow_size: 2`
   - `reimu`（亮）：`back_color: 0xF5FCFD`, `candidate_text_color: 0x282C32`, `comment_text_color: 0x717172`, `label_color: 0x888785`, `hilited_candidate_back_color: 0xF5FCFD`, `hilited_candidate_text_color: 0x4F00E5`, `hilited_comment_text_color: 0x9F9CF2`, `hilited_candidate_label_color: 0x4F00E5`, `text_color: 0x6B54E9`, `hilited_text_color: 0xD8000000`
   - `reimu_dark`（暗）：`back_color: 0x121614`, `border_color: 0x121614`, `candidate_text_color: 0xC0C0C0`, `comment_text_color: 0x717172`, `label_color: 0x717172`, `hilited_candidate_back_color: 0x1E2420`, `hilited_candidate_text_color: 0x6B47FF`, `hilited_comment_text_color: 0x7772AF`, `hilited_candidate_label_color: 0x6B47FF`, `text_color: 0x6B54E9`, `hilited_text_color: 0xFFFFFF`
6. **纯粹的形式 Rime 经典 (`purity_of_essence` / `purity_of_form_custom`)**：
   - `purity_of_essence`（亮）：`color_space: srgb`, `corner_radius: 10`, `hilited_corner_radius: 6`, `back_color: 0xFAFAFA`, `candidate_text_color: 0x000000`, `comment_text_color: 0x808080`, `label_color: 0x888888`, `hilited_candidate_back_color: 0x444444`, `hilited_candidate_text_color: 0xEEEEEE`, `hilited_comment_text_color: 0xBBBBBB`, `hilited_candidate_label_color: 0xCCCCCC`, `text_color: 0x2C2CCC`, `hilited_text_color: 0x000000`
   - `purity_of_form_custom`（暗）：`color_space: srgb`, `corner_radius: 10`, `hilited_corner_radius: 6`, `back_color: 0x545554`, `candidate_text_color: 0xEEEEEE`, `comment_text_color: 0x808080`, `label_color: 0xBBBBBB`, `hilited_candidate_back_color: 0xE3E3E3`, `hilited_candidate_text_color: 0x000000`, `hilited_comment_text_color: 0x808080`, `hilited_candidate_label_color: 0x4C4C4C`, `text_color: 0x808080`, `hilited_text_color: 0xEEEEEE`

---

### 3.4 无损备份、安装与部署流程规范

#### 3.4.1 自动快照备份策略 (`BackupManager`)
- **备份存储根目录**：`~/Library/Application Support/SquirrelMate/Backups/`（当运行于环境变量沙盒测试时支持注入隔离的备份目录，避免污染宿主目录）。
- **备份目录命名**：`<YYYYMMdd-HHmmss>_<tag>/`（内含 `metadata.json` 记录时间、原路径、备份类型、文件数，以及 `files/` 完整副本）。
- **两种备份粒度**：
  1. **轻量配置快照 (`config_patch`)**：每次点击「保存并重新部署」前自动触发，仅备份所有 `*.yaml` 与 `custom_phrase*.txt`（排除 `build/` 和 `364MB` 的 `.gram`，毫秒级完成，最多自动滚动保留最近 30 份轻量快照）。
  2. **全量安全快照 (`full_before_install`)**：在一键安装/更新 `rime-ice` 或一键恢复历史快照前自动触发，完整备份除 `build/` 编译缓存外的所有配置与 `*.userdb/` 用户词频目录（对于 `*.gram` 大文件，采用同卷 APFS 硬链接或跳过并在 `metadata.json` 标记保留，实现秒级无额外 364MB 磁盘浪费！）。

#### 3.4.2 一键安装 `rime-ice` 原子事务流程
```mermaid
sequenceDiagram
    participant UI as SwiftUI Installer View
    participant DL as DownloadService (URLSession)
    participant FS as RimeInstallerService
    participant BK as BackupManager

    UI->>DL: 下载 full.zip (支持镜像/直连/本地导入, 实时进度 & Cancel)
    DL-->>UI: 下载完成至临时目录 /var/folders/.../full.zip
    UI->>FS: 校验 ZIP 结构 (使用 /usr/bin/ditto -x -k 解压至临时 staging 目录)
    FS->>FS: 校验 staging 内包含 rime_ice.schema.yaml & default.yaml
    FS->>BK: 创建 full_before_install 快照
    FS->>FS: 提取需保留资产: installation.yaml, user.yaml, *.userdb/, *.gram, custom_phrase*.txt 及可选 *.custom.yaml
    FS->>FS: 将 staging 文件同步至 $RIME_DIR (剔除旧 build/ 缓存以强制干净重编译)
    FS->>FS: 还原保留的 installation.yaml, *.userdb/, *.gram 与 *.custom.yaml
    FS-->>UI: 刷新配置模型状态，提示可一键重新部署
```

#### 3.4.3 一键部署命令规范 (`SquirrelDeployService`)
- **部署调用方式**：
  - 检查当前 `$RIME_DIR` 是否等于用户真实 `~/Library/Rime`（通过 `URL.standardizedFileURL` 比对）且未开启 Dry-Run 标志。
  - 若为真实目录且 `/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel` 可执行：使用 `Process` 异步调用 `/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel --reload`，界面展示「正在通知鼠须管重新编译部署...」状态并在进程返回 `0` 后显示绿色成功反馈 Toast。
  - **若处于沙盒目录模式（`$RIME_DIR != ~/Library/Rime`）**：仅将 `*.custom.yaml` 写入沙盒目录，**严禁执行 `Squirrel --reload`**，并在界面清晰提示 `✅ 已写入沙盒目录（沙盒隔离模式不触发系统鼠须管重载）`。

---

## 4. V1.0 工程师验收清单 (V1.0 Acceptance Criteria Checklist)

技术工程师在完成开发并交付前，必须逐项通过以下验收标准：

### 4.1 构建、打包与工程规范
- [ ] **原生 Swift 6 / SwiftUI 构建**：项目位于 `/Users/yhz/Desktop/grad_new/squirrel-mate`，使用 Swift Package Manager (`Package.swift`, macOS `14.0+`) 组织，划分清晰的 Core Library target（如 `SquirrelMateCore`，便于 100% 独立跑单元测试）与 App Executable target（`SquirrelMate`）。
- [ ] **零警告编译通过**：`swift build` 与 `swift build -c release` 完整编译通过，无编译错误。
- [ ] **一键生成原生 `.app` 应用包脚本**：提供可执行打包脚本（如 `scripts/build_app.sh`），自动构建 Release 二进制、组装标准 `SquirrelMate.app/Contents/{MacOS,Resources,Info.plist}`（含高分屏矢量/生成的应用图标 `AppIcon.icns`、`LSMinimumSystemVersion`、`NSHighResolutionCapable`），双击 `SquirrelMate.app` 即可作为正规 macOS 窗口应用独立启动并拥有完整菜单栏与键盘焦点。
- [ ] **文档齐全**：提供开源级精美中英双语/中文主叙事 `README.md`，说明功能亮点、构建运行方式、沙盒环境变量 `SQUIRREL_MATE_RIME_DIR` 用法及致谢（Rime / 鼠须管 / 雾凇拼音 `iDvel/rime-ice` / 万象语言模型 `amzxyz/RIME-LMDG` / Lufs X 皮肤）。

### 4.2 功能完整性（零假按钮铁律）
- [ ] **零空壳/假按钮**：侧边栏全部 5 个面板中的每一个开关、滑块、下拉框、搜索框、文件导入面板、备份/恢复按钮、Diff 预览视图全部真实连接到底层状态与文件读写逻辑，无任何 `TODO` 占位按钮。
- [ ] **实时候选栏预览 60fps 联动**：切换 6 套精选皮肤、切换亮/暗预览、修改字体/字号、修改圆角、切换横排(`linear`)/竖排(`stacked`)、切换单行内嵌(`inline_preedit`)、调整每页候选数(`4`～`9`)，顶部预览候选栏均立即发生肉眼可见的准确视觉变化。
- [ ] **真实数据准确回显**：将真实配置（例如拷贝到沙盒目录的现有 `~/Library/Rime` 副本）加载进应用时，能准确识别出当前已安装雾凇拼音、已拥有 `wanxiang-lts-zh-hans.gram`、`menu/page_size: 7`、当前亮暗皮肤 `wechat` / `wechat_dark`、字体 `LXGWWenKai-Regular`、`memorize_size: false` 等真实状态！
- [ ] **无损 YAML 合并**：用户原有的未知自定义键（例如用户在 `squirrel.custom.yaml` 或 `rime_ice.custom.yaml` 手写的额外属性）在经过 SquirrelMate 读取、修改其他选项并保存后，**必须原封不动保留**，绝不丢失。
- [ ] **应用扫描真实可用**：在「应用自动英文」面板中能真实扫描出本机 `/Applications` 和 `/System/Applications/Utilities/Terminal.app`（包括本机已安装的 `Antigravity`、`Cursor`、`Terminal` 等），显示真实应用图标与 Bundle ID，「一键勾选开发工具」与搜索框真实工作。
- [ ] **一键安装与取消能力**：雾凇拼音 ZIP 与万象 `.gram` 安装器同时支持网络下载（含镜像源切换、实时进度、随时取消）和本地 `.zip` / `.gram` 文件离线导入，并在沙盒目录中验证保留 `installation.yaml` 与 `*.userdb`。

### 4.3 自动化单元测试与宿主安全红线
- [ ] **`swift test` 100% 通过**：包含不少于 20 个高价值单元测试用例，至少覆盖：
  1. **ABGR 颜色编解码测试**：覆盖 `0x7BAE4F`（微信绿）、`0xD05925`（macOS 蓝）、`0xD8000000`（半透明黑），以及**关键边界 `0x000000`（不透明纯黑）vs `0x00000000`（全透明）** 的区分与往返序列化。
  2. **`default.custom.yaml` 读写与无损合并测试**：主方案排序（全拼 vs 小鹤双拼）、`menu/page_size` 更新、逗号句号翻页开关及未知自定义字段保留。
  3. **`squirrel.custom.yaml` 双写同步与 `app_options` 测试**：验证修改字体/字号/圆角/横竖排时，同时更新 `style/*` 与 `preset_color_schemes/<active_id>`，且斜杠键写入不破坏既有 `style` 兄弟节点；验证 `app_options/<bundle_id>/ascii_mode` 增删改。
  4. **`rime_ice.custom.yaml` 语法模型与模糊音/纠错测试**：验证万象 `grammar` 块开关，以及 `zh/z`、`an/ang`、`tain->tian` 等 `speller/algebra/+` 规则的幂等增删（多次保存绝不重复追加相同规则！）。
  5. **备份快照与一键安装保留策略测试**：在临时沙盒目录模拟 `full.zip` 安装，验证 `installation.yaml` 和模拟 `rime_ice.userdb/` 100% 完好保留，且备份快照可一键完整恢复。
- [ ] **宿主环境零污染铁律验证**：开发与测试全程**严禁修改、覆盖或删除宿主真实的 `/Users/yhz/Library/Rime` 与 `/Users/yhz/Library/Rime.backup_lufs` 下的任何文件，严禁在开发测试期间调用 `Squirrel --reload`**（所有端到端验证统一通过临时沙盒目录或 `SQUIRREL_MATE_RIME_DIR` 完成）。
