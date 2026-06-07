// Hide console window in release mode
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod dictionary;

use axum::{
    extract::State,
    http::StatusCode,
    response::IntoResponse,
    routing::post,
    Json, Router,
};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use std::time::Instant;
use tokio::process::Command;
use tower_http::cors::{Any, CorsLayer};

// Simple logging macro
macro_rules! log_info {
    ($($arg:tt)*) => {
        println!("[INFO] {}", format!($($arg)*))
    };
}

macro_rules! log_warn {
    ($($arg:tt)*) => {
        eprintln!("[WARN] {}", format!($($arg)*))
    };
}

macro_rules! log_error {
    ($($arg:tt)*) => {
        eprintln!("[ERROR] {}", format!($($arg)*))
    };
}

#[derive(Debug, Deserialize)]
struct TranslateRequest {
    text: String,
    source_lang: String,
    target_lang: String,
    provider: String,
    base_url: Option<String>,
    api_key: Option<String>,
    model: Option<String>,
    offline: Option<bool>,
}

#[derive(Debug, Serialize)]
struct TranslateResponse {
    translated_text: String,
    mode: String,
}

#[derive(Debug, Deserialize)]
struct ScoreRequest {
    reference: String,
    candidate: String,
    method: String,
    base_url: Option<String>,
    api_key: Option<String>,
    model: Option<String>,
    offline: Option<bool>,
}

#[derive(Debug, Serialize)]
struct ScoreResponse {
    score: f64,
    details: String,
    mode: String,
}

