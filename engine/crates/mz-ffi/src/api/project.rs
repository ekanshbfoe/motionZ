//! Projects and editing for the UI. One project is open at a time; every edit returns the new
//! view and updates the live preview.

use std::collections::{BTreeSet, HashMap};
use std::path::{Path, PathBuf};
use std::sync::Mutex;

use anyhow::{anyhow, bail, Result};
use mz_model::{Color, Document, Id, MediaKind, ProjectKind, Vec2};
use mz_project::session::{MediaFacts, Property, ShapeKind, Value};
use mz_project::view::{doc_view, parse_ids};
use mz_project::{NewProject, ProjectStore, Session, TemplateSource};
use mz_time::FrameRate;

use crate::preview_state;

pub struct ProjectInfo {
    pub id: String,
    pub title: String,
    pub width: u32,
    pub height: u32,
    pub fps: f64,
    pub duration_ms: i64,
    pub modified_at: i64,
    pub elements: u32,
    /// `project`, `element` (ADR-0020) or `template` (ADR-0022).
    pub kind: String,
    /// The library group the project is in.
    pub group: Option<String>,
    /// When it was last opened in the editor (epoch ms; 0 = never).
    pub opened_at: i64,
    /// The document plus the media it uses.
    pub size_bytes: i64,
    /// For a template: `imported` or `saved`.
    pub template_source: Option<String>,
    /// For a saved template: the title of the project it was copied from.
    pub template_from: Option<String>,
    /// For a template: when it joined Your templates (epoch ms; 0 otherwise).
    pub added_at: i64,
}

/// A group of projects in the library (ADR-0020).
pub struct GroupInfo {
    pub id: String,
    pub name: String,
    pub created_at: i64,
}

pub struct ElementInfo {
    pub id: String,
    pub name: String,
    pub kind: String,
    pub start_ms: i64,
    pub end_ms: i64,
    pub hidden: bool,
    pub locked: bool,
    pub selected: bool,
    pub keyframes_ms: Vec<i64>,
    pub media_id: Option<String>,
    pub text: Option<String>,
    /// The timeline row this element shares with split pieces (its own id when alone).
    pub lane: String,
}

pub struct ElementProps {
    pub x: f32,
    pub y: f32,
    pub scale_x: f32,
    pub scale_y: f32,
    pub rotation: f32,
    pub opacity: f32,
    /// RGBA 0..1 when the layer has a solid fill.
    pub fill_rgba: Option<Vec<f32>>,
    pub text_size: Option<f32>,
    pub volume: Option<f32>,
    pub stroke_width: Option<f32>,
    pub stroke_rgba: Option<Vec<f32>>,
    /// Trim start, end and offset.
    pub trim: Option<Vec<f32>>,
    pub letter_spacing: Option<f32>,
    pub line_spacing: Option<f32>,
    pub corner_radius: Option<f32>,
    pub shadow_blur: Option<f32>,
    pub shadow_rgba: Option<Vec<f32>>,
    pub shadow_offset: Option<Vec<f32>>,
    pub glow_radius: Option<f32>,
    pub glow_intensity: Option<f32>,
    pub glow_rgba: Option<Vec<f32>>,
    /// Position along z.
    pub depth: f32,
    /// 3D tilt about x and y, degrees.
    pub tilt: Vec<f32>,
    /// Shear along x and y, degrees.
    pub skew: Vec<f32>,
    /// A camera's field of view, degrees.
    pub fov: Option<f32>,
    /// Media time (ms) shown by a time-remapped clip.
    pub time_remap: Option<f32>,
    /// A morphing shape's progress (0..1).
    pub morph: Option<f32>,
    /// Where a following element is along its path (0..1).
    pub follow: Option<f32>,
    pub keyed_here: Vec<String>,
    pub animated: Vec<String>,
    /// Properties computed by an expression.
    pub expressions: Vec<String>,
}

pub struct ProjectView {
    pub revision: u64,
    pub title: String,
    pub width: u32,
    pub height: u32,
    pub fps: f64,
    pub duration_ms: i64,
    /// The canvas background, RGBA8 packed as 0xRRGGBBAA.
    pub background_rgba: u32,
    pub elements: Vec<ElementInfo>,
    pub undo_label: Option<String>,
    pub redo_label: Option<String>,
    pub dirty: bool,
}

struct State {
    store: ProjectStore,
    cache_dir: PathBuf,
    session: Option<Session>,
}

static STATE: Mutex<Option<State>> = Mutex::new(None);

fn now_ms() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_millis() as i64)
        .unwrap_or(0)
}

fn with<R>(f: impl FnOnce(&mut State) -> Result<R>) -> Result<R> {
    let mut g = STATE.lock().unwrap_or_else(|p| p.into_inner());
    let st = g
        .as_mut()
        .ok_or_else(|| anyhow!("projects are not initialised"))?;
    f(st)
}

pub(crate) fn with_session<R>(f: impl FnOnce(&mut Session, &Path) -> Result<R>) -> Result<R> {
    with(|st| {
        let cache = st.cache_dir.clone();
        let s = st
            .session
            .as_mut()
            .ok_or_else(|| anyhow!("no project is open"))?;
        f(s, &cache)
    })
}

fn view(s: &Session) -> ProjectView {
    let v = doc_view(s.document(), s.editor());
    ProjectView {
        revision: v.revision,
        title: v.title,
        width: v.width,
        height: v.height,
        fps: v.fps,
        duration_ms: v.duration_ms,
        background_rgba: s.document().root.background.to_rgba_u32(),
        elements: v
            .elements
            .into_iter()
            .map(|e| ElementInfo {
                id: e.id,
                name: e.name,
                kind: e.kind,
                start_ms: e.start_ms,
                end_ms: e.end_ms,
                hidden: e.hidden,
                locked: e.locked,
                selected: e.selected,
                keyframes_ms: e.keyframes_ms,
                media_id: e.media_id,
                text: e.text,
                lane: e.lane,
            })
            .collect(),
        undo_label: v.undo_label,
        redo_label: v.redo_label,
        dirty: v.dirty,
    }
}

/// A media or audio clip's source: its file, its PCM cache, and the stretch of media it plays
/// (start and length, ms).
fn clip_source(element_id: &str) -> Result<(PathBuf, PathBuf, i64, i64)> {
    use mz_model::Content;
    let e = id(element_id)?;
    with(|st| {
        let s = st
            .session
            .as_ref()
            .ok_or_else(|| anyhow!("no project open"))?;
        let (_, el) = s
            .document()
            .root
            .find_deep(e)
            .ok_or_else(|| anyhow!("element not found"))?;
        let (media, timing) = match &el.content {
            Content::Media(m) => (m.media, &m.timing),
            Content::Audio(a) => (a.media, &a.timing),
            _ => bail!("not a media or audio clip"),
        };
        let item = s
            .document()
            .media
            .get(&media)
            .ok_or_else(|| anyhow!("media missing"))?;
        let path = s
            .media_path(media)
            .ok_or_else(|| anyhow!("media missing"))?;
        Ok((
            path,
            pcm_cache(&st.cache_dir, &item.sha256),
            timing.in_point,
            el.span.duration().max(1),
        ))
    })
}

