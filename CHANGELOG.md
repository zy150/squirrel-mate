# Changelog

All notable changes to **SquirrelMate（鼠须管伴侣）** will be documented in this file.

## [1.0.0] - 2026-12-11

### Added
- **Zero-YAML Native macOS Configurator**: Built with pure Swift 6 + SwiftUI (macOS 14+, zero external SPM dependencies).
- **Quick Start & Dictionary Manager**:
  - Automatic detection of Squirrel engine, installed dictionary flavor (雾凇拼音 / 白霜拼音 / Lufs / Custom), and offline Wanxiang grammar model.
  - One-click install/update/uninstall for dictionaries (`rime-ice`, `rime-frost`, custom ZIP URL or local `.zip`) and Wanxiang offline grammar model (`wanxiang-lts-zh-hans.gram`), preserving `installation.yaml`, `user.yaml`, `*.userdb`, and custom patches.
  - Visual custom phrase editor (`custom_phrase.txt`), interactive "Typing Tips" card with shuffle, and one-click shortcut to macOS Keyboard Input Sources settings.
- **WYSIWYG Appearance & Community Skins**:
  - Live 60fps candidate bar preview supporting Light/Dark modes, horizontal/vertical layout, corner radius, font size, and macOS installed fonts (including LXGW WenKai / PingFang / native color Emoji).
  - 6 curated Light/Dark theme pairs plus one-click community skin YAML paste-import and share-export.
- **Typing Habits & Per-App Auto-English**:
  - Candidate count (4–9), dynamic width (`memorize_size`), comma/period paging, 8 bidirectional fuzzy pinyin groups, and typo corrections with plain-Chinese examples.
  - Virtualized installed app scanner with real app icons and one-click developer tool presets (Terminal, iTerm2, VS Code, Cursor, Antigravity, Xcode, etc.).
- **Backups, Profiles, iCloud Sync & Sandbox**:
  - Save and switch multiple personal preference profiles; one-click factory reset with automatic safety snapshot.
  - Optional iCloud Drive sync for backups and profiles, optional auto-deploy toggle, quit confirmation for unsaved changes, and isolated Sandbox testing mode (fresh empty or cloned) with auto-cleanup on quit.
- **Packaging & CI**:
  - Automated `.app` + `.dmg` builder script (`scripts/build_app.sh --dmg`), 30 automated unit tests (`scripts/run_tests.sh`), and GitHub Actions release workflow.
