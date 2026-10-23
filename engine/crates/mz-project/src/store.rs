use std::fs;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use mz_format::fsio::{atomic_write, clean_stale_temps, load_project, save_project};
use mz_model::{Color, Document, Id};
use mz_time::{FrameRate, Ms};

/// Listing entry, stored next to each project so the home screen never parses whole documents.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ProjectSummary {
    pub id: String,
    pub title: String,
    pub width: u32,
    pub height: u32,
    pub fps: f64,
    pub duration_ms: Ms,
    pub modified_at: i64,
    pub revision: u64,
    pub elements: usize,
}

impl ProjectSummary {
    pub fn of(doc: &Document) -> Self {
        ProjectSummary {
            id: doc.header.id.to_string(),
            title: doc.header.title.clone(),
            width: doc.root.width,
            height: doc.root.height,
            fps: doc.root.frame_rate.as_f64(),
            duration_ms: doc.root.duration,
            modified_at: doc.header.modified_at,
            revision: doc.header.revision,
            elements: doc.root.elements.len(),
        }
    }
}

/// Parameters of the create-project sheet.
#[derive(Clone, Debug, PartialEq)]
pub struct NewProject {
    pub title: String,
    pub width: u32,
    pub height: u32,
    pub frame_rate: FrameRate,
    pub duration_ms: Ms,
    pub background: Color,
}

/// One user's projects and media (`<root>` is `users/<userId>`).
#[derive(Clone, Debug)]
pub struct ProjectStore {
    root: PathBuf,
    device_id: String,
}

#[derive(Debug)]
pub enum StoreError {
    Io(std::io::Error),
    Format(mz_format::FormatError),
    NotFound(String),
}

impl std::fmt::Display for StoreError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            StoreError::Io(e) => write!(f, "storage: {e}"),
            StoreError::Format(e) => write!(f, "{e}"),
            StoreError::NotFound(id) => write!(f, "project {id} not found"),
        }
    }
}

impl std::error::Error for StoreError {}

impl From<std::io::Error> for StoreError {
    fn from(e: std::io::Error) -> Self {
        StoreError::Io(e)
    }
}

impl From<mz_format::FormatError> for StoreError {
    fn from(e: mz_format::FormatError) -> Self {
        StoreError::Format(e)
    }
}

impl ProjectStore {
    pub fn new(root: impl Into<PathBuf>, device_id: impl Into<String>) -> Self {
        ProjectStore {
            root: root.into(),
            device_id: device_id.into(),
        }
    }

    pub fn root(&self) -> &Path {
        &self.root
    }

    pub fn device_id(&self) -> &str {
        &self.device_id
    }

    pub fn projects_dir(&self) -> PathBuf {
        self.root.join("projects")
    }

    pub fn media_dir(&self) -> PathBuf {
        self.root.join("media")
    }

    pub fn project_dir(&self, id: &str) -> PathBuf {
        self.projects_dir().join(id)
    }

    pub fn document_path(&self, id: &str) -> PathBuf {
        self.project_dir(id).join("project.json")
    }

    fn summary_path(&self, id: &str) -> PathBuf {
        self.project_dir(id).join("summary.json")
    }

    /// Creates a project and returns its document.
    pub fn create(&self, p: &NewProject, now_ms: i64) -> Result<Document, StoreError> {
        let mut doc = Document::new(
            &p.title,
            p.width,
            p.height,
            p.frame_rate,
            p.duration_ms,
            now_ms,
            &self.device_id,
        );
        doc.root.background = p.background;
        self.save(&doc)?;
        Ok(doc)
    }

    /// Saves the document and its listing summary atomically.
    pub fn save(&self, doc: &Document) -> Result<(), StoreError> {
        let id = doc.header.id.to_string();
        save_project(&self.document_path(&id), doc)?;
        let summary =
            serde_json::to_vec_pretty(&ProjectSummary::of(doc)).expect("summary serialises");
        atomic_write(&self.summary_path(&id), &summary)?;
        Ok(())
    }