/// The loudness of a clip's sound in `count` buckets over what it plays (0..1 peaks), for the
/// timeline's waveform. Empty when the sound has not been decoded yet.
pub fn clip_waveform(element_id: String, count: u32) -> Result<Vec<f32>> {
    use mz_audio::source::PcmSource;
    let (_, pcm, from, len) = clip_source(&element_id)?;
    let Ok(mut f) = mz_audio::pcmfile::PcmFile::open(&pcm) else {
        return Ok(Vec::new());
    };
    let (rate, ch) = (f.sample_rate() as i64, f.channels().max(1));
    let n = count.clamp(1, 2048) as i64;
    let first = from * rate / 1000;
    let per = (len * rate / 1000 / n).max(1);
    let mut buf = vec![0.0f32; per as usize * ch];
    Ok((0..n)
        .map(|i| {
            f.read(first + i * per, &mut buf);
            buf.iter().fold(0.0f32, |m, v| m.max(v.abs())).min(1.0)
        })
        .collect())
}

/// `count` frames across what a video clip plays, as top-down RGBA8 `width`×`height`, for the
/// timeline's filmstrip.
pub fn clip_filmstrip(
    element_id: String,
    count: u32,
    width: u32,
    height: u32,
) -> Result<Vec<Vec<u8>>> {
    let (path, _, from, len) = clip_source(&element_id)?;
    let n = count.clamp(1, 32);
    let times = (0..n)
        .map(|i| from as f64 + (i as f64 + 0.5) * len as f64 / n as f64)
        .collect();
    super::media::decode_frames_rgba(path.to_string_lossy().into_owned(), times, width, height)
}

pub(crate) fn pcm_cache(cache: &Path, sha: &str) -> PathBuf {
    cache.join("pcm").join(format!("{sha}.pcm"))
}

/// Hands the session's document and media locations to the preview.
pub(crate) fn push_preview(s: &Session, cache: &Path) {
    let doc = s.document().clone();
    let mut media = HashMap::new();
    let mut audio = HashMap::new();
    for (id, m) in &doc.media {
        if let Some(p) = s.media_path(*id) {
            media.insert(*id, p);
        }
        let pcm = pcm_cache(cache, &m.sha256);
        if pcm.exists() {
            audio.insert(*id, pcm);
        }
    }
    preview_state::with(|p| {
        preview_state::update(p, doc, media, audio);
    });
}

pub(crate) fn edited(f: impl FnOnce(&mut Session) -> Result<()>) -> Result<ProjectView> {
    with_session(|s, cache| {
        f(s)?;
        push_preview(s, cache);
        Ok(view(s))
    })
}

pub(crate) fn id(s: &str) -> Result<Id> {
    s.parse::<Id>().map_err(|e| anyhow!("bad id {s}: {e}"))
}

/// Numbers from the app must be finite: a NaN or infinity would be saved as `null` and make the
/// project unreadable.
pub(crate) fn finite(values: &[f32]) -> Result<()> {
    if values.iter().all(|v| v.is_finite()) {
        Ok(())
    } else {
        bail!("not a number")
    }
}

fn ids(v: &[String]) -> Result<BTreeSet<Id>> {
    parse_ids(v).map_err(|e| anyhow!(e))
}

/// Points the project store at the signed-in user's directory (`users/<id>`) and a cache directory.
pub fn projects_init(user_root: String, cache_dir: String, device_id: String) -> Result<()> {
    let mut g = STATE.lock().unwrap_or_else(|p| p.into_inner());
    *g = Some(State {
        store: ProjectStore::new(user_root, device_id),
        cache_dir: cache_dir.into(),
        session: None,
    });
    Ok(())
}

pub fn projects_list() -> Result<Vec<ProjectInfo>> {
    with(|st| {
        Ok(st
            .store
            .list()
            .into_iter()
            .map(|p| ProjectInfo {
                id: p.id,
                title: p.title,
                width: p.width,
                height: p.height,
                fps: p.fps,
                duration_ms: p.duration_ms,
                modified_at: p.modified_at,
                elements: p.elements as u32,
                kind: kind_name(p.kind).into(),
                group: p.group,
                opened_at: p.opened_at,
                size_bytes: p.bytes as i64,
                template_source: p.template.as_ref().map(|t| {
                    match t.source {
                        TemplateSource::Imported => "imported",
                        TemplateSource::Saved => "saved",
                    }
                    .into()
                }),
                template_from: p.template.as_ref().and_then(|t| t.from.clone()),
                added_at: p.template.as_ref().map_or(0, |t| t.added_at),
            })
            .collect())
    })
}

fn kind_name(k: ProjectKind) -> &'static str {
    match k {
        ProjectKind::Project => "project",
        ProjectKind::Element => "element",
        ProjectKind::Template => "template",
    }
}

fn group_info(g: mz_project::Group) -> GroupInfo {
    GroupInfo {
        id: g.id,
        name: g.name,
        created_at: g.created_at,
    }
}

/// The library's groups, oldest first.
pub fn library_groups() -> Result<Vec<GroupInfo>> {
    with(|st| {
        Ok(st
            .store
            .library()
            .groups
            .into_iter()
            .map(group_info)
            .collect())
    })
}

pub fn library_create_group(name: String) -> Result<GroupInfo> {
    let name = name.trim().to_owned();
    if name.is_empty() {
        bail!("a group needs a name");
    }
    with(|st| Ok(group_info(st.store.create_group(&name, now_ms())?)))
}

pub fn library_rename_group(group_id: String, name: String) -> Result<()> {
    with(|st| Ok(st.store.rename_group(&group_id, &name)?))
}

/// Deletes a group; its projects become ungrouped.
pub fn library_delete_group(group_id: String) -> Result<()> {
    with(|st| Ok(st.store.delete_group(&group_id)?))
}

/// Puts a project in a group, or takes it out with `None`.
pub fn library_assign_group(project_id: String, group_id: Option<String>) -> Result<()> {
    with(|st| Ok(st.store.assign_group(&project_id, group_id.as_deref())?))
}

/// Creates a project and returns its id. `fps` may be fractional (29.97).
pub fn projects_create(
    title: String,
    width: u32,
    height: u32,
    fps: f64,
    duration_ms: i64,
    background_rgba: u32,
    kind: String,
) -> Result<String> {
    let kind = match kind.as_str() {
        "project" => ProjectKind::Project,
        "element" => ProjectKind::Element,
        other => bail!("unknown project kind {other}"),
    };
    if !(16..=8192).contains(&width) || !(16..=8192).contains(&height) {
        bail!("canvas must be between 16 and 8192 px");
    }
    let frame_rate = FrameRate::from_f64(fps).map_err(|e| anyhow!("{e}"))?;
    with(|st| {
        let p = NewProject {
            title,
            width,
            height,
            frame_rate,
            duration_ms: duration_ms.max(100),
            background: Color::from_rgba_u32(background_rgba),
        };
        let mut doc = st.store.create(&p, now_ms())?;
        if kind != ProjectKind::Project {
            doc.header.kind = kind;
            st.store.save(&doc)?;
        }
        Ok(doc.header.id.to_string())
    })
}

pub fn projects_delete(project_id: String) -> Result<()> {
    with(|st| {
        if st.session.as_ref().is_some_and(|s| s.id() == project_id) {
            st.session = None;
        }
        st.store.delete(&project_id)?;
        // Media only the deleted project used goes too (the open project's, saved or not, stays).
        let keep = st.session.as_ref().map_or_else(Default::default, |s| {
            s.document()
                .media
                .values()
                .map(|m| m.sha256.clone())
                .collect()
        });
        st.store.reclaim_media(&keep);
        Ok(())
    })
}

