//! Composition from Dart: groups, cameras, null objects and parenting. Group, camera, text
//! animator and clip-timing settings go through the style patch (`edit_set_style`).

use anyhow::Result;

use super::project::{edited, id, ProjectView};

/// Groups the given layers (ids from one scene) into a nested scene.
pub fn edit_group(element_ids: Vec<String>) -> Result<ProjectView> {
    let ids = element_ids
        .iter()
        .map(|e| id(e))
        .collect::<Result<Vec<_>>>()?;
    edited(|s| s.group(&ids).map(|_| ()).map_err(Into::into))
}

pub fn edit_ungroup(element_id: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| s.ungroup(e).map(|_| ()).map_err(Into::into))
}

pub fn edit_add_camera(at_ms: i64) -> Result<ProjectView> {
    edited(|s| s.add_camera(at_ms).map(|_| ()).map_err(Into::into))
}

pub fn edit_add_null(at_ms: i64) -> Result<ProjectView> {
    edited(|s| s.add_null(at_ms).map(|_| ()).map_err(Into::into))
}

/// Parents a layer to another in its scene; an empty `parent_id` detaches it.
pub fn edit_set_parent(element_id: String, parent_id: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let p = if parent_id.is_empty() {
        None
    } else {
        Some(id(&parent_id)?)
    };
    edited(|s| Ok(s.set_parent(e, p)?))
}

/// Shakes a layer: `strength` px and `twist` degrees at `speed` jolts per second, settling over
/// `settle` seconds (0 keeps shaking). Zero strength and twist remove the shake.
pub fn edit_set_shake(
    element_id: String,
    strength: f32,
    twist: f32,
    speed: f32,
    settle: f32,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.set_shake(e, strength, twist, speed, settle)?))
}

/// Makes a layer ride along a shape's outline; an empty `path_id` stops following.
pub fn edit_set_follow(element_id: String, path_id: String, orient: bool) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let p = if path_id.is_empty() {
        None
    } else {
        Some(id(&path_id)?)
    };
    edited(|s| Ok(s.set_follow(e, p, orient)?))
}

/// Morphs a shape into a library shape; an empty `shape_id` ends the morph.
pub fn edit_morph_into(element_id: String, shape_id: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.morph_into(e, (!shape_id.is_empty()).then_some(shape_id.as_str()))?))
}