    pub fn open(&self, id: &str) -> Result<(Document, bool), StoreError> {
        let path = self.document_path(id);
        if !path.exists() && !mz_format::fsio::backup_path(&path).exists() {
            return Err(StoreError::NotFound(id.to_owned()));
        }
        let _ = clean_stale_temps(&self.project_dir(id));
        Ok(load_project(&path)?)
    }

    /// Every project, most recently modified first. Unreadable entries are skipped.
    pub fn list(&self) -> Vec<ProjectSummary> {
        let Ok(dir) = fs::read_dir(self.projects_dir()) else {
            return Vec::new();
        };
        let mut out: Vec<ProjectSummary> = dir
            .flatten()
            .filter_map(|e| {
                let id = e.file_name().to_string_lossy().into_owned();
                let bytes = fs::read(self.summary_path(&id)).ok()?;
                serde_json::from_slice(&bytes).ok()
            })
            .collect();
        out.sort_by(|a, b| {
            b.modified_at
                .cmp(&a.modified_at)
                .then(a.title.cmp(&b.title))
        });
        out
    }

    pub fn delete(&self, id: &str) -> Result<(), StoreError> {
        let dir = self.project_dir(id);
        if !dir.exists() {
            return Err(StoreError::NotFound(id.to_owned()));
        }
        fs::remove_dir_all(dir)?;
        Ok(())
    }

    /// Copies a project under a new id and title.
    pub fn duplicate(&self, id: &str, title: &str, now_ms: i64) -> Result<Document, StoreError> {
        let (mut doc, _) = self.open(id)?;
        doc.header.id = Id::new();
        doc.header.title = title.to_owned();
        doc.header.created_at = now_ms;
        doc.header.modified_at = now_ms;
        doc.header.revision = 0;
        doc.header.device_id = self.device_id.clone();
        self.save(&doc)?;
        Ok(doc)
    }

    pub fn rename(&self, id: &str, title: &str, now_ms: i64) -> Result<(), StoreError> {
        let (mut doc, _) = self.open(id)?;
        doc.header.title = title.to_owned();
        doc.header.modified_at = now_ms;
        doc.header.revision += 1;
        self.save(&doc)
    }
}

#[cfg(test)]
pub(crate) use tests::temp_store;

#[cfg(test)]
mod tests {
    use super::*;

    pub(crate) fn temp_store(tag: &str) -> ProjectStore {
        let dir = std::env::temp_dir().join(format!("mz-store-{tag}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        ProjectStore::new(dir, "dev-1")
    }

    fn new(title: &str) -> NewProject {
        NewProject {
            title: title.into(),
            width: 1080,
            height: 1920,
            frame_rate: FrameRate::FPS_30,
            duration_ms: 5000,
            background: Color::BLACK,
        }
    }

    #[test]
    fn create_list_rename_duplicate_delete() {
        let s = temp_store("crud");
        let a = s.create(&new("A"), 100).unwrap();
        let b = s.create(&new("B"), 200).unwrap();
        let list = s.list();
        assert_eq!(
            list.iter().map(|p| p.title.as_str()).collect::<Vec<_>>(),
            ["B", "A"]
        );
        assert_eq!(list[0].width, 1080);
        s.rename(&a.header.id.to_string(), "A2", 300).unwrap();
        assert_eq!(s.list()[0].title, "A2");
        let c = s
            .duplicate(&b.header.id.to_string(), "B copy", 400)
            .unwrap();
        assert_ne!(c.header.id, b.header.id);
        assert_eq!(s.list().len(), 3);
        s.delete(&a.header.id.to_string()).unwrap();
        assert_eq!(s.list().len(), 2);
        assert!(matches!(
            s.open(&a.header.id.to_string()),
            Err(StoreError::NotFound(_))
        ));
        assert_eq!(
            s.open(&c.header.id.to_string()).unwrap().0.header.device_id,
            "dev-1"
        );
        fs::remove_dir_all(s.root()).unwrap();
    }
}