pub fn projects_duplicate(project_id: String, title: String) -> Result<String> {
    with(|st| {
        // The copy includes edits the open editor has not saved yet.
        if let Some(s) = st.session.as_mut().filter(|s| s.id() == project_id) {
            s.save()?;
        }
        Ok(st
            .store
            .duplicate(&project_id, &title, now_ms())?
            .header
            .id
            .to_string())
    })
}

pub struct StarterInfo {
    pub id: String,
    pub title: String,
    pub width: u32,
    pub height: u32,
}

/// The starter projects offered on the home screen.
#[flutter_rust_bridge::frb(sync)]
pub fn projects_starters() -> Vec<StarterInfo> {
    mz_project::starters::STARTERS
        .iter()
        .map(|s| StarterInfo {
            id: s.id.into(),
            title: s.title.into(),
            width: s.width,
            height: s.height,
        })
        .collect()
}

/// Creates a project from a starter; returns its id.
pub fn projects_create_starter(starter_id: String) -> Result<String> {
    with(|st| {
        Ok(st
            .store
            .create_starter(&starter_id, now_ms())?
            .header
            .id
            .to_string())
    })
}

/// Writes a project and its media as an `.mzp` package (saving it first when it is open).
pub fn projects_export_package(project_id: String, out_path: String) -> Result<()> {
    with(|st| {
        if let Some(s) = st.session.as_mut().filter(|s| s.id() == project_id) {
            s.save()?;
        }
        Ok(st.store.export_package(&project_id, Path::new(&out_path))?)
    })
}

/// Imports an `.mzp` package as a new project; returns its id.
pub fn projects_import_package(path: String) -> Result<String> {
    with(|st| {
        Ok(st
            .store
            .import_package(Path::new(&path), now_ms())?
            .header
            .id
            .to_string())
    })
}

/// Reads an `.mzp` package into Your templates (ADR-0022); returns the template's id.
pub fn templates_import(path: String) -> Result<String> {
    with(|st| {
        Ok(st
            .store
            .import_template(Path::new(&path), now_ms())?
            .header
            .id
            .to_string())
    })
}

/// Copies a project into Your templates (saving it first when it is open); returns the id.
pub fn templates_save_project(project_id: String) -> Result<String> {
    with(|st| {
        if let Some(s) = st.session.as_mut().filter(|s| s.id() == project_id) {
            s.save()?;
        }
        Ok(st
            .store
            .save_as_template(&project_id, now_ms())?
            .header
            .id
            .to_string())
    })
}

/// Starts a new project from a template; returns the project's id.
pub fn templates_use(template_id: String) -> Result<String> {
    with(|st| {
        Ok(st
            .store
            .use_template(&template_id, now_ms())?
            .header
            .id
            .to_string())
    })
}

pub fn projects_rename(project_id: String, title: String) -> Result<()> {
    with(|st| {
        // Renaming the file under an open editor would be undone by its next save.
        if let Some(s) = st.session.as_mut().filter(|s| s.id() == project_id) {
            s.set_title(&title)?;
            s.save()?;
            return Ok(());
        }
        Ok(st.store.rename(&project_id, &title, now_ms())?)
    })
}

/// Opens a project for editing (saving any previously open one) and shows it in the preview.
pub fn project_open(project_id: String, undo_budget_mb: u32) -> Result<ProjectView> {
    with(|st| {
        // The open project is kept until its edits are safely on disk.
        if let Some(old) = st.session.as_mut() {
            old.save()?;
        }
        st.session = None;
        let s = Session::open(
            st.store.clone(),
            &project_id,
            (undo_budget_mb.max(4) as usize) << 20,
            now_ms,
        )?;
        st.store.mark_opened(&project_id, now_ms())?;
        crate::api::style::register_project_fonts(&s);
        // A newly opened project starts paused at its beginning, whatever played before.
        preview_state::with(|p| {
            p.playing = false;
            if let Some(player) = &p.player {
                let _ = player.seek(0.0);
            }
        });
        push_preview(&s, &st.cache_dir);
        rebuild_missing_audio(&s, &st.cache_dir);
        let v = view(&s);
        st.session = Some(s);
        Ok(v)
    })
}

/// A cover image for the project's card: a PNG of the frame at the project's thumbnail time (a
/// third of the way in when unset), at most `max_side` px. Cached per revision under
/// `<cache>/thumbnails/projects/`; returns the file's path (ADR-0020).
pub fn project_thumbnail(project_id: String, max_side: u32) -> Result<String> {
    let (store, cache) = with(|st| Ok((st.store.clone(), st.cache_dir.clone())))?;
    let (doc, _) = store.open(&project_id)?;
    let dir = cache.join("thumbnails/projects");
    let max_side = max_side.clamp(32, 1024);
    let stem = format!(
        "{project_id}-{}-{}",
        doc.header.revision, doc.header.modified_at
    );
    let out = dir.join(format!("{stem}-{max_side}.png"));
    if out.exists() {
        return Ok(out.to_string_lossy().into_owned());
    }
    std::fs::create_dir_all(&dir)?;
    // Older covers of this project are stale.
    if let Ok(entries) = std::fs::read_dir(&dir) {
        for e in entries.flatten() {
            let name = e.file_name().to_string_lossy().into_owned();
            if name.starts_with(&format!("{project_id}-")) && !name.starts_with(&stem) {
                let _ = std::fs::remove_file(e.path());
            }
        }
    }
    let (w, h) = (doc.root.width.max(1), doc.root.height.max(1));
    let scale = (max_side as f64 / w.max(h) as f64).min(1.0);
    let size = |v: u32| (((v as f64 * scale).round() as u32) & !1).max(2);
    let at_ms = doc.header.thumbnail_at.unwrap_or(doc.root.duration / 3);
    let mut settings = mz_export::plan::ExportSettings::new(
        size(w),
        size(h),
        doc.root.frame_rate,
        at_ms,
        at_ms + 1,
    );
    settings.format = mz_export::format::ExportFormat::Still {
        format: mz_export::format::StillFormat::Png,
        at_ms,
    };
    let video = doc
        .media
        .values()
        .map(|m| (m.id, store.media_path(m)))
        .filter(|(_, p)| p.exists())
        .collect();
    let inputs = crate::api::export::Inputs {
        doc: std::sync::Arc::new(doc),
        video,
        audio_pcm: HashMap::new(),
    };
    // Written beside the final name, then renamed, so a half-written cover is never shown.
    let tmp = dir.join(format!("{stem}-{max_side}.tmp.png"));
    crate::api::export::run_images(&settings, inputs, &tmp, |_, _| true)?;
    std::fs::rename(&tmp, &out)?;
    Ok(out.to_string_lossy().into_owned())
}

/// The selected layer's frame on the canvas: four corners in scene pixels (x, y pairs,
/// clockwise from top-left) at `at_ms`, or `None` for layers that draw nothing (cameras, nulls).
#[flutter_rust_bridge::frb(sync)]
pub fn project_element_outline(element_id: String, at_ms: f64) -> Result<Option<Vec<f32>>> {
    let id = id(&element_id)?;
    with_session(|s, _| {
        let fonts = crate::fonts_state::current();
        Ok(
            mz_render::element_outline(&fonts, &s.document().root, id, at_ms)
                .map(|q| q.iter().flat_map(|p| [p.x, p.y]).collect()),
        )
    })
}

