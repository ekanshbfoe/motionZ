//! `.mzp` packages: a zip holding `manifest.json`, `project.json` and `media/<sha256>.<ext>`.
//!
//! Import never trusts the archive: entry names must match the expected layout (no zip-slip),
//! sizes are bounded, and every media file's SHA-256 must match the document's media table.

use std::collections::BTreeMap;
use std::fs::{self, File};
use std::io::{self, Read, Seek, Write};
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipArchive, ZipWriter};

use mz_model::{Document, MediaItem};

use crate::codec::{decode, encode};
use crate::error::FormatError;

pub const MANIFEST: &str = "manifest.json";
pub const PROJECT: &str = "project.json";
pub const PACKAGE_VERSION: u32 = 1;
const MAX_ENTRIES: usize = 10_000;
const MAX_PROJECT_BYTES: u64 = 64 << 20;
const MAX_TOTAL_BYTES: u64 = 16 << 30;

#[derive(Serialize, Deserialize, Debug, PartialEq)]
pub struct Manifest {
    pub package: u32,
    pub app: String,
    pub media: Vec<ManifestMedia>,
}

#[derive(Serialize, Deserialize, Debug, PartialEq)]
pub struct ManifestMedia {
    pub sha256: String,
    pub path: String,
    pub byte_len: u64,
}

/// The extension a medium is stored and packaged under: its file name's, lower-cased, when it
/// is 1 to 8 ASCII letters or digits; `bin` otherwise. The media store and packages share it,
/// so a file imported from a package is found where the project looks for it.
pub fn media_ext(name: &str) -> String {
    Path::new(name)
        .extension()
        .and_then(|e| e.to_str())
        .map(|e| e.to_ascii_lowercase())
        .filter(|e| (1..=8).contains(&e.len()) && e.bytes().all(|b| b.is_ascii_alphanumeric()))
        .unwrap_or_else(|| "bin".into())
}

fn media_entry_name(m: &MediaItem) -> String {
    format!("media/{}.{}", m.sha256, media_ext(&m.name))
}

