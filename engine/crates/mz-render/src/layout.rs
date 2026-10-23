//! Evaluated placement of every element at a time, including layer parenting (spec 05 §7).

use std::collections::HashMap;

use mz_model::{Affine2, Element, Id, Scene};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct WorldTransform {
    /// Element-local → scene pixels, with parents applied.
    pub matrix: Affine2,
    /// The element's own opacity (not inherited through parenting).
    pub opacity: f32,
}

/// Evaluates every element's transform at timeline time `t` (ms, may be fractional).
/// Parenting composes the parent's full matrix (position, rotation, scale, skew) evaluated at the
/// same time; opacity is not inherited. Cycles are broken by ignoring the repeated link.
pub fn world_matrices(scene: &Scene, t: f64) -> HashMap<Id, WorldTransform> {
    let by_id: HashMap<Id, &Element> = scene.elements.iter().map(|e| (e.id, &**e)).collect();
    let mut out = HashMap::with_capacity(by_id.len());
    for e in &scene.elements {
        resolve(e, &by_id, t, &mut out, &mut Vec::new());
    }
    out
}

fn resolve(
    e: &Element,
    by_id: &HashMap<Id, &Element>,
    t: f64,
    out: &mut HashMap<Id, WorldTransform>,
    stack: &mut Vec<Id>,
) -> WorldTransform {
    if let Some(w) = out.get(&e.id) {
        return *w;
    }
    let local = e.transform.sample(e.ctx_at(t));
    let mut matrix = local.matrix();
    if let Some(pid) = e.parent {
        if !stack.contains(&pid) {
            if let Some(p) = by_id.get(&pid) {
                stack.push(e.id);
                let pw = resolve(p, by_id, t, out, stack);
                stack.pop();
                matrix = pw.matrix.then_after(matrix);
            }
        }
    }
    let w = WorldTransform {
        matrix,
        opacity: local.opacity,
    };
    out.insert(e.id, w);
    w
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::Content;
    use mz_model::{Track, Vec2, Vec3};
    use mz_time::{FrameRate, Lifespan};
    use std::sync::Arc;

    fn null_at(x: f32, y: f32, rot: f32) -> Element {
        let mut e = Element::new("n", Lifespan::new(0, 1000), Content::Null);
        e.transform.position = Track::fixed(Vec3::new(x, y, 0.0));
        e.transform.rotation = Track::fixed(rot);
        e
    }

    #[test]
    fn child_follows_parent() {
        let parent = null_at(100.0, 100.0, 90.0);
        let mut child = null_at(10.0, 0.0, 0.0);
        child.parent = Some(parent.id);
        child.transform.opacity = Track::fixed(0.5);
        let mut s = Scene::new(200, 200, FrameRate::FPS_30, 1000);
        let (pid, cid) = (parent.id, child.id);
        s.elements = vec![Arc::new(child), Arc::new(parent)];
        let w = world_matrices(&s, 0.0);
        let p = w[&cid].matrix.apply(Vec2::ZERO);
        // Child origin sits 10 px along the parent's rotated x axis (pointing down).
        assert!(
            (p.x - 100.0).abs() < 1e-3 && (p.y - 110.0).abs() < 1e-3,
            "{p:?}"
        );
        assert_eq!(w[&cid].opacity, 0.5);
        assert_eq!(w[&pid].opacity, 1.0);
    }

    #[test]
    fn cycles_do_not_hang() {
        let mut a = null_at(0.0, 0.0, 0.0);
        let mut b = null_at(5.0, 0.0, 0.0);
        a.parent = Some(b.id);
        b.parent = Some(a.id);
        let mut s = Scene::new(10, 10, FrameRate::FPS_30, 1000);
        s.elements = vec![Arc::new(a), Arc::new(b)];
        assert_eq!(world_matrices(&s, 0.0).len(), 2);
    }
}