/// A dot that reshapes the selected shape on the canvas (Shapes v2).
pub struct ShapeHandleInfo {
    /// The shape parameter it drives (`inner`, `head`, `sweep`…).
    pub param: String,
    /// Where it is, in scene pixels.
    pub x: f32,
    pub y: f32,
}

/// The reshaping dots of shape layer `element_id` at `at_ms`; empty for layers without any.
#[flutter_rust_bridge::frb(sync)]
pub fn project_shape_handles(element_id: String, at_ms: f64) -> Result<Vec<ShapeHandleInfo>> {
    let id = id(&element_id)?;
    with_session(|s, _| {
        let Some((handles, m)) = mz_render::shape_handles(&s.document().root, id, at_ms) else {
            return Ok(Vec::new());
        };
        Ok(handles
            .iter()
            .map(|h| {
                let p = m.apply(mz_model::Vec2::new(h.pos.x, h.pos.y));
                ShapeHandleInfo {
                    param: h.param.into(),
                    x: p.x,
                    y: p.y,
                }
            })
            .collect())
    })
}

/// The value of `param` with its dot dragged to scene point (`x`, `y`) at `at_ms`, before
/// clamping to the parameter's range; `None` when the layer has no such dot.
#[flutter_rust_bridge::frb(sync)]
pub fn project_shape_handle_value(
    element_id: String,
    param: String,
    x: f32,
    y: f32,
    at_ms: f64,
) -> Result<Option<f32>> {
    let id = id(&element_id)?;
    with_session(|s, _| {
        let Some((handles, m)) = mz_render::shape_handles(&s.document().root, id, at_ms) else {
            return Ok(None);
        };
        let (Some(h), Some(inv)) = (handles.iter().find(|h| h.param == param), m.inverse()) else {
            return Ok(None);
        };
        let local = inv.apply(mz_model::Vec2::new(x, y));
        Ok(Some(
            h.value_at(mz_vector::lyon_math::point(local.x, local.y)),
        ))
    })
}

/// Inserts a copy of an element project at `at_ms` as one nested layer (ADR-0020).
pub fn edit_insert_element(element_id: String, at_ms: i64) -> Result<ProjectView> {
    let element = with(|st| Ok(st.store.open(&element_id)?.0))?;
    edited(|s| {
        s.insert_element(&element, at_ms)?;
        Ok(())
    })
}

/// Saves and closes `project_id` if it is still the open project. An editor closing late must
/// not close a project opened after it.
pub fn project_close_if_open(project_id: String) -> Result<()> {
    with(|st| {
        if let Some(s) = st.session.as_mut().filter(|s| s.id() == project_id) {
            s.save()?;
            st.session = None;
        }
        Ok(())
    })
}

/// Saves and closes the open project.
pub fn project_close() -> Result<()> {
    with(|st| {
        if let Some(s) = st.session.as_mut() {
            s.save()?;
        }
        st.session = None;
        Ok(())
    })
}

/// Saves if there are unsaved changes (autosave). Returns whether a write happened.
pub fn project_save() -> Result<bool> {
    with_session(|s, _| Ok(s.save()?))
}

