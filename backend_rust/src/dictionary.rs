use serde::{Deserialize, Serialize};
use std::collections::HashMap;

#[derive(Debug, Deserialize, Serialize, Clone)]
pub struct DictEntry {
    pub pos: String,
    pub meaning: String,
    #[serde(default)]
    pub pattern: String,
    #[serde(default)]
    pub example: String,
    #[serde(default)]
    pub example_translation: String,
    #[serde(default)]
    pub base_form: String,
    #[serde(default)]
    pub inflection_tags: Vec<String>,
    #[serde(default)]
    #[allow(dead_code)]
    pub level: String,
    #[serde(default)]
    pub related: Vec<String>,
    #[serde(default)]
    pub category: String,
    #[serde(default)]
    pub synonyms: Vec<String>,
    #[serde(default)]
    pub antonyms: Vec<String>,
    #[serde(default)]
    pub register: String,
    #[serde(default)]
    pub frequency: String,
    #[serde(default)]
    pub notes: String,
}

#[derive(Debug, Deserialize)]
struct DictFile {
    #[allow(dead_code)]
    category: String,
    entries: HashMap<String, DictEntry>,
}

#[derive(Debug, Serialize)]
struct UserDictFile {
    category: String,
    entries: HashMap<String, DictEntry>,
}

/// Load all dictionary JSON files from the given directory.
/// Returns a combined HashMap keyed by lowercase word/phrase.
pub fn load_dictionary(data_dir: &std::path::Path) -> HashMap<String, DictEntry> {
    let dict_dir = data_dir.join("dictionary");
    let mut combined: HashMap<String, DictEntry> = HashMap::new();

    let files = ["core.json", "common_words.json", "phrasal_verbs.json", "idioms.json", "user_words.json"];

    for filename in &files {
        let path = dict_dir.join(filename);
        match std::fs::read_to_string(&path) {
            Ok(content) => {
                match serde_json::from_str::<DictFile>(&content) {
                    Ok(dict_file) => {
                        let count = dict_file.entries.len();
                        for (key, entry) in dict_file.entries {
                            combined.insert(key.to_lowercase(), entry);
                        }
                        #[cfg(debug_assertions)]
                        {
                            println!("[INFO] Loaded dictionary: {} ({} entries)", filename, count);
                        }
                        crate::log_write(&format!("[INFO] Loaded dictionary: {} ({} entries)", filename, count));
                    }
                    Err(e) => {
                        #[cfg(debug_assertions)]
                        {
                            eprintln!("[WARN] Failed to parse dictionary {}: {}", filename, e);
                        }
                        crate::log_write(&format!("[WARN] Failed to parse dictionary {}: {}", filename, e));
                    }
                }
            }
            Err(e) => {
                // user_words.json may not exist yet — that's fine
                if filename != &"user_words.json" {
                    #[cfg(debug_assertions)]
                    {
                        eprintln!("[WARN] Failed to read dictionary {}: {}", filename, e);
                    }
                    crate::log_write(&format!("[WARN] Failed to read dictionary {}: {}", filename, e));
                }
            }
        }
    }

    // Fallback: if no JSON files found, use minimal built-in dictionary
    if combined.is_empty() {
        #[cfg(debug_assertions)]
        {
            eprintln!("[WARN] No dictionary JSON files loaded, using minimal built-in fallback");
        }
        crate::log_write("[WARN] No dictionary JSON files loaded, using minimal built-in fallback");
        combined.insert(
            "the".to_string(),
            DictEntry {
                pos: "article".to_string(),
                meaning: "这/那".to_string(),
                pattern: "the + n.".to_string(),
                example: "The book is on the table.".to_string(),
                example_translation: String::new(),
                base_form: String::new(),
                inflection_tags: vec![],
                level: "A1".to_string(),
                related: vec![],
                category: String::new(),
                synonyms: vec![],
                antonyms: vec![],
                register: String::new(),
                frequency: String::new(),
                notes: String::new(),
            },
        );
    }

    #[cfg(debug_assertions)]
    {
        println!("[INFO] Dictionary loaded: {} total entries", combined.len());
    }
    crate::log_write(&format!("[INFO] Dictionary loaded: {} total entries", combined.len()));
    combined
}

/// Save a word entry to user_words.json (isolated from built-in dictionaries).
/// Creates the file if it doesn't exist; appends/updates the entry if it does.
pub fn save_to_user_dictionary(data_dir: &std::path::Path, word: &str, entry: &DictEntry) {
    let dict_dir = data_dir.join("dictionary");
    let path = dict_dir.join("user_words.json");

    // Ensure directory exists
    let _ = std::fs::create_dir_all(&dict_dir);

    // Load existing user_words.json or create empty
    let mut entries: HashMap<String, DictEntry> = if path.exists() {
        match std::fs::read_to_string(&path) {
            Ok(content) => {
                serde_json::from_str::<DictFile>(&content)
                    .map(|f| f.entries)
                    .unwrap_or_default()
            }
            Err(_) => HashMap::new(),
        }
    } else {
        HashMap::new()
    };

    // Insert/update the entry
    entries.insert(word.to_lowercase(), entry.clone());

    // Write back
    let user_file = UserDictFile {
        category: "user_words".to_string(),
        entries,
    };

    match serde_json::to_string_pretty(&user_file) {
        Ok(json) => {
            if std::fs::write(&path, json).is_err() {
                #[cfg(debug_assertions)]
                { eprintln!("[WARN] Failed to write user_words.json"); }
                crate::log_write("[WARN] Failed to write user_words.json");
            } else {
                #[cfg(debug_assertions)]
                { println!("[INFO] Saved to user dictionary: {}", word); }
                crate::log_write(&format!("[INFO] Saved to user dictionary: {}", word));
            }
        }
        Err(e) => {
            #[cfg(debug_assertions)]
            { eprintln!("[WARN] Failed to serialize user_words.json: {}", e); }
            crate::log_write(&format!("[WARN] Failed to serialize user_words.json: {}", e));
        }
    }
}