fn valid_media_name(name: &str) -> bool {
    let Some(rest) = name.strip_prefix("media/") else {
        return false;
    };
    let (hash, ext) = rest.split_once('.').unwrap_or((rest, ""));
    hash.len() == 64
        && hash
            .bytes()
            .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
        && ext.len() <= 8
        && ext.bytes().all(|b| b.is_ascii_alphanumeric())
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

/// SHA-256 of a file, streamed.
pub fn sha256_file(path: &Path) -> io::Result<String> {
    let mut f = File::open(path)?;
    let mut h = Sha256::new();
    let mut buf = vec![0u8; 1 << 16];
    loop {
        let n = f.read(&mut buf)?;
        if n == 0 {
            break;
        }
        h.update(&buf[..n]);
    }
    Ok(hex(&h.finalize()))
}

/// Writes a package. `locate` gives the on-device path of each referenced media item; media
/// that is not referenced by the document is left out.
pub fn write_package<W: Write + Seek>(
    doc: &Document,
    out: W,
    locate: impl Fn(&MediaItem) -> Option<PathBuf>,
) -> Result<(), FormatError> {
    let mut zip = ZipWriter::new(out);
    let deflate = SimpleFileOptions::default().compression_method(CompressionMethod::Deflated);
    // Media is already compressed: store it.
    let stored = SimpleFileOptions::default()
        .compression_method(CompressionMethod::Stored)
        .large_file(true);
    let referenced = doc.referenced_media();
    let mut manifest = Manifest {
        package: PACKAGE_VERSION,
        app: "motionZ".into(),
        media: Vec::new(),
    };
    let mut packed = doc.clone();
    packed.media.retain(|id, _| referenced.contains(id));
    for m in packed.media.values() {
        let src = locate(m).ok_or_else(|| {
            FormatError::Package(format!("media {} is not available on this device", m.name))
        })?;
        let name = media_entry_name(m);
        zip.start_file(&name, stored).map_err(zip_err)?;
        let mut f = File::open(&src)?;
        let n = io::copy(&mut f, &mut zip)?;
        manifest.media.push(ManifestMedia {
            sha256: m.sha256.clone(),
            path: name,
            byte_len: n,
        });
    }
    zip.start_file(PROJECT, deflate).map_err(zip_err)?;
    zip.write_all(&encode(&packed))?;
    zip.start_file(MANIFEST, deflate).map_err(zip_err)?;
    zip.write_all(&serde_json::to_vec_pretty(&manifest).expect("manifest serialises"))?;
    zip.finish().map_err(zip_err)?;
    Ok(())
}

fn zip_err(e: zip::result::ZipError) -> FormatError {
    FormatError::Package(e.to_string())
}

/// An imported package: the document and where each media file was extracted, by SHA-256.
pub struct Imported {
    pub document: Document,
    pub media_files: BTreeMap<String, PathBuf>,
}

/// Reads and verifies a package, extracting media into `media_dir` as `<sha256>.<ext>`.
pub fn read_package<R: Read + Seek>(input: R, media_dir: &Path) -> Result<Imported, FormatError> {
    let mut zip = ZipArchive::new(input).map_err(zip_err)?;
    if zip.len() > MAX_ENTRIES {
        return Err(FormatError::Package("too many entries".into()));
    }
    let mut total = 0u64;
    for i in 0..zip.len() {
        let f = zip.by_index(i).map_err(zip_err)?;
        let name = f.name().to_owned();
        if f.is_dir() {
            continue;
        }
        if name != MANIFEST && name != PROJECT && !valid_media_name(&name) {
            return Err(FormatError::Package(format!("unexpected entry {name:?}")));
        }
        total = total.saturating_add(f.size());
    }
    if total > MAX_TOTAL_BYTES {
        return Err(FormatError::Package("package is too large".into()));
    }
    let project = read_entry(&mut zip, PROJECT, MAX_PROJECT_BYTES)?;
    let manifest: Manifest = serde_json::from_slice(&read_entry(&mut zip, MANIFEST, 1 << 20)?)
        .map_err(|e| FormatError::Package(format!("manifest: {e}")))?;
    if manifest.package > PACKAGE_VERSION {
        return Err(FormatError::TooNew {
            found: manifest.package,
            supported: PACKAGE_VERSION,
        });
    }
    let document = decode(&project)?;
    fs::create_dir_all(media_dir)?;
    let mut media_files = BTreeMap::new();
    // Files this import created, removed again if it fails half way.
    let mut created = Vec::new();
    let result = extract_media(
        &mut zip,
        &document,
        media_dir,
        &mut media_files,
        &mut created,
    );
    if let Err(e) = result {
        for f in created {
            let _ = fs::remove_file(f);
        }
        return Err(e);
    }
    Ok(Imported {
        document,
        media_files,
    })
}

/// Streams each media entry to disk, checking what is actually inflated: sizes in the zip
/// directory are the package's own claims, so a crafted entry could otherwise fill the device
/// before its hash is checked.
fn extract_media<R: Read + Seek>(
    zip: &mut ZipArchive<R>,
    document: &Document,
    media_dir: &Path,
    media_files: &mut BTreeMap<String, PathBuf>,
    created: &mut Vec<PathBuf>,
) -> Result<(), FormatError> {
    let mut total = 0u64;
    for m in document.media.values() {
        let name = media_entry_name(m);
        let mut entry = zip
            .by_name(&name)
            .map_err(|_| FormatError::Package(format!("missing media {name}")))?;
        let dest = media_dir.join(name.trim_start_matches("media/"));
        let tmp = dest.with_extension("part");
        let mut h = Sha256::new();
        let mut written = 0u64;
        let copied = (|| -> Result<(), FormatError> {
            let mut out = File::create(&tmp)?;
            let mut buf = vec![0u8; 1 << 16];
            loop {
                let n = entry.read(&mut buf)?;
                if n == 0 {
                    break;
                }
                written += n as u64;
                total += n as u64;
                if written > m.byte_len || total > MAX_TOTAL_BYTES {
                    return Err(FormatError::Package(format!(
                        "media {name} is larger than the package says"
                    )));
                }
                h.update(&buf[..n]);
                out.write_all(&buf[..n])?;
            }
            out.sync_all()?;
            Ok(())
        })();
        if let Err(e) = copied {
            let _ = fs::remove_file(&tmp);
            return Err(e);
        }
        if hex(&h.finalize()) != m.sha256 {
            let _ = fs::remove_file(&tmp);
            return Err(FormatError::Package(format!(
                "media {name} is corrupt (hash mismatch)"
            )));
        }
        if !dest.exists() {
            created.push(dest.clone());
        }
        fs::rename(&tmp, &dest)?;
        media_files.insert(m.sha256.clone(), dest);
    }
    Ok(())
}

fn read_entry<R: Read + Seek>(
    zip: &mut ZipArchive<R>,
    name: &str,
    limit: u64,
) -> Result<Vec<u8>, FormatError> {
    let f = zip
        .by_name(name)
        .map_err(|_| FormatError::Package(format!("missing {name}")))?;
    if f.size() > limit {
        return Err(FormatError::Package(format!("{name} is too large")));
    }
    let mut buf = Vec::with_capacity(f.size() as usize);
    f.take(limit + 1).read_to_end(&mut buf)?;
    if buf.len() as u64 > limit {
        return Err(FormatError::Package(format!("{name} is too large")));
    }
    Ok(buf)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::fixtures::sample_document;
    use mz_model::Id;
    use std::io::Cursor;

    fn setup(tag: &str) -> (PathBuf, Document) {
        let dir = std::env::temp_dir().join(format!("mz-pkg-{tag}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        let bytes = b"not really a video, but bytes all the same".to_vec();
        let src = dir.join("clip.mp4");
        fs::write(&src, &bytes).unwrap();
        let mut doc = sample_document();
        let m = doc.media.get_mut(&Id::from_u128(10)).unwrap();
        m.sha256 = sha256_file(&src).unwrap();
        (dir, doc)
    }

    #[test]
    fn round_trip_with_media() {
        let (dir, doc) = setup("rt");
        let mut buf = Cursor::new(Vec::new());
        write_package(&doc, &mut buf, |_| Some(dir.join("clip.mp4"))).unwrap();
        buf.set_position(0);
        let imported = read_package(buf, &dir.join("out")).unwrap();
        assert_eq!(imported.document, doc);
        let path = &imported.media_files[&doc.media[&Id::from_u128(10)].sha256];
        assert_eq!(
            fs::read(path).unwrap(),
            fs::read(dir.join("clip.mp4")).unwrap()
        );
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn media_larger_than_declared_is_refused_and_cleaned_up() {
        let (dir, mut doc) = setup("bomb");
        let m = doc.media.get_mut(&Id::from_u128(10)).unwrap();
        m.byte_len = 5;
        let mut buf = Cursor::new(Vec::new());
        write_package(&doc, &mut buf, |_| Some(dir.join("clip.mp4"))).unwrap();
        buf.set_position(0);
        let out = dir.join("out");
        let Err(e) = read_package(buf, &out) else {
            panic!("imported an oversized entry")
        };
        let e = e.to_string();
        assert!(e.contains("larger than the package says"), "{e}");
        assert_eq!(
            fs::read_dir(&out).unwrap().count(),
            0,
            "nothing left behind"
        );
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn rejects_hash_mismatch() {
        let (dir, mut doc) = setup("hash");
        let mut buf = Cursor::new(Vec::new());
        write_package(&doc, &mut buf, |_| Some(dir.join("clip.mp4"))).unwrap();
        // Same package, but claim a different hash for the media inside.
        doc.media.get_mut(&Id::from_u128(10)).unwrap().sha256 = "0".repeat(64);
        let mut tampered = Cursor::new(Vec::new());
        fs::write(dir.join("clip2.mp4"), b"different").unwrap();
        // Write a package whose project claims hash 000… while carrying other bytes under that name.
        {
            let mut zip = ZipWriter::new(&mut tampered);
            let o = SimpleFileOptions::default();
            zip.start_file(format!("media/{}.mp4", "0".repeat(64)), o)
                .unwrap();
            zip.write_all(b"different").unwrap();
            zip.start_file(PROJECT, o).unwrap();
            zip.write_all(&encode(&doc)).unwrap();
            zip.start_file(MANIFEST, o).unwrap();
            zip.write_all(br#"{"package":1,"app":"x","media":[]}"#)
                .unwrap();
            zip.finish().unwrap();
        }
        tampered.set_position(0);
        assert!(
            matches!(read_package(tampered, &dir.join("out")), Err(FormatError::Package(m)) if m.contains("hash"))
        );
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn rejects_path_traversal_entries() {
        let (dir, doc) = setup("slip");
        let mut buf = Cursor::new(Vec::new());
        {
            let mut zip = ZipWriter::new(&mut buf);
            let o = SimpleFileOptions::default();
            zip.start_file("../../evil.sh", o).unwrap();
            zip.write_all(b"rm -rf").unwrap();
            zip.start_file(PROJECT, o).unwrap();
            zip.write_all(&encode(&doc)).unwrap();
            zip.finish().unwrap();
        }
        buf.set_position(0);
        assert!(
            matches!(read_package(buf, &dir.join("out")), Err(FormatError::Package(m)) if m.contains("unexpected entry"))
        );
        assert!(!dir.join("../evil.sh").exists());
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn entry_name_rules() {
        assert!(valid_media_name(&format!("media/{}.mp4", "a".repeat(64))));
        assert!(!valid_media_name(&format!(
            "media/{}.mp4/../x",
            "a".repeat(64)
        )));
        assert!(!valid_media_name("media/abc.mp4"));
        assert!(!valid_media_name(&format!(
            "media/{}.toolongext",
            "a".repeat(64)
        )));
    }
}