/// Property values of an element at `at_ms` for the inspector.
#[flutter_rust_bridge::frb(sync)]
pub fn project_element_props(element_id: String, at_ms: i64) -> Result<ElementProps> {
    let e = id(&element_id)?;
    with_session(|s, _| {
        let p = mz_project::view::element_props(s.document(), e, at_ms)
            .ok_or_else(|| anyhow!("element not found"))?;
        Ok(ElementProps {
            x: p.position.0,
            y: p.position.1,
            scale_x: p.scale.0,
            scale_y: p.scale.1,
            rotation: p.rotation,
            opacity: p.opacity,
            fill_rgba: p.fill_rgba.map(|c| c.to_vec()),
            text_size: p.text_size,
            volume: p.volume,
            stroke_width: p.stroke_width,
            stroke_rgba: p.stroke_rgba.map(|c| c.to_vec()),
            trim: p.trim.map(|t| t.to_vec()),
            letter_spacing: p.letter_spacing,
            line_spacing: p.line_spacing,
            corner_radius: p.corner_radius,
            shadow_blur: p.shadow_blur,
            shadow_rgba: p.shadow_rgba.map(|c| c.to_vec()),
            shadow_offset: p.shadow_offset.map(|(x, y)| vec![x, y]),
            glow_radius: p.glow_radius,
            glow_intensity: p.glow_intensity,
            glow_rgba: p.glow_rgba.map(|c| c.to_vec()),
            depth: p.depth,
            tilt: vec![p.tilt.0, p.tilt.1],
            skew: vec![p.skew.0, p.skew.1],
            fov: p.fov,
            time_remap: p.time_remap,
            morph: p.morph,
            follow: p.follow,
            keyed_here: p.keyed_here,
            animated: p.animated,
            expressions: s
                .expression_names(e)
                .iter()
                .map(|n| (*n).to_owned())
                .collect(),
        })
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn project_view() -> Result<ProjectView> {
    with_session(|s, _| Ok(view(s)))
}

fn facts_for(path: &Path, name: &str) -> Result<MediaFacts> {
    let ext = Path::new(name)
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or("")
        .to_ascii_lowercase();
    let image_mime = match ext.as_str() {
        "png" => Some("image/png"),
        "jpg" | "jpeg" => Some("image/jpeg"),
        "webp" => Some("image/webp"),
        "gif" => Some("image/gif"),
        _ => None,
    };
    if let Some(mime) = image_mime {
        let (w, h) =
            mz_media::images::image_size(path).ok_or_else(|| anyhow!("unreadable image"))?;
        return Ok(MediaFacts {
            kind: MediaKind::Image,
            mime: mime.into(),
            width: Some(w),
            height: Some(h),
            rotation: 0,
            duration_ms: None,
            fps: None,
            has_audio: false,
            hdr: false,
        });
    }
    probe_av(path)
}

#[cfg(target_os = "android")]
fn probe_av(path: &Path) -> Result<MediaFacts> {
    let info = mz_media::android::probe(path).map_err(|e| anyhow!("{e}"))?;
    let duration_ms = Some(info.duration_us / 1000);
    if let Some(v) = info.video() {
        return Ok(MediaFacts {
            kind: MediaKind::Video,
            mime: v.mime.clone(),
            width: Some(v.width),
            height: Some(v.height),
            rotation: v.rotation,
            duration_ms,
            fps: v.frame_rate,
            has_audio: info.audio().is_some(),
            hdr: v.hdr,
        });
    }
    let a = info
        .audio()
        .ok_or_else(|| anyhow!("no audio or video track"))?;
    Ok(MediaFacts {
        kind: MediaKind::Audio,
        mime: a.mime.clone(),
        width: None,
        height: None,
        rotation: 0,
        duration_ms,
        fps: None,
        has_audio: true,
        hdr: false,
    })
}

#[cfg(not(target_os = "android"))]
fn probe_av(_path: &Path) -> Result<MediaFacts> {
    bail!("video and audio import needs Android's media framework")
}

/// Imports a file (copied into the media store) and adds it as a layer at `at_ms`.
pub fn edit_import_media(path: String, name: String, at_ms: i64) -> Result<ProjectView> {
    let src = PathBuf::from(&path);
    let facts = facts_for(&src, &name)?;
    let has_audio = facts.has_audio;
    let (media, decode) = with_session(|s, cache| {
        let media = s.import_media(&src, &name, facts.clone())?;
        let m = &s.document().media[&media];
        let dst = pcm_cache(cache, &m.sha256);
        let job = (has_audio && !dst.exists())
            .then(|| s.media_path(media).map(|src| (src, dst)))
            .flatten();
        Ok((media, job))
    })?;
    // Decoding a long song takes seconds: outside the engine lock, so the UI's synchronous
    // calls keep answering meanwhile.
    if let Some((src, dst)) = decode {
        decode_audio(&src, &dst)?;
    }
    edited(|s| {
        s.add_media_layer(media, at_ms)?;
        Ok(())
    })
}

#[cfg(target_os = "android")]
pub(crate) fn decode_audio(src: &Path, dst: &Path) -> Result<()> {
    std::fs::create_dir_all(dst.parent().unwrap())?;
    let tmp = dst.with_extension("part");
    mz_media::android::decode_audio_to_pcm(src, &tmp).map_err(|e| anyhow!("{e}"))?;
    std::fs::rename(tmp, dst)?;
    Ok(())
}

#[cfg(not(target_os = "android"))]
pub(crate) fn decode_audio(_src: &Path, _dst: &Path) -> Result<()> {
    Ok(())
}

/// Decoded audio lives in the cache, which Android (or the user, in Settings) may clear: when a
/// project opens, missing decodes are redone in the background and handed to the preview as
/// they finish.
#[cfg(target_os = "android")]
pub(crate) fn rebuild_missing_audio(s: &Session, cache: &Path) {
    /// Decodes under way, so pressing play again does not start the same one twice.
    static BUSY: Mutex<BTreeSet<PathBuf>> = Mutex::new(BTreeSet::new());
    let mut busy = BUSY.lock().unwrap_or_else(|p| p.into_inner());
    let missing: Vec<(Id, PathBuf, PathBuf)> = s
        .document()
        .media
        .iter()
        .filter(|(_, m)| m.has_audio)
        .filter_map(|(id, m)| {
            let dst = pcm_cache(cache, &m.sha256);
            let src = s.media_path(*id)?;
            (!dst.exists() && src.exists() && !busy.contains(&dst)).then_some((*id, src, dst))
        })
        .collect();
    busy.extend(missing.iter().map(|m| m.2.clone()));
    drop(busy);
    if missing.is_empty() {
        return;
    }
    let _ = std::thread::Builder::new()
        .name("mz-pcm-rebuild".into())
        .spawn(move || {
            for (id, src, dst) in missing {
                let Some(dir) = dst.parent() else { continue };
                let tmp = dst.with_extension("part");
                let ok = std::fs::create_dir_all(dir).is_ok()
                    && mz_media::android::decode_audio_to_pcm(&src, &tmp).is_ok()
                    && std::fs::rename(&tmp, &dst).is_ok();
                BUSY.lock().unwrap_or_else(|p| p.into_inner()).remove(&dst);
                if !ok {
                    let _ = std::fs::remove_file(&tmp);
                    continue;
                }
                preview_state::with(|p| {
                    if p.document
                        .as_ref()
                        .is_some_and(|d| d.media.contains_key(&id))
                    {
                        p.audio_sources.insert(id, dst.clone());
                        preview_state::sync_player(p);
                    }
                });
            }
        });
}

#[cfg(not(target_os = "android"))]
pub(crate) fn rebuild_missing_audio(_s: &Session, _cache: &Path) {}

pub fn edit_add_shape(kind: String, at_ms: i64) -> Result<ProjectView> {
    let k = match kind.as_str() {
        "rectangle" => ShapeKind::Rectangle,
        "rounded" => ShapeKind::RoundedRectangle,
        "ellipse" => ShapeKind::Ellipse,
        other => bail!("unknown shape {other}"),
    };
    edited(|s| s.add_shape(k, at_ms).map(|_| ()).map_err(Into::into))
}

pub fn edit_add_text(text: String, at_ms: i64) -> Result<ProjectView> {
    edited(|s| s.add_text(&text, at_ms).map(|_| ()).map_err(Into::into))
}

#[flutter_rust_bridge::frb(sync)]
pub fn edit_select(element_ids: Vec<String>) -> Result<ProjectView> {
    let set = ids(&element_ids)?;
    with_session(|s, _| {
        s.select(set);
        Ok(view(s))
    })
}

pub fn edit_delete(element_ids: Vec<String>) -> Result<ProjectView> {
    let set = ids(&element_ids)?;
    edited(|s| Ok(s.delete(&set)?))
}

pub fn edit_duplicate(element_ids: Vec<String>) -> Result<ProjectView> {
    let v: Vec<Id> = ids(&element_ids)?.into_iter().collect();
    edited(|s| s.duplicate(&v).map(|_| ()).map_err(Into::into))
}

pub fn edit_move(element_ids: Vec<String>, delta_ms: i64, gesture: bool) -> Result<ProjectView> {
    let set = ids(&element_ids)?;
    edited(|s| Ok(s.move_by(&set, delta_ms, gesture)?))
}

pub fn edit_trim(
    element_id: String,
    start: bool,
    at_ms: i64,
    gesture: bool,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| {
        if start {
            s.trim_start(e, at_ms, gesture)?
        } else {
            s.trim_end(e, at_ms, gesture)?
        }
        Ok(())
    })
}

pub fn edit_split(element_id: String, at_ms: i64) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| s.split(e, at_ms).map(|_| ()).map_err(Into::into))
}

pub fn edit_reorder(element_id: String, to_index: u32) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.reorder(e, to_index as usize)?))
}

pub fn edit_rename(element_id: String, name: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.rename(e, &name)?))
}

pub fn edit_set_hidden(element_id: String, hidden: bool) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.set_hidden(e, hidden)?))
}

pub fn edit_set_text(element_id: String, text: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.set_text(e, &text)?))
}

pub(crate) fn property(name: &str) -> Result<Property> {
    Property::from_name(name).ok_or_else(|| anyhow!("unknown property {name}"))
}

/// Sets a property at `at_ms`: one value for scalars, two for x/y, four for RGBA (0..1).
pub fn edit_set_property(
    element_id: String,
    name: String,
    values: Vec<f32>,
    at_ms: i64,
    animate: bool,
    gesture: bool,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let p = property(&name)?;
    finite(&values)?;
    let v = match values.as_slice() {
        [x] => Value::Scalar(*x),
        [x, y] => Value::Vec2(Vec2::new(*x, *y)),
        [r, g, b, a] => Value::Color(Color::rgba(*r, *g, *b, *a)),
        _ => bail!("expected 1, 2 or 4 values"),
    };
    edited(|s| Ok(s.set_property(e, p, v, at_ms, animate, gesture)?))
}

pub fn edit_keyframe(
    element_id: String,
    name: String,
    at_ms: i64,
    add: bool,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let p = property(&name)?;
    edited(|s| {
        if add {
            s.add_keyframe(e, p, at_ms)?
        } else {
            s.remove_keyframe(e, p, at_ms)?
        }
        Ok(())
    })
}

/// Moves every keyframe the layer has at `from_ms` to `to_ms` (a drag on the timeline merges
/// into one undo step while `gesture` is set, until `edit_end_gesture`).
pub fn edit_move_keyframes(
    element_id: String,
    from_ms: i64,
    to_ms: i64,
    gesture: bool,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.move_keyframes(e, from_ms, to_ms, gesture)?))
}

