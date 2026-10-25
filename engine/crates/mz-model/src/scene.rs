//! A composition: an ordered stack of elements on a timeline (spec 05 §2).

use std::sync::Arc;

use serde::{Deserialize, Serialize};

use mz_time::{FrameRate, Ms};

use crate::content::Content;
use crate::element::{Element, Label};
use crate::ids::Id;
use crate::math::Color;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Marker {
    pub at: Ms,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub name: String,
    #[serde(default)]
    pub label: Label,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Scene {
    pub id: Id,
    #[serde(default)]
    pub name: String,
    pub width: u32,
    pub height: u32,
    pub frame_rate: FrameRate,
    /// Length of the composition in ms.
    pub duration: Ms,
    pub background: Color,
    /// Bottom to top in draw order.
    #[serde(default)]
    pub elements: Vec<Arc<Element>>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub markers: Vec<Marker>,
}

impl Scene {
    pub fn new(width: u32, height: u32, frame_rate: FrameRate, duration: Ms) -> Self {
        Scene {
            id: Id::new(),
            name: String::new(),
            width,
            height,
            frame_rate,
            duration,
            background: Color::BLACK,
            elements: Vec::new(),
            markers: Vec::new(),
        }
    }

    pub fn index_of(&self, id: Id) -> Option<usize> {
        self.elements.iter().position(|e| e.id == id)
    }

    pub fn get(&self, id: Id) -> Option<&Arc<Element>> {
        self.elements.iter().find(|e| e.id == id)
    }

    /// The time inside the groups along `path` (from [`Scene::find_deep`]) at time `t` of this
    /// scene: each group maps its parent's time through its own start, trim and retiming.
    pub fn time_along(&self, path: &[Id], t: f64) -> f64 {
        let mut scene = self;
        let mut t = t;
        for id in path {
            let Some(e) = scene.get(*id) else { break };
            let Content::Group(g) = &e.content else { break };
            t = g.time_at(e.span, t).unwrap_or(t);
            scene = &g.scene;
        }
        t
    }

    /// Depth-first search through nested groups. Returns the path of group element ids and the element.
    pub fn find_deep(&self, id: Id) -> Option<(Vec<Id>, &Arc<Element>)> {
        for e in &self.elements {
            if e.id == id {
                return Some((Vec::new(), e));
            }
            if let Content::Group(g) = &e.content {
                if let Some((mut path, found)) = g.scene.find_deep(id) {
                    path.insert(0, e.id);
                    return Some((path, found));
                }
            }
        }
        None
    }

    /// Visits every element, including those inside groups, with its nesting depth.
    pub fn walk(&self, f: &mut impl FnMut(&Element, usize)) {
        fn go(s: &Scene, depth: usize, f: &mut impl FnMut(&Element, usize)) {
            for e in &s.elements {
                f(e, depth);
                if let Content::Group(g) = &e.content {
                    go(&g.scene, depth + 1, f);
                }
            }
        }
        go(self, 0, f);
    }

    /// End of the last element (the natural length of the content).
    pub fn content_end(&self) -> Ms {
        self.elements.iter().map(|e| e.span.end).max().unwrap_or(0)
    }

    pub fn frame_count(&self) -> i64 {
        self.frame_rate.frame_count(self.duration)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_time::Lifespan;

    #[test]
    fn time_along_follows_each_group_start() {
        use crate::content::GroupContent;
        use std::sync::Arc;
        let inner = Element::new("leaf", Lifespan::new(0, 5000), Content::Null);
        let leaf = inner.id;
        let mut nested = Scene::new(100, 100, mz_time::FrameRate::FPS_30, 5000);
        nested.elements.push(Arc::new(inner));
        let group = Element::new(
            "group",
            Lifespan::new(2000, 7000),
            Content::Group(GroupContent {
                scene: Arc::new(nested),
                precompose: Default::default(),
                retime: Default::default(),
                timing: Default::default(),
                show_background: false,
            }),
        );
        let mut root = Scene::new(100, 100, mz_time::FrameRate::FPS_30, 7000);
        root.elements.push(Arc::new(group));
        let (path, _) = root.find_deep(leaf).unwrap();
        assert_eq!(root.time_along(&path, 3000.0), 1000.0);
        assert_eq!(root.time_along(&[], 3000.0), 3000.0);
    }
}
