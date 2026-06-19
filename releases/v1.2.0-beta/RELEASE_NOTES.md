# 记译 MemoLing v1.2.0-beta

> **发布类型**：公开测试版（Public Beta）
> **发布日期**：2026-06-19
> **构建平台**：Windows x64
> **前端版本**：`1.2.0-beta+1`（Flutter 3.44.1 / Dart 3.12.1）
> **后端版本**：`0.2.0-beta.1`（Rust / Axum 0.7）
> **风险等级**：中（功能新增+多项缺陷修复，建议生产环境用户观望）
> **升级建议**：可立即升级，无需修改任何用户配置；旧词本 `data/dictionary/user_words.json` 需在升级前手动备份（本次发版流程因重建会清空 release 目录，详见文末"已知问题"）

---

## 一、版本变更摘要

按 [语义化版本 2.0.0](https://semver.org/) 规则，从上一正式版 `v1.1.0` 升至 `v1.2.0-beta`：

- **次版本号 +1**：`v1.1.0 → v1.2.0-beta`
  - 新增多项面向用户的功能（向后兼容）
  - 修复多个阻塞级与体验级缺陷
- **预发布标识 `-beta`**：标记为功能完整但仍需真实场景验证的测试版，不建议部署至关键生产环境
- **修订号保持 0**：本轮没有仅修 bug 的独立 hotfix

---

## 二、新增功能

### 1. 单词本（Vocabulary）全面重构

| 子项 | 说明 |
|---|---|
| 5 列自适应网格布局 | 卡片宽度按窗口尺寸自动调整，统一卡片高宽比（`childAspectRatio: 1.1`） |
| 分类系统 | 自动识别单词类别：核心词 / 常用词 / 短语动词 / 习语 / 用户生词 |
| 词性彩色徽章 | 卡片正面以不同颜色区分 `n.` / `v.` / `adj.` / `adv.` / `phr.` 等 |
| 例句中英对照 | 卡片同时显示英文例句与中文翻译（来自 `example_translation` 字段） |
| 短语分类图标 | 短语动词、习语、动词短语等显示专属图标 |
| 熟练度指示器 | 5 档色阶标记掌握程度（新词 → 已掌握） |
| 收藏切换 | 点击心形图标即可添加/移除收藏 |
| 词频 & 语域标签 | 以小标签形式展示 `frequency` 与 `register`（formal/informal 等） |
| 多义词展开 | 单词含多个义项时可点开展开完整释义列表 |
| 悬停高亮 | 鼠标悬停时卡片边框与阴影加深 |
| 右键菜单 | 提供"查看详情 / 编辑笔记 / 删除"等操作入口 |
| 搜索框 | 带防抖的实时搜索，按 `word` / `meaning` / `example` 全文模糊匹配 |
| 分类筛选 | 单选/多选类别过滤 |
| 排序 | 支持按字母顺序 / 添加时间 / 熟练度排序 |
| 批量操作 | 一键全选、批量删除、导出为 JSON / CSV |
| 统计计数 | 顶部展示总词数 / 已掌握数 / 待复习数 |

### 2. 单词屈折归一化（Inflection Normalization）

新增 `normalize_english_word()` 后端函数与前端 `Gloss` 模型字段：

- **输入**：`sits`、`sat`、`sitting`、`runs`、`ran` 等任意屈折形式
- **输出**：
  - `base_form`: 原型（`sit`、`run`）
  - `inflection_tags`: 标签数组（`["3sg/plural"]`、`["past"]`、`["past-participle"]`、`["-ing"]`）
- **支持规则**：
  - 不规则动词查表（go→went→gone / sit→sat→sat / run→ran→run 等）
  - 不规则名词复数（child→children / mouse→mice 等）
  - `-ing` / `-ed` / `-s` / `-es` / `-er` / `-est` 规则变化
  - 缩写形式（`'s`、`'re`、`'ve` 等）
- **前端显示**：
  - 词本卡片底部新增青绿色屈折形式徽章
  - 原文面板悬停屈折词时显示 tooltip：`sit → sits：v. 坐  标签: 屈折形式`
- **存储逻辑**：仅存储原型 + 标签，不重复存储屈折形式

### 3. 短语例句翻译与短语分类

- 所有短语动词条目（共 88 条）补充 `example_translation`（例句中文翻译）
- 短语分类枚举扩展为：`phrasal_verb`（动词短语）/ `idiom`（习语）/ `verb_phrase`（动词短语）/`collocation`（搭配）
- 前端按分类在词本中显示不同图标与配色
- 短语详情对话框新增"相关短语"区域，可点击跳转

### 4. 自定义标题栏

- 完全弃用 `fluent_ui` 内置 `TitleBar`（其手势拦截导致窗口无法拖动）
- 新建 `custom_title_bar.dart`：`Container(height: 40)` + `Row` + 全宽 `DragToMoveArea`
- 标题栏包含：应用图标 + 应用名 + 主题切换 + 最小化/最大化/关闭按钮
- 解决**窗口无法拖动**与**无法调整大小**两个长期阻塞问题

### 5. 单词详情对话框（Gloss Detail Dialog）

- 全屏弹出式对话框，最大宽 380 / 最大高 520
- 包含完整字段：释义 / 例句 / 同义词 / 反义词 / 私人笔记 / CEFR 等级 / 语域 / 词频
- 多义项以层级结构展示（n. → 1. … / 2. …）
- 熟练度调整控件
- 私人笔记编辑区（自动持久化至 `SharedPreferences`）
- 删除确认对话框
- `SingleChildScrollView` 包裹防止长内容溢出

### 6. 用户进度数据（User Progress）独立存储

- 新增 `UserProgress` 模型与 `MasteryLevel` 枚举（`newWord` / `learning` / `familiar` / `mastered`）
- 熟练度 / 收藏 / 私人笔记全部使用 `SharedPreferences` 持久化
- 提供 JSON 备份文件便于跨设备迁移
- 与字典数据完全解耦，升级字典不影响用户数据

---

## 三、缺陷修复

| 严重度 | 问题 | 根因 | 修复方式 |
|---|---|---|---|
| 🔴 P0 | Release 版启动即崩溃 | `println!` 在 release 模式写入已关闭的 stdout | 全部 `println!` / `eprintln!` 用 `#[cfg(debug_assertions)]` 包裹，release 模式下统一写入 `data/backend.log` |
| 🔴 P0 | 窗口无法拖动 | `fluent_ui` 的 `TitleBar` 拦截了鼠标事件 | 完全移除 `TitleBar`，使用 `Container + Row + DragToMoveArea` 自定义实现 |
| 🔴 P0 | 窗口无法调整大小 | `windowManager.setResizable` 未被调用 | 显式启用 `setResizable(true)` 并设置最小尺寸约束 |
| 🔴 P0 | 关闭窗口后后端进程残留 | `_shutdownBackend()` 被 `unawaited` 包裹异步触发，窗口先于后端退出销毁 | 改为 `await _shutdownBackend()`，顺序：隐藏 → 等待后端退出 → 销毁窗口 |
| 🟠 P1 | Debug 模式反复报 `debugFrameWasSentToEngine` 断言失败 | `_startBackend()` 在 `runApp()` 之前被 `await`，阻塞了 Flutter 引擎首帧 | 调整初始化顺序：`windowManager.ensureInitialized() → runApp() → unawaited(_startBackend())` |
| 🟠 P1 | 日志查看器空内容 | 日志文件路径在 release 模式与开发模式不一致 | 统一使用 `exe同级目录\data\backend.log` 绝对路径 |
| 🟠 P1 | 日志文件每次启动被清空 | `truncate(true)` 导致覆盖 | 改为 `append(true)` 追加写入 |
| 🟠 P1 | 单词本布局计算异常 | `ScaffoldPage.scrollable(children: [...])` 与 `Expanded(GridView)` 冲突 | 改用 `ScaffoldPage(content: Column)` 显式控制布局 |
| 🟡 P2 | `ChoiceChip` 编译失败 | fluent_ui 在该版本未导出 `ChoiceChip` | 替换为 `Button` 控件 |
| 🟡 P2 | `favorite_star_add` / `star_add` 图标不存在 | fluentui_system_icons 无此命名 | 替换为 `heart_fill` / `heart` |
| 🟡 P2 | `ScaffoldPage.scrollable` 嵌套 `Expanded` 导致渲染错误 | 滚动容器与布局约束冲突 | 改用 `Column` 父级 + `Expanded(GridView)` |
| 🟢 P3 | `package:flutter/src/widgets/binding.dart` 行 1549 断言 | 同 P1 | 同 P1 |
| 🟢 P3 | `DragToMoveArea` 拖动范围受限 | `Container` 缺少 `width: double.infinity` | 添加全宽属性 |

---

## 四、技术变更

### 4.1 启动顺序重构

```
旧:  main() → runApp() → await _startBackend()  ❌ 阻塞首帧
新:  main() → WidgetsFlutterBinding.ensureInitialized()
       → windowManager.ensureInitialized()
       → runApp()
       → unawaited(_startBackend())              ✅ 不阻塞
```

### 4.2 窗口关闭流程重构

```
旧:  onWindowClose() → hide() → destroy()  ❌ 后端进程残留
新:  onWindowClose() → hide()
                       → await _shutdownBackend()  // POST /shutdown
                       → await proc.exit (≤ 5s)
                       → destroy()
```

### 4.3 屈折归一化算法（伪代码）

```
fn normalize_english_word(input):
    1. 转小写、剥离标点
    2. 查不规则动词/名词映射表 → 命中则返回 (原型, 标签)
    3. 模式匹配 -ing / -ed / -s/-es / -er/-est → 规则还原
    4. 命中缩写表 ('s / 're / 've) → 返回展开形式
    5. 未命中 → 返回 (input, [])
```

### 4.4 后端日志策略

- **Debug 模式**：stdout + `data/backend.log`
- **Release 模式**：仅写入 `data/backend.log`（线程安全 `OnceLock<Mutex<File>>`）
- 统一宏：`log_info!` / `log_warn!` / `log_error!`

### 4.5 字典加载

- 启动时并行读取 `data/dictionary/*.json`（4 个文件）
- 合并到统一 `HashMap<String, DictEntry>` 用于 O(1) 查询
- 单个文件损坏不阻塞其他文件加载，使用 `#[warn]` 级别日志

---

## 五、构建产物

| 文件 | 大小 | 说明 |
|---|---|---|
| `my_desktop_app.exe` | 89.7 KB | Flutter 应用启动器 |
| `language_learning_backend.exe` | 4.4 MB | Rust 后端 |
| `data/app.so` | 5.6 MB | Dart AOT 编译产物 |
| `data/icudtl.dat` | 841 KB | ICU 数据 |
| `data/flutter_assets/*` | ~25 MB | Flutter 资源（字体/着色器/包资源） |
| `data/dictionary/*.json` | 150 KB | 字典（4 个分类文件） |
| `flutter_windows.dll` | 20.3 MB | Flutter 引擎 |
| `flutter_acrylic_plugin.dll` | 82 KB | 亚克力效果插件 |
| `screen_retriever_windows_plugin.dll` | 117 KB | 屏幕尺寸查询 |
| `window_manager_plugin.dll` | 128 KB | 窗口管理插件 |
| **合计** | **≈ 38.8 MB** | （含可复用的 Flutter 引擎） |

---

## 六、系统要求

| 项 | 要求 |
|---|---|
| 操作系统 | Windows 10 (1809+) / Windows 11 |
| 架构 | x64 |
| 运行时依赖 | 无（自带 Flutter 引擎与 ICU） |
| 端口 | 后端默认监听 `127.0.0.1:3000` |
| 磁盘空间 | 至少 100 MB（含用户数据与缓存） |
| 网络 | 可选（仅在配置 AI 提供商时需要联网） |

---

## 七、已知问题与限制

> 以下为 beta 版已知问题，将在 1.2.0 正式版修复。

1. **首装或更新时 `user_words.json` 不在分发包中**
   - 本次打包流程为重建 `data/` 目录，原 release 目录下的用户生词文件未被保留
   - 建议用户在升级前手动备份 `data/dictionary/user_words.json`
   - 正式版将加入"打包脚本自动保留用户数据"步骤

2. **idioms.json 内容为空**
   - 当前仅 88 条短语动词，习语库尚未填充
   - 1.2.0 正式版前会补充基础习语数据

3. **`/health` 端点返回 404**
   - 后端当前未实现该端点，第三方健康检查工具可能误报
   - 状态查询可通过 `GET /version` 替代（即将在 1.2.1 添加）

4. **窗口位置/尺寸跨会话持久化**
   - 1.1.0 已实现，beta 版未做端到端验证
   - 退出应用时偶发未保存位置

5. **亚克力特效在部分老旧显卡驱动下可能闪烁**
   - 推荐在设置中切换至"无背景特效"模式

---

## 八、升级指引

### 8.1 全新安装

1. 解压 `memoling-v1.2.0-beta-windows-x64.zip` 至任意目录（建议非系统盘）
2. 双击 `my_desktop_app.exe` 启动
3. 首次启动会自动在 `exe同级目录\data\` 下创建本地数据库

### 8.2 从 v1.1.0 升级

```
升级前：
1. 退出应用（确保后端进程也已关闭）
2. 备份 data\ 目录（特别是 dictionary\user_words.json）
3. 备份 %APPDATA%\com.memoling.memoling\ 下的 SharedPreferences 文件

升级中：
4. 解压新版本覆盖安装（建议使用全新目录）
5. 将备份的 user_words.json 复制回 data\dictionary\
6. 重新启动应用

升级后：
7. 在设置页检查"AI 提供商"配置是否需要重新输入
8. 验证收藏列表、笔记、熟练度是否正确恢复
```

### 8.3 回滚至 v1.1.0

- 直接用 v1.1.0 安装包覆盖
- 由于 `user_words.json` 结构兼容 v1.1.0，词本数据可保留
- 用户进度（熟练度/收藏/笔记）需重新从备份恢复

---

## 九、反馈与支持

- **问题反馈**：请附带复现步骤、操作系统版本、Flutter 控制台日志（`%APPDATA%\com.memoling.memoling\logs\`）
- **日志位置**：`exe同级目录\data\backend.log`、`exe同级目录\log\debug_*.log`
- **数据备份**：建议每周备份一次 `data\directory\user_words.json` 与 SharedPreferences

---

## 十、致谢

感谢所有参与测试与反馈的早期用户。本 beta 版主要面向尝鲜用户与测试人员，**不建议在生产环境（教学/翻译团队协作）使用**。

> 升级风险等级：**中**。涉及窗口管理重构与数据存储变更，建议先在测试环境验证 1-2 周。
> 上一正式版本 `v1.1.0` 用户**无需修改任何配置**即可平滑升级，但请遵循 §8 升级指引完成数据备份。
