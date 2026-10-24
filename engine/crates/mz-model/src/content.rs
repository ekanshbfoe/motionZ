//! What an element draws or plays (spec 05 §4, §6.7–6.12, 14).

use std::collections::BTreeMap;
use std::sync::Arc;

use serde::{Deserialize, Serialize};

use crate::effect::Param;
use crate::ids::Id;
use crate::math::{Color, Vec2};
use crate::paint::{Fill, Fit};
use crate::scene::Scene;
use crate::timing::ClipTiming;
use crate::track::Track;
use mz_time::Lifespan;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "camelCase")]
pub enum Content {
    Shape(ShapeContent),
    Text(TextContent),
    /// A video or still image, drawn in a `size` rectangle centred on the element origin.
    Media(MediaContent),
    Audio(AudioContent),
    Drawing(DrawingContent),
    /// A nested composition (group or precomp).
    Group(GroupContent),
    /// Applies its effects to everything composited below it in the same scene.
    Adjustment,
    Camera(CameraSettings),
    /// An invisible handle for parenting.
    Null,
}

impl Content {
    /// Draws pixels of its own.
    pub fn is_visual(&self) -> bool {
        matches!(
            self,
            Content::Shape(_)
                | Content::Text(_)
                | Content::Media(_)
                | Content::Drawing(_)
                | Content::Group(_)
        )
    }

    /// Takes part in transform hierarchies and camera projection.
    pub fn has_transform(&self) -> bool {
        !matches!(self, Content::Audio(_) | Content::Adjustment)
    }

    pub fn supports_effects(&self) -> bool {
        !matches!(self, Content::Audio(_) | Content::Camera(_) | Content::Null)
    }

    /// Plays sound (audio clips, and videos with an audio track).
    pub fn has_audio(&self) -> bool {
        matches!(
            self,
            Content::Audio(_) | Content::Media(_) | Content::Group(_)
        )
    }

    pub fn kind_name(&self) -> &'static str {
        match self {
            Content::Shape(_) => "shape",
            Content::Text(_) => "text",
            Content::Media(_) => "media",
            Content::Audio(_) => "audio",
            Content::Drawing(_) => "drawing",
            Content::Group(_) => "group",
            Content::Adjustment => "adjustment",
            Content::Camera(_) => "camera",
            Content::Null => "null",
        }
    }
}

// ---------------------------------------------------------------- shapes

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ShapeContent {
    pub geometry: Geometry,
    pub fill: Fill,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "camelCase")]
pub enum Geometry {
    /// A rectangle centred on the origin.
    Rect {
        size: Track<Vec2>,
        radius: Track<f32>,
    },
    /// An ellipse centred on the origin.
    Ellipse { size: Track<Vec2> },
    /// A shape from the parametric shape library (`mz-vector`), e.g. `star`, `polygon`, `heart`.
    Parametric {
        shape: String,
        #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
        params: BTreeMap<String, Param>,
    },
    /// A free path of one or more contours.
    Path { contours: Vec<Contour> },
    /// Between two shapes (P14 morph): `amount` 0 shows `from`, 1 shows `to`.
    Morph {
        from: Box<Geometry>,
        to: Box<Geometry>,
        amount: Track<f32>,
    },
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Contour {
    pub closed: bool,
    /// Subtracted from the other contours (a hole).
    #[serde(default)]
    pub hole: bool,
    pub points: Vec<PathPoint>,
}

/// A path vertex. Handles are offsets from `pos`; `None` means a sharp corner on that side.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PathPoint {
    pub pos: Track<Vec2>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub handle_in: Option<Track<Vec2>>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub handle_out: Option<Track<Vec2>>,
}

