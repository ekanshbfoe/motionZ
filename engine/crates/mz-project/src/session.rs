use std::collections::BTreeSet;
use std::path::Path;
use std::sync::Arc;

use mz_edit::{ops, EditError, Editor};
use mz_model::content::{
    AudioContent, BrushStroke, Content, DrawingContent, FontRef, Geometry, MediaContent,
    ShapeContent, TextContent, TextStyle,
};
use mz_model::effect::Param;
use mz_model::paint::{Fill, Fit};
use mz_model::{
    ClipTiming, Color, Document, Easing, Element, Id, MediaItem, MediaKind, Track, Transform, Vec2,
    Vec3,
};
use mz_time::{Lifespan, Ms};

use crate::effects;
use crate::store::{ProjectStore, StoreError};
use crate::style::{add_brush_stroke, apply_style, StylePatch};

#[derive(Debug)]
pub enum SessionError {
    Store(StoreError),
    Edit(EditError),
    Io(std::io::Error),
    Invalid(String),
}

impl std::fmt::Display for SessionError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            SessionError::Store(e) => e.fmt(f),
            SessionError::Edit(e) => e.fmt(f),
            SessionError::Io(e) => write!(f, "i/o: {e}"),
            SessionError::Invalid(m) => f.write_str(m),
        }
    }
}

impl std::error::Error for SessionError {}

impl From<StoreError> for SessionError {
    fn from(e: StoreError) -> Self {
        SessionError::Store(e)
    }
}

impl From<EditError> for SessionError {
    fn from(e: EditError) -> Self {
        SessionError::Edit(e)
    }
}

impl From<std::io::Error> for SessionError {
    fn from(e: std::io::Error) -> Self {
        SessionError::Io(e)
    }
}

type Result<T> = std::result::Result<T, SessionError>;

/// Facts about an imported file (from the platform probe).
#[derive(Clone, Debug, PartialEq)]
pub struct MediaFacts {
    pub kind: MediaKind,
    pub mime: String,
    pub width: Option<u32>,
    pub height: Option<u32>,
    pub rotation: u16,
    pub duration_ms: Option<Ms>,
    pub fps: Option<f64>,
    pub has_audio: bool,
    pub hdr: bool,
}

/// Built-in shapes the add-layer menu offers.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ShapeKind {
    Rectangle,
    RoundedRectangle,
    Ellipse,
}

/// How layers follow a change of canvas size (Project settings).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Reframe {
    /// The whole layout scales to fit inside the new frame, centred: nothing is lost.
    Fit,
    /// The layout scales to cover the new frame, centred: edges may be cropped.
    Fill,
    /// Layers keep their pixel size and are re-centred.
    Keep,
}

/// Properties the inspector can set (and keyframe).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Property {
    Position,
    Anchor,
    Scale,
    Rotation,
    Opacity,
    FillColor,
    TextSize,
    Volume,
    StrokeWidth,
    StrokeColor,
    TrimStart,
    TrimEnd,
    TrimOffset,
    LetterSpacing,
    LineSpacing,
    CornerRadius,
    ShadowBlur,
    ShadowColor,
    ShadowOffset,
    GlowRadius,
    GlowIntensity,
    GlowColor,
    /// Position along z (px, away from the viewer).
    Depth,
    /// 3D tilt about x and y (degrees).
    Tilt,
    /// Shear along x and y (degrees).
    Skew,
    /// A camera's field of view (degrees).
    Fov,
    /// Media time shown (ms) for a clip with a time remap.
    TimeRemap,
    /// How far a morph has gone (0..1).
    Morph,
    /// Where along its path a following element is (0..1).
    Follow,
}

impl Property {
    /// Every property with its edit-API name.
    pub const ALL: [(Property, &'static str); 29] = [
        (Property::Position, "position"),
        (Property::Anchor, "anchor"),
        (Property::Scale, "scale"),
        (Property::Rotation, "rotation"),
        (Property::Opacity, "opacity"),
        (Property::FillColor, "fillColor"),
        (Property::TextSize, "textSize"),
        (Property::Volume, "volume"),
        (Property::StrokeWidth, "strokeWidth"),
        (Property::StrokeColor, "strokeColor"),
        (Property::TrimStart, "trimStart"),
        (Property::TrimEnd, "trimEnd"),
        (Property::TrimOffset, "trimOffset"),
        (Property::LetterSpacing, "letterSpacing"),
        (Property::LineSpacing, "lineSpacing"),
        (Property::CornerRadius, "cornerRadius"),
        (Property::ShadowBlur, "shadowBlur"),
        (Property::ShadowColor, "shadowColor"),
        (Property::ShadowOffset, "shadowOffset"),
        (Property::GlowRadius, "glowRadius"),
        (Property::GlowIntensity, "glowIntensity"),
        (Property::GlowColor, "glowColor"),
        (Property::Depth, "depth"),
        (Property::Tilt, "tilt"),
        (Property::Skew, "skew"),
        (Property::Fov, "fov"),
        (Property::TimeRemap, "timeRemap"),
        (Property::Morph, "morph"),
        (Property::Follow, "follow"),
    ];

    pub fn name(self) -> &'static str {
        Self::ALL.iter().find(|(p, _)| *p == self).unwrap().1
    }

    pub fn from_name(name: &str) -> Option<Property> {
        Self::ALL.iter().find(|(_, n)| *n == name).map(|(p, _)| *p)
    }
}

#[derive(Clone, Debug, PartialEq)]
pub enum Value {
    Scalar(f32),
    Vec2(Vec2),
    Color(Color),
}

pub struct Session {
    store: ProjectStore,
    id: String,
    editor: Editor,
    clock: fn() -> i64,
}

/// The undo step that imports a medium and adds its layer.
fn media_step(media: Id) -> String {
    format!("media-{media}")
}

fn default_len(doc: &Document) -> Ms {
    doc.root.duration.clamp(1000, 5000)
}

impl Session {
    pub fn open(
        store: ProjectStore,
        id: &str,
        undo_budget: usize,
        clock: fn() -> i64,
    ) -> Result<Session> {
        let (doc, _from_backup) = store.open(id)?;
        let editor = Editor::new(doc, undo_budget, clock);
        Ok(Session {
            store,
            id: id.to_owned(),
            editor,
            clock,
        })
    }

    pub fn id(&self) -> &str {
        &self.id
    }

    pub fn document(&self) -> &Arc<Document> {
        self.editor.document()
    }

    pub fn editor(&self) -> &Editor {
        &self.editor
    }

    pub fn editor_mut(&mut self) -> &mut Editor {
        &mut self.editor
    }

    /// Saves when there are unsaved changes; returns whether a write happened.
    pub fn save(&mut self) -> Result<bool> {
        if !self.editor.is_dirty() {
            return Ok(false);
        }
        let doc = self.editor.document().clone();
        self.store.save(&doc)?;
        self.editor.mark_saved(doc.header.revision);
        Ok(true)
    }

    // ------------------------------------------------------------- media

    /// Copies `src` into the content-addressed media store (if new) and registers it in the project.
    pub fn import_media(&mut self, src: &Path, name: &str, facts: MediaFacts) -> Result<Id> {
        let sha = mz_format::package::sha256_file(src)?;
        let ext = mz_format::package::media_ext(name);
        let dir = self.store.media_dir();
        std::fs::create_dir_all(&dir)?;
        let dst = dir.join(format!("{sha}.{ext}"));
        if !dst.exists() {
            let tmp = dir.join(format!("{sha}.{ext}.part"));
            std::fs::copy(src, &tmp)?;
            std::fs::rename(&tmp, &dst)?;
        }
        if let Some(existing) = self.document().media.values().find(|m| m.sha256 == sha) {
            return Ok(existing.id);
        }
        let byte_len = std::fs::metadata(&dst)?.len();
        let id = Id::new();
        let item = MediaItem {
            id,
            kind: facts.kind,
            sha256: sha,
            name: name.to_owned(),
            mime: facts.mime,
            byte_len,
            width: facts.width,
            height: facts.height,
            rotation: facts.rotation,
            duration_ms: facts.duration_ms,
            frame_rate: facts.fps.and_then(|f| mz_time::FrameRate::from_f64(f).ok()),
            has_audio: facts.has_audio,
            hdr: facts.hdr,
        };
        // Shares an undo step with the layer that shows it (see `add_media_layer`).
        self.editor
            .transact("Import media", Some(&media_step(id)), |d, _| {
                d.media.insert(id, item);
                Ok(())
            })?;
        Ok(id)
    }

    /// Where a media item's file lives on this device.
    pub fn media_path(&self, id: Id) -> Option<std::path::PathBuf> {
        Some(self.store.media_path(self.document().media.get(&id)?))
    }

    // ------------------------------------------------------------- adding layers

    fn add(&mut self, label: &str, scope: &[Id], el: Element) -> Result<Id> {
        self.add_in_step(label, None, scope, el)
    }

    fn add_in_step(
        &mut self,
        label: &str,
        step: Option<&str>,
        scope: &[Id],
        el: Element,
    ) -> Result<Id> {
        let id = el.id;
        self.editor.transact(label, step, |d, sel| {
            ops::add_element(d, scope, None, el)?;
            sel.elements = BTreeSet::from([id]);
            Ok(())
        })?;
        Ok(id)
    }

    fn centred(&self, name: &str, at: Ms, len: Ms, content: Content) -> Element {
        let doc = self.document();
        let mut e = Element::new(name, Lifespan::new(at, at + len.max(1)), content);
        e.transform = Transform::at(Vec3::new(
            doc.root.width as f32 / 2.0,
            doc.root.height as f32 / 2.0,
            0.0,
        ));
        e
    }