/// One keyframe of a property: its timeline time and the easing into it, as the document's
/// JSON (`{"type":"cubicBezier","x1":…}`, spec 06 §3).
#[derive(Clone, Debug)]
pub struct KeyframeEasing {
    pub at_ms: i64,
    pub easing_json: String,
}

/// The keyframes of a property on a layer, in time order.
#[flutter_rust_bridge::frb(sync)]
pub fn edit_keyframes(element_id: String, name: String) -> Result<Vec<KeyframeEasing>> {
    let e = id(&element_id)?;
    let p = property(&name)?;
    with_session(|s, _| {
        s.keyframes(e, p)?
            .into_iter()
            .map(|(at_ms, easing)| {
                Ok(KeyframeEasing {
                    at_ms,
                    easing_json: serde_json::to_string(&easing)?,
                })
            })
            .collect()
    })
}

/// Sets the easing into the keyframe at `at_ms` (or into all of the property's keyframes).
pub fn edit_set_easing(
    element_id: String,
    name: String,
    at_ms: i64,
    easing_json: String,
    all: bool,
    gesture: bool,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let p = property(&name)?;
    let easing: mz_model::Easing = serde_json::from_str(&easing_json)?;
    edited(|s| Ok(s.set_easing(e, p, at_ms, easing, all, gesture)?))
}

/// The curve of an easing (document JSON) sampled at `n` evenly spaced points over 0..1, for
/// drawing it exactly as playback will use it.
#[flutter_rust_bridge::frb(sync)]
pub fn easing_sample(easing_json: String, n: u32) -> Result<Vec<f32>> {
    let e: mz_model::Easing = serde_json::from_str(&easing_json)?;
    let n = n.clamp(2, 1024);
    Ok((0..n).map(|i| e.apply(i as f32 / (n - 1) as f32)).collect())
}

/// The easing played backwards (the ••• menu's Mirror), as document JSON.
#[flutter_rust_bridge::frb(sync)]
pub fn easing_reversed(easing_json: String) -> Result<String> {
    let e: mz_model::Easing = serde_json::from_str(&easing_json)?;
    Ok(serde_json::to_string(&e.reversed())?)
}

/// Project settings: canvas size, frame rate and background as one undo step. `reframe` is
/// `fit`, `fill` or `keep`: how layers follow a change of frame.
pub fn edit_set_canvas(
    width: u32,
    height: u32,
    fps: f64,
    background_rgba: u32,
    reframe: String,
) -> Result<ProjectView> {
    use mz_project::session::Reframe;
    let r = match reframe.as_str() {
        "fit" => Reframe::Fit,
        "fill" => Reframe::Fill,
        "keep" => Reframe::Keep,
        _ => bail!("unknown reframe {reframe}"),
    };
    edited(|s| Ok(s.set_canvas(width, height, fps, Color::from_rgba_u32(background_rgba), r)?))
}

/// The layers `element_ids` copied as a clipboard document (JSON), for Paste or Save as element.
pub fn edit_copy_layers(element_ids: Vec<String>) -> Result<String> {
    let ids = element_ids
        .iter()
        .map(|e| id(e))
        .collect::<Result<Vec<_>>>()?;
    with_session(|s, _| Ok(serde_json::to_string(&s.copy_layers(&ids)?)?))
}

/// Pastes clipboard layers on top of the open project at `at_ms`.
pub fn edit_paste_layers(clip_json: String, at_ms: i64) -> Result<ProjectView> {
    let clip: Document = serde_json::from_str(&clip_json)?;
    edited(|s| {
        s.paste_layers(&clip, at_ms)?;
        Ok(())
    })
}

/// Saves clipboard layers as a new element (a reusable piece for any project). Returns its id.
pub fn projects_create_element(clip_json: String, title: String) -> Result<String> {
    let clip: Document = serde_json::from_str(&clip_json)?;
    with(|st| {
        let p = NewProject {
            title,
            width: clip.root.width,
            height: clip.root.height,
            frame_rate: clip.root.frame_rate,
            duration_ms: clip.root.duration.max(100),
            background: Color::from_rgba_u32(0),
        };
        let mut doc = st.store.create(&p, now_ms())?;
        doc.header.kind = ProjectKind::Element;
        doc.root.elements = clip.root.elements;
        doc.root.duration = clip.root.duration.max(100);
        doc.media = clip.media;
        st.store.save(&doc)?;
        Ok(doc.header.id.to_string())
    })
}

pub fn edit_undo() -> Result<ProjectView> {
    edited(|s| {
        s.undo();
        Ok(())
    })
}

