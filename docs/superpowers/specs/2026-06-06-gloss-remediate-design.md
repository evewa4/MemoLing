# Gloss Remediate — 设计规格

**日期**: 2026-06-06
**状态**: 已批准，待实现

## 目标

解决"用户 hover 单词 → 后端无 dict 也无 AI 命中 → 显示 unknown"的体验问题。引入**被动补救 + 同句预热**机制，让本地词库随用户使用越来越厚，逐步消除 unknown。

## 范围

- ✅ 后端新增 `/gloss/remediate` 端点（带句子上下文）
- ✅ 后端 `GlossResponse` 扩展 `senses` 字段（多义词）
- ✅ 前端在 unknown 触发时扫描同句所有未缓存词并发补救
- ✅ 前端 Tooltip UI 显示多义词标记
- ❌ 跨句子预热、UI 进度条、配置开关（YAGNI）

## 触发流程

```
用户 hover "bank" (句子: "I went to the bank")
  ↓
fetchGlossStatic("bank") → 后端 /gloss
  ↓
dict miss → AI 失败 → 返回 "unknown"
  ↓
前端 AppProvider 检测到 unknown
  ↓
扫描 sourceText = "I went to the bank"
  ↓ 过滤停用词 + 去重
待补救词: ["bank"]  // 假设 went/to 不在缓存
  ↓
并发 max=3 调用 /gloss/remediate
  ↓
写入 AppData/gloss_cache.json + 前端 _glossCache
```

## 后端设计

### 1. 数据结构变更

