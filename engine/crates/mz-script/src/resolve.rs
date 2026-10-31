//! Each frame, every expression runs and the renderer gets a document with plain values in
//! their place (only elements with expressions are copied). Groups resolve their scenes at the
//! nested time. Failing expressions keep the property's animated value and are reported.

use std::collections::HashSet;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::sync::Arc;

use mz_model::content::Content;
use mz_model::visit::{visit_tracks, AnyTrack};
use mz_model::{Document, Element, EvalCtx, Id, Scene};

use crate::{Input, Limits, ScriptError, ScriptHost};

/// A resolved frame: `None` when nothing in the document has an expression.
pub struct Resolved {
    pub document: Option<Document>,
    /// The element and message of every expression that failed this frame.
    pub errors: Vec<(Id, String)>,
}

pub struct FrameResolver {
    host: ScriptHost,
    /// Which document the index below belongs to (address and revision).
    indexed: Option<(usize, mz_model::Id, u64)>,
    /// Elements with expressions, and groups whose scenes have some.
    with_expressions: HashSet<Id>,
}

fn has_expression(el: &Element) -> bool {
    let mut e = el.clone();
    let mut any = false;
    visit_tracks(&mut e, &mut |t: &mut dyn AnyTrack| {
        any |= t.expression().is_some()
    });
    any
}

/// Marks elements with expressions; returns whether the scene has any.
fn index(scene: &Scene, out: &mut HashSet<Id>) -> bool {
    let mut found = false;
    for el in &scene.elements {
        let nested = match &el.content {
            Content::Group(g) => index(&g.scene, out),
            _ => false,
        };
        if nested || has_expression(el) || crate::am_effects::has_script(el) {
            out.insert(el.id);
            found = true;
        }
    }
    found
}

fn seed_of(id: Id, n: u32) -> u32 {
    let mut h = DefaultHasher::new();
    id.hash(&mut h);
    n.hash(&mut h);
    (h.finish() & 0xFFFF) as u32
}

impl FrameResolver {
    pub fn new(limits: Limits) -> Result<Self, ScriptError> {
        Ok(FrameResolver {
            host: ScriptHost::new(limits)?,
            indexed: None,
            with_expressions: HashSet::new(),
        })
    }

    pub fn host(&mut self) -> &mut ScriptHost {
        &mut self.host
    }

    pub fn resolve(&mut self, doc: &Document, time_ms: f64) -> Resolved {
        // The project's id too: after one project closes, another document can land at the
        // same address with the same revision.
        let key = (
            doc as *const Document as usize,
            doc.header.id,
            doc.header.revision,
        );
        if self.indexed != Some(key) {
            self.with_expressions.clear();
            index(&doc.root, &mut self.with_expressions);
            self.indexed = Some(key);
        }
        let mut errors = Vec::new();
        if self.with_expressions.is_empty() {
            return Resolved {
                document: None,
                errors,
            };
        }
        let fps = doc.root.frame_rate.as_f64();
        let root = self.scene(&doc.root, time_ms, fps, &mut errors);
        Resolved {
            document: root.map(|root| Document {
                header: doc.header.clone(),
                root,
                media: doc.media.clone(),
            }),
            errors,
        }
    }

    fn scene(
        &mut self,
        scene: &Scene,
        time_ms: f64,
        fps: f64,
        errors: &mut Vec<(Id, String)>,
    ) -> Option<Scene> {
        let mut out: Option<Scene> = None;
        for (index, el) in scene.elements.iter().enumerate() {
            if !self.with_expressions.contains(&el.id) || !el.is_active_at(time_ms.floor() as i64) {
                continue;
            }
            let mut e = (**el).clone();
            if let Content::Group(g) = &e.content {
                if let Some(t) = g.time_at(e.span, time_ms) {
                    if let Some(ns) = self.scene(&g.scene, t, fps, errors) {
                        if let Content::Group(g) = &mut e.content {
                            g.scene = Arc::new(ns);
                        }
                    }
                }
            }
            self.element(&mut e, index, time_ms, fps, errors);
            if crate::am_effects::has_script(&e) {
                crate::am_effects::run(&mut self.host, &mut e, time_ms, fps, errors);
            }
            out.get_or_insert_with(|| scene.clone()).elements[index] = Arc::new(e);
        }
        out
    }

