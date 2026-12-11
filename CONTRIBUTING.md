# 参与贡献 (Contributing to SquirrelMate)

欢迎任何形式的贡献！无论是反馈 Bug、提出小白体验建议、分享好看的鼠须管皮肤配色，还是直接提交 Pull Request。

## 本地开发环境要求

- macOS 14.0 (Sonoma) 或更高版本
- Swift 6 工具链（Xcode 或 Apple Command Line Tools）

## 快速开始

```bash
# 1. 克隆仓库
git clone https://github.com/zy150/squirrel-mate.git
cd squirrel-mate

# 2. 运行全部单元测试（全程在临时目录运行，绝不修改本机 ~/Library/Rime）
./scripts/run_tests.sh

# 3. 编译并打包 .app（加 --dmg 可同时打安装包）
./scripts/build_app.sh --dmg

# 4. 使用沙盒隔离环境变量安全启动调试（推荐，绝不触碰真实输入法配置）
SQUIRREL_MATE_RIME_DIR=/tmp/squirrel-mate-dev open dist/SquirrelMate.app
```

## 安全开发铁律

1. **绝不破坏用户原有 Rime 配置**：任何写入操作必须遵循 Rime `*.custom.yaml` 的斜杠路径补丁规范（如 `style/color_scheme`、`app_options/<bundle_id>/ascii_mode`），并保留未管理的自定义字段。
2. **测试必须隔离**：所有新增单元测试只能在 `FileManager.default.temporaryDirectory` 下执行，禁止读写 `~/Library/Rime` 或调用 `Squirrel --reload`。
3. **提交 PR 前请确保** `./scripts/run_tests.sh` 全部通过且 `swift build -c release` 零报错。
