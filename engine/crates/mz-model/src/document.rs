//! A project: header, root scene and media table (ADR-0008, ADR-0010).

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use mz_time::{FrameRate, Ms};

use crate::ids::Id;
use crate::scene::Scene;

/// The current document format version. Older versions are migrated by `mz-format`.
pub const FORMAT_VERSION: u32 = 1;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Header {
    pub format: u32,
    pub id: Id,
    pub title: String,
    /// Epoch milliseconds.
    pub created_at: i64,
    pub modified_at: i64,
    /// Increases by one on every committed edit; the basis for future sync conflict detection.
    pub revision: u64,
    /// The device that made the last change.
    pub device_id: String,
    /// Account that owns the project; `None` for the local guest.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub owner_id: Option<String>,
    /// Timeline position used for the project thumbnail.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub thumbnail_at: Option<Ms>,
    /// A project, an element kept to be inserted into projects (ADR-0020) or a template
    /// (ADR-0022).
    #[serde(default, skip_serializing_if = "ProjectKind::is_project")]
    pub kind: ProjectKind,
}

/// What a document is for. Older documents have no kind and are projects.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum ProjectKind {
    #[default]
    Project,
    /// A reusable piece (a logo sting, a lower third) inserted into projects as a nested scene.
    Element,
    /// Kept in Your templates; new projects are copied from it (ADR-0022).
    Template,
}

impl ProjectKind {
    pub fn is_project(&self) -> bool {
        *self == ProjectKind::Project
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum MediaKind {
    Video,
    Image,
    /// Animated image (GIF, animated WebP).
    AnimatedImage,
    Audio,
    Font,
    /// A colour lookup table (`.cube`) for the LUT effect.
    Lut,
}

/// A media item referenced by the project, addressed by content hash (ADR-0010).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MediaItem {
    pub id: Id,
    pub kind: MediaKind,
    /// Lower-case hex SHA-256 of the file's bytes.
    pub sha256: String,
    pub name: String,
    pub mime: String,
    pub byte_len: u64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub width: Option<u32>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub height: Option<u32>,
    /// Clockwise display rotation in degrees (0, 90, 180, 270).
    #[serde(default)]
    pub rotation: u16,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub duration_ms: Option<Ms>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub frame_rate: Option<FrameRate>,
    #[serde(default)]
    pub has_audio: bool,
    #[serde(default)]
    pub hdr: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Document {
    pub header: Header,
    pub root: Scene,
    #[serde(default)]
    pub media: BTreeMap<Id, MediaItem>,
}

impl Document {
    pub fn new(
        title: impl Into<String>,
        width: u32,
        height: u32,
        frame_rate: FrameRate,
        duration: Ms,
        now_ms: i64,
        device_id: impl Into<String>,
    ) -> Self {
        Document {
            header: Header {
                format: FORMAT_VERSION,
                id: Id::new(),
                title: title.into(),
                created_at: now_ms,
                modified_at: now_ms,
                revision: 0,
                device_id: device_id.into(),
                owner_id: None,
                thumbnail_at: None,
                kind: ProjectKind::Project,
            },
            root: Scene::new(width, height, frame_rate, duration),
            media: BTreeMap::new(),
        }
    }

    /// Media referenced anywhere in the project.
    pub fn referenced_media(&self) -> std::collections::BTreeSet<Id> {
        use crate::content::{Content, FontSource};
        use crate::effect::Param;
        use crate::paint::Fill;
        let mut out = std::collections::BTreeSet::new();
        self.root.walk(&mut |e, _| {
            match &e.content {
                Content::Media(m) => {
                    out.insert(m.media);
                }
                Content::Audio(a) => {
                    out.insert(a.media);
                }
                Content::Shape(s) => {
                    if let Fill::Media { media, .. } = &s.fill {
                        out.insert(*media);
                    }
                }
                Content::Text(t) => {
                    if let Fill::Media { media, .. } = &t.fill {
                        out.insert(*media);
                    }
                    if t.style.font.source == FontSource::User {
                        out.extend(t.style.font.media);
                    }
                }
                _ => {}
            }
            for fx in &e.effects {
                for p in fx.params.values() {
                    if let Param::Media(Some(id)) = p {
                        out.insert(*id);
                    }
                }
            }
        });
        out
    }
}
