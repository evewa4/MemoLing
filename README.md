# 记译 MemoLing

> 本项目由 AI 辅助编写完成

一款 Windows 桌面语言学习工具，采用 **Fluent 2** 设计语言，结合 Flutter 前端和 Rust 后端，帮助用户通过翻译练习和智能评分提高语言能力。

## 功能特性

- **翻译练习** — 输入原文和自己的翻译，获取 AI 参考翻译
- **智能评分** — 基于 AI 和 BLEU 的翻译评分系统
- **多引擎支持** — DeepSeek、通义千问、OpenAI 及自定义接口
- **难度模式** — 简单（单词悬停释义）/ 普通（语法分析）/ 困难（无辅助）/ 自定义
- **语法分析** — 词法和语法角色标注，多义项显示
- **智能缓存** — 本地词库随使用自动扩充，离线也能查已缓存词汇
- **被动补救** — 遇到 unknown 词汇时自动带上下文重新查询，顺便预热同句未缓存词
- **Fluent 2 UI** — Windows 原生设计语言，Acrylic 毛玻璃效果
- **深色模式** — 亮/暗主题切换，圆形扩散动画
- **可调布局** — 拖拽调整面板大小
- **毛玻璃效果** — 可开关，模糊强度和着色浓度可调

## 技术栈

| 层 | 技术 |
|---|---|
| 前端 | Flutter + fluent_ui + flutter_acrylic + window_manager |
| 后端 | Rust + Axum |
| AI | DeepSeek / 通义千问 / OpenAI / 自定义 |

## 项目结构

```
language_learning_tool/
├── backend_rust/              # Rust 后端
│   ├── src/main.rs            # API 服务（翻译/评分/释义/语法分析）
│   └── Cargo.toml
├── frontend_flutter/
│   └── my_desktop_app/        # Flutter 前端
│       ├── lib/
│       │   ├── main.dart      # FluentApp 入口
│       │   ├── models/        # 数据模型（Gloss, Syntax）
│       │   ├── providers/     # 状态管理（AppProvider）
│       │   ├── services/      # API 服务 + RemediateQueue
│       │   ├── pages/         # 页面（HomePage）
│       │   └── widgets/       # 组件（FrostedPanel, CustomTitleBar 等）
│       └── pubspec.yaml
├── docs/                      # 设计文档
└── release/                   # 发布产物（不入库）
```

## 快速开始

### 前置要求

- Rust 1.70+
- Flutter 3.10+（启用 Windows 桌面支持）

### 后端启动

```bash
cd backend_rust
cargo run
```

后端将在 `http://localhost:3000` 启动

### 前端启动

```bash
cd frontend_flutter/my_desktop_app
flutter pub get
flutter run -d windows
```

## API 端点

| 端点 | 说明 |
|---|---|
| `POST /translate` | 获取翻译 |
| `POST /score` | 翻译评分 |
| `POST /gloss` | 单词释义 |
| `POST /gloss/remediate` | 带上下文的单词释义（补救查询） |
| `POST /parse_syntax` | 语法分析 |

## 致谢 / Acknowledgements

本项目使用以下开源项目：

- [Flutter](https://github.com/flutter/flutter) — BSD-3-Clause
- [fluent_ui](https://github.com/bdlukaa/fluent_ui) — MIT
- [flutter_acrylic](https://github.com/aloisdeniel/flutter_acrylic) — MIT
- [window_manager](https://github.com/leanflutter/window_manager) — MIT
- [provider](https://github.com/rrousselGit/provider) — MIT
- [shared_preferences](https://github.com/flutter/packages) — BSD-3-Clause
- [Rust](https://github.com/rust-lang/rust) — MIT / Apache-2.0
- [Axum](https://github.com/tokio-rs/axum) — MIT
- [Tokio](https://github.com/tokio-rs/tokio) — MIT
- [reqwest](https://github.com/seanmonstar/reqwest) — MIT / Apache-2.0
- [serde](https://github.com/serde-rs/serde) — MIT / Apache-2.0

## 许可证

本项目基于 MIT 协议开源，详见 [LICENSE](./LICENSE)