**GlossResponse**（[main.rs:85-92](file:///e:/AIcode/language_learning_tool/backend_rust/src/main.rs#L85-L92)）新增 `senses`：

```rust
#[derive(Debug, Serialize, Deserialize, Clone)]
struct GlossResponse {
    word: String,
    part_of_speech: String,
    meaning: String,
    phrase_usage: String,
    example: String,
    senses: Vec<GlossSense>,  // 新增
}

#[derive(Debug, Serialize, Deserialize, Clone)]
struct GlossSense {
    context: String,           // 新增 - 描述义项的语境，如 "financial institution"
    part_of_speech: String,
    meaning: String,
    phrase_usage: String,
    example: String,
}
```

### 2. 新端点 `POST /gloss/remediate`

**Request**:
```json
{ "word": "bank", "sentence": "I went to the bank", "base_url": "...", "api_key": "...", "model": "..." }
```

**流程**:
1. 内存 cache 命中（且非 unknown）→ 返回缓存
2. 本地文件 cache 命中（且非 unknown）→ 返回缓存
3. dict 命中 → 返回
4. **带句子上下文的 AI 调用**（与 /gloss 区别在此）
5. 失败 → 返回 unknown（不写缓存）

**AI Prompt 改写**:
```
System: You are a dictionary assistant. The user is reading an English sentence.
Determine which sense of the target word fits this context, and also list 1-2
other common senses for reference.

Return JSON:
{
  "primary": { "part_of_speech": "...", "meaning": "...", "phrase_usage": "...", "example": "..." },
  "senses": [
    { "context": "financial institution", "part_of_speech": "noun", "meaning": "银行", "phrase_usage": "at the bank", "example": "..." },
    { "context": "river edge", "part_of_speech": "noun", "meaning": "河岸", "phrase_usage": "on the bank of...", "example": "..." }
  ]
}
```

**User prompt**: `Word: "bank"\nSentence: "I went to the bank"`

### 3. 缓存策略

- 成功响应（part_of_speech != "unknown"）→ 写入 memory + 文件 cache
- 失败 → **不写入**任何缓存（与 /gloss 现有逻辑一致）

## 前端设计

### 1. Gloss 模型扩展（[gloss.dart](file:///e:/AIcode/language_learning_tool/frontend_flutter/my_desktop_app/lib/models/gloss.dart)）

```dart
class GlossSense {
  final String context;
  final String partOfSpeech;
  final String meaning;
  final String phraseUsage;
  final String example;
  // ...
}

class Gloss {
  // 现有字段保持（word/partOfSpeech/meaning/phraseUsage/example）
  final List<GlossSense> senses;  // 新增
  // ...
}
```

`phraseUsage` 必传（项目硬约束）。

### 2. ApiService 新增（[api_service.dart](file:///e:/AIcode/language_learning_tool/frontend_flutter/my_desktop_app/lib/services/api_service.dart)）

```dart
Future<Gloss> getGlossRemediate({
  required String word,
  required String sentence,
  String providerBaseUrl = '',
  String apiKey = '',
  String model = '',
}) async { ... }
```

### 3. AppProvider 新增（[app_provider.dart](file:///e:/AIcode/language_learning_tool/frontend_flutter/my_desktop_app/lib/providers/app_provider.dart)）

- 新字段 `_remediateQueue: RemediateQueue?`
- 改造 `fetchGlossStatic`：返回结果后判断 `meaning == '未知词汇'`，若是则调用 `_remediateQueue?.enqueueSentence(sourceText)`
- 停用词列表：复用后端规则（articles/prepositions/conjunctions/pronouns/auxiliaries）

### 4. RemediateQueue

```dart
class RemediateQueue {
  static const _maxConcurrent = 3;
  int _running = 0;
  final List<Future<void>> _waiting = [];

  Future<void> enqueueSentence(String sentence) async {
    final words = _extractWords(sentence);
    final uncached = words.where((w) => !_glossCache.containsKey(w));
    for (final word in uncached) {
      _throttle(() => _remediateOne(word, sentence));
    }
  }

  Future<void> _throttle(Future<void> Function() task) async {
    while (_running >= _maxConcurrent) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    _running++;
    try { await task(); } finally { _running--; }
  }
}
```

### 5. UI 显示（[home_page.dart:744-751](file:///e:/AIcode/language_learning_tool/frontend_flutter/my_desktop_app/lib/pages/home_page.dart#L744-L751)）

**Easy view（_WordTooltipWrapper）**:
- 单义：现有显示格式不变
- 多义：`${g.word}：${g.partOfSpeech} ${g.meaning}\n[多义词 - ${senses.length}个义项]`，点击展开

**Normal view（_GrammarWordWidget）**:
- 暂不引入多义显示（保持只显示语法角色，避免信息过载）
- TODO: 后续可加

## 离线模式行为

- `_offlineMode == true` 时，`RemediateQueue.enqueueSentence` 直接返回（不调用 API）
- 后端 `/gloss/remediate` 在无 API key 时跳过 AI 步骤，直接返回 unknown（与 /gloss 一致）

## 失败处理

- 补救调用失败 → 仅记日志，不影响前端
- 不做"负缓存"（避免过早放弃）。每 hover 一次未缓存的 unknown 单词就会触发一次补救。
- 不做指数退避（YAGNI）。连续失败时用户不会重复 hover 同一 unknown 词，所以自然节流。

## 测试验证

1. **编译**: `cd backend_rust && cargo build` 通过
2. **静态分析**: `cd frontend_flutter/my_desktop_app && flutter analyze` 无 error
3. **手动测试**:
   - 句子中有陌生单词（不在 dict）→ 第一次 hover 显示 unknown → 等 1-2 秒后重新 hover → 显示 AI 返回的释义（说明 cache 写成功）
   - 同一句子 hover 多个陌生单词 → 不卡顿（验证并发限流）
   - 离线模式 → hover unknown 单词不调用 API（验证离线短路）
   - 多义词 "bank" → hover 显示 primary + "多义词" 标记

## 风险

| 风险 | 缓解 |
|------|------|
| AI 返回 JSON 解析失败（带 senses 字段的 prompt 更复杂） | 解析失败时 fallback 到不带 senses 的旧格式 GlossResponse |
| API 余额不足（已知 403 问题） | RemediateQueue 限流 max=3，避免爆发；失败静默 |
| 引入并发复杂度 | 简化实现：单 Future 调度器，不引入第三方包 |
| 句子里大量生词导致 N 次补救 | 限制单次句子最多补救 10 个词（防爆） |