#[derive(Debug, Deserialize)]
struct GlossRequest {
    word: String,
    #[allow(dead_code)]
    lang: String,
    base_url: Option<String>,
    api_key: Option<String>,
    model: Option<String>,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
struct GlossResponse {
    word: String,
    part_of_speech: String,
    meaning: String,
    phrase_usage: String,
    example: String,
    #[serde(default)]
    senses: Vec<GlossSense>,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
struct GlossSense {
    context: String,
    part_of_speech: String,
    meaning: String,
    phrase_usage: String,
    example: String,
}

#[derive(Debug, Deserialize)]
struct RemediateRequest {
    word: String,
    sentence: String,
    #[allow(dead_code)]
    lang: Option<String>,
    base_url: Option<String>,
    api_key: Option<String>,
    model: Option<String>,
}

#[derive(Debug, Deserialize)]
struct ParseSyntaxRequest {
    sentence: String,
}

#[derive(Debug, Serialize)]
struct Token {
    text: String,
    role: String,
    start: usize,
    end: usize,
}

#[derive(Debug, Serialize)]
struct Relation {
    from: usize,
    to: usize,
    r#type: String,
}

#[derive(Debug, Serialize)]
struct ParseSyntaxResponse {
    tokens: Vec<Token>,
    relations: Vec<Relation>,
}

#[derive(Debug, Deserialize)]
struct TestConnectionRequest {
    base_url: String,
    api_key: String,
    model: String,
}

#[derive(Debug, Serialize)]
struct TestConnectionResponse {
    success: bool,
    message: String,
    latency_ms: u64,
}

struct AppState {
    word_cache: Mutex<HashMap<String, GlossResponse>>,
    http_client: reqwest::Client,
    dict: HashMap<&'static str, dictionary::DictEntry>,
    data_dir: std::path::PathBuf,
}

// OpenAI-compatible chat completion request
#[derive(Debug, Serialize)]
struct ChatRequest {
    model: String,
    messages: Vec<ChatMessage>,
    temperature: f64,
}

#[derive(Debug, Serialize, Deserialize)]
struct ChatMessage {
    role: String,
    content: String,
}

#[derive(Debug, Deserialize)]
struct ChatResponse {
    choices: Vec<ChatChoice>,
}

#[derive(Debug, Deserialize)]
struct ChatChoice {
    message: ChatMessage,
}

async fn call_llm(
    client: &reqwest::Client,
    base_url: &str,
    api_key: &str,
    model: &str,
    system_prompt: &str,
    user_prompt: &str,
) -> Result<String, String> {
    let url = format!("{}/v1/chat/completions", base_url.trim_end_matches('/'));
    log_info!("Calling LLM: {} model={}", url, model);

    let request = ChatRequest {
        model: model.to_string(),
        messages: vec![
            ChatMessage {
                role: "system".to_string(),
                content: system_prompt.to_string(),
            },
            ChatMessage {
                role: "user".to_string(),
                content: user_prompt.to_string(),
            },
        ],
        temperature: 0.3,
    };

    let start = Instant::now();

    let response = client
        .post(&url)
        .header("Authorization", format!("Bearer {}", api_key))
        .header("Content-Type", "application/json")
        .json(&request)
        .send()
        .await
        .map_err(|e| {
            log_error!("LLM request failed: {}", e);
            format!("Request failed: {}", e)
        })?;

    let latency = start.elapsed();
    log_info!("LLM response status: {} in {:?}", response.status(), latency);

    if !response.status().is_success() {
        let status = response.status();
        let body = response.text().await.unwrap_or_default();
        log_error!("LLM API error {}: {}", status, body);
        return Err(format!("API error {}: {}", status, body));
    }

    let chat_response: ChatResponse = response
        .json()
        .await
        .map_err(|e| {
            log_error!("LLM parse error: {}", e);
            format!("Parse error: {}", e)
        })?;

    chat_response
        .choices
        .first()
        .map(|c| c.message.content.clone())
        .ok_or_else(|| {
            log_error!("LLM no response in choices");
            "No response from API".to_string()
        })
}

async fn test_connection(
    State(state): State<Arc<AppState>>,
    Json(req): Json<TestConnectionRequest>,
) -> Result<Json<TestConnectionResponse>, AppError> {
    log_info!("Test connection: base_url={} model={}", req.base_url, req.model);

    if req.base_url.is_empty() || req.api_key.is_empty() {
        log_warn!("Test connection: missing base_url or api_key");
        return Ok(Json(TestConnectionResponse {
            success: false,
            message: "请填写 Base URL 和 API Key".to_string(),
            latency_ms: 0,
        }));
    }

    let start = Instant::now();

    let result = call_llm(
        &state.http_client,
        &req.base_url,
        &req.api_key,
        &req.model,
        "You are a helpful assistant.",
        "Say hello in one word.",
    )
    .await;

    let latency = start.elapsed().as_millis() as u64;

    match result {
        Ok(response) => {
            log_info!("Test connection success: latency={}ms response={}", latency, response);
            Ok(Json(TestConnectionResponse {
                success: true,
                message: format!("连接成功！响应: {}", response),
                latency_ms: latency,
            }))
        }
        Err(e) => {
            log_error!("Test connection failed: {}", e);
            Ok(Json(TestConnectionResponse {
                success: false,
                message: format!("连接失败: {}", e),
                latency_ms: latency,
            }))
        }
    }
}

async fn translate(
    State(state): State<Arc<AppState>>,
    Json(req): Json<TranslateRequest>,
) -> Result<Json<TranslateResponse>, AppError> {
    log_info!("Translate request: provider={} lang={}->{} text_len={}", 
        req.provider, req.source_lang, req.target_lang, req.text.len());

    let offline = req.offline.unwrap_or(false);
    let base_url = req.base_url.unwrap_or_default();
    let api_key = req.api_key.unwrap_or_default();
    let model = req.model.unwrap_or_default();

    // If offline mode requested, inform user that translation requires AI
    if offline {
        log_info!("Translate in offline mode: AI translation not available");
        return Ok(Json(TranslateResponse {
            translated_text: format!("【离线模式】参考翻译需要 AI 支持，请关闭离线模式或配置 API Key。\n\n原文：{}", req.text),
            mode: "offline".to_string(),
        }));
    }

    // If API key is provided, use real LLM
    if !api_key.is_empty() && !base_url.is_empty() {
        let system_prompt = "You are a professional translator. Translate the given text accurately. Only output the translation, nothing else.";
        let user_prompt = format!(
            "Translate the following text from {} to {}:\n\n{}",
            req.source_lang, req.target_lang, req.text
        );

        match call_llm(&state.http_client, &base_url, &api_key, &model, system_prompt, &user_prompt).await {
            Ok(translated) => {
                log_info!("Translate success (LLM): {} chars", translated.len());
                return Ok(Json(TranslateResponse {
                    translated_text: translated.trim().to_string(),
                    mode: "ai".to_string(),
                }));
            }
            Err(e) => {
                log_warn!("Translate LLM failed: {}", e);
                return Ok(Json(TranslateResponse {
                    translated_text: format!("【AI翻译失败】请检查 API Key 和网络连接。\n错误：{}", e),
                    mode: "fallback".to_string(),
                }));
            }
        }
    }

    // No API key: prompt user to configure
    log_info!("Translate: no API key configured");
    Ok(Json(TranslateResponse {
        translated_text: "【未配置 API】请先在设置中配置 API Key 以使用翻译功能。".to_string(),
        mode: "fallback".to_string(),
    }))
}

async fn score(
    State(state): State<Arc<AppState>>,
    Json(req): Json<ScoreRequest>,
) -> Result<Json<ScoreResponse>, AppError> {
    log_info!("Score request: method={} ref_len={} cand_len={}", 
        req.method, req.reference.len(), req.candidate.len());

    let offline = req.offline.unwrap_or(false);
    let base_url = req.base_url.unwrap_or_default();
    let api_key = req.api_key.unwrap_or_default();
    let model = req.model.unwrap_or_default();

    // If offline mode or no API, use BLEU-like scoring
    if offline || api_key.is_empty() || base_url.is_empty() || req.method != "llm" {
        // BLEU-like fallback scoring
        let reference_words: Vec<&str> = req.reference.split_whitespace().collect();
        let candidate_words: Vec<&str> = req.candidate.split_whitespace().collect();

        let mut matches = 0;
        for word in &candidate_words {
            if reference_words.contains(word) {
                matches += 1;
            }
        }

        let score = if candidate_words.is_empty() {
            0.0
        } else {
            matches as f64 / candidate_words.len().max(reference_words.len()) as f64
        };

        let details = format!(
            "词重叠率: {:.0}% (匹配 {} 个词, 参考共 {} 个词)",
            score * 100.0,
            matches,
            reference_words.len()
        );

        log_info!("Score BLEU result: score={}", score);
        let mode = if offline { "offline" } else { "fallback" };
        return Ok(Json(ScoreResponse { score, details, mode: mode.to_string() }));
    }

    // LLM scoring
    let system_prompt = "You are a translation quality evaluator. Score the candidate translation against the reference on a 0-1 scale. Respond in JSON format: {\"score\": 0.85, \"details\": \"brief explanation\"}. Only output the JSON.";
    let user_prompt = format!(
        "Reference translation: {}\nCandidate translation: {}\n\nEvaluate the candidate translation quality.",
        req.reference, req.candidate
    );

    match call_llm(&state.http_client, &base_url, &api_key, &model, system_prompt, &user_prompt).await {
        Ok(response) => {
            log_info!("Score LLM raw response: {}", response);
            let cleaned = response
                .trim()
                .trim_start_matches("```json")
                .trim_start_matches("```")
                .trim_end_matches("```")
                .trim();

            if let Ok(parsed) = serde_json::from_str::<serde_json::Value>(cleaned) {
                let score = parsed["score"].as_f64().unwrap_or(0.0);
                let details = parsed["details"].as_str().unwrap_or("").to_string();
                log_info!("Score LLM result: score={}", score);
                return Ok(Json(ScoreResponse { score, details, mode: "ai".to_string() }));
            }
            log_warn!("Score LLM response JSON parse failed, falling back to BLEU");
        }
        Err(e) => {
            log_warn!("Score LLM failed, falling back to BLEU: {}", e);
        }
    }

    // BLEU fallback after LLM failure
    let reference_words: Vec<&str> = req.reference.split_whitespace().collect();
    let candidate_words: Vec<&str> = req.candidate.split_whitespace().collect();

    let mut matches = 0;
    for word in &candidate_words {
        if reference_words.contains(word) {
            matches += 1;
        }
    }

    let score = if candidate_words.is_empty() {
        0.0
    } else {
        matches as f64 / candidate_words.len().max(reference_words.len()) as f64
    };

    let details = format!(
        "词重叠率: {:.0}% (匹配 {} 个词, 参考共 {} 个词)",
        score * 100.0,
        matches,
        reference_words.len()
    );

    log_info!("Score BLEU result: score={}", score);
    Ok(Json(ScoreResponse { score, details, mode: "fallback".to_string() }))
}

async fn gloss(
    State(state): State<Arc<AppState>>,
    Json(req): Json<GlossRequest>,
) -> Result<Json<GlossResponse>, AppError> {
    let word_lower = req.word.to_lowercase();

    let base_url = req.base_url.unwrap_or_default();
    let api_key = req.api_key.unwrap_or_default();
    let model = req.model.unwrap_or_default();
    let has_api = !api_key.is_empty() && !base_url.is_empty();
    log_info!("Gloss request: word={} has_api={} base_url={} key_len={}", req.word, has_api, base_url, api_key.len());

    // Check memory cache, but skip if cached result is "unknown" and we now have API
    {
        let cache = state.word_cache.lock().unwrap();
        if let Some(cached) = cache.get(&word_lower) {
            if cached.part_of_speech != "unknown" || !has_api {
                log_info!("Gloss cache hit: {}", word_lower);
                return Ok(Json(cached.clone()));
            }
            log_info!("Gloss cache hit but unknown, retrying with API: {}", word_lower);
        }
    }

    // Check local persistent file cache, but skip "unknown" entries if we have API
    let local_cache_path = state.data_dir.join("gloss_cache.json");
    if let Ok(local_data) = load_local_gloss_cache(&local_cache_path) {
        if let Some(cached) = local_data.get(&word_lower) {
            if cached.part_of_speech != "unknown" || !has_api {
                log_info!("Gloss local file cache hit: {}", word_lower);
                let response = cached.clone();
                {
                    let mut cache = state.word_cache.lock().unwrap();
                    cache.insert(word_lower.clone(), response.clone());
                }
                return Ok(Json(response));
            }
            log_info!("Gloss local cache hit but unknown, retrying with API: {}", word_lower);
        }
    }

    // Priority 1: Look up in built-in dictionary
    if let Some(entry) = state.dict.get(word_lower.as_str()) {
        let response = GlossResponse {
            word: req.word.clone(),
            part_of_speech: entry.pos.to_string(),
            meaning: entry.meaning.to_string(),
            phrase_usage: entry.phrase.to_string(),
            example: entry.example.to_string(),
            senses: vec![],
        };
        {
            let mut cache = state.word_cache.lock().unwrap();
            cache.insert(word_lower.clone(), response.clone());
        }
        save_gloss_to_local_cache(&local_cache_path, &word_lower, &response);
        log_info!("Gloss result (dictionary): {} = {} ({})", response.word, response.meaning, response.part_of_speech);
        return Ok(Json(response));
    }

    // Priority 2: Call AI to get gloss if API key is provided
    if has_api {
        let system_prompt = "You are a dictionary assistant. Given an English word, provide its translation in JSON format: {\"part_of_speech\": \"noun/verb/adj/adv/prep/conj/etc\", \"meaning\": \"Chinese meaning\", \"phrase_usage\": \"common usage pattern like 'sit down / sit on + n.'\", \"example\": \"an example sentence\"}. Only output the JSON.";
        let user_prompt = format!("Look up the English word: {}", req.word);

        match call_llm(&state.http_client, &base_url, &api_key, &model, system_prompt, &user_prompt).await {
            Ok(response) => {
                let cleaned = response.trim()
                    .trim_start_matches("```json").trim_start_matches("```")
                    .trim_end_matches("```").trim();

                if let Ok(parsed) = serde_json::from_str::<serde_json::Value>(cleaned) {
                    let gloss_resp = GlossResponse {
                        word: req.word.clone(),
                        part_of_speech: parsed["part_of_speech"].as_str().unwrap_or("unknown").to_string(),
                        meaning: parsed["meaning"].as_str().unwrap_or("未知").to_string(),
                        phrase_usage: parsed["phrase_usage"].as_str().unwrap_or("").to_string(),
                        example: parsed["example"].as_str().unwrap_or("").to_string(),
                        senses: vec![],
                    };
                    log_info!("Gloss AI result: {} = {} ({})", gloss_resp.word, gloss_resp.meaning, gloss_resp.part_of_speech);

                    // Save to memory cache
                    {
                        let mut cache = state.word_cache.lock().unwrap();
                        cache.insert(word_lower.clone(), gloss_resp.clone());
                    }

                    // Save to local persistent file (only if not unknown)
                    if gloss_resp.part_of_speech != "unknown" {
                        save_gloss_to_local_cache(&local_cache_path, &word_lower, &gloss_resp);
                    }

                    return Ok(Json(gloss_resp));
                }
                log_warn!("Gloss AI response JSON parse failed");
            }
            Err(e) => {
                log_warn!("Gloss AI call failed: {}", e);
            }
        }
    }

    // Priority 3: Fallback (unknown word) - DO NOT cache at all, always retry
    let response = GlossResponse {
        word: req.word.clone(),
        part_of_speech: "unknown".to_string(),
        meaning: "未知词汇".to_string(),
        phrase_usage: String::new(),
        example: "No example available.".to_string(),
        senses: vec![],
    };

    log_info!("Gloss result: {} = 未知词汇 (no cache)", response.word);
    Ok(Json(response))
}

async fn gloss_remediate(
    State(state): State<Arc<AppState>>,
    Json(req): Json<RemediateRequest>,
) -> Result<Json<GlossResponse>, AppError> {
    let word_lower = req.word.to_lowercase();

    let base_url = req.base_url.unwrap_or_default();
    let api_key = req.api_key.unwrap_or_default();
    let model = req.model.unwrap_or_default();
    let has_api = !api_key.is_empty() && !base_url.is_empty();
    log_info!("Remediate request: word={} sentence_len={} has_api={}", req.word, req.sentence.len(), has_api);

    let local_cache_path = state.data_dir.join("gloss_cache.json");

    // 1. Check memory cache
    {
        let cache = state.word_cache.lock().unwrap();
        if let Some(cached) = cache.get(&word_lower) {
            if cached.part_of_speech != "unknown" {
                log_info!("Remediate cache hit (mem): {}", word_lower);
                return Ok(Json(cached.clone()));
            }
        }
    }

    // 2. Check local file cache
    if let Ok(local_data) = load_local_gloss_cache(&local_cache_path) {
        if let Some(cached) = local_data.get(&word_lower) {
            if cached.part_of_speech != "unknown" {
                log_info!("Remediate cache hit (file): {}", word_lower);
                let response = cached.clone();
                let mut cache = state.word_cache.lock().unwrap();
                cache.insert(word_lower.clone(), response.clone());
                return Ok(Json(response));
            }
        }
    }

    // 3. Look up dict
    if let Some(entry) = state.dict.get(word_lower.as_str()) {
        let response = GlossResponse {
            word: req.word.clone(),
            part_of_speech: entry.pos.to_string(),
            meaning: entry.meaning.to_string(),
            phrase_usage: entry.phrase.to_string(),
            example: entry.example.to_string(),
            senses: vec![],
        };
        let mut cache = state.word_cache.lock().unwrap();
        cache.insert(word_lower.clone(), response.clone());
        save_gloss_to_local_cache(&local_cache_path, &word_lower, &response);
        log_info!("Remediate result (dict): {} = {}", response.word, response.meaning);
        return Ok(Json(response));
    }

    // 4. Call AI with sentence context
    if has_api {
        let system_prompt = "You are a dictionary assistant. The user is reading an English sentence and needs to understand a specific word in that context. Identify the most appropriate sense for the given sentence, and also list 1-2 other common senses for reference. Return ONLY a JSON object: {\"primary\": {\"part_of_speech\": \"noun/verb/adj/adv/prep/conj/etc\", \"meaning\": \"Chinese meaning\", \"phrase_usage\": \"common usage pattern like 'sit down / sit on + n.'\", \"example\": \"an example sentence\"}, \"senses\": [{\"context\": \"brief context description like 'financial institution' or 'river edge'\", \"part_of_speech\": \"noun/verb/adj/adv/prep/conj/etc\", \"meaning\": \"Chinese meaning\", \"phrase_usage\": \"common usage pattern\", \"example\": \"an example sentence\"}]}. The 'senses' array may be empty if the word has only one common meaning. Output only the JSON.";
        let user_prompt = format!("Word: \"{}\"\nSentence: \"{}\"", req.word, req.sentence);

        match call_llm(&state.http_client, &base_url, &api_key, &model, system_prompt, &user_prompt).await {
            Ok(response) => {
                let cleaned = response.trim()
                    .trim_start_matches("```json").trim_start_matches("```")
                    .trim_end_matches("```").trim();

                if let Ok(parsed) = serde_json::from_str::<serde_json::Value>(cleaned) {
                    let primary = &parsed["primary"];
                    let mut senses: Vec<GlossSense> = Vec::new();
                    if let Some(arr) = parsed["senses"].as_array() {
                        for s in arr {
                            senses.push(GlossSense {
                                context: s["context"].as_str().unwrap_or("").to_string(),
                                part_of_speech: s["part_of_speech"].as_str().unwrap_or("unknown").to_string(),
                                meaning: s["meaning"].as_str().unwrap_or("").to_string(),
                                phrase_usage: s["phrase_usage"].as_str().unwrap_or("").to_string(),
                                example: s["example"].as_str().unwrap_or("").to_string(),
                            });
                        }
                    }
                    let gloss_resp = GlossResponse {
                        word: req.word.clone(),
                        part_of_speech: primary["part_of_speech"].as_str().unwrap_or("unknown").to_string(),
                        meaning: primary["meaning"].as_str().unwrap_or("未知").to_string(),
                        phrase_usage: primary["phrase_usage"].as_str().unwrap_or("").to_string(),
                        example: primary["example"].as_str().unwrap_or("").to_string(),
                        senses,
                    };
                    log_info!("Remediate AI result: {} = {} ({}) senses={}", gloss_resp.word, gloss_resp.meaning, gloss_resp.part_of_speech, gloss_resp.senses.len());

                    let mut cache = state.word_cache.lock().unwrap();
                    cache.insert(word_lower.clone(), gloss_resp.clone());
                    drop(cache);

                    if gloss_resp.part_of_speech != "unknown" {
                        save_gloss_to_local_cache(&local_cache_path, &word_lower, &gloss_resp);
                    }
                    return Ok(Json(gloss_resp));
                }
                log_warn!("Remediate AI response JSON parse failed");
            }
            Err(e) => {
                log_warn!("Remediate AI call failed: {}", e);
            }
        }
    }

    // 5. Fallback (unknown)
    let response = GlossResponse {
        word: req.word.clone(),
        part_of_speech: "unknown".to_string(),
        meaning: "未知词汇".to_string(),
        phrase_usage: String::new(),
        example: "No example available.".to_string(),
        senses: vec![],
    };
    log_info!("Remediate result: {} = unknown", response.word);
    Ok(Json(response))
}

fn load_local_gloss_cache(path: &std::path::Path) -> Result<HashMap<String, GlossResponse>, ()> {
    let content = std::fs::read_to_string(path).map_err(|_| ())?;
    let map: HashMap<String, GlossResponse> = serde_json::from_str(&content).map_err(|_| ())?;
    Ok(map)
}

fn save_gloss_to_local_cache(path: &std::path::Path, word: &str, entry: &GlossResponse) {
    // Ensure parent directory exists
    if let Some(parent) = path.parent() {
        let _ = std::fs::create_dir_all(parent);
    }

    let mut cache = load_local_gloss_cache(path).unwrap_or_default();
    cache.insert(word.to_string(), entry.clone());

    if let Ok(json) = serde_json::to_string_pretty(&cache) {
        if std::fs::write(path, json).is_err() {
            log_warn!("Failed to save gloss cache to {}", path.display());
        } else {
            log_info!("Saved gloss cache entry: {}", word);
        }
    }
}

async fn parse_syntax(
    State(_state): State<Arc<AppState>>,
    Json(req): Json<ParseSyntaxRequest>,
) -> Result<Json<ParseSyntaxResponse>, AppError> {
    log_info!("Parse syntax request: {} chars", req.sentence.len());
    let words: Vec<&str> = req.sentence.split_whitespace().collect();
    let mut tokens = Vec::new();
    let mut relations = Vec::new();
    let mut offset = 0;

    // Simple rule-based POS tagging
    let determiners = ["the", "a", "an", "this", "that", "these", "those", "my", "your", "his", "her", "its", "our", "their"];
    let prepositions = ["in", "on", "at", "to", "for", "with", "by", "from", "of", "about", "into", "through", "over", "under", "between", "after", "before"];
    let conjunctions = ["and", "but", "or", "so", "yet", "because", "although", "while", "if", "when", "which", "that", "who", "whom", "whose"];
    let pronouns = ["i", "you", "he", "she", "it", "we", "they", "me", "him", "us", "them"];
    let auxiliaries = ["is", "am", "are", "was", "were", "be", "been", "being", "have", "has", "had", "do", "does", "did", "will", "would", "shall", "should", "can", "could", "may", "might", "must"];

    // First pass: assign preliminary roles
    let mut roles: Vec<String> = Vec::new();
    let lower_words: Vec<String> = words.iter().map(|w| {
        let w2 = w.replace(|c: char| !c.is_alphanumeric(), "");
        w2.to_lowercase()
    }).collect();

    for (_i, word) in words.iter().enumerate() {
        let clean = word.replace(|c: char| !c.is_alphanumeric(), "");
        let lower = clean.to_lowercase();

        let role = if conjunctions.contains(&lower.as_str()) {
            "clause_marker".to_string()
        } else if prepositions.contains(&lower.as_str()) {
            "modifier".to_string()
        } else if pronouns.contains(&lower.as_str()) {
            "subject".to_string()
        } else if auxiliaries.contains(&lower.as_str()) {
            "predicate".to_string()
        } else if lower.ends_with("ly") {
            "modifier".to_string() // adverbs
        } else if lower.ends_with("ing") && lower.len() > 4 {
            "modifier".to_string() // present participles as modifiers
        } else if lower.ends_with("ed") && lower.len() > 3 {
            "modifier".to_string() // past participles as modifiers
        } else if lower.ends_with("tion") || lower.ends_with("ment") || lower.ends_with("ness") || lower.ends_with("ity") {
            "object".to_string() // common noun suffixes
        } else {
            "unknown".to_string()
        };
        roles.push(role);
    }

    // Second pass: use positional heuristics to refine
    // Find the main verb (predicate) - typically after subject
    let mut predicate_idx: Option<usize> = None;
    let mut subject_end: Option<usize> = None;

    for (i, role) in roles.iter().enumerate() {
        if role == "predicate" && predicate_idx.is_none() {
            predicate_idx = Some(i);
        }
    }

    // If no auxiliary found, look for action verbs by position
    if predicate_idx.is_none() {
        for (i, _word) in words.iter().enumerate() {
            if i == 0 { continue; }
            let lower = lower_words[i].clone();
            // Common verbs
            let common_verbs = ["run", "runs", "walk", "walks", "eat", "eats", "sleep", "sleeps", "sit", "sits", "jump", "jumps", "read", "reads", "write", "writes", "speak", "speaks", "learn", "learns", "go", "goes", "come", "comes", "make", "makes", "take", "takes", "give", "gives", "see", "sees", "know", "knows", "think", "thinks", "want", "wants", "like", "likes", "love", "loves", "hate", "hates", "need", "needs", "play", "plays", "work", "works", "live", "lives", "say", "says", "tell", "tells", "get", "gets", "put", "puts", "fly", "flies", "swim", "swims", "drive", "drives", "buy", "buys", "sell", "sells", "teach", "teaches", "study", "studies"];
            if common_verbs.contains(&lower.as_str()) {
                predicate_idx = Some(i);
                roles[i] = "predicate".to_string();
                break;
            }
        }
    }

    // Mark subject: words before the predicate that aren't modifiers/clause_markers
    if let Some(pred_idx) = predicate_idx {
        for i in 0..pred_idx {
            if roles[i] == "unknown" || roles[i] == "subject" {
                roles[i] = "subject".to_string();
                if subject_end.is_none() || i > subject_end.unwrap() {
                    subject_end = Some(i);
                }
            }
        }
        // Mark object: words after the predicate that aren't modifiers/clause_markers
        for i in (pred_idx + 1)..words.len() {
            if roles[i] == "unknown" {
                // First unknown after predicate is likely object
                roles[i] = "object".to_string();
                break;
            }
        }
    } else {
        // No predicate found: first capitalized word group is subject
        for (i, word) in words.iter().enumerate() {
            if i == 0 && word.chars().next().unwrap_or(' ').is_uppercase() {
                roles[0] = "subject".to_string();
                subject_end = Some(0);
            }
            if i == 1 {
                roles[1] = "predicate".to_string();
                predicate_idx = Some(1);
            }
        }
    }

    // Remaining unknowns after object are modifiers
    let mut found_object = false;
    if let Some(pred_idx) = predicate_idx {
        for i in (pred_idx + 1)..words.len() {
            if roles[i] == "object" {
                found_object = true;
            } else if found_object && roles[i] == "unknown" {
                roles[i] = "modifier".to_string();
            }
        }
    }

    // Determiners attach to their following noun's role
    for i in 0..words.len() {
        let lower = lower_words[i].clone();
        if determiners.contains(&lower.as_str()) {
            // Take the role of the next word if it's subject/object
            if i + 1 < words.len() {
                let next_role = roles[i + 1].clone();
                if next_role == "subject" || next_role == "object" {
                    roles[i] = next_role;
                } else {
                    roles[i] = "modifier".to_string();
                }
            }
        }
    }

    // Build tokens and relations
    for (i, word) in words.iter().enumerate() {
        let start = offset;
        let end = offset + word.len();

        tokens.push(Token {
            text: word.to_string(),
            role: roles[i].clone(),
            start,
            end,
        });

        offset = end + 1;
    }

    // Build relations
    if let (Some(pred_idx), Some(subj_end_idx)) = (predicate_idx, subject_end) {
        relations.push(Relation {
            from: subj_end_idx,
            to: pred_idx,
            r#type: "subject_predicate".to_string(),
        });
    }

    // Find object for relation
    if let Some(pred_idx) = predicate_idx {
        for i in (pred_idx + 1)..tokens.len() {
            if tokens[i].role == "object" {
                relations.push(Relation {
                    from: pred_idx,
                    to: i,
                    r#type: "predicate_object".to_string(),
                });
                break;
            }
        }
    }

    log_info!("Parse syntax result: {} tokens, {} relations", tokens.len(), relations.len());
    Ok(Json(ParseSyntaxResponse { tokens, relations }))
}

#[tokio::main]
async fn main() {
    dotenv::dotenv().ok();

    // Use the directory of the running executable as the working directory
    // so that data/ files are co-located with the exe (especially important for
    // release builds with hidden console where default cwd is C:\Windows\System32)
    if let Ok(exe_path) = std::env::current_exe() {
        if let Some(exe_dir) = exe_path.parent() {
            let _ = std::env::set_current_dir(exe_dir);
        }
    }

    let state = Arc::new(AppState {
        word_cache: Mutex::new(HashMap::new()),
        http_client: reqwest::Client::new(),
        dict: dictionary::build_dictionary(),
        data_dir: std::path::PathBuf::from("data"),
    });

    let cors = CorsLayer::new()
        .allow_origin(Any)
        .allow_methods(Any)
        .allow_headers(Any);

    let app = Router::new()
        .route("/translate", post(translate))
        .route("/score", post(score))
        .route("/gloss", post(gloss))
        .route("/gloss/remediate", post(gloss_remediate))
        .route("/parse_syntax", post(parse_syntax))
        .route("/test_connection", post(test_connection))
        .layer(cors)
        .with_state(state);

    let listener = tokio::net::TcpListener::bind("0.0.0.0:3000").await.unwrap();
    log_info!("Server running on http://0.0.0.0:3000");

    // Start Flutter frontend automatically (look for frontend exe relative to this binary)
    let backend_exe = std::env::current_exe().unwrap_or_else(|_| ".".into());
    let backend_dir = backend_exe.parent().unwrap_or(std::path::Path::new("."));
    let frontend_path = backend_dir.join("frontend").join("my_desktop_app.exe");

    let frontend_monitor = if frontend_path.exists() {
        log_info!("Starting Flutter frontend: {}", frontend_path.display());
        match Command::new(&frontend_path)
            .current_dir(backend_dir.join("frontend"))
            .spawn()
        {
            Ok(mut child) => {
                Some(tokio::spawn(async move {
                    let status = child.wait().await;
                    log_info!("Flutter frontend exited: {:?}", status);
                }))
            }
            Err(e) => {
                log_error!("Failed to start Flutter frontend: {}", e);
                None
            }
        }
    } else {
        log_info!("Flutter frontend not found at {}, running in server-only mode", frontend_path.display());
        None
    };

    // Run server and monitor frontend concurrently; exit backend when frontend closes
    if let Some(monitor) = frontend_monitor {
        tokio::select! {
            result = axum::serve(listener, app) => {
                if let Err(e) = result {
                    log_error!("Server error: {}", e);
                }
            }
            _ = monitor => {
                log_info!("Flutter frontend closed, shutting down backend...");
                std::process::exit(0);
            }
        }
    } else {
        axum::serve(listener, app).await.unwrap();
    }
}

struct AppError(anyhow::Error);

impl IntoResponse for AppError {
    fn into_response(self) -> axum::response::Response {
        log_error!("Unhandled error: {}", self.0);
        (
            StatusCode::INTERNAL_SERVER_ERROR,
            format!("Something went wrong: {}", self.0),
        )
            .into_response()
    }
}

impl<E> From<E> for AppError
where
    E: Into<anyhow::Error>,
{
    fn from(err: E) -> Self {
        Self(err.into())
    }
}
