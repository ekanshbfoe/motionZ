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