pub fn edit_redo() -> Result<ProjectView> {
    edited(|s| {
        s.redo();
        Ok(())
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn edit_end_gesture() -> Result<()> {
    with_session(|s, _| {
        s.end_gesture();
        Ok(())
    })
}

/// Exports the open project to an H.264 MP4 at its own size and frame rate.
pub fn project_export_mp4(out_path: String) -> Result<crate::api::media::ExportSummary> {
    with_session(|s, cache| export_session(s, cache, &out_path))
}

#[cfg(target_os = "android")]
fn export_session(
    s: &Session,
    cache: &Path,
    out: &str,
) -> Result<crate::api::media::ExportSummary> {
    use mz_export::android::{export_video, MediaFiles};
    let doc = s.document().clone();
    let mut files = MediaFiles {
        fonts: Some(crate::fonts_state::current()),
        ..Default::default()
    };
    for (id, m) in &doc.media {
        if let Some(p) = s.media_path(*id) {
            files.video.insert(*id, p);
        }
        let pcm = pcm_cache(cache, &m.sha256);
        if pcm.exists() {
            files.audio_pcm.insert(*id, pcm);
        }
    }
    let settings = mz_export::ExportSettings::new(
        doc.root.width,
        doc.root.height,
        doc.root.frame_rate,
        0,
        doc.root.duration,
    );
    let r = export_video(&doc, &settings, Path::new(out), files, 0, |_, _| true)
        .map_err(|e| anyhow!("{e}"))?;
    Ok(crate::api::media::ExportSummary {
        frames: r.frames,
        audio_frames: r.audio_frames,
        encoder: r.encoder,
        elapsed_ms: r.elapsed_ms,
        bytes: r.bytes,
        width: r.width,
        height: r.height,
        bitrate: r.bitrate,
        media_errors: r.media_errors,
    })
}

#[cfg(not(target_os = "android"))]
fn export_session(_: &Session, _: &Path, _: &str) -> Result<crate::api::media::ExportSummary> {
    bail!("export needs Android's codecs")
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    /// The project API is process-global: tests that open projects take turns.
    pub(crate) static SERIAL: Mutex<()> = Mutex::new(());

    #[test]
    fn easing_samples_and_mirror() {
        let s = easing_sample(r#"{"type":"linear"}"#.into(), 5).unwrap();
        assert_eq!(s, [0.0, 0.25, 0.5, 0.75, 1.0]);
        let hold = easing_sample(r#"{"type":"hold"}"#.into(), 3).unwrap();
        assert_eq!(hold, [0.0, 0.0, 1.0]);
        let ease_in = r#"{"type":"cubicBezier","x1":0.42,"y1":0.0,"x2":1.0,"y2":1.0}"#;
        let mirrored = easing_reversed(ease_in.into()).unwrap();
        let a = easing_sample(ease_in.into(), 11).unwrap();
        let b = easing_sample(mirrored, 11).unwrap();
        assert!((b[3] - (1.0 - a[7])).abs() < 1e-4, "{} vs {}", b[3], a[7]);
        assert!(easing_sample("{".into(), 3).is_err());
    }

    #[test]
    fn outlines_of_selected_layers() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-outline-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid =
            projects_create("O".into(), 1000, 1000, 30.0, 2000, 0xff, "project".into()).unwrap();
        project_open(pid, 8).unwrap();
        let v = edit_add_shape("rectangle".into(), 0).unwrap();
        let q = project_element_outline(v.elements[0].id.clone(), 0.0)
            .unwrap()
            .unwrap();
        assert_eq!(q.len(), 8);
        // Centred on the canvas.
        let cx = (q[0] + q[4]) / 2.0;
        assert!((cx - 500.0).abs() < 1.0, "{q:?}");
        let v = crate::api::compose::edit_add_null(0).unwrap();
        let null = v.elements.iter().find(|e| e.kind == "null").unwrap();
        assert!(project_element_outline(null.id.clone(), 0.0)
            .unwrap()
            .is_none());
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn numbers_that_are_not_finite_are_refused() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-nan-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid = projects_create("N".into(), 100, 100, 30.0, 2000, 0, "project".into()).unwrap();
        project_open(pid.clone(), 8).unwrap();
        let v = edit_add_shape("rectangle".into(), 0).unwrap();
        let el = v.elements[0].id.clone();
        let set = |values: Vec<f32>| {
            edit_set_property(el.clone(), "opacity".into(), values, 0, false, false)
        };
        assert!(set(vec![f32::NAN]).is_err());
        assert!(set(vec![f32::INFINITY]).is_err());
        let shake = crate::api::compose::edit_set_shake(el.clone(), f32::NAN, 0.0, 1.0, 0.0);
        assert!(shake.is_err());
        assert!(set(vec![0.5]).is_ok());
        // The project still saves and opens.
        project_close().unwrap();
        project_open(pid, 8).unwrap();
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn rename_and_duplicate_see_unsaved_edits() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-rename-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let a = projects_create("A".into(), 100, 100, 30.0, 2000, 0, "project".into()).unwrap();
        project_open(a.clone(), 8).unwrap();
        edit_add_shape("rectangle".into(), 0).unwrap();
        let copy = projects_duplicate(a.clone(), "A copy".into()).unwrap();
        projects_rename(a.clone(), "Renamed".into()).unwrap();
        // The next autosave keeps the new title.
        edit_add_shape("ellipse".into(), 0).unwrap();
        project_close().unwrap();
        let list = projects_list().unwrap();
        let title = |id: &str| list.iter().find(|p| p.id == id).unwrap().title.clone();
        assert_eq!(title(&a), "Renamed");
        assert_eq!(project_open(copy, 8).unwrap().elements.len(), 1);
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn a_late_close_leaves_the_next_project_open() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-late-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let a = projects_create("A".into(), 100, 100, 30.0, 2000, 0, "project".into()).unwrap();
        let b = projects_create("B".into(), 100, 100, 30.0, 2000, 0, "project".into()).unwrap();
        project_open(a.clone(), 8).unwrap();
        project_open(b.clone(), 8).unwrap();
        project_close_if_open(a).unwrap();
        assert_eq!(project_view().unwrap().title, "B", "B stays open");
        project_close_if_open(b).unwrap();
        assert!(project_view().is_err());
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    #[cfg(unix)]
    fn a_failed_save_keeps_the_project_open_with_its_edits() {
        use std::os::unix::fs::PermissionsExt;
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-keep-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let a = projects_create("A".into(), 100, 100, 30.0, 2000, 0, "project".into()).unwrap();
        let b = projects_create("B".into(), 100, 100, 30.0, 2000, 0, "project".into()).unwrap();
        project_open(a.clone(), 8).unwrap();
        edit_add_shape("rectangle".into(), 0).unwrap();
        let dir = with(|st| Ok(st.store.project_dir(&a))).unwrap();
        let lock =
            |mode| std::fs::set_permissions(&dir, std::fs::Permissions::from_mode(mode)).unwrap();
        lock(0o555);
        assert!(project_close().is_err());
        assert!(project_open(b.clone(), 8).is_err());
        assert_eq!(project_view().unwrap().title, "A", "A is still open");
        assert_eq!(project_view().unwrap().elements.len(), 1, "with its edit");
        lock(0o755);
        project_close().unwrap();
        assert_eq!(project_open(a, 8).unwrap().elements.len(), 1);
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn library_groups_kinds_and_elements() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-lib-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let el =
            projects_create("Sting".into(), 500, 500, 30.0, 2000, 0, "element".into()).unwrap();
        project_open(el.clone(), 8).unwrap();
        edit_add_shape("ellipse".into(), 0).unwrap();
        project_close().unwrap();
        let pid =
            projects_create("Ad".into(), 1080, 1920, 30.0, 5000, 0xff, "project".into()).unwrap();
        assert!(projects_create("X".into(), 100, 100, 30.0, 100, 0, "folder".into()).is_err());

        let g = library_create_group(" Client ".into()).unwrap();
        assert_eq!(g.name, "Client");
        assert!(library_create_group("  ".into()).is_err());
        library_assign_group(pid.clone(), Some(g.id.clone())).unwrap();
        library_rename_group(g.id.clone(), "Clients".into()).unwrap();
        assert_eq!(library_groups().unwrap()[0].name, "Clients");

        let v = project_open(pid.clone(), 8).unwrap();
        assert!(v.elements.is_empty());
        let v = edit_insert_element(el.clone(), 500).unwrap();
        assert_eq!(v.elements.len(), 1);
        assert_eq!(v.elements[0].name, "Sting");
        project_close().unwrap();

        let list = projects_list().unwrap();
        let p = list.iter().find(|p| p.id == pid).unwrap();
        assert_eq!(
            (p.kind.as_str(), p.group.as_deref()),
            ("project", Some(g.id.as_str()))
        );
        assert!(p.opened_at > 0 && p.size_bytes > 0);
        let e = list.iter().find(|p| p.id == el).unwrap();
        assert_eq!(e.kind, "element");
        library_delete_group(g.id).unwrap();
        assert!(projects_list().unwrap().iter().all(|p| p.group.is_none()));
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn thumbnails_render_once_per_revision() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-thumb-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid = projects_create(
            "Red".into(),
            1080,
            1920,
            30.0,
            3000,
            0xff0000ff,
            "project".into(),
        )
        .unwrap();
        let a = project_thumbnail(pid.clone(), 256).unwrap();
        let bytes = std::fs::read(&a).unwrap();
        assert_eq!(&bytes[1..4], b"PNG");
        let modified = std::fs::metadata(&a).unwrap().modified().unwrap();
        assert_eq!(project_thumbnail(pid.clone(), 256).unwrap(), a, "cached");
        assert_eq!(std::fs::metadata(&a).unwrap().modified().unwrap(), modified);

        // An edit makes a new cover and removes the stale one.
        project_open(pid.clone(), 8).unwrap();
        edit_add_shape("ellipse".into(), 0).unwrap();
        project_close().unwrap();
        let b = project_thumbnail(pid, 256).unwrap();
        assert_ne!(a, b);
        assert!(!Path::new(&a).exists());
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn create_open_edit_undo_close() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-proj-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid = projects_create(
            "Clip".into(),
            1080,
            1920,
            29.97,
            6000,
            0x000000ff,
            "project".into(),
        )
        .unwrap();
        assert_eq!(projects_list().unwrap().len(), 1);
        let v = project_open(pid.clone(), 32).unwrap();
        assert_eq!((v.width, v.height), (1080, 1920));
        assert!((v.fps - 29.97).abs() < 0.01);
        let v = edit_add_shape("ellipse".into(), 0).unwrap();
        let el = v.elements[0].id.clone();
        assert!(v.elements[0].selected);
        let v = edit_set_property(
            el.clone(),
            "position".into(),
            vec![100.0, 200.0],
            0,
            true,
            false,
        )
        .unwrap();
        assert_eq!(v.elements[0].keyframes_ms, vec![0]);
        let v =
            edit_set_property(el.clone(), "opacity".into(), vec![0.5], 0, false, false).unwrap();
        assert!(v.dirty);
        let props = project_element_props(el.clone(), 0).unwrap();
        assert_eq!((props.x, props.y, props.opacity), (100.0, 200.0, 0.5));
        // Depth is the position track's z, so it shares the position keyframe.
        assert_eq!(props.keyed_here, ["position", "depth"]);
        let v = edit_add_text("Hi".into(), 500).unwrap();
        assert_eq!(v.elements.len(), 2);
        let v = edit_undo().unwrap();
        assert_eq!(v.elements.len(), 1);
        assert!(edit_set_property(el.clone(), "nope".into(), vec![1.0], 0, false, false).is_err());
        assert!(project_save().unwrap());
        project_close().unwrap();
        assert!(project_view().is_err());
        assert_eq!(projects_list().unwrap()[0].elements, 1);
        std::fs::remove_dir_all(root).unwrap();
    }

    /// Mirrors the on-device end-to-end test: what the preview receives after UI-style edits
    /// shows the shape at the canvas centre.
    #[test]
    fn preview_document_shows_added_shape() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-e2e-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid = projects_create(
            "E2E".into(),
            1920,
            1080,
            30.0,
            10_000,
            0x000000ff,
            "project".into(),
        )
        .unwrap();
        // Something was playing before (another project or the demo).
        preview_state::with(|p| p.playing = true);
        let v = project_open(pid, 32).unwrap();
        assert!(!preview_state::with(|p| p.playing), "opens paused");
        let v = edit_add_shape("rectangle".into(), 0).unwrap_or(v);
        let id = v.elements[0].id.clone();
        let (w, h) = (v.width as f32, v.height as f32);
        edit_set_property(
            id.clone(),
            "position".into(),
            vec![w / 2.0, h / 2.0],
            0,
            true,
            false,
        )
        .unwrap();
        edit_set_property(
            id,
            "position".into(),
            vec![w * 0.8, h / 2.0],
            2000,
            true,
            false,
        )
        .unwrap();
        let doc = preview_state::with(|p| p.document.clone()).expect("pushed to the preview");
        let ctx = mz_gpu::egl::EglContext::new(mz_gpu::egl::Target::Headless).unwrap();
        let gpu = unsafe { mz_gpu::Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
        let mut r = mz_render::Renderer::new(gpu);
        let req = mz_render::RenderRequest {
            document: &doc,
            scene: &doc.root,
            time: 0.0,
            output: (320, 180),
        };
        let px = r.render_to_rgba8(&req, &mut mz_render::NoImages).unwrap();
        let c = &px[(90 * 320 + 160) * 4..(90 * 320 + 160) * 4 + 4];
        assert!(c[2] > 150, "centre {c:?}");
        project_close().unwrap();
        std::fs::remove_dir_all(root).unwrap();
    }
    #[test]
    fn styles_shapes_drawings_and_font_needs_over_json() {
        use crate::api::style::*;
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-style-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid = projects_create(
            "S".into(),
            1080,
            1080,
            30.0,
            6000,
            0x000000ff,
            "project".into(),
        )
        .unwrap();
        project_open(pid, 32).unwrap();
        let v = edit_add_text("Hi".into(), 0).unwrap();
        let text = v.elements[0].id.clone();
        let patch = r#"{
            "fill": {"type": "gradient", "kind": "radial",
                     "stops": [{"at": 0, "color": {"value": [1, 0, 0, 1]}},
                               {"at": 1, "color": {"value": [0, 0, 1, 1]}}],
                     "start": {"value": [0.5, 0.5]}, "end": {"value": [1, 0.5]}},
            "font": {"family": "Lobster", "weight": 400, "source": "google"},
            "align": "center"
        }"#;
        edit_set_style(text.clone(), patch.into(), false).unwrap();
        let style: serde_json::Value =
            serde_json::from_str(&project_element_style(text.clone()).unwrap()).unwrap();
        assert_eq!(style["fill"]["type"], "gradient");
        assert_eq!(style["align"], "center");
        let needs = project_fonts_needed().unwrap();
        assert_eq!(needs.len(), 1);
        assert_eq!(
            (needs[0].family.as_str(), needs[0].weight),
            ("Lobster", 400)
        );
        assert!(edit_set_style(text.clone(), "{\"fill\": 5}".into(), false).is_err());
        // Strokes and decoration properties.
        edit_set_style(
            text.clone(),
            r#"{"stroke": {"color": {"value": [0,0,0,1]}, "width": {"value": 3}}}"#.into(),
            false,
        )
        .unwrap();
        edit_set_property(
            text.clone(),
            "strokeWidth".into(),
            vec![6.0],
            0,
            false,
            false,
        )
        .unwrap();
        assert_eq!(
            project_element_props(text, 0).unwrap().stroke_width,
            Some(6.0)
        );
        // The shape library and drawing layers.
        let lib = shapes_library();
        assert!(lib.len() >= 15 && lib.iter().any(|s| s.id == "star"));
        let v = edit_add_library_shape("star".into(), 0).unwrap();
        assert_eq!(v.elements.len(), 2);
        assert!(edit_add_library_shape("nope".into(), 0).is_err());
        let v = edit_add_drawing(0).unwrap();
        let drawing = v
            .elements
            .iter()
            .find(|e| e.kind == "drawing")
            .unwrap()
            .id
            .clone();
        edit_add_brush_stroke(
            drawing.clone(),
            r#"{"tool": "brush", "color": [1,1,1,1], "width": 8,
                "points": [{"x": 0, "y": 0, "pressure": 0.5}, {"x": 40, "y": 5, "pressure": 1}]}"#
                .into(),
        )
        .unwrap();
        let st: serde_json::Value =
            serde_json::from_str(&project_element_style(drawing).unwrap()).unwrap();
        assert_eq!(st["drawingStrokes"], 1);
        project_close().unwrap();
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn packages_export_and_import() {
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-pkg-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid =
            projects_create("Pkg".into(), 320, 240, 30.0, 1000, 0xff, "project".into()).unwrap();
        project_open(pid.clone(), 32).unwrap();
        edit_add_text("Hello".into(), 0).unwrap();
        let pkg = root.join("p.mzp");
        projects_export_package(pid.clone(), pkg.to_string_lossy().into()).unwrap();
        let id = projects_import_package(pkg.to_string_lossy().into()).unwrap();
        assert_ne!(id, pid);
        assert_eq!(projects_list().unwrap().len(), 2);
        let v = project_open(id, 32).unwrap();
        assert_eq!(
            v.elements.len(),
            1,
            "the unsaved edit was saved into the package"
        );
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }
}
