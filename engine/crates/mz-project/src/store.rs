use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use mz_format::fsio::{atomic_write, clean_stale_temps, load_project, save_project};
use mz_model::{Color, Document, Id, MediaItem, ProjectKind};

use crate::templates::TemplateEntry;
use mz_time::{FrameRate, Ms};

/// Repairs what can be repaired safely (duplicate ids, empty spans, parent loops, bad sizes;
/// see `mz_format::validate`). Returns whether the document changed.
fn repair(doc: &mut Document) -> bool {
    mz_format::validate_and_repair(doc)
        .iter()
        .any(|i| !matches!(i, mz_format::Issue::MissingMedia { .. }))
}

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
    #[serde(default)]
    pub kind: ProjectKind,
    /// When the project was last opened in the editor (epoch ms; 0 = never).
    #[serde(default)]
    pub opened_at: i64,
    /// The document plus the media it uses, in bytes.
    #[serde(default)]
    pub bytes: u64,
    /// The project's group in the library index; filled in by [`ProjectStore::list`].
    #[serde(default, skip_serializing)]
    pub group: Option<String>,
    /// Where a template came from; filled in by [`ProjectStore::list`].
    #[serde(default, skip_serializing)]
    pub template: Option<TemplateEntry>,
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
            kind: doc.header.kind,
            opened_at: 0,
            bytes: 0,
            group: None,
            template: None,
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
        let path = self.document_path(&id);
        save_project(&path, doc)?;
        let mut summary = ProjectSummary::of(doc);
        summary.opened_at = self.read_summary(&id).map_or(0, |s| s.opened_at);
        let media: u64 = doc
            .referenced_media()
            .iter()
            .filter_map(|m| doc.media.get(m))
            .map(|m| m.byte_len)
            .sum();
        summary.bytes = fs::metadata(&path).map_or(0, |m| m.len()) + media;
        self.write_summary(&id, &summary)
    }

    fn read_summary(&self, id: &str) -> Option<ProjectSummary> {
        serde_json::from_slice(&fs::read(self.summary_path(id)).ok()?).ok()
    }

    fn write_summary(&self, id: &str, summary: &ProjectSummary) -> Result<(), StoreError> {
        let bytes = serde_json::to_vec_pretty(summary).expect("summary serialises");
        atomic_write(&self.summary_path(id), &bytes)?;
        Ok(())
    }

    /// Records that the project was opened in the editor. Only the summary changes: opening is
    /// not an edit, so the revision stays (ADR-0020).
    pub fn mark_opened(&self, id: &str, now_ms: i64) -> Result<(), StoreError> {
        let mut summary = self
            .read_summary(id)
            .ok_or_else(|| StoreError::NotFound(id.to_owned()))?;
        summary.opened_at = now_ms;
        self.write_summary(id, &summary)
    }

    pub fn open(&self, id: &str) -> Result<(Document, bool), StoreError> {
        let path = self.document_path(id);
        if !path.exists() && !mz_format::fsio::backup_path(&path).exists() {
            return Err(StoreError::NotFound(id.to_owned()));
        }
        let _ = clean_stale_temps(&self.project_dir(id));
        let (mut doc, from_backup) = load_project(&path)?;
        if repair(&mut doc) {
            self.save(&doc)?;
        }
        // Documents saved before ADR-0023 kept the length they were created with.
        // An empty project keeps the length it was created with.
        let fitted = mz_edit::ops::fit_duration(&mut doc, None);
        // The card is written after the document; a crash between the two leaves an old card.
        let stale = self
            .read_summary(id)
            .is_none_or(|s| s.revision != doc.header.revision || s.title != doc.header.title);
        if stale {
            let _ = self.save(&doc);
        } else if fitted {
            if let Some(mut summary) = self.read_summary(id) {
                summary.duration_ms = doc.root.duration;
                let _ = self.write_summary(id, &summary);
            }
        }
        Ok((doc, from_backup))
    }

    /// Every project, most recently modified first. Unreadable entries are skipped.
    pub fn list(&self) -> Vec<ProjectSummary> {
        let Ok(dir) = fs::read_dir(self.projects_dir()) else {
            return Vec::new();
        };
        let mut out: Vec<ProjectSummary> = dir
            .flatten()
            .filter_map(|e| self.read_summary(&e.file_name().to_string_lossy()))
            .collect();
        let lib = self.library();
        for p in &mut out {
            p.group = lib.group_of(&p.id).map(str::to_owned);
            p.template = lib.templates.get(&p.id).cloned();
        }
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
        self.forget_member(id)
    }

    /// Deletes media files no project uses any more; returns the bytes freed. `keep` holds the
    /// hashes an open, not yet saved project uses. Files written in the last hour are left
    /// alone, as an import may be under way.
    pub fn reclaim_media(&self, keep: &BTreeSet<String>) -> u64 {
        self.reclaim_media_older_than(keep, std::time::Duration::from_secs(3600))
    }

    fn reclaim_media_older_than(&self, keep: &BTreeSet<String>, fresh: std::time::Duration) -> u64 {
        let mut used = keep.clone();
        if let Ok(dir) = fs::read_dir(self.projects_dir()) {
            for e in dir.flatten() {
                let id = e.file_name().to_string_lossy().into_owned();
                // A project that cannot be read keeps everything: never guess.
                let Ok((doc, _)) = load_project(&self.document_path(&id)) else {
                    return 0;
                };
                used.extend(doc.media.values().map(|m| m.sha256.clone()));
            }
        }
        let Ok(media) = fs::read_dir(self.media_dir()) else {
            return 0;
        };
        let mut freed = 0;
        for f in media.flatten() {
            let path = f.path();
            let Some(sha) = path.file_stem().and_then(|s| s.to_str()) else {
                continue;
            };
            let Ok(meta) = f.metadata() else { continue };
            let young = meta
                .modified()
                .ok()
                .and_then(|t| t.elapsed().ok())
                .is_none_or(|age| age < fresh);
            let partial = path.extension().is_some_and(|e| e == "part");
            if !used.contains(sha) && !young && !partial && fs::remove_file(&path).is_ok() {
                freed += meta.len();
            }
        }
        freed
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

    /// Where a media item's file lives: `media/<sha256>.<ext>`.
    pub fn media_path(&self, m: &MediaItem) -> PathBuf {
        let ext = mz_format::package::media_ext(&m.name);
        let path = self.media_dir().join(format!("{}.{ext}", m.sha256));
        if path.exists() {
            return path;
        }
        // Builds before the shared rule stored any extension as it came.
        let raw = Path::new(&m.name)
            .extension()
            .and_then(|e| e.to_str())
            .map(|e| {
                self.media_dir()
                    .join(format!("{}.{}", m.sha256, e.to_ascii_lowercase()))
            });
        match raw {
            Some(old) if old.exists() => old,
            _ => path,
        }
    }

    /// Writes project `id` with the media it uses as an `.mzp` package at `out`.
    pub fn export_package(&self, id: &str, out: &Path) -> Result<(), StoreError> {
        let (doc, _) = self.open(id)?;
        let file = std::io::BufWriter::new(fs::File::create(out)?);
        mz_format::package::write_package(&doc, file, |m| {
            let p = self.media_path(m);
            p.exists().then_some(p)
        })?;
        Ok(())
    }

    /// Imports an `.mzp` package: its media joins this store's (deduplicated by hash) and the
    /// project gets a new id, so importing the same package twice gives two projects. A template
    /// imported this way becomes a project; [`ProjectStore::import_template`] keeps it one.
    pub fn import_package(&self, path: &Path, now_ms: i64) -> Result<Document, StoreError> {
        fs::create_dir_all(self.media_dir())?;
        let imported = mz_format::package::read_package(
            std::io::BufReader::new(fs::File::open(path)?),
            &self.media_dir(),
        )?;
        let mut doc = imported.document;
        repair(&mut doc);
        if doc.header.kind == ProjectKind::Template {
            doc.header.kind = ProjectKind::Project;
        }
        doc.header.id = Id::new();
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
pub(crate) mod tests {
    use super::*;

    pub(crate) fn temp_store(tag: &str) -> ProjectStore {
        let dir = std::env::temp_dir().join(format!("mz-store-{tag}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        ProjectStore::new(dir, "dev-1")
    }

    pub(crate) fn new_project(title: &str) -> NewProject {
        new(title)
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
    fn old_documents_open_with_the_length_of_their_content() {
        let s = temp_store("fit-on-open");
        let mut doc = s.create(&new("Clip"), 1).unwrap();
        // As saved before ADR-0023: a 25 s clip in a 10 s project.
        doc.root
            .elements
            .push(std::sync::Arc::new(mz_model::Element::new(
                "clip",
                mz_time::Lifespan::new(0, 25_000),
                mz_model::content::Content::Null,
            )));
        s.save(&doc).unwrap();
        let id = doc.header.id.to_string();
        assert_eq!(s.list()[0].duration_ms, 5000);
        assert_eq!(s.open(&id).unwrap().0.root.duration, 25_000);
        assert_eq!(s.list()[0].duration_ms, 25_000, "the card shows it too");
        fs::remove_dir_all(s.root()).unwrap();
    }

    #[test]
    fn a_card_left_behind_by_a_crash_is_rebuilt_on_open() {
        let s = temp_store("stale-card");
        let mut doc = s.create(&new("Before"), 1).unwrap();
        let id = doc.header.id.to_string();
        // As if the app died between writing the document and its card.
        doc.header.title = "After".into();
        doc.header.revision += 1;
        mz_format::fsio::save_project(&s.document_path(&id), &doc).unwrap();
        assert_eq!(s.list()[0].title, "Before");
        s.open(&id).unwrap();
        assert_eq!(s.list()[0].title, "After");
        fs::remove_dir_all(s.root()).unwrap();
    }

    #[test]
    fn media_no_project_uses_is_reclaimed() {
        let s = temp_store("reclaim");
        fs::create_dir_all(s.media_dir()).unwrap();
        let mut a = s.create(&new("A"), 1).unwrap();
        let b = s.create(&new("B"), 2).unwrap();
        let mut item = mz_model::fixtures::sample_document()
            .media
            .into_values()
            .next()
            .unwrap();
        item.sha256 = "aa".into();
        a.media.insert(item.id, item.clone());
        s.save(&a).unwrap();
        let used = s.media_path(&item);
        fs::write(&used, b"a").unwrap();
        let orphan = s.media_dir().join("bb.mp4");
        fs::write(&orphan, b"b").unwrap();
        let unsaved = s.media_dir().join("cc.mp4");
        fs::write(&unsaved, b"c").unwrap();
        s.delete(&b.header.id.to_string()).unwrap();
        let keep = BTreeSet::from(["cc".to_string()]);
        // Freshly written files are left alone.
        assert_eq!(s.reclaim_media(&keep), 0);
        assert_eq!(
            s.reclaim_media_older_than(&keep, std::time::Duration::ZERO),
            1
        );
        assert!(used.exists() && unsaved.exists() && !orphan.exists());
        fs::remove_dir_all(s.root()).unwrap();
    }

    #[test]
    fn damaged_documents_are_repaired_on_open_and_import() {
        use mz_model::content::Content;
        use mz_model::Element;
        use std::sync::Arc;
        let s = temp_store("repair");
        let mut doc = s.create(&new("Broken"), 1).unwrap();
        let a = Element::new("a", mz_time::Lifespan::new(0, 1000), Content::Null);
        let mut b = Element::new("b", mz_time::Lifespan::new(2000, 2000), Content::Null);
        b.id = a.id;
        doc.root.elements.push(Arc::new(a));
        doc.root.elements.push(Arc::new(b));
        s.save(&doc).unwrap();
        let id = doc.header.id.to_string();
        let check = |doc: &Document| {
            let [a, b] = [&doc.root.elements[0], &doc.root.elements[1]];
            assert_ne!(a.id, b.id, "ids made unique");
            assert!(b.span.end > b.span.start, "span made non-empty");
        };
        check(&s.open(&id).unwrap().0);
        let (on_disk, _) = load_project(&s.document_path(&id)).unwrap();
        check(&on_disk);

        // A package carrying the damage is repaired as it comes in.
        let mut doc = s.create(&new("Pkg"), 2).unwrap();
        let a = Element::new("a", mz_time::Lifespan::new(0, 1000), Content::Null);
        let mut b = Element::new("b", mz_time::Lifespan::new(500, 100), Content::Null);
        b.id = a.id;
        doc.root.elements.push(Arc::new(a));
        doc.root.elements.push(Arc::new(b));
        let pkg = s.root().join("broken.mzp");
        let file = fs::File::create(&pkg).unwrap();
        mz_format::package::write_package(&doc, file, |_| None).unwrap();
        check(&s.import_package(&pkg, 3).unwrap());
        fs::remove_dir_all(s.root()).unwrap();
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

    #[test]
    fn summaries_carry_kind_size_group_and_opened_time() {
        let s = temp_store("summary");
        let doc = s.create(&new("A"), 100).unwrap();
        let id = doc.header.id.to_string();
        let p = &s.list()[0];
        assert_eq!(
            (p.kind, p.opened_at, p.group.as_deref()),
            (ProjectKind::Project, 0, None)
        );
        assert!(p.bytes > 0, "the document itself counts");

        s.mark_opened(&id, 500).unwrap();
        let (mut doc, _) = s.open(&id).unwrap();
        assert_eq!(s.list()[0].opened_at, 500);
        assert_eq!(doc.header.revision, 0, "opening is not an edit");

        // Saving keeps the opened time; the kind follows the document.
        doc.header.kind = ProjectKind::Element;
        s.save(&doc).unwrap();
        let g = s.create_group("G", 1).unwrap();
        s.assign_group(&id, Some(&g.id)).unwrap();
        let p = &s.list()[0];
        assert_eq!((p.kind, p.opened_at), (ProjectKind::Element, 500));
        assert_eq!(p.group.as_deref(), Some(g.id.as_str()));
        // Summaries written before these fields existed still list.
        fs::write(
            s.project_dir(&id).join("summary.json"),
            br#"{"id":"x","title":"Old","width":1,"height":1,"fps":30.0,"duration_ms":1,"modified_at":1,"revision":0,"elements":0}"#,
        )
        .unwrap();
        assert_eq!(s.list()[0].title, "Old");
        assert!(matches!(
            s.mark_opened("ghost", 1),
            Err(StoreError::NotFound(_))
        ));
        fs::remove_dir_all(s.root()).unwrap();
    }

    #[test]
    fn packages_carry_media_and_import_as_new_projects() {
        let a = temp_store("pkg-a");
        let mut doc = a.create(&new("Trip"), 100).unwrap();
        fs::create_dir_all(a.media_dir()).unwrap();
        let src = a.root().join("clip.png");
        fs::write(&src, b"not really a png, but bytes all the same").unwrap();
        let sha = mz_format::package::sha256_file(&src).unwrap();
        let item = MediaItem {
            id: Id::new(),
            kind: mz_model::MediaKind::Image,
            sha256: sha.clone(),
            name: "clip.png".into(),
            mime: "image/png".into(),
            byte_len: 41,
            width: Some(2),
            height: Some(2),
            rotation: 0,
            duration_ms: None,
            frame_rate: None,
            has_audio: false,
            hdr: false,
        };
        fs::copy(&src, a.media_path(&item)).unwrap();
        doc.media.insert(item.id, item.clone());
        // Packages carry the media elements use.
        let clip = mz_model::Element::new(
            "clip",
            mz_time::Lifespan::new(0, 1000),
            mz_model::content::Content::Media(mz_model::content::MediaContent {
                media: item.id,
                size: mz_model::Vec2::new(2.0, 2.0),
                fit: mz_model::paint::Fit::Fill,
                timing: Default::default(),
                volume: mz_model::Track::fixed(1.0),
                muted: false,
            }),
        );
        doc.root.elements.push(std::sync::Arc::new(clip));
        a.save(&doc).unwrap();
        let pkg = a.root().join("trip.mzp");
        a.export_package(&doc.header.id.to_string(), &pkg).unwrap();

        let b = temp_store("pkg-b");
        let imported = b.import_package(&pkg, 500).unwrap();
        assert_ne!(imported.header.id, doc.header.id);
        assert_eq!(imported.header.title, "Trip");
        assert_eq!(imported.media[&item.id].sha256, sha);
        assert_eq!(
            fs::read(b.media_path(&item)).unwrap(),
            b"not really a png, but bytes all the same"
        );
        assert_eq!(b.list().len(), 1);
        let again = b.import_package(&pkg, 600).unwrap();
        assert_ne!(again.header.id, imported.header.id);
        fs::remove_dir_all(a.root()).unwrap();
        fs::remove_dir_all(b.root()).unwrap();
    }
}