    fn element(
        &mut self,
        e: &mut Element,
        index: usize,
        time_ms: f64,
        fps: f64,
        errors: &mut Vec<(Id, String)>,
    ) {
        let ctx = e.ctx_at(time_ms);
        let dur = (e.span.duration().max(1) as f64) / 1000.0;
        let id = e.id;
        let host = &mut self.host;
        let mut n = 0u32;
        visit_tracks(e, &mut |t: &mut dyn AnyTrack| {
            let Some(src) = t.expression().map(str::to_owned) else {
                return;
            };
            n += 1;
            let result = {
                let tr: &dyn AnyTrack = &*t;
                let value = tr.components_at(ctx);
                let keys: Vec<f64> = tr.key_times().iter().map(|p| p * dur).collect();
                let at = |s: f64| tr.components_at(EvalCtx::new(s / dur, s));
                host.eval(
                    &src,
                    &Input {
                        time: ctx.seconds,
                        value: &value,
                        index,
                        fps,
                        duration: dur,
                        seed: seed_of(id, n),
                        keys: &keys,
                        value_at: &at,
                    },
                )
            };
            match result {
                Ok(c) => {
                    if !t.freeze(&c) {
                        errors.push((
                            id,
                            format!("the expression gave {} numbers; more are needed", c.len()),
                        ));
                    }
                }
                Err(e) => errors.push((id, e.0)),
            }
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::{Geometry, GroupContent, Precompose, Retime, ShapeContent};
    use mz_model::paint::Fill;
    use mz_model::{ClipTiming, Color, Keyframe, Track, Vec2, Vec3};
    use mz_time::{FrameRate, Lifespan};

    fn shape(name: &str) -> Element {
        Element::new(
            name,
            Lifespan::new(0, 4000),
            Content::Shape(ShapeContent {
                geometry: Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(10.0, 10.0)),
                },
                fill: Fill::solid(Color::WHITE),
            }),
        )
    }

    #[test]
    fn expressions_resolve_into_plain_values() {
        let mut doc = Document::new("x", 100, 100, FrameRate::FPS_30, 4000, 0, "t");
        let mut a = shape("a");
        a.transform.rotation.expression = Some("time * 90".into());
        a.transform.position = Track::keyed(vec![
            Keyframe::new(0.0, Vec3::new(0.0, 0.0, 0.0)),
            Keyframe::new(0.25, Vec3::new(100.0, 0.0, 0.0)),
        ]);
        a.transform.position.expression = Some("loop()".into());
        let mut bad = shape("bad");
        bad.transform.opacity.expression = Some("nope(".into());
        let plain = shape("plain");
        // A group whose nested scene has an expression (on its own timeline).
        let mut nested = Scene::new(50, 50, FrameRate::FPS_30, 4000);
        let mut inner = shape("inner");
        inner.transform.scale.expression = Some("[time, time]".into());
        nested.elements = vec![Arc::new(inner)];
        let group = Element::new(
            "g",
            Lifespan::new(1000, 4000),
            Content::Group(GroupContent {
                scene: Arc::new(nested),
                precompose: Precompose::Off,
                retime: Retime::default(),
                timing: ClipTiming::default(),
                show_background: false,
            }),
        );
        doc.root.elements = vec![Arc::new(a), Arc::new(bad), Arc::new(plain), Arc::new(group)];

        let mut r = FrameResolver::new(Limits::default()).unwrap();
        let out = r.resolve(&doc, 1500.0);
        let d = out.document.expect("resolved");
        let a = &d.root.elements[0];
        assert_eq!(a.transform.rotation.value, 135.0);
        assert!(a.transform.rotation.expression.is_none() && !a.transform.rotation.is_animated());
        // loop(): keys at 0 s and 1 s, so 1.5 s shows the middle of the cycle.
        assert!(
            (a.transform.position.value.x - 50.0).abs() < 1e-3,
            "{:?}",
            a.transform.position.value
        );
        assert_eq!(out.errors.len(), 1);
        assert_eq!(out.errors[0].0, doc.root.elements[1].id);
        assert!(
            Arc::ptr_eq(&d.root.elements[2], &doc.root.elements[2]),
            "untouched elements are shared"
        );
        let Content::Group(g) = &d.root.elements[3].content else {
            panic!()
        };
        // The group starts at 1 s: its scene is 0.5 s in.
        assert_eq!(
            g.scene.elements[0].transform.scale.value,
            Vec2::new(0.5, 0.5)
        );

        let none = Document::new("y", 10, 10, FrameRate::FPS_30, 1000, 0, "t");
        assert!(r.resolve(&none, 0.0).document.is_none());
    }
}