// ---------------------------------------------------------------- text

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum TextAlign {
    #[default]
    Left,
    Center,
    Right,
    Justify,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum FontSource {
    /// Shipped with the app.
    #[default]
    Bundled,
    /// Downloaded on demand from Google Fonts (OFL).
    Google,
    /// Imported by the user; stored in the media table.
    User,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct FontRef {
    pub family: String,
    /// CSS-style weight, 100..900.
    pub weight: u16,
    #[serde(default)]
    pub italic: bool,
    #[serde(default)]
    pub source: FontSource,
    /// For user fonts: the media id of the font file.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub media: Option<Id>,
}

impl Default for FontRef {
    fn default() -> Self {
        FontRef {
            family: "Inter".into(),
            weight: 400,
            italic: false,
            source: FontSource::Bundled,
            media: None,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct TextStyle {
    pub font: FontRef,
    /// Font size in px.
    pub size: Track<f32>,
    pub align: TextAlign,
    /// Wrap width in px; `None` = a single unbounded line per paragraph.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub wrap_width: Option<f32>,
    /// Extra space between characters, in ems.
    pub letter_spacing: Track<f32>,
    /// Line height as a multiple of the font size.
    pub line_spacing: Track<f32>,
}

impl Default for TextStyle {
    fn default() -> Self {
        TextStyle {
            font: FontRef::default(),
            size: Track::fixed(64.0),
            align: TextAlign::Center,
            wrap_width: None,
            letter_spacing: Track::fixed(0.0),
            line_spacing: Track::fixed(1.2),
        }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TextContent {
    pub text: String,
    #[serde(default)]
    pub style: TextStyle,
    pub fill: Fill,
    /// Per-character animation, applied in order.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub animators: Vec<crate::text_animator::TextAnimator>,
}

// ---------------------------------------------------------------- media and audio

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MediaContent {
    pub media: Id,
    /// Display size in px (initially the media's own size).
    pub size: Vec2,
    #[serde(default)]
    pub fit: Fit,
    #[serde(default)]
    pub timing: ClipTiming,
    /// Linear gain of the media's own audio track.
    #[serde(default = "unit_gain")]
    pub volume: Track<f32>,
    #[serde(default)]
    pub muted: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct AudioContent {
    pub media: Id,
    #[serde(default)]
    pub timing: ClipTiming,
    #[serde(default = "unit_gain")]
    pub volume: Track<f32>,
    /// Keep pitch when the speed changes.
    #[serde(default = "yes")]
    pub preserve_pitch: bool,
    #[serde(default)]
    pub fade_in_ms: u32,
    #[serde(default)]
    pub fade_out_ms: u32,
}

fn unit_gain() -> Track<f32> {
    Track::fixed(1.0)
}

fn yes() -> bool {
    true
}

// ---------------------------------------------------------------- drawing

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum BrushTool {
    #[default]
    Pen,
    /// Width follows pressure.
    Brush,
    Marker,
    Eraser,
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct BrushPoint {
    pub x: f32,
    pub y: f32,
    /// 0..1.
    pub pressure: f32,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct BrushStroke {
    pub tool: BrushTool,
    pub color: Color,
    pub width: f32,
    pub points: Vec<BrushPoint>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
pub struct DrawingContent {
    pub strokes: Vec<BrushStroke>,
}

// ---------------------------------------------------------------- groups

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum Precompose {
    /// Children composite straight into the parent (no intermediate image).
    Off,
    /// Rendered to an intermediate image at the on-screen scale.
    #[default]
    Dynamic,
    /// Rendered to an intermediate image at the nested scene's own size.
    Fixed,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum RetimeMethod {
    /// Plays the nested scene at its own pace, trimmed by the clip timing.
    #[default]
    Off,
    /// Stretches the middle section to fill the clip.
    Stretch,
    /// Plays, then holds the out-mark frame.
    Freeze,
    /// Loops the middle section.
    Loop,
    /// A whole number of middle loops, stretched to fit exactly.
    LoopStretch,
    /// Plays once, then shows nothing.
    Blank,
}

/// How a nested scene fills a clip whose length differs from the scene's (spec 06 §9).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct Retime {
    pub method: RetimeMethod,
    /// The middle section, in nested-scene ms; `None` means the scene start or end.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub in_mark: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub out_mark: Option<i64>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GroupContent {
    pub scene: Arc<Scene>,
    #[serde(default)]
    pub precompose: Precompose,
    #[serde(default)]
    pub retime: Retime,
    /// Trim and speed when `retime.method` is `Off`.
    #[serde(default)]
    pub timing: ClipTiming,
    /// Draws the nested scene's background colour.
    #[serde(default)]
    pub show_background: bool,
}

impl GroupContent {
    /// The nested scene's time (ms) shown at parent time `t` for a clip spanning `span`, or
    /// `None` when nothing shows (`Blank` after the scene ends). Times are clamped inside the
    /// nested scene (spec 06 §9).
    pub fn time_at(&self, span: Lifespan, t: f64) -> Option<f64> {
        let dur = self.scene.duration.max(1) as f64;
        let last = dur - 1.0;
        let local = (t - span.start as f64).max(0.0);
        let clip = span.duration().max(1) as f64;
        let in_m = (self.retime.in_mark.unwrap_or(0) as f64).clamp(0.0, last);
        let out_m = (self.retime.out_mark.map_or(dur, |m| m as f64)).clamp(in_m + 1.0, dur);
        let mid = out_m - in_m;
        let tail = dur - out_m;
        Some(
            match self.retime.method {
                RetimeMethod::Off => self.timing.media_time(span, Some(self.scene.duration), t),
                RetimeMethod::Freeze => local.min(out_m - 1.0),
                RetimeMethod::Blank => {
                    if local > last {
                        return None;
                    }
                    local
                }
                RetimeMethod::Stretch => {
                    // Head and tail play at normal speed; the middle fills the rest of the clip.
                    let room = (clip - in_m - tail).max(1.0);
                    if local < in_m {
                        local
                    } else if local < in_m + room {
                        in_m + (local - in_m) / room * mid
                    } else {
                        out_m + (local - in_m - room)
                    }
                }
                RetimeMethod::Loop => {
                    if local < in_m {
                        local
                    } else {
                        in_m + (local - in_m).rem_euclid(mid)
                    }
                }
                RetimeMethod::LoopStretch => {
                    if local < in_m {
                        local
                    } else {
                        let room = (clip - in_m).max(1.0);
                        let n = (room / mid).round().max(1.0);
                        let len = room / n;
                        in_m + ((local - in_m).rem_euclid(len)) / len * mid
                    }
                }
            }
            .clamp(0.0, last),
        )
    }
}

// ---------------------------------------------------------------- camera

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum Projection {
    #[default]
    Perspective,
    Orthographic,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Focus {
    /// Distance of the sharp plane from the camera, px.
    pub distance: Track<f32>,
    /// Depth of the sharp band, px.
    pub depth: Track<f32>,
    pub strength: Track<f32>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Fog {
    /// Alpha is the maximum fog amount.
    pub color: Track<Color>,
    pub near: Track<f32>,
    pub far: Track<f32>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CameraSettings {
    #[serde(default)]
    pub projection: Projection,
    /// Field of view in degrees across the larger scene dimension.
    pub fov: Track<f32>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub focus: Option<Focus>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub fog: Option<Fog>,
}

impl Default for CameraSettings {
    fn default() -> Self {
        CameraSettings {
            projection: Projection::Perspective,
            fov: Track::fixed(60.0),
            focus: None,
            fog: None,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn group(method: RetimeMethod, in_m: Option<i64>, out_m: Option<i64>) -> GroupContent {
        let scene = Scene::new(100, 100, mz_time::FrameRate::FPS_30, 1000);
        GroupContent {
            scene: Arc::new(scene),
            precompose: Precompose::Dynamic,
            retime: Retime {
                method,
                in_mark: in_m,
                out_mark: out_m,
            },
            timing: ClipTiming::default(),
            show_background: false,
        }
    }

    #[test]
    fn retime_methods_map_clip_time_to_scene_time() {
        // A 2 s clip of a 1 s scene, starting at 500 ms.
        let span = Lifespan::new(500, 2500);
        let at = |g: &GroupContent, t: f64| g.time_at(span, t);
        let off = group(RetimeMethod::Off, None, None);
        assert_eq!(at(&off, 500.0), Some(0.0));
        assert_eq!(at(&off, 900.0), Some(400.0));
        assert_eq!(at(&off, 2000.0), Some(999.0), "holds the last frame");
        let freeze = group(RetimeMethod::Freeze, None, Some(600));
        assert_eq!(at(&freeze, 1500.0), Some(599.0));
        let blank = group(RetimeMethod::Blank, None, None);
        assert_eq!(at(&blank, 1200.0), Some(700.0));
        assert_eq!(at(&blank, 1600.0), None);
        // Loop 200..800 after a 200 ms head.
        let lp = group(RetimeMethod::Loop, Some(200), Some(800));
        assert_eq!(at(&lp, 600.0), Some(100.0));
        assert_eq!(at(&lp, 500.0 + 200.0 + 650.0), Some(250.0));
        // Stretch: the 600 ms middle fills 2000 - 200 - 200 = 1600 ms of clip.
        let st = group(RetimeMethod::Stretch, Some(200), Some(800));
        assert_eq!(at(&st, 500.0 + 200.0 + 800.0), Some(500.0));
        assert_eq!(
            at(&st, 500.0 + 1900.0),
            Some(900.0),
            "the tail plays at normal speed"
        );
        // Loop-stretch: 1800 ms of room → 3 loops of 600 ms, each exactly the middle.
        let ls = group(RetimeMethod::LoopStretch, Some(200), Some(800));
        assert_eq!(at(&ls, 500.0 + 200.0 + 300.0), Some(500.0));
        assert_eq!(at(&ls, 500.0 + 200.0 + 900.0), Some(500.0));
    }

    #[test]
    fn capability_matrix() {
        let shape = Content::Shape(ShapeContent {
            geometry: Geometry::Ellipse {
                size: Track::fixed(Vec2::ONE),
            },
            fill: Fill::None,
        });
        let audio = Content::Audio(AudioContent {
            media: Id::from_u128(1),
            timing: ClipTiming::default(),
            volume: unit_gain(),
            preserve_pitch: true,
            fade_in_ms: 0,
            fade_out_ms: 0,
        });
        let camera = Content::Camera(CameraSettings::default());
        assert!(
            shape.is_visual()
                && shape.has_transform()
                && shape.supports_effects()
                && !shape.has_audio()
        );
        assert!(
            !audio.is_visual()
                && !audio.has_transform()
                && !audio.supports_effects()
                && audio.has_audio()
        );
        assert!(!camera.is_visual() && camera.has_transform() && !camera.supports_effects());
        assert!(
            !Content::Adjustment.is_visual()
                && Content::Adjustment.supports_effects()
                && !Content::Adjustment.has_transform()
        );
        assert!(!Content::Null.supports_effects() && Content::Null.has_transform());
        let names: Vec<_> = [shape, audio, camera, Content::Adjustment, Content::Null]
            .iter()
            .map(Content::kind_name)
            .collect();
        assert_eq!(names, ["shape", "audio", "camera", "adjustment", "null"]);
    }

    #[test]
    fn defaults_are_sensible() {
        assert_eq!(TextStyle::default().align, TextAlign::Center);
        assert_eq!(FontRef::default().weight, 400);
        assert_eq!(CameraSettings::default().fov.value, 60.0);
        assert_eq!(Retime::default().method, RetimeMethod::Off);
    }
}
