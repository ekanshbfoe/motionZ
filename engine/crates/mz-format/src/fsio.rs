//! Crash-safe file writes (spec 08 §2.1; PLAN.md P3).
//!
//! `save_project` writes `path.tmp-<pid>`, fsyncs it, keeps the previous good file as
//! `path.bak` (hard link), renames the temp file over `path`, then fsyncs the directory. At every
//! instant `path` holds either the old or the new complete document.

use std::fs::{self, File};
use std::io::Write;
use std::path::{Path, PathBuf};

use mz_model::Document;

use crate::codec::{decode, encode};
use crate::error::FormatError;

fn sibling(path: &Path, suffix: &str) -> PathBuf {
    let mut name = path.file_name().unwrap_or_default().to_os_string();
    name.push(suffix);
    path.with_file_name(name)
}

pub fn backup_path(path: &Path) -> PathBuf {
    sibling(path, ".bak")
}

fn sync_dir(dir: &Path) -> std::io::Result<()> {
    // Directory fsync makes the rename durable; not supported everywhere, so best effort.
    match File::open(dir) {
        Ok(d) => d.sync_all().or(Ok(())),
        Err(_) => Ok(()),
    }
}

/// Writes `bytes` to `path` atomically, keeping the previous version as `path.bak`.
pub fn atomic_write(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
    let dir = path
        .parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or(Path::new("."));
    fs::create_dir_all(dir)?;
    let tmp = sibling(path, &format!(".tmp-{}", std::process::id()));
    {
        let mut f = File::create(&tmp)?;
        f.write_all(bytes)?;
        f.sync_all()?;
    }
    if path.exists() {
        let bak = backup_path(path);
        let _ = fs::remove_file(&bak);
        if fs::hard_link(path, &bak).is_err() {
            fs::copy(path, &bak)?;
        }
    }
    fs::rename(&tmp, path)?;
    sync_dir(dir)
}

pub fn save_project(path: &Path, doc: &Document) -> Result<(), FormatError> {
    atomic_write(path, &encode(doc)).map_err(FormatError::Io)
}

/// Loads `path`, falling back to `path.bak` when the main file is missing or unreadable.
/// Returns the document and whether the backup was used.
pub fn load_project(path: &Path) -> Result<(Document, bool), FormatError> {
    match fs::read(path)
        .map_err(FormatError::Io)
        .and_then(|b| decode(&b))
    {
        Ok(doc) => Ok((doc, false)),
        Err(primary) => {
            let bak = backup_path(path);
            match fs::read(&bak) {
                Ok(b) => decode(&b).map(|d| (d, true)).map_err(|_| primary),
                Err(_) => Err(primary),
            }
        }
    }
}

/// Removes temporary files left behind by an interrupted save in `dir`.
pub fn clean_stale_temps(dir: &Path) -> std::io::Result<usize> {
    let mut removed = 0;
    for entry in fs::read_dir(dir)? {
        let entry = entry?;
        if entry.file_name().to_string_lossy().contains(".tmp-") {
            fs::remove_file(entry.path())?;
            removed += 1;
        }
    }
    Ok(removed)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::fixtures::sample_document;

    fn temp_dir(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("mz-format-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    #[test]
    fn save_load_and_backup() {
        let dir = temp_dir("save");
        let path = dir.join("project.json");
        let mut doc = sample_document();
        save_project(&path, &doc).unwrap();
        doc.header.revision = 1;
        save_project(&path, &doc).unwrap();
        let (loaded, from_backup) = load_project(&path).unwrap();
        assert_eq!(loaded.header.revision, 1);
        assert!(!from_backup);
        assert_eq!(
            decode(&fs::read(backup_path(&path)).unwrap())
                .unwrap()
                .header
                .revision,
            0
        );
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn crash_before_rename_keeps_old_document() {
        let dir = temp_dir("crash");
        let path = dir.join("project.json");
        let doc = sample_document();
        save_project(&path, &doc).unwrap();
        // Simulate a crash after writing a partial temp file but before the rename.
        fs::write(sibling(&path, ".tmp-4242"), &encode(&doc)[..100]).unwrap();
        assert_eq!(load_project(&path).unwrap().0, doc);
        assert_eq!(clean_stale_temps(&dir).unwrap(), 1);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn corrupt_main_file_falls_back_to_backup() {
        let dir = temp_dir("corrupt");
        let path = dir.join("project.json");
        let doc = sample_document();
        save_project(&path, &doc).unwrap();
        save_project(&path, &doc).unwrap();
        fs::write(&path, b"{ truncated").unwrap();
        let (loaded, from_backup) = load_project(&path).unwrap();
        assert!(from_backup);
        assert_eq!(loaded, doc);
        fs::remove_dir_all(dir).unwrap();
    }
}
