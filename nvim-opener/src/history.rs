use std::fs;
use std::path::PathBuf;

use chrono::Utc;
use schemars::JsonSchema;
use serde::{Deserialize, Serialize};

const MAX_HISTORY_GROUPS: usize = 30;

#[derive(Debug, Clone, Serialize, Deserialize, JsonSchema)]
#[serde(rename_all = "camelCase")]
pub struct LinkItem {
    pub path: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub line: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub end_line: Option<u32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub label: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub description: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct HistoryGroup {
    pub timestamp: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub title: Option<String>,
    pub links: Vec<LinkItem>,
}

#[derive(Clone)]
pub struct HistoryStore {
    data_dir: PathBuf,
}

impl HistoryStore {
    pub fn new(data_dir: PathBuf) -> Self {
        Self { data_dir }
    }

    fn file_path(&self) -> PathBuf {
        self.data_dir.join("history.json")
    }

    pub fn load(&self) -> Vec<HistoryGroup> {
        let Ok(bytes) = fs::read(self.file_path()) else {
            return Vec::new();
        };
        serde_json::from_slice(&bytes).unwrap_or_default()
    }

    pub fn save(&self, groups: &[HistoryGroup]) {
        if fs::create_dir_all(&self.data_dir).is_err() {
            return;
        }
        let trimmed = if groups.len() > MAX_HISTORY_GROUPS {
            &groups[..MAX_HISTORY_GROUPS]
        } else {
            groups
        };
        let Ok(bytes) = serde_json::to_vec(trimmed) else {
            return;
        };
        let target = self.file_path();
        let tmp = self.data_dir.join("history.json.tmp");
        if fs::write(&tmp, bytes).is_ok() {
            let _ = fs::rename(&tmp, &target);
        }
    }

    pub fn push(&self, title: Option<String>, links: Vec<LinkItem>) {
        if links.is_empty() {
            return;
        }
        let mut groups = self.load();
        groups.insert(
            0,
            HistoryGroup {
                timestamp: Utc::now().to_rfc3339(),
                title: title.filter(|t| !t.is_empty()),
                links,
            },
        );
        self.save(&groups);
    }

    pub fn clear(&self) {
        self.save(&[]);
    }
}