    pub fn add_shape(&mut self, kind: ShapeKind, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let s = doc.root.width.min(doc.root.height) as f32 * 0.4;
        let (geometry, name) = match kind {
            ShapeKind::Rectangle => (
                Geometry::Rect {
                    size: Track::fixed(Vec2::new(s, s)),
                    radius: Track::fixed(0.0),
                },
                "Rectangle",
            ),
            ShapeKind::RoundedRectangle => (
                Geometry::Rect {
                    size: Track::fixed(Vec2::new(s, s)),
                    radius: Track::fixed(s * 0.15),
                },
                "Rounded rectangle",
            ),
            ShapeKind::Ellipse => (
                Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(s, s)),
                },
                "Ellipse",
            ),
        };
        let el = self.centred(
            name,
            at,
            default_len(&doc),
            Content::Shape(ShapeContent {
                geometry,
                fill: Fill::solid(Color::rgba(0.42, 0.36, 0.91, 1.0)),
            }),
        );
        self.add("Add shape", &[], el)
    }

    pub fn add_text(&mut self, text: &str, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let mut style = TextStyle {
            font: FontRef::default(),
            ..Default::default()
        };
        style.size = Track::fixed(doc.root.width.min(doc.root.height) as f32 * 0.08);
        let el = self.centred(
            "Text",
            at,
            default_len(&doc),
            Content::Text(TextContent {
                text: text.to_owned(),
                style,
                fill: Fill::solid(Color::WHITE),
                animators: Vec::new(),
            }),
        );
        self.add("Add text", &[], el)
    }

    /// Adds an imported image or video as a layer that fits the canvas.
    pub fn add_media_layer(&mut self, media: Id, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let m = doc
            .media
            .get(&media)
            .ok_or_else(|| SessionError::Invalid("unknown media".into()))?
            .clone();
        let (mw, mh) = match (m.width, m.height) {
            (Some(w), Some(h)) if m.rotation % 180 == 90 => (h as f32, w as f32),
            (Some(w), Some(h)) => (w as f32, h as f32),
            _ => (doc.root.width as f32, doc.root.height as f32),
        };
        let k = (doc.root.width as f32 / mw).min(doc.root.height as f32 / mh);
        // Video and audio come in at their full length; stills get the default length.
        let len = match m.kind {
            MediaKind::Video => m.duration_ms.unwrap_or(5000),
            MediaKind::Audio => m.duration_ms.unwrap_or_else(|| default_len(&doc)),
            _ => default_len(&doc),
        };
        let content = match m.kind {
            MediaKind::Video | MediaKind::Image | MediaKind::AnimatedImage => {
                Content::Media(MediaContent {
                    media,
                    size: Vec2::new(mw * k, mh * k),
                    fit: Fit::Fill,
                    timing: ClipTiming::default(),
                    volume: Track::fixed(1.0),
                    muted: false,
                })
            }
            MediaKind::Audio => Content::Audio(AudioContent {
                media,
                timing: ClipTiming::default(),
                volume: Track::fixed(1.0),
                preserve_pitch: true,
                fade_in_ms: 0,
                fade_out_ms: 0,
            }),
            MediaKind::Font | MediaKind::Lut => {
                return Err(SessionError::Invalid("this file is not a layer".into()))
            }
        };
        let name = Path::new(&m.name)
            .file_stem()
            .and_then(|s| s.to_str())
            .unwrap_or("Media")
            .to_owned();
        let el = self.centred(&name, at, len, content);
        // Right after its import, one Undo takes back the media and its layer together.
        self.add_in_step("Add media", Some(&media_step(media)), &[], el)
    }

    // ------------------------------------------------------------- edits

    pub fn select(&mut self, ids: BTreeSet<Id>) {
        let mut s = self.editor.selection().clone();
        s.elements = ids;
        self.editor.select(s);
    }

    pub fn delete(&mut self, ids: &BTreeSet<Id>) -> Result<()> {
        self.editor.transact("Delete", None, |d, sel| {
            ops::remove_elements(d, ids)?;
            sel.elements.retain(|i| !ids.contains(i));
            Ok(())
        })?;
        Ok(())
    }

    pub fn duplicate(&mut self, ids: &[Id]) -> Result<Vec<Id>> {
        Ok(self.editor.transact("Duplicate", None, |d, sel| {
            let new = ops::duplicate(d, ids)?;
            sel.elements = new.iter().copied().collect();
            Ok(new)
        })?)
    }

    /// Moves clips in time. `gesture` coalesces a drag into one undo step.
    pub fn move_by(&mut self, ids: &BTreeSet<Id>, delta: Ms, gesture: bool) -> Result<()> {
        self.editor
            .transact("Move", gesture.then_some("move"), |d, _| {
                ops::move_by(d, ids, delta)
            })?;
        Ok(())
    }

    pub fn trim_start(&mut self, id: Id, at: Ms, gesture: bool) -> Result<()> {
        self.editor
            .transact("Trim", gesture.then_some("trim-start"), |d, _| {
                ops::trim_start(d, id, at)
            })?;
        Ok(())
    }

    pub fn trim_end(&mut self, id: Id, at: Ms, gesture: bool) -> Result<()> {
        self.editor
            .transact("Trim", gesture.then_some("trim-end"), |d, _| {
                ops::trim_end(d, id, at)
            })?;
        Ok(())
    }

    pub fn split(&mut self, id: Id, at: Ms) -> Result<Id> {
        Ok(self.editor.transact("Split", None, |d, sel| {
            let r = ops::split(d, id, at)?;
            sel.elements = BTreeSet::from([r]);
            Ok(r)
        })?)
    }

    pub fn reorder(&mut self, id: Id, to: usize) -> Result<()> {
        self.editor
            .transact("Reorder", None, |d, _| ops::reorder(d, id, to))?;
        Ok(())
    }

    /// Renames the project itself.
    pub fn set_title(&mut self, title: &str) -> Result<()> {
        self.editor.transact("Rename project", None, |d, _| {
            d.header.title = title.to_owned();
            Ok(())
        })?;
        Ok(())
    }

    pub fn rename(&mut self, id: Id, name: &str) -> Result<()> {
        self.editor.transact("Rename", None, |d, _| {
            ops::element_mut(d, id)?.name = name.to_owned();
            Ok(())
        })?;
        Ok(())
    }

    pub fn set_hidden(&mut self, id: Id, hidden: bool) -> Result<()> {
        self.editor
            .transact(if hidden { "Hide" } else { "Show" }, None, |d, _| {
                ops::element_mut(d, id)?.hidden = hidden;
                Ok(())
            })?;
        Ok(())
    }

    pub fn set_text(&mut self, id: Id, text: &str) -> Result<()> {
        self.editor.transact(
            "Edit text",
            Some("text"),
            |d, _| match &mut ops::element_mut(d, id)?.content {
                Content::Text(t) => {
                    t.text = text.to_owned();
                    Ok(())
                }
                _ => Err(EditError::Invalid("not a text layer".into())),
            },
        )?;
        Ok(())
    }

    /// Applies a structural style patch (fill type, stroke, decorations, font, geometry).
    /// `gesture` coalesces a slider drag into one undo step.
    pub fn set_style(&mut self, id: Id, patch: &StylePatch, gesture: bool) -> Result<()> {
        self.editor
            .transact("Change style", gesture.then_some("style"), |d, _| {
                apply_style(ops::element_mut(d, id)?, patch).map_err(EditError::Invalid)
            })?;
        Ok(())
    }

    /// Adds a shape from the parametric library (`shape` is its id, e.g. `star`).
    pub fn add_library_shape(&mut self, shape: &str, label: &str, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let s = doc.root.width.min(doc.root.height) as f32 * 0.4;
        // Wide shapes (a ribbon) and tall ones (a drop) keep their natural proportions.
        let def = mz_vector::shapes::get(shape);
        let (w, h) = def.map_or((s, s), |d| d.size(s));
        let open = def.is_some_and(|d| d.open);
        let mut params = std::collections::BTreeMap::new();
        params.insert(
            "size".to_owned(),
            mz_model::effect::Param::Vec2(Track::fixed(Vec2::new(w, h))),
        );
        let mut el = self.centred(
            label,
            at,
            default_len(&doc),
            Content::Shape(ShapeContent {
                geometry: Geometry::Parametric {
                    shape: shape.to_owned(),
                    params,
                },
                // A line has no area: it shows as an outline.
                fill: if open {
                    Fill::None
                } else {
                    Fill::solid(Color::rgba(0.42, 0.36, 0.91, 1.0))
                },
            }),
        );
        if open {
            el.decorations.stroke = Some(mz_model::paint::Stroke::solid(Color::WHITE, 6.0));
        }
        self.add("Add shape", &[], el)
    }

    /// Adds a shape drawn with the pen tool (`geometry` is in layer coordinates around the canvas
    /// centre). Open paths get an outline, since they have no area to fill.
    pub fn add_path_shape(&mut self, geometry: Geometry, at: Ms) -> Result<Id> {
        let Geometry::Path { contours } = &geometry else {
            return Err(SessionError::Invalid("not a path".into()));
        };
        if contours.iter().all(|c| c.points.len() < 2) {
            return Err(SessionError::Invalid("a path needs two points".into()));
        }
        let open = contours.iter().any(|c| !c.closed);
        let doc = self.document().clone();
        let mut el = self.centred(
            "Path",
            at,
            default_len(&doc),
            Content::Shape(ShapeContent {
                geometry,
                fill: if open {
                    Fill::None
                } else {
                    Fill::solid(Color::rgba(0.42, 0.36, 0.91, 1.0))
                },
            }),
        );
        if open {
            el.decorations.stroke = Some(mz_model::paint::Stroke::solid(Color::WHITE, 6.0));
        }
        self.add("Add path", &[], el)
    }

    /// Adds an empty drawing layer covering the canvas (its origin is the canvas centre).
    pub fn add_drawing(&mut self, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let el = self.centred(
            "Drawing",
            at,
            default_len(&doc),
            Content::Drawing(DrawingContent::default()),
        );
        self.add("Add drawing", &[], el)
    }

    /// Appends a freehand stroke (points in the layer's local coordinates).
    pub fn add_brush_stroke(&mut self, id: Id, stroke: BrushStroke) -> Result<()> {
        self.editor.transact("Draw", None, |d, _| {
            add_brush_stroke(ops::element_mut(d, id)?, stroke).map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    /// Imports a `.cube` colour table into the project (checked first) for the LUT effect.
    pub fn import_lut(&mut self, src: &Path, name: &str) -> Result<Id> {
        let text = std::fs::read_to_string(src)?;
        mz_effects::cube::parse(&text).map_err(SessionError::Invalid)?;
        self.import_media(
            src,
            name,
            MediaFacts {
                kind: MediaKind::Lut,
                mime: "application/x-cube".into(),
                width: None,
                height: None,
                rotation: 0,
                duration_ms: None,
                fps: None,
                has_audio: false,
                hdr: false,
            },
        )
    }

    /// Imports a font file into the project (so packages carry it); text uses it by family.
    pub fn import_font(&mut self, src: &Path, name: &str) -> Result<Id> {
        let mime = match Path::new(name).extension().and_then(|e| e.to_str()) {
            Some(e) if e.eq_ignore_ascii_case("otf") => "font/otf",
            Some(e) if e.eq_ignore_ascii_case("ttc") => "font/collection",
            _ => "font/ttf",
        };
        self.import_media(
            src,
            name,
            MediaFacts {
                kind: MediaKind::Font,
                mime: mime.into(),
                width: None,
                height: None,
                rotation: 0,
                duration_ms: None,
                fps: None,
                has_audio: false,
                hdr: false,
            },
        )
    }

    // ------------------------------------------------------------- effects

    pub fn add_effect(&mut self, id: Id, effect: &str) -> Result<Id> {
        Ok(self.editor.transact("Add effect", None, |d, _| {
            effects::add_effect(ops::element_mut(d, id)?, effect).map_err(EditError::Invalid)
        })?)
    }

    pub fn remove_effect(&mut self, id: Id, fx: Id) -> Result<()> {
        self.editor.transact("Remove effect", None, |d, _| {
            effects::remove_effect(ops::element_mut(d, id)?, fx).map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    pub fn move_effect(&mut self, id: Id, fx: Id, to: usize) -> Result<()> {
        self.editor.transact("Reorder effects", None, |d, _| {
            effects::move_effect(ops::element_mut(d, id)?, fx, to).map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    pub fn duplicate_effect(&mut self, id: Id, fx: Id) -> Result<Id> {
        Ok(self.editor.transact("Duplicate effect", None, |d, _| {
            effects::duplicate_effect(ops::element_mut(d, id)?, fx).map_err(EditError::Invalid)
        })?)
    }

    pub fn solo_effect(&mut self, id: Id, fx: Id) -> Result<()> {
        self.editor.transact("Solo effect", None, |d, _| {
            effects::solo_effect(ops::element_mut(d, id)?, fx).map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    pub fn reset_effect(&mut self, id: Id, fx: Id) -> Result<()> {
        self.editor.transact("Reset effect", None, |d, _| {
            effects::reset_effect(ops::element_mut(d, id)?, fx).map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    /// Pastes copied effects onto every layer in `ids` that can have effects, as one step.
    pub fn paste_effects(&mut self, ids: &[Id], json: &str) -> Result<()> {
        self.editor.transact("Paste effects", None, |d, _| {
            let mut pasted = false;
            for id in ids {
                if effects::paste_effects(ops::element_mut(d, *id)?, json).is_ok() {
                    pasted = true;
                }
            }
            if pasted {
                Ok(())
            } else {
                Err(EditError::Invalid(
                    "these layers cannot have effects".into(),
                ))
            }
        })?;
        Ok(())
    }

    pub fn set_effect_enabled(&mut self, id: Id, fx: Id, on: bool) -> Result<()> {
        let label = if on {
            "Enable effect"
        } else {
            "Disable effect"
        };
        self.editor.transact(label, None, |d, _| {
            effects::set_effect_enabled(ops::element_mut(d, id)?, fx, on)
                .map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    /// Sets an effect parameter at timeline time `at` (keyframed with `animate`).
    #[allow(clippy::too_many_arguments)]
    pub fn set_effect_param(
        &mut self,
        id: Id,
        fx: Id,
        name: &str,
        value: &effects::ParamValue,
        at: Ms,
        animate: bool,
        gesture: bool,
    ) -> Result<()> {
        let (p, tol) = self.local(id, at)?;
        self.editor
            .transact("Change effect", gesture.then_some("effect"), |d, _| {
                effects::set_effect_param(
                    ops::element_mut(d, id)?,
                    fx,
                    name,
                    value,
                    p,
                    tol,
                    animate,
                )
                .map_err(EditError::Invalid)
            })?;
        Ok(())
    }

    /// Replaces effect `fx`'s settings with one of its presets, fitted to the layer's length.
    pub fn apply_effect_preset(&mut self, id: Id, fx: Id, preset: &str) -> Result<()> {
        self.editor.transact("Apply preset", None, |d, _| {
            let e = ops::element_mut(d, id)?;
            let ms = e.span.duration();
            effects::apply_preset(e, fx, preset, ms).map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    pub fn effect_keyframe(&mut self, id: Id, fx: Id, name: &str, at: Ms, add: bool) -> Result<()> {
        let (p, tol) = self.local(id, at)?;
        let label = if add {
            "Add keyframe"
        } else {
            "Remove keyframe"
        };
        self.editor.transact(label, None, |d, _| {
            effects::effect_keyframe(ops::element_mut(d, id)?, fx, name, p, tol, add)
                .map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    pub fn set_blend(&mut self, id: Id, blend: mz_model::paint::BlendMode) -> Result<()> {
        self.editor.transact("Blend mode", None, |d, _| {
            ops::element_mut(d, id)?.blend = blend;
            Ok(())
        })?;
        Ok(())
    }

    pub fn set_clip_to_below(&mut self, id: Id, on: bool) -> Result<()> {
        let label = if on {
            "Clip to layer below"
        } else {
            "Release clip"
        };
        self.editor.transact(label, None, |d, _| {
            ops::element_mut(d, id)?.clip_to_below = on;
            Ok(())
        })?;
        Ok(())
    }

    /// Groups elements of one scene into a nested scene in their place.
    pub fn group(&mut self, ids: &[Id]) -> Result<Id> {
        let ids: BTreeSet<Id> = ids.iter().copied().collect();
        let mut out = None;
        self.editor.transact("Group", None, |d, sel| {
            let g = ops::group(d, &ids, "Group")?;
            sel.elements = BTreeSet::from([g]);
            out = Some(g);
            Ok(())
        })?;
        Ok(out.expect("group ran"))
    }

    /// Inserts a copy of an element document at `at` as one nested layer; its media join this
    /// project (they are already in the shared store). One undoable edit (ADR-0020).
    pub fn insert_element(&mut self, element: &Document, at: Ms) -> Result<Id> {
        let (w, h) = (self.document().root.width, self.document().root.height);
        let el = ops::nested_copy(element, at, w, h);
        let id = el.id;
        let media: Vec<MediaItem> = element
            .referenced_media()
            .iter()
            .filter_map(|m| element.media.get(m).cloned())
            .collect();
        self.editor.transact("Insert element", None, |d, sel| {
            for m in media {
                d.media.entry(m.id).or_insert(m);
            }
            ops::add_element(d, &[], None, el)?;
            ops::check_nesting(d)?;
            sel.elements = BTreeSet::from([id]);
            Ok(())
        })?;
        Ok(id)
    }

    /// Moves a group's contents back into its scene; returns their ids.
    pub fn ungroup(&mut self, id: Id) -> Result<Vec<Id>> {
        let mut out = Vec::new();
        self.editor.transact("Ungroup", None, |d, sel| {
            out = ops::ungroup(d, id)?;
            sel.elements = out.iter().copied().collect();
            Ok(())
        })?;
        Ok(out)
    }

    /// Adds a camera: the scene is then seen through it in 3D.
    pub fn add_camera(&mut self, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let el = self.centred(
            "Camera",
            at,
            doc.root.duration.max(1000) - at.min(doc.root.duration - 1),
            Content::Camera(mz_model::content::CameraSettings::default()),
        );
        self.add("Add camera", &[], el)
    }

    /// Adds an invisible null object to parent other layers to.
    pub fn add_null(&mut self, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let el = self.centred("Null", at, default_len(&doc), Content::Null);
        self.add("Add null object", &[], el)
    }

    /// Makes `id` follow `parent`'s transform (`None` detaches). The parent must be in the
    /// same scene and must not already follow `id`.
    pub fn set_parent(&mut self, id: Id, parent: Option<Id>) -> Result<()> {
        self.editor.transact("Set parent", None, |d, _| {
            if let Some(p) = parent {
                let scope = ops::scope_of(d, id)?;
                if ops::scope_of(d, p)? != scope {
                    return Err(EditError::Invalid(
                        "parent must be in the same scene".into(),
                    ));
                }
                let scene = ops::scene_mut(d, &scope)?;
                let mut at = Some(p);
                while let Some(a) = at {
                    if a == id {
                        return Err(EditError::Invalid(
                            "that would make a parenting loop".into(),
                        ));
                    }
                    at = scene.get(a).and_then(|e| e.parent);
                }
            }
            ops::element_mut(d, id)?.parent = parent;
            Ok(())
        })?;
        Ok(())
    }

    /// Shakes a layer: `strength` px of position jitter and `twist` degrees of rotation at
    /// `speed` jolts per second, dying away over `settle` seconds (0 keeps shaking). A zero
    /// strength and twist removes the shake.
    pub fn set_shake(
        &mut self,
        id: Id,
        strength: f32,
        twist: f32,
        speed: f32,
        settle: f32,
    ) -> Result<()> {
        use mz_model::{Modifier, Vec4};
        let off = strength <= 0.0 && twist <= 0.0;
        self.editor.transact(
            if off { "Remove shake" } else { "Shake" },
            Some("shake"),
            |d, _| {
                let e = ops::element_mut(d, id)?;
                let seed = (id.0.as_u128() & 0xFFFF) as u32;
                let shake = |a: Vec4| Modifier::Shake {
                    amplitude: a,
                    frequency: speed.max(0.1),
                    settle: settle.max(0.0),
                    seed,
                };
                let t = &mut e.transform;
                t.position
                    .modifiers
                    .retain(|m| !matches!(m, Modifier::Shake { .. }));
                t.rotation
                    .modifiers
                    .retain(|m| !matches!(m, Modifier::Shake { .. }));
                if !off {
                    if strength > 0.0 {
                        t.position
                            .modifiers
                            .push(shake(Vec4::new(strength, strength, 0.0, 0.0)));
                    }
                    if twist > 0.0 {
                        t.rotation
                            .modifiers
                            .push(shake(Vec4::new(twist, 0.0, 0.0, 0.0)));
                    }
                }
                Ok(())
            },
        )?;
        Ok(())
    }

    /// Makes a layer ride along `path`'s outline (`None` stops): progress runs 0 → 1 over the
    /// layer's time; `orient` turns it with the path.
    pub fn set_follow(&mut self, id: Id, path: Option<Id>, orient: bool) -> Result<()> {
        self.editor.transact("Follow path", None, |d, _| {
            if let Some(p) = path {
                let scope = ops::scope_of(d, id)?;
                if p == id || ops::scope_of(d, p)? != scope {
                    return Err(EditError::Invalid(
                        "follow a shape in the same scene".into(),
                    ));
                }
                let scene = ops::scene_mut(d, &scope)?;
                if !matches!(scene.get(p).map(|e| &e.content), Some(Content::Shape(_))) {
                    return Err(EditError::Invalid("only shapes can be followed".into()));
                }
            }
            let e = ops::element_mut(d, id)?;
            e.follow = path.map(|p| {
                let keep = e.follow.as_ref().map(|f| f.progress.clone());
                mz_model::PathFollow {
                    path: p,
                    progress: keep.unwrap_or_else(|| {
                        Track::keyed(vec![
                            mz_model::Keyframe::new(0.0, 0.0),
                            mz_model::Keyframe::new(1.0, 1.0),
                        ])
                    }),
                    orient,
                }
            });
            Ok(())
        })?;
        Ok(())
    }

    /// The name a shape layer gets for `geometry`: its library label, or the basic shape's.
    fn shape_name(geometry: &Geometry) -> Option<&'static str> {
        match geometry {
            Geometry::Rect { radius, .. }
                if radius.sample(mz_model::EvalCtx::new(0.0, 0.0)) > 0.0 =>
            {
                Some("Rounded rectangle")
            }
            Geometry::Rect { .. } => Some("Rectangle"),
            Geometry::Ellipse { .. } => Some("Ellipse"),
            Geometry::Parametric { shape, .. } => mz_vector::shapes::get(shape).map(|d| d.label),
            _ => None,
        }
    }

    /// Turns a shape layer into shape `shape` (a library id, or `rectangle`, `rounded`,
    /// `ellipse`) the same size, keeping its colours, effects and animation. A layer still
    /// named after its old shape takes the new shape's name.
    pub fn change_shape(&mut self, id: Id, shape: &str) -> Result<()> {
        let def = mz_vector::shapes::get(shape);
        if def.is_none() && !matches!(shape, "rectangle" | "rounded" | "ellipse") {
            return Err(SessionError::Invalid(format!("no shape {shape}")));
        }
        self.editor.transact("Change shape", None, |d, _| {
            let e = ops::element_mut(d, id)?;
            let ctx = e.ctx_at(e.span.start as f64);
            let Content::Shape(s) = &mut e.content else {
                return Err(EditError::Invalid("only shapes change shape".into()));
            };
            let size = mz_vector::path_bounds(&mz_vector::geometry_path(&s.geometry, ctx).0)
                .map_or(Vec2::new(200.0, 200.0), |b| {
                    Vec2::new(b[2] - b[0], b[3] - b[1])
                });
            let old = Self::shape_name(&s.geometry);
            s.geometry = match shape {
                "rectangle" | "rounded" => Geometry::Rect {
                    size: Track::fixed(size),
                    radius: Track::fixed(if shape == "rounded" {
                        size.x.min(size.y) * 0.15
                    } else {
                        0.0
                    }),
                },
                "ellipse" => Geometry::Ellipse {
                    size: Track::fixed(size),
                },
                name => {
                    let mut params = std::collections::BTreeMap::new();
                    params.insert(
                        "size".to_owned(),
                        mz_model::effect::Param::Vec2(Track::fixed(size)),
                    );
                    Geometry::Parametric {
                        shape: name.to_owned(),
                        params,
                    }
                }
            };
            // A line has no area: without an outline it would vanish.
            if def.is_some_and(|d| d.open) && e.decorations.stroke.is_none() {
                e.decorations.stroke = Some(mz_model::paint::Stroke::solid(Color::WHITE, 6.0));
            }
            if old.is_some_and(|n| n == e.name) {
                if let Some(new) = Self::shape_name(&s.geometry) {
                    e.name = new.to_owned();
                }
            }
            Ok(())
        })?;
        Ok(())
    }

    /// Turns a shape layer into a free path as it looks at `at` (ms), so its points can be
    /// edited with the pen tool. Animated shape settings are fixed at that moment.
    pub fn shape_to_path(&mut self, id: Id, at: f64) -> Result<()> {
        self.editor.transact("Edit points", None, |d, _| {
            let e = ops::element_mut(d, id)?;
            let ctx = e.ctx_at(at);
            let Content::Shape(s) = &mut e.content else {
                return Err(EditError::Invalid("only shapes have points".into()));
            };
            if matches!(s.geometry, Geometry::Path { .. }) {
                return Ok(());
            }
            let contours =
                mz_vector::geometry::to_contours(&mz_vector::geometry_path(&s.geometry, ctx).0);
            if contours.is_empty() {
                return Err(EditError::Invalid("nothing to edit".into()));
            }
            s.geometry = Geometry::Path { contours };
            Ok(())
        })?;
        Ok(())
    }

    /// Morphs a shape into a library shape over its time (`None` keeps whichever shape the
    /// morph shows most and ends it).
    pub fn morph_into(&mut self, id: Id, shape: Option<&str>) -> Result<()> {
        self.editor.transact("Morph", None, |d, _| {
            let e = ops::element_mut(d, id)?;
            let ctx = e.ctx_at(e.span.start as f64);
            let Content::Shape(s) = &mut e.content else {
                return Err(EditError::Invalid("only shapes morph".into()));
            };
            let current = match &s.geometry {
                Geometry::Morph { from, to, amount } => {
                    if amount.sample(ctx) < 0.5 {
                        (**from).clone()
                    } else {
                        (**to).clone()
                    }
                }
                g => g.clone(),
            };
            s.geometry = match shape {
                None => current,
                Some(name) => {
                    mz_vector::shapes::get(name)
                        .ok_or_else(|| EditError::Invalid(format!("no shape {name}")))?;
                    // The target takes the current shape's size.
                    let size = mz_vector::path_bounds(&mz_vector::geometry_path(&current, ctx).0)
                        .map_or(mz_model::Vec2::new(200.0, 200.0), |b| {
                            mz_model::Vec2::new(b[2] - b[0], b[3] - b[1])
                        });
                    let mut params = std::collections::BTreeMap::new();
                    params.insert(
                        "size".to_owned(),
                        mz_model::effect::Param::Vec2(Track::fixed(size)),
                    );
                    Geometry::Morph {
                        from: Box::new(current),
                        to: Box::new(Geometry::Parametric {
                            shape: name.to_owned(),
                            params,
                        }),
                        amount: Track::keyed(vec![
                            mz_model::Keyframe::new(0.0, 0.0),
                            mz_model::Keyframe::new(1.0, 1.0),
                        ]),
                    }
                }
            };
            Ok(())
        })?;
        Ok(())
    }

    /// Adds an adjustment layer: its effects apply to everything below it.
    pub fn add_adjustment(&mut self, at: Ms) -> Result<Id> {
        let doc = self.document().clone();
        let el = self.centred("Adjustment", at, default_len(&doc), Content::Adjustment);
        self.add("Add adjustment layer", &[], el)
    }

    /// Sets (or with `None` removes) the expression that computes a property each frame.
    pub fn set_expression(&mut self, id: Id, prop: Property, source: Option<String>) -> Result<()> {
        let label = if source.is_some() {
            "Set expression"
        } else {
            "Remove expression"
        };
        self.editor.transact(label, None, |d, _| {
            let e = ops::element_mut(d, id)?;
            let mut src = source.clone();
            with_track(e, prop, &mut |t| t.set_expression(src.take()))
        })?;
        Ok(())
    }

    /// A property's expression, if it has one.
    pub fn expression(&self, id: Id, prop: Property) -> Result<Option<String>> {
        let doc = self.document();
        let (_, e) = doc.root.find_deep(id).ok_or(EditError::NotFound(id))?;
        let mut e = (**e).clone();
        let mut out = None;
        with_track(&mut e, prop, &mut |t| out = t.expression())?;
        Ok(out)
    }

    /// Names of the properties with an expression (edit-API names).
    pub fn expression_names(&self, id: Id) -> Vec<&'static str> {
        Property::ALL
            .iter()
            .filter(|(p, _)| self.expression(id, *p).ok().flatten().is_some())
            .map(|(_, n)| *n)
            .collect()
    }

    /// Sets (or removes) the expression of an effect parameter.
    pub fn set_effect_expression(
        &mut self,
        id: Id,
        fx: Id,
        name: &str,
        source: Option<String>,
    ) -> Result<()> {
        self.editor.transact("Effect expression", None, |d, _| {
            crate::effects::set_effect_expression(
                ops::element_mut(d, id)?,
                fx,
                name,
                source.clone(),
            )
            .map_err(EditError::Invalid)
        })?;
        Ok(())
    }

    /// Lifespan fraction and half-frame tolerance for a timeline time on element `id`.
    fn local(&self, id: Id, at: Ms) -> Result<(f64, f64)> {
        let doc = self.document();
        let (path, e) = doc.root.find_deep(id).ok_or(EditError::NotFound(id))?;
        // A layer inside groups is keyed in its group's own time.
        let at = doc.root.time_along(&path, at as f64).round() as Ms;
        let half_frame_ms = 500.0 / doc.root.frame_rate.as_f64();
        let dur = e.span.duration().max(1) as f64;
        Ok((e.span.fraction(at), half_frame_ms / dur))
    }

    /// Sets a property at timeline time `at`. With `animate`, a keyframe is written (created on a
    /// static track, updated if one sits on this frame); otherwise a static value is changed only
    /// when the track has no keyframes.
    pub fn set_property(
        &mut self,
        id: Id,
        prop: Property,
        value: Value,
        at: Ms,
        animate: bool,
        gesture: bool,
    ) -> Result<()> {
        let (p, tol) = self.local(id, at)?;
        self.editor
            .transact("Change property", gesture.then_some("property"), |d, _| {
                let e = ops::element_mut(d, id)?;
                apply(e, prop, &value, p, tol, animate)
            })?;
        Ok(())
    }

    /// Adds a keyframe holding the current value of `prop` at `at`.
    pub fn add_keyframe(&mut self, id: Id, prop: Property, at: Ms) -> Result<()> {
        let (p, tol) = self.local(id, at)?;
        self.editor.transact("Add keyframe", None, |d, _| {
            let e = ops::element_mut(d, id)?;
            with_track(e, prop, &mut |t| t.add(p, tol))
        })?;
        Ok(())
    }

    pub fn remove_keyframe(&mut self, id: Id, prop: Property, at: Ms) -> Result<()> {
        let (p, tol) = self.local(id, at)?;
        self.editor.transact("Remove keyframe", None, |d, _| {
            let e = ops::element_mut(d, id)?;
            with_track(e, prop, &mut |t| t.remove(p, tol))
        })?;
        Ok(())
    }

    /// Moves every keyframe a layer has at `from` (all of its tracks, as the timeline shows
    /// them) to `to`, kept inside the clip. A `gesture` (dragging a keyframe) merges into one
    /// undo step until [`Self::end_gesture`].
    pub fn move_keyframes(&mut self, id: Id, from: Ms, to: Ms, gesture: bool) -> Result<()> {
        let (p, tol) = self.local(id, from)?;
        let (q, _) = self.local(id, to)?;
        let q = q.clamp(0.0, 1.0);
        self.editor
            .transact("Move keyframe", gesture.then_some("keyframe"), |d, _| {
                let e = ops::element_mut(d, id)?;
                let mut found = false;
                mz_model::visit::visit_tracks(e, &mut |t| found |= t.shift_key(p, q, tol));
                if found {
                    Ok(())
                } else {
                    Err(EditError::Invalid("no keyframe here".into()))
                }
            })?;
        Ok(())
    }

    /// The keyframes of `prop` on a layer: timeline time and the easing into each, in order.
    pub fn keyframes(&self, id: Id, prop: Property) -> Result<Vec<(Ms, Easing)>> {
        let doc = self.document();
        let (_, e) = doc.root.find_deep(id).ok_or(EditError::NotFound(id))?;
        let mut copy = Element::clone(e);
        let mut keys = Vec::new();
        with_track(&mut copy, prop, &mut |t| keys = t.easings())?;
        Ok(keys
            .into_iter()
            .map(|(p, easing)| (e.span.time_at(p), easing))
            .collect())
    }

    /// Sets the easing into `prop`'s keyframe at `at`, or into all of its keyframes with `all`.
    /// A `gesture` (dragging a curve handle) merges into one undo step until [`Self::end_gesture`].
    pub fn set_easing(
        &mut self,
        id: Id,
        prop: Property,
        at: Ms,
        easing: Easing,
        all: bool,
        gesture: bool,
    ) -> Result<()> {
        let (p, tol) = self.local(id, at)?;
        self.editor
            .transact("Change easing", gesture.then_some("easing"), |d, _| {
                let e = ops::element_mut(d, id)?;
                let mut found = false;
                with_track(e, prop, &mut |t| found = t.ease(p, tol, &easing, all))?;
                if found {
                    Ok(())
                } else {
                    Err(EditError::Invalid("no keyframe here".into()))
                }
            })?;
        Ok(())
    }

    /// The keyframes of effect `fx`'s parameter `name`: timeline time and the easing into each.
    pub fn effect_keyframes(&self, id: Id, fx: Id, name: &str) -> Result<Vec<(Ms, Easing)>> {
        let doc = self.document();
        let (_, e) = doc.root.find_deep(id).ok_or(EditError::NotFound(id))?;
        let mut copy = Element::clone(e);
        let mut keys = Vec::new();
        with_param_track(&mut copy, fx, name, &mut |t| keys = t.easings())?;
        Ok(keys
            .into_iter()
            .map(|(p, easing)| (e.span.time_at(p), easing))
            .collect())
    }

    /// [`Self::set_easing`] for an effect parameter.
    #[allow(clippy::too_many_arguments)]
    pub fn set_effect_easing(
        &mut self,
        id: Id,
        fx: Id,
        name: &str,
        at: Ms,
        easing: Easing,
        all: bool,
        gesture: bool,
    ) -> Result<()> {
        let (p, tol) = self.local(id, at)?;
        self.editor
            .transact("Change easing", gesture.then_some("easing"), |d, _| {
                let e = ops::element_mut(d, id)?;
                let mut found = false;
                with_param_track(e, fx, name, &mut |t| found = t.ease(p, tol, &easing, all))?;
                if found {
                    Ok(())
                } else {
                    Err(EditError::Invalid("no keyframe here".into()))
                }
            })?;
        Ok(())
    }

    /// The root layers `ids` as a clipboard document (see [`ops::clip_document`]).
    pub fn copy_layers(&self, ids: &[Id]) -> Result<Document> {
        Ok(ops::clip_document(self.document(), ids)?)
    }

    /// Pastes a clipboard document's layers on top at `at`, selecting them.
    pub fn paste_layers(&mut self, clip: &Document, at: Ms) -> Result<Vec<Id>> {
        Ok(self.editor.transact("Paste", None, |d, sel| {
            let ids = ops::paste(d, clip, at)?;
            sel.elements = ids.iter().copied().collect();
            Ok(ids)
        })?)
    }

    /// Changes the canvas (size, frame rate, background) as one undo step. (The length follows
    /// the content.) Top-level
    /// layers move with the frame centre and, for Fit and Fill, scale by the frame's change, so
    /// nothing is left pinned to a corner; keyframed positions and scales are remapped too.
    pub fn set_canvas(
        &mut self,
        width: u32,
        height: u32,
        fps: f64,
        background: Color,
        reframe: Reframe,
    ) -> Result<()> {
        if width < 2 || height < 2 || width > 8192 || height > 8192 {
            return Err(EditError::Invalid("canvas size out of range".into()).into());
        }
        let rate = mz_time::FrameRate::from_f64(fps)
            .map_err(|e| EditError::Invalid(format!("frame rate: {e:?}")))
            .map_err(SessionError::from)?;
        self.editor.transact("Project settings", None, |d, _| {
            let r = &mut d.root;
            let (w0, h0) = (r.width.max(1) as f32, r.height.max(1) as f32);
            let (w1, h1) = (width as f32, height as f32);
            let k = match reframe {
                Reframe::Fit => (w1 / w0).min(h1 / h0),
                Reframe::Fill => (w1 / w0).max(h1 / h0),
                Reframe::Keep => 1.0,
            };
            let (c0, c1) = (Vec2::new(w0 / 2.0, h0 / 2.0), Vec2::new(w1 / 2.0, h1 / 2.0));
            for e in r.elements.iter_mut() {
                if e.parent.is_some() {
                    continue; // children follow their parent
                }
                let e = Arc::make_mut(e);
                e.transform.position.map_values(|p| {
                    Vec3::new((p.x - c0.x) * k + c1.x, (p.y - c0.y) * k + c1.y, p.z)
                });
                if k != 1.0 {
                    e.transform
                        .scale
                        .map_values(|s| Vec2::new(s.x * k, s.y * k));
                }
            }
            r.width = width;
            r.height = height;
            r.frame_rate = rate;
            r.background = background;
            Ok(())
        })?;
        Ok(())
    }

    pub fn undo(&mut self) -> bool {
        self.editor.undo()
    }

    pub fn redo(&mut self) -> bool {
        self.editor.redo()
    }

    pub fn end_gesture(&mut self) {
        self.editor.end_gesture();
    }

    pub fn now(&self) -> i64 {
        (self.clock)()
    }
}

/// Type-erased add/remove keyframe over any track type.
trait KeyOps {
    fn add(&mut self, p: f64, tol: f64);
    fn remove(&mut self, p: f64, tol: f64);
    fn expression(&self) -> Option<String>;
    fn set_expression(&mut self, e: Option<String>);
    /// Each keyframe's lifespan fraction and the easing into it, in time order.
    fn easings(&self) -> Vec<(f64, Easing)>;
    /// Sets the easing into the keyframe near `p` (or into every keyframe with `all`).
    /// False when there is no keyframe near `p`.
    fn ease(&mut self, p: f64, tol: f64, easing: &Easing, all: bool) -> bool;
}

impl<T: mz_model::Interpolate + mz_model::track::Modulate> KeyOps for Track<T> {
    fn add(&mut self, p: f64, tol: f64) {
        self.add_key(p, tol);
    }
    fn remove(&mut self, p: f64, tol: f64) {
        self.remove_key(p, tol);
    }
    fn expression(&self) -> Option<String> {
        self.expression.clone()
    }
    fn set_expression(&mut self, e: Option<String>) {
        self.expression = e.filter(|e| !e.trim().is_empty());
    }
    fn easings(&self) -> Vec<(f64, Easing)> {
        self.keys()
            .iter()
            .map(|k| (k.t, k.easing.clone()))
            .collect()
    }
    fn ease(&mut self, p: f64, tol: f64, easing: &Easing, all: bool) -> bool {
        let Some(i) = self.key_near(p, tol) else {
            return false;
        };
        let targets = if all { 0..self.keys().len() } else { i..i + 1 };
        for k in targets {
            self.set_easing(k, easing.clone());
        }
        true
    }
}

fn with_param_track(
    e: &mut Element,
    fx: Id,
    name: &str,
    f: &mut dyn FnMut(&mut dyn KeyOps),
) -> std::result::Result<(), EditError> {
    match effects::effect_param_mut(e, fx, name).map_err(EditError::Invalid)? {
        Param::Float(t) => f(t),
        Param::Color(t) => f(t),
        Param::Vec2(t) => f(t),
        Param::Vec3(t) => f(t),
        Param::Vec4(t) => f(t),
        Param::Quat(t) => f(t),
        _ => return Err(EditError::Invalid(format!("{name} cannot be keyframed"))),
    }
    Ok(())
}

fn with_track(
    e: &mut Element,
    prop: Property,
    f: &mut dyn FnMut(&mut dyn KeyOps),
) -> std::result::Result<(), EditError> {
    match prop {
        Property::Position => f(&mut e.transform.position),
        Property::Anchor => f(&mut e.transform.anchor),
        Property::Scale => f(&mut e.transform.scale),
        Property::Rotation => f(&mut e.transform.rotation),
        Property::Opacity => f(&mut e.transform.opacity),
        Property::FillColor => match &mut e.content {
            Content::Shape(ShapeContent {
                fill: Fill::Solid { color },
                ..
            })
            | Content::Text(TextContent {
                fill: Fill::Solid { color },
                ..
            }) => f(color),
            _ => return Err(EditError::Invalid("layer has no solid fill".into())),
        },
        Property::TextSize => match &mut e.content {
            Content::Text(t) => f(&mut t.style.size),
            _ => return Err(EditError::Invalid("not a text layer".into())),
        },
        Property::Volume => match &mut e.content {
            Content::Audio(a) => f(&mut a.volume),
            Content::Media(m) => f(&mut m.volume),
            _ => return Err(EditError::Invalid("layer has no audio".into())),
        },
        Property::StrokeWidth => f(&mut stroke_mut(e)?.width),
        Property::StrokeColor => f(&mut stroke_mut(e)?.color),
        Property::TrimStart => f(&mut trim_mut(e)?.start),
        Property::TrimEnd => f(&mut trim_mut(e)?.end),
        Property::TrimOffset => f(&mut trim_mut(e)?.offset),
        Property::LetterSpacing => f(&mut text_mut(e)?.style.letter_spacing),
        Property::LineSpacing => f(&mut text_mut(e)?.style.line_spacing),
        Property::CornerRadius => f(radius_mut(e)?),
        Property::ShadowBlur => f(&mut shadow_mut(e)?.blur),
        Property::ShadowColor => f(&mut shadow_mut(e)?.color),
        Property::ShadowOffset => f(&mut shadow_mut(e)?.offset),
        Property::GlowRadius => f(&mut glow_mut(e)?.radius),
        Property::GlowIntensity => f(&mut glow_mut(e)?.intensity),
        Property::GlowColor => f(&mut glow_mut(e)?.color),
        Property::Depth => f(&mut e.transform.position),
        Property::Tilt => f(&mut e.transform.tilt),
        Property::Skew => f(&mut e.transform.skew),
        Property::Fov => f(&mut camera_mut(e)?.fov),
        Property::TimeRemap => f(remap_mut(e)?),
        Property::Morph => f(morph_mut(e)?),
        Property::Follow => f(follow_mut(e)?),
    }
    Ok(())
}

type EditResult<T> = std::result::Result<T, EditError>;

fn camera_mut(e: &mut Element) -> EditResult<&mut mz_model::content::CameraSettings> {
    match &mut e.content {
        Content::Camera(c) => Ok(c),
        _ => Err(EditError::Invalid("not a camera".into())),
    }
}

/// The clip timing of a media, audio or group layer.
fn timing_mut(e: &mut Element) -> EditResult<&mut mz_model::timing::ClipTiming> {
    match &mut e.content {
        Content::Media(m) => Ok(&mut m.timing),
        Content::Audio(a) => Ok(&mut a.timing),
        Content::Group(g) => Ok(&mut g.timing),
        _ => Err(EditError::Invalid("layer has no clip timing".into())),
    }
}

fn morph_mut(e: &mut Element) -> EditResult<&mut Track<f32>> {
    match &mut e.content {
        Content::Shape(ShapeContent {
            geometry: Geometry::Morph { amount, .. },
            ..
        }) => Ok(amount),
        _ => Err(EditError::Invalid("not a morphing shape".into())),
    }
}

fn follow_mut(e: &mut Element) -> EditResult<&mut Track<f32>> {
    e.follow
        .as_mut()
        .map(|f| &mut f.progress)
        .ok_or_else(|| EditError::Invalid("not following a path".into()))
}

/// The time remap track, created on first use starting at the clip's in-point.
fn remap_mut(e: &mut Element) -> EditResult<&mut Track<f32>> {
    let t = timing_mut(e)?;
    let start = t.in_point as f32;
    Ok(t.remap.get_or_insert_with(|| Track::fixed(start)))
}

fn stroke_mut(e: &mut Element) -> EditResult<&mut mz_model::paint::Stroke> {
    e.decorations
        .stroke
        .as_mut()
        .ok_or_else(|| EditError::Invalid("layer has no stroke".into()))
}

/// The stroke's trim, created (whole path) on first use.
fn trim_mut(e: &mut Element) -> EditResult<&mut mz_model::paint::Trim> {
    Ok(stroke_mut(e)?
        .trim
        .get_or_insert_with(|| mz_model::paint::Trim {
            start: Track::fixed(0.0),
            end: Track::fixed(1.0),
            offset: Track::fixed(0.0),
        }))
}

fn text_mut(e: &mut Element) -> EditResult<&mut TextContent> {
    match &mut e.content {
        Content::Text(t) => Ok(t),
        _ => Err(EditError::Invalid("not a text layer".into())),
    }
}

fn radius_mut(e: &mut Element) -> EditResult<&mut Track<f32>> {
    match &mut e.content {
        Content::Shape(ShapeContent {
            geometry: Geometry::Rect { radius, .. },
            ..
        }) => Ok(radius),
        _ => Err(EditError::Invalid("not a rectangle".into())),
    }
}

fn shadow_mut(e: &mut Element) -> EditResult<&mut mz_model::paint::Shadow> {
    e.decorations
        .shadow
        .as_mut()
        .ok_or_else(|| EditError::Invalid("layer has no shadow".into()))
}

fn glow_mut(e: &mut Element) -> EditResult<&mut mz_model::paint::Glow> {
    e.decorations
        .glow
        .as_mut()
        .ok_or_else(|| EditError::Invalid("layer has no glow".into()))
}

fn set<T: mz_model::Interpolate + mz_model::track::Modulate>(
    t: &mut Track<T>,
    p: f64,
    tol: f64,
    v: T,
    animate: bool,
) {
    if animate && t.keys().is_empty() {
        t.add_key(p, tol);
    }
    t.set_at(p, tol, v);
}

fn apply(
    e: &mut Element,
    prop: Property,
    value: &Value,
    p: f64,
    tol: f64,
    animate: bool,
) -> std::result::Result<(), EditError> {
    let bad = || EditError::Invalid(format!("{prop:?} does not take {value:?}"));
    match (prop, value) {
        (Property::Position, Value::Vec2(v)) => {
            let z = e.transform.position.keyframed(p).z;
            set(
                &mut e.transform.position,
                p,
                tol,
                Vec3::new(v.x, v.y, z),
                animate,
            )
        }
        (Property::Anchor, Value::Vec2(v)) => set(&mut e.transform.anchor, p, tol, *v, animate),
        (Property::Scale, Value::Vec2(v)) => set(&mut e.transform.scale, p, tol, *v, animate),
        (Property::Scale, Value::Scalar(s)) => {
            set(&mut e.transform.scale, p, tol, Vec2::new(*s, *s), animate)
        }
        (Property::Rotation, Value::Scalar(s)) => {
            set(&mut e.transform.rotation, p, tol, *s, animate)
        }
        (Property::Opacity, Value::Scalar(s)) => {
            set(&mut e.transform.opacity, p, tol, s.clamp(0.0, 1.0), animate)
        }
        (Property::FillColor, Value::Color(c)) => match &mut e.content {
            Content::Shape(ShapeContent { fill, .. }) | Content::Text(TextContent { fill, .. }) => {
                match fill {
                    Fill::Solid { color } => set(color, p, tol, *c, animate),
                    other => *other = Fill::solid(*c),
                }
            }
            _ => return Err(bad()),
        },
        (Property::TextSize, Value::Scalar(s)) => match &mut e.content {
            Content::Text(t) => set(&mut t.style.size, p, tol, s.max(1.0), animate),
            _ => return Err(bad()),
        },
        (Property::Volume, Value::Scalar(s)) => match &mut e.content {
            Content::Audio(a) => set(&mut a.volume, p, tol, s.max(0.0), animate),
            Content::Media(m) => set(&mut m.volume, p, tol, s.max(0.0), animate),
            _ => return Err(bad()),
        },
        (Property::StrokeWidth, Value::Scalar(s)) => {
            set(&mut stroke_mut(e)?.width, p, tol, s.max(0.0), animate)
        }
        (Property::StrokeColor, Value::Color(c)) => {
            set(&mut stroke_mut(e)?.color, p, tol, *c, animate)
        }
        (Property::TrimStart, Value::Scalar(s)) => {
            set(&mut trim_mut(e)?.start, p, tol, s.clamp(0.0, 1.0), animate)
        }
        (Property::TrimEnd, Value::Scalar(s)) => {
            set(&mut trim_mut(e)?.end, p, tol, s.clamp(0.0, 1.0), animate)
        }
        (Property::TrimOffset, Value::Scalar(s)) => {
            set(&mut trim_mut(e)?.offset, p, tol, *s, animate)
        }
        (Property::LetterSpacing, Value::Scalar(s)) => {
            set(&mut text_mut(e)?.style.letter_spacing, p, tol, *s, animate)
        }
        (Property::LineSpacing, Value::Scalar(s)) => set(
            &mut text_mut(e)?.style.line_spacing,
            p,
            tol,
            s.max(0.1),
            animate,
        ),
        (Property::CornerRadius, Value::Scalar(s)) => {
            set(radius_mut(e)?, p, tol, s.max(0.0), animate)
        }
        (Property::ShadowBlur, Value::Scalar(s)) => {
            set(&mut shadow_mut(e)?.blur, p, tol, s.max(0.0), animate)
        }
        (Property::ShadowColor, Value::Color(c)) => {
            set(&mut shadow_mut(e)?.color, p, tol, *c, animate)
        }
        (Property::ShadowOffset, Value::Vec2(v)) => {
            set(&mut shadow_mut(e)?.offset, p, tol, *v, animate)
        }
        (Property::GlowRadius, Value::Scalar(s)) => {
            set(&mut glow_mut(e)?.radius, p, tol, s.max(0.0), animate)
        }
        (Property::GlowIntensity, Value::Scalar(s)) => {
            set(&mut glow_mut(e)?.intensity, p, tol, s.max(0.0), animate)
        }
        (Property::GlowColor, Value::Color(c)) => set(&mut glow_mut(e)?.color, p, tol, *c, animate),
        (Property::Depth, Value::Scalar(z)) => {
            let at = e.transform.position.keyframed(p);
            set(
                &mut e.transform.position,
                p,
                tol,
                Vec3::new(at.x, at.y, *z),
                animate,
            )
        }
        (Property::Tilt, Value::Vec2(v)) => set(&mut e.transform.tilt, p, tol, *v, animate),
        (Property::Skew, Value::Vec2(v)) => set(
            &mut e.transform.skew,
            p,
            tol,
            Vec2::new(v.x.clamp(-85.0, 85.0), v.y.clamp(-85.0, 85.0)),
            animate,
        ),
        (Property::Fov, Value::Scalar(s)) => set(
            &mut camera_mut(e)?.fov,
            p,
            tol,
            s.clamp(1.0, 170.0),
            animate,
        ),
        (Property::TimeRemap, Value::Scalar(s)) => set(remap_mut(e)?, p, tol, s.max(0.0), animate),
        (Property::Morph, Value::Scalar(s)) => {
            set(morph_mut(e)?, p, tol, s.clamp(0.0, 1.0), animate)
        }
        (Property::Follow, Value::Scalar(s)) => set(follow_mut(e)?, p, tol, *s, animate),
        _ => return Err(bad()),
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::{temp_store, NewProject};
    use mz_model::EvalCtx;
    use mz_time::FrameRate;

    fn session(tag: &str) -> Session {
        let store = temp_store(tag);
        let doc = store
            .create(
                &NewProject {
                    title: "T".into(),
                    width: 1000,
                    height: 1000,
                    frame_rate: FrameRate::FPS_30,
                    duration_ms: 10_000,
                    background: Color::BLACK,
                },
                0,
            )
            .unwrap();
        Session::open(store, &doc.header.id.to_string(), 1 << 20, || 7).unwrap()
    }

    #[test]
    fn elements_insert_as_one_nested_layer_and_undo() {
        let mut s = session("insert-el");
        // An element: a 400×400 piece with one shape and some media.
        let mut el = session("insert-el-src");
        el.add_shape(ShapeKind::Ellipse, 0).unwrap();
        let mut piece = (**el.document()).clone();
        piece.root.width = 2000;
        piece.root.height = 500;
        piece.root.duration = 3000;
        piece.header.title = "Logo sting".into();
        piece.header.kind = mz_model::ProjectKind::Element;

        let id = s.insert_element(&piece, 1000).unwrap();
        let doc = s.document();
        let g = doc.root.get(id).unwrap();
        assert_eq!(g.name, "Logo sting");
        assert_eq!((g.span.start, g.span.end), (1000, 4000));
        let Content::Group(gc) = &g.content else {
            panic!("not nested")
        };
        assert_eq!(gc.scene.elements.len(), 1);
        assert_ne!(
            gc.scene.elements[0].id, piece.root.elements[0].id,
            "fresh ids"
        );
        // 2000 px wide into a 1000 px canvas: scaled to half.
        assert_eq!(g.transform.scale.keyframed(0.0), Vec2::new(0.5, 0.5));
        // The renderer centres the nested canvas on the layer's origin: the piece's centre
        // lands on the canvas centre.
        let to_parent = g
            .transform
            .sample(g.ctx_at(1000.0))
            .matrix()
            .then_after(mz_model::Affine2::translate(-1000.0, -250.0));
        let c = to_parent.apply(Vec2::new(1000.0, 250.0));
        let (w, h) = (doc.root.width as f32, doc.root.height as f32);
        assert!(
            (c.x - w / 2.0).abs() < 1e-3 && (c.y - h / 2.0).abs() < 1e-3,
            "{c:?}"
        );
        assert!(s.editor().selection().elements.contains(&id));

        // Inserting twice gives independent copies.
        let again = s.insert_element(&piece, 0).unwrap();
        assert_ne!(again, id);
        assert!(s.undo() && s.undo());
        assert!(s.document().root.get(id).is_none());
    }

    #[test]
    fn copy_and_paste_layers() {
        let mut s = session("clip");
        let a = s.add_shape(ShapeKind::Rectangle, 500).unwrap();
        let b = s.add_text("Hi", 1500).unwrap();
        let clip = s.copy_layers(&[a, b]).unwrap();
        assert_eq!(clip.root.elements.len(), 2);
        assert_eq!(clip.root.elements[0].span.start, 0, "times start at 0");
        let before = s.document().root.elements.len();
        let pasted = s.paste_layers(&clip, 2000).unwrap();
        let r = &s.document().root;
        assert_eq!(r.elements.len(), before + 2);
        assert!(!pasted.contains(&a) && !pasted.contains(&b), "fresh ids");
        assert_eq!(r.get(pasted[0]).unwrap().span.start, 2000);
        assert_eq!(r.get(pasted[1]).unwrap().span.start, 3000);
        assert_eq!(r.elements.last().unwrap().id, pasted[1], "on top");
        s.undo();
        assert_eq!(s.document().root.elements.len(), before);
        assert!(s.copy_layers(&[]).is_err());
    }

    #[test]
    fn canvas_changes_keep_layers_in_place() {
        let mut s = session("canvas");
        let (w0, h0) = {
            let r = &s.document().root;
            (r.width as f32, r.height as f32)
        };
        let id = s.add_shape(ShapeKind::Rectangle, 0).unwrap();
        // A layer at the centre and one keyed a quarter in from the top-left.
        let (cx, cy) = (w0 / 2.0, h0 / 2.0);
        s.set_property(
            id,
            Property::Position,
            Value::Vec2(Vec2::new(cx, cy)),
            0,
            true,
            false,
        )
        .unwrap();
        s.set_property(
            id,
            Property::Position,
            Value::Vec2(Vec2::new(w0 / 4.0, h0 / 4.0)),
            1000,
            true,
            false,
        )
        .unwrap();
        let get = |s: &Session| s.document().root.get(id).unwrap().clone();
        let scale0 = get(&s).transform.scale.value;

        // Square frame of the short side, Fit: the centre stays the centre, the quarter point
        // keeps its place relative to the centre, scaled by the frame's change.
        let side = w0.min(h0) as u32;
        s.set_canvas(
            side,
            side,
            30.0,
            Color::rgba(0.0, 1.0, 0.0, 1.0),
            Reframe::Fit,
        )
        .unwrap();
        let e = get(&s);
        let k = (side as f32 / w0).min(side as f32 / h0);
        let c = side as f32 / 2.0;
        let keys = e.transform.position.keys();
        assert_eq!((keys[0].value.x, keys[0].value.y), (c, c));
        assert!((keys[1].value.x - (c - w0 / 4.0 * k)).abs() < 0.01);
        assert!((keys[1].value.y - (c - h0 / 4.0 * k)).abs() < 0.01);
        assert!((e.transform.scale.value.x - scale0.x * k).abs() < 1e-5);
        let r = &s.document().root;
        assert_eq!((r.width, r.height), (side, side));
        assert_eq!(r.frame_rate.as_f64(), 30.0);

        // One undo step puts it all back.
        s.undo();
        let r = &s.document().root;
        assert_eq!((r.width as f32, r.height as f32), (w0, h0));
        assert_eq!(get(&s).transform.position.keys()[0].value.x, cx);

        // Keep size: same pixels, re-centred; resolution-only change scales exactly.
        s.set_canvas(
            side,
            side,
            30.0,
            Color::rgba(0.0, 0.0, 0.0, 1.0),
            Reframe::Keep,
        )
        .unwrap();
        assert_eq!(get(&s).transform.scale.value, scale0);
        s.set_canvas(
            side * 2,
            side * 2,
            30.0,
            Color::rgba(0.0, 0.0, 0.0, 1.0),
            Reframe::Fit,
        )
        .unwrap();
        assert_eq!(get(&s).transform.position.keys()[0].value.x, side as f32);
        assert!(s
            .set_canvas(1, 1, 30.0, Color::rgba(0.0, 0.0, 0.0, 1.0), Reframe::Fit)
            .is_err());
    }

    #[test]
    fn add_animate_undo_and_save() {
        let mut s = session("anim");
        let id = s.add_shape(ShapeKind::Rectangle, 0).unwrap();
        assert!(s.editor().selection().elements.contains(&id));
        s.set_property(
            id,
            Property::Position,
            Value::Vec2(Vec2::new(100.0, 100.0)),
            0,
            true,
            false,
        )
        .unwrap();
        s.set_property(
            id,
            Property::Position,
            Value::Vec2(Vec2::new(900.0, 100.0)),
            4000,
            true,
            false,
        )
        .unwrap();
        let doc = s.document().clone();
        let e = doc.root.get(id).unwrap();
        assert_eq!(e.transform.position.keys().len(), 2);
        let mid = e
            .transform
            .position
            .sample(EvalCtx::new(e.span.fraction(2000), 0.0));
        assert!((mid.x - 500.0).abs() < 1.0, "{mid:?}");
        // A change within half a frame of a keyframe updates it instead of adding another.
        s.set_property(
            id,
            Property::Position,
            Value::Vec2(Vec2::new(800.0, 100.0)),
            4010,
            true,
            false,
        )
        .unwrap();
        assert_eq!(
            s.document()
                .root
                .get(id)
                .unwrap()
                .transform
                .position
                .keys()
                .len(),
            2
        );
        assert!(s.undo());
        assert!(s.save().unwrap());
        assert!(!s.save().unwrap());
        let root = s.store.root().to_path_buf();
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn keyframes_move_together_and_replace() {
        let mut s = session("movekeys");
        let id = s.add_text("Hello", 1000).unwrap();
        let times = |s: &Session, p| -> Vec<Ms> {
            s.keyframes(id, p)
                .unwrap()
                .into_iter()
                .map(|k| k.0)
                .collect()
        };
        s.add_keyframe(id, Property::Rotation, 1000).unwrap();
        s.add_keyframe(id, Property::Rotation, 2000).unwrap();
        s.add_keyframe(id, Property::Opacity, 2000).unwrap();
        // A drag: two steps, one undo.
        s.move_keyframes(id, 2000, 2200, true).unwrap();
        s.move_keyframes(id, 2200, 2500, true).unwrap();
        s.end_gesture();
        assert_eq!(times(&s, Property::Rotation), vec![1000, 2500]);
        assert_eq!(times(&s, Property::Opacity), vec![2500]);
        // Dropped onto another keyframe, it takes that one's place.
        s.move_keyframes(id, 2500, 1000, false).unwrap();
        assert_eq!(times(&s, Property::Rotation), vec![1000]);
        assert!(s.move_keyframes(id, 4000, 1500, false).is_err());
        assert!(s.undo());
        assert!(s.undo());
        assert_eq!(times(&s, Property::Rotation), vec![1000, 2000]);
        assert_eq!(times(&s, Property::Opacity), vec![2000]);
    }

    #[test]
    fn static_edits_and_keyframe_toggle() {
        let mut s = session("static");
        let id = s.add_text("Hello", 1000).unwrap();
        s.set_property(
            id,
            Property::Opacity,
            Value::Scalar(0.5),
            1500,
            false,
            false,
        )
        .unwrap();
        assert_eq!(
            s.document().root.get(id).unwrap().transform.opacity.value,
            0.5
        );
        s.add_keyframe(id, Property::Rotation, 1000).unwrap();
        s.add_keyframe(id, Property::Rotation, 3000).unwrap();
        assert_eq!(
            s.document()
                .root
                .get(id)
                .unwrap()
                .transform
                .rotation
                .keys()
                .len(),
            2
        );
        s.remove_keyframe(id, Property::Rotation, 3000).unwrap();
        assert_eq!(
            s.document()
                .root
                .get(id)
                .unwrap()
                .transform
                .rotation
                .keys()
                .len(),
            1
        );
        assert!(s
            .set_property(id, Property::Volume, Value::Scalar(1.0), 1000, false, false)
            .is_err());
        s.set_text(id, "World").unwrap();
        s.set_property(
            id,
            Property::FillColor,
            Value::Color(Color::rgba(1.0, 0.0, 0.0, 1.0)),
            1000,
            false,
            false,
        )
        .unwrap();
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn unusual_media_names_survive_a_package_round_trip() {
        let mut s = session("odd-ext");
        let src = s.store.root().join("in");
        std::fs::create_dir_all(s.store.root()).unwrap();
        std::fs::write(&src, b"fake photo bytes").unwrap();
        let facts = MediaFacts {
            kind: MediaKind::Image,
            mime: "image/jpeg".into(),
            width: Some(10),
            height: Some(10),
            rotation: 0,
            duration_ms: None,
            fps: None,
            has_audio: false,
            hdr: false,
        };
        let m = s.import_media(&src, "photo.jpeg_large", facts).unwrap();
        s.add_media_layer(m, 0).unwrap();
        // Importing is one undo step: media and layer go together.
        s.undo();
        assert!(s.document().media.is_empty() && s.document().root.elements.is_empty());
        s.redo();
        assert_eq!(s.document().root.elements.len(), 1);
        s.save().unwrap();
        let item = s.document().media[&m].clone();
        assert!(s.store.media_path(&item).exists());
        let pkg = s.store.root().join("odd.mzp");
        s.store.export_package(s.id(), &pkg).unwrap();
        // Imported into another store, the media is found where the project looks for it.
        let other = crate::store::ProjectStore::new(s.store.root().join("other"), "dev-2");
        let doc = other.import_package(&pkg, 1).unwrap();
        assert!(other.media_path(&doc.media[&m]).exists());
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn imports_media_once_and_adds_fitted_layers() {
        let mut s = session("media");
        let src = s.store.root().join("in.mp4");
        std::fs::create_dir_all(s.store.root()).unwrap();
        std::fs::write(&src, b"fake video bytes").unwrap();
        let facts = MediaFacts {
            kind: MediaKind::Video,
            mime: "video/avc".into(),
            width: Some(1920),
            height: Some(1080),
            rotation: 0,
            duration_ms: Some(3000),
            fps: Some(30.0),
            has_audio: true,
            hdr: false,
        };
        let a = s.import_media(&src, "clip.mp4", facts.clone()).unwrap();
        let b = s.import_media(&src, "clip again.mp4", facts).unwrap();
        assert_eq!(a, b, "same bytes are the same media");
        assert!(s.media_path(a).unwrap().exists());
        let layer = s.add_media_layer(a, 500).unwrap();
        let doc = s.document().clone();
        let e = doc.root.get(layer).unwrap();
        assert_eq!(e.span, Lifespan::new(500, 3500));
        // A song comes in at its full length, not the 5 s default.
        let song_src = s.store.root().join("song.mp3");
        std::fs::write(&song_src, b"fake song bytes").unwrap();
        let song = s
            .import_media(
                &song_src,
                "song.mp3",
                MediaFacts {
                    kind: MediaKind::Audio,
                    mime: "audio/mpeg".into(),
                    width: None,
                    height: None,
                    rotation: 0,
                    duration_ms: Some(180_000),
                    fps: None,
                    has_audio: true,
                    hdr: false,
                },
            )
            .unwrap();
        let track = s.add_media_layer(song, 0).unwrap();
        assert_eq!(
            s.document().root.get(track).unwrap().span,
            Lifespan::new(0, 180_000)
        );
        let Content::Media(m) = &e.content else {
            panic!()
        };
        assert!(
            (m.size.x - 1000.0).abs() < 1e-3 && (m.size.y - 562.5).abs() < 1e-3,
            "{:?}",
            m.size
        );
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn timeline_edits_with_gestures() {
        let mut s = session("tl");
        let id = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        for _ in 0..5 {
            s.move_by(&BTreeSet::from([id]), 100, true).unwrap();
        }
        s.end_gesture();
        assert_eq!(s.document().root.get(id).unwrap().span.start, 500);
        assert_eq!(s.editor().undo_info().undo.as_deref(), Some("Move"));
        let r = s.split(id, 2000).unwrap();
        assert_eq!(s.document().root.elements.len(), 2);
        s.trim_end(r, 3000, false).unwrap();
        s.delete(&BTreeSet::from([id])).unwrap();
        assert_eq!(s.document().root.elements.len(), 1);
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }
    #[test]
    fn style_patches_and_decoration_properties() {
        use crate::style::{default_shadow, default_stroke, StylePatch};
        use crate::view::element_props;
        let mut s = session("style");
        let id = s.add_shape(ShapeKind::RoundedRectangle, 0).unwrap();
        // Decoration properties need the decoration first.
        assert!(s
            .set_property(
                id,
                Property::StrokeWidth,
                Value::Scalar(3.0),
                0,
                false,
                false
            )
            .is_err());
        s.set_style(
            id,
            &StylePatch {
                stroke: Some(Some(default_stroke())),
                shadow: Some(Some(default_shadow())),
                ..Default::default()
            },
            false,
        )
        .unwrap();
        s.set_property(
            id,
            Property::StrokeWidth,
            Value::Scalar(2.0),
            0,
            true,
            false,
        )
        .unwrap();
        s.set_property(
            id,
            Property::StrokeWidth,
            Value::Scalar(10.0),
            1000,
            true,
            false,
        )
        .unwrap();
        s.set_property(id, Property::TrimEnd, Value::Scalar(0.5), 0, false, false)
            .unwrap();
        s.set_property(
            id,
            Property::CornerRadius,
            Value::Scalar(30.0),
            0,
            false,
            false,
        )
        .unwrap();
        let p = element_props(s.document(), id, 500).unwrap();
        assert!(
            (p.stroke_width.unwrap() - 6.0).abs() < 1.0,
            "{:?}",
            p.stroke_width
        );
        assert_eq!(p.trim, Some([0.0, 0.5, 0.0]));
        assert_eq!(p.corner_radius, Some(30.0));
        assert!(p.animated.contains(&"strokeWidth".to_string()));
        assert!(p.shadow_blur.is_some() && p.glow_radius.is_none());
        // Slider drags with `gesture` coalesce into one undo step.
        for blur in [4.0, 8.0, 12.0] {
            let mut sh = default_shadow();
            sh.blur = Track::fixed(blur);
            s.set_style(
                id,
                &StylePatch {
                    shadow: Some(Some(sh)),
                    ..Default::default()
                },
                true,
            )
            .unwrap();
        }
        s.end_gesture();
        assert!(s.undo());
        let p = element_props(s.document(), id, 0).unwrap();
        assert_eq!(p.shadow_blur, Some(16.0));
        assert_eq!(Property::from_name("glowColor"), Some(Property::GlowColor));
        assert_eq!(Property::TrimOffset.name(), "trimOffset");
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn pen_paths_get_an_outline_when_open() {
        use mz_model::content::{Contour, PathPoint};
        let mut s = session("pen");
        let pt = |x: f32, y: f32| PathPoint {
            pos: Track::fixed(Vec2::new(x, y)),
            handle_in: None,
            handle_out: None,
        };
        let path = |closed: bool, n: usize| Geometry::Path {
            contours: vec![Contour {
                closed,
                hole: false,
                points: (0..n)
                    .map(|i| pt(i as f32 * 10.0, (i % 2) as f32 * 10.0))
                    .collect(),
            }],
        };
        let open = s.add_path_shape(path(false, 3), 0).unwrap();
        let e = s.document().root.get(open).unwrap();
        assert!(e.decorations.stroke.is_some());
        assert!(matches!(
            &e.content,
            Content::Shape(ShapeContent {
                fill: Fill::None,
                ..
            })
        ));
        let closed = s.add_path_shape(path(true, 3), 0).unwrap();
        assert!(s
            .document()
            .root
            .get(closed)
            .unwrap()
            .decorations
            .stroke
            .is_none());
        assert!(s.add_path_shape(path(false, 1), 0).is_err());
        assert!(s
            .add_path_shape(
                Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(1.0, 1.0))
                },
                0
            )
            .is_err());
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn groups_cameras_nulls_and_parenting() {
        use crate::style::{style_view, StylePatch};
        use mz_model::content::{Precompose, RetimeMethod};
        let mut s = session("comp");
        let a = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        let b = s.add_shape(ShapeKind::Rectangle, 0).unwrap();
        let g = s.group(&[a, b]).unwrap();
        assert_eq!(s.document().root.elements.len(), 1);
        // Children stay editable inside the group.
        s.set_property(g, Property::Opacity, Value::Scalar(0.5), 0, false, false)
            .unwrap();
        s.set_property(a, Property::Rotation, Value::Scalar(30.0), 0, false, false)
            .unwrap();
        let patch: StylePatch = serde_json::from_str(
            r#"{"precompose":"fixed","retime":{"method":"loop"},"showBackground":true}"#,
        )
        .unwrap();
        s.set_style(g, &patch, false).unwrap();
        let v = style_view(s.document().root.get(g).unwrap());
        assert_eq!(v.precompose, Some(Precompose::Fixed));
        assert_eq!(v.retime.unwrap().method, RetimeMethod::Loop);
        assert!(s.ungroup(g).is_err());
        let plain: StylePatch =
            serde_json::from_str(r#"{"precompose":"off","retime":{"method":"off"}}"#).unwrap();
        s.set_style(g, &plain, false).unwrap();
        s.set_property(g, Property::Opacity, Value::Scalar(1.0), 0, false, false)
            .unwrap();
        assert_eq!(s.ungroup(g).unwrap().len(), 2);
        assert_eq!(s.document().root.elements.len(), 2);

        let cam = s.add_camera(0).unwrap();
        s.set_property(cam, Property::Fov, Value::Scalar(35.0), 0, false, false)
            .unwrap();
        s.set_property(
            a,
            Property::Tilt,
            Value::Vec2(Vec2::new(20.0, 0.0)),
            0,
            false,
            false,
        )
        .unwrap();
        s.set_property(a, Property::Depth, Value::Scalar(300.0), 0, false, false)
            .unwrap();
        let ae = s.document().root.get(a).unwrap().clone();
        assert_eq!(ae.transform.position.value.z, 300.0);
        s.set_property(
            a,
            Property::Skew,
            Value::Vec2(Vec2::new(-21.0, 120.0)),
            0,
            false,
            false,
        )
        .unwrap();
        let skew = s.document().root.get(a).unwrap().transform.skew.value;
        assert_eq!((skew.x, skew.y), (-21.0, 85.0));

        // Easing: read per keyframe, set on one or on all, undone as one step per gesture.
        s.add_keyframe(a, Property::Rotation, 0).unwrap();
        s.set_property(
            a,
            Property::Rotation,
            Value::Scalar(90.0),
            1000,
            true,
            false,
        )
        .unwrap();
        s.set_property(a, Property::Rotation, Value::Scalar(0.0), 2000, true, false)
            .unwrap();
        let keys = s.keyframes(a, Property::Rotation).unwrap();
        assert_eq!(
            keys.iter().map(|k| k.0).collect::<Vec<_>>(),
            [0, 1000, 2000]
        );
        assert!(keys.iter().all(|k| k.1 == Easing::Linear));
        for x in [0.1, 0.2, 0.3] {
            let e = Easing::CubicBezier {
                x1: x,
                y1: 0.0,
                x2: 0.2,
                y2: 1.0,
            };
            s.set_easing(a, Property::Rotation, 1000, e, false, true)
                .unwrap();
        }
        s.end_gesture();
        let keys = s.keyframes(a, Property::Rotation).unwrap();
        assert_eq!(
            keys[1].1,
            Easing::CubicBezier {
                x1: 0.3,
                y1: 0.0,
                x2: 0.2,
                y2: 1.0
            }
        );
        assert_eq!(keys[2].1, Easing::Linear);
        s.undo();
        assert_eq!(
            s.keyframes(a, Property::Rotation).unwrap()[1].1,
            Easing::Linear
        );
        s.set_easing(a, Property::Rotation, 2000, Easing::Hold, true, false)
            .unwrap();
        assert!(s
            .keyframes(a, Property::Rotation)
            .unwrap()
            .iter()
            .all(|k| k.1 == Easing::Hold));
        assert!(s
            .set_easing(a, Property::Rotation, 1500, Easing::Hold, false, false)
            .is_err());
        assert_eq!(ae.transform.tilt.value, Vec2::new(20.0, 0.0));

        let null = s.add_null(0).unwrap();
        s.set_parent(a, Some(null)).unwrap();
        assert!(s.set_parent(null, Some(a)).is_err());
        assert_eq!(
            style_view(s.document().root.get(a).unwrap()).parent,
            Some(null)
        );
        s.set_parent(a, None).unwrap();
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn text_animators_and_clip_timing_through_style() {
        use crate::style::{style_view, StylePatch};
        let mut s = session("anim");
        let t = s.add_text("Hello", 0).unwrap();
        let patch: StylePatch = serde_json::from_str(
            r#"{"animators":[{"name":"Fade","selector":{"end":{"value":0.5}},"props":{"opacity":{"value":0.0}}}]}"#,
        )
        .unwrap();
        s.set_style(t, &patch, false).unwrap();
        let v = style_view(s.document().root.get(t).unwrap());
        assert_eq!(v.animators.unwrap()[0].name, "Fade");
        // A shape has no clip timing.
        let sh = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        let timing: StylePatch = serde_json::from_str(r#"{"timing":{"hold":500}}"#).unwrap();
        assert!(s.set_style(sh, &timing, false).is_err());
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn expressions_on_properties_and_effect_parameters() {
        let mut s = session("expr");
        let id = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        s.set_expression(id, Property::Rotation, Some("time * 90".into()))
            .unwrap();
        assert_eq!(
            s.expression(id, Property::Rotation).unwrap().as_deref(),
            Some("time * 90")
        );
        assert_eq!(s.expression_names(id), ["rotation"]);
        s.undo();
        assert!(s.expression(id, Property::Rotation).unwrap().is_none());
        s.redo();
        s.set_expression(id, Property::Rotation, Some("  ".into()))
            .unwrap();
        assert!(s.expression_names(id).is_empty(), "blank removes");
        let fx = s.add_effect(id, "blur.gaussian").unwrap();
        s.set_effect_expression(id, fx, "radius", Some("wiggle(1, 5)".into()))
            .unwrap();
        let e = s.document().root.get(id).unwrap().clone();
        assert_eq!(
            crate::effects::effect_expression(&e, fx, "radius").as_deref(),
            Some("wiggle(1, 5)")
        );
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn effect_parameters_have_easing_like_properties() {
        let mut s = session("fxease");
        let id = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        let fx = s.add_effect(id, "blur.gaussian").unwrap();
        assert!(
            s.effect_keyframes(id, fx, "radius").is_err(),
            "not changed yet"
        );
        s.effect_keyframe(id, fx, "radius", 0, true).unwrap();
        s.effect_keyframe(id, fx, "radius", 1000, true).unwrap();
        let ease: Easing =
            serde_json::from_str(r#"{"type":"cubicBezier","x1":0.4,"y1":0.0,"x2":0.2,"y2":1.0}"#)
                .unwrap();
        s.set_effect_easing(id, fx, "radius", 1000, ease.clone(), false, false)
            .unwrap();
        let keys = s.effect_keyframes(id, fx, "radius").unwrap();
        assert_eq!(keys.iter().map(|k| k.0).collect::<Vec<_>>(), [0, 1000]);
        assert_eq!(keys[1].1, ease);
        assert!(s
            .set_effect_easing(id, fx, "radius", 500, ease, false, false)
            .is_err());
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn a_preset_replaces_settings_fitted_to_the_layer() {
        let mut s = session("preset");
        let id = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        let fx = s
            .add_effect(id, "com.alightcreative.effects.lensblur2")
            .unwrap();
        let ms = s.document().root.get(id).unwrap().span.duration();
        s.apply_effect_preset(id, fx, "focusing").unwrap();
        // "Focusing" keeps its 0.92 s start whatever the layer's length.
        let keys = s.effect_keyframes(id, fx, "strength").unwrap();
        assert_eq!(keys.len(), 2);
        assert_eq!(keys[0].0, 0);
        assert!((keys[1].0 - 920).abs() <= 2, "{ms} ms layer: {keys:?}");
        assert!(matches!(keys[1].1, Easing::CubicBezier { .. }));
        assert!(s.apply_effect_preset(id, fx, "nope").is_err());
        assert!(s.undo());
        assert!(s.effect_keyframes(id, fx, "strength").is_err(), "undone");
        let e = s.document().root.get(id).unwrap();
        let v = crate::effects::effects_view(e, mz_model::EvalCtx::new(0.0, 0.0), 0.0);
        assert!(v[0].presets.iter().any(|p| p.label == "Focusing"));
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn shake_follow_and_morph() {
        use crate::style::style_view;
        let mut s = session("builtins");
        let path = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        let rider = s.add_shape(ShapeKind::Rectangle, 0).unwrap();
        s.set_shake(rider, 20.0, 5.0, 12.0, 0.5).unwrap();
        let v = style_view(s.document().root.get(rider).unwrap());
        let sh = v.shake.unwrap();
        assert_eq!(
            (sh.strength, sh.twist, sh.speed, sh.settle),
            (20.0, 5.0, 12.0, 0.5)
        );
        s.set_shake(rider, 0.0, 0.0, 12.0, 0.5).unwrap();
        assert!(style_view(s.document().root.get(rider).unwrap())
            .shake
            .is_none());

        s.set_follow(rider, Some(path), true).unwrap();
        assert!(s.set_follow(rider, Some(rider), true).is_err());
        s.set_property(
            rider,
            Property::Follow,
            Value::Scalar(0.25),
            0,
            false,
            false,
        )
        .unwrap();
        let f = s
            .document()
            .root
            .get(rider)
            .unwrap()
            .follow
            .clone()
            .unwrap();
        assert_eq!((f.path, f.orient), (path, true));
        s.set_follow(rider, None, false).unwrap();
        assert!(s.document().root.get(rider).unwrap().follow.is_none());

        s.morph_into(path, Some("star")).unwrap();
        let v = style_view(s.document().root.get(path).unwrap());
        assert_eq!(v.morph_to.as_deref(), Some("star"));
        s.set_property(path, Property::Morph, Value::Scalar(0.8), 0, false, false)
            .unwrap();
        s.morph_into(path, None).unwrap();
        // At its start the morph shows the ellipse; ending it keeps that.
        assert!(matches!(
            s.document().root.get(path).unwrap().content,
            Content::Shape(ShapeContent {
                geometry: Geometry::Ellipse { .. },
                ..
            }) | Content::Shape(ShapeContent {
                geometry: Geometry::Parametric { .. },
                ..
            })
        ));
        assert!(s.morph_into(path, Some("nope")).is_err());
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn effects_blend_clip_and_adjustment_layers() {
        use crate::effects::{effects_view, ParamValue};
        use mz_model::paint::BlendMode;
        let mut s = session("fx");
        let id = s.add_shape(ShapeKind::Ellipse, 0).unwrap();
        let fx = s.add_effect(id, "blur.gaussian").unwrap();
        s.set_effect_param(id, fx, "radius", &ParamValue::Float(2.0), 0, true, false)
            .unwrap();
        s.set_effect_param(
            id,
            fx,
            "radius",
            &ParamValue::Float(20.0),
            2000,
            true,
            false,
        )
        .unwrap();
        let e = s.document().root.get(id).unwrap().clone();
        let v = effects_view(&e, e.ctx_at(1000.0), 0.01);
        assert!(v[0].params[0].animated);
        s.set_effect_enabled(id, fx, false).unwrap();
        assert_eq!(
            s.editor().undo_info().undo.as_deref(),
            Some("Disable effect")
        );
        s.set_blend(id, BlendMode::Screen).unwrap();
        s.set_clip_to_below(id, true).unwrap();
        let e = s.document().root.get(id).unwrap();
        assert_eq!((e.blend, e.clip_to_below), (BlendMode::Screen, true));
        let adj = s.add_adjustment(0).unwrap();
        assert!(matches!(
            s.document().root.get(adj).unwrap().content,
            Content::Adjustment
        ));
        s.add_effect(adj, "color.invert").unwrap();
        s.remove_effect(id, fx).unwrap();
        assert!(s.document().root.get(id).unwrap().effects.is_empty());
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }

    #[test]
    fn library_shapes_drawings_and_fonts() {
        use mz_model::content::{BrushPoint, BrushStroke, BrushTool};
        let mut s = session("lib");
        let star = s.add_library_shape("star", "Star", 0).unwrap();
        let e = s.document().root.get(star).unwrap();
        assert!(matches!(
            &e.content,
            Content::Shape(ShapeContent { geometry: Geometry::Parametric { shape, .. }, .. }) if shape == "star"
        ));
        // Change shape keeps the size and colour; the default name follows the shape.
        let heart = s.add_library_shape("heart", "Heart", 0).unwrap();
        s.change_shape(heart, "rocket").unwrap();
        let e = s.document().root.get(heart).unwrap();
        assert_eq!(e.name, "Rocket");
        assert!(matches!(
            &e.content,
            Content::Shape(ShapeContent { geometry: Geometry::Parametric { shape, .. }, .. }) if shape == "rocket"
        ));
        s.change_shape(heart, "ellipse").unwrap();
        assert!(s.change_shape(heart, "nope").is_err());
        // Edit points: a free path with the shape's curves.
        s.shape_to_path(star, 0.0).unwrap();
        let e = s.document().root.get(star).unwrap();
        assert!(matches!(
            &e.content,
            Content::Shape(ShapeContent { geometry: Geometry::Path { contours }, .. }) if contours[0].points.len() == 10
        ));
        // A ribbon is added wide; a zigzag is a line, so it gets an outline and no fill.
        let ribbon = s.add_library_shape("ribbon", "Ribbon", 0).unwrap();
        let e = s.document().root.get(ribbon).unwrap();
        let Content::Shape(ShapeContent {
            geometry: Geometry::Parametric { params, .. },
            ..
        }) = &e.content
        else {
            panic!("not a shape")
        };
        let Some(mz_model::effect::Param::Vec2(size)) = params.get("size") else {
            panic!("no size")
        };
        let v = size.sample(EvalCtx::new(0.0, 0.0));
        assert!(v.x > 2.5 * v.y, "{v:?}");
        let zig = s.add_library_shape("zigzag", "Zigzag", 0).unwrap();
        let e = s.document().root.get(zig).unwrap();
        assert!(e.decorations.stroke.is_some());
        assert!(matches!(
            &e.content,
            Content::Shape(ShapeContent {
                fill: Fill::None,
                ..
            })
        ));
        let d = s.add_drawing(0).unwrap();
        let stroke = BrushStroke {
            tool: BrushTool::Pen,
            color: Color::WHITE,
            width: 6.0,
            points: vec![
                BrushPoint {
                    x: 0.0,
                    y: 0.0,
                    pressure: 1.0,
                },
                BrushPoint {
                    x: 50.0,
                    y: 10.0,
                    pressure: 1.0,
                },
            ],
        };
        s.add_brush_stroke(d, stroke.clone()).unwrap();
        s.add_brush_stroke(d, stroke.clone()).unwrap();
        assert!(s.add_brush_stroke(star, stroke).is_err());
        assert_eq!(
            crate::style::style_view(s.document().root.get(d).unwrap()).drawing_strokes,
            Some(2)
        );
        assert!(s.undo());
        assert_eq!(
            crate::style::style_view(s.document().root.get(d).unwrap()).drawing_strokes,
            Some(1)
        );
        // A font file becomes project media without a layer.
        let src = s.store.root().join("Font.otf");
        std::fs::write(&src, b"not really a font").unwrap();
        let layers = s.document().root.elements.len();
        let f = s.import_font(&src, "Font.otf").unwrap();
        let m = &s.document().media[&f];
        assert_eq!((m.kind, m.mime.as_str()), (MediaKind::Font, "font/otf"));
        assert_eq!(s.document().root.elements.len(), layers);
        assert!(s.media_path(f).unwrap().exists());
        std::fs::remove_dir_all(s.store.root()).unwrap();
    }
}
