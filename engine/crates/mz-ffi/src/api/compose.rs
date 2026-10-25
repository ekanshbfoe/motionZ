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
    crate::api::project::finite(&[strength, twist, speed, settle])?;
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

#[cfg(test)]
mod tests {
    use super::*;
    use crate::api::project::{
        edit_add_shape, edit_add_text, edit_set_property, project_close, project_open,
        projects_create, projects_init, tests::SERIAL, with_session,
    };
    use crate::api::style::edit_set_style;
    use mz_render::{NoImages, RenderRequest, Renderer};

    fn centre(at_ms: f64) -> [u8; 4] {
        let doc = with_session(|s, _| Ok(s.document().clone())).unwrap();
        let ctx = mz_gpu::egl::EglContext::new(mz_gpu::egl::Target::Headless).unwrap();
        let gpu = unsafe { mz_gpu::Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
        let mut r = Renderer::new(gpu);
        let (w, h) = (480u32, 270u32);
        let req = RenderRequest {
            document: &doc,
            scene: &doc.root,
            time: at_ms,
            output: (w, h),
        };
        let px = r.render_to_rgba8(&req, &mut NoImages).unwrap();
        let i = ((h / 2 * w + w / 2) * 4) as usize;
        [px[i], px[i + 1], px[i + 2], px[i + 3]]
    }

    #[test]
    fn grouped_shape_stays_put_through_a_camera() {
        // The device gate's scene (integration_test "deep groups, a 3D camera…"): grouping used
        // to anchor the group at the canvas centre while the renderer also centres the nested
        // canvas on the group's origin, so the shape moved off-canvas and the centre was black.
        let lit = |px: [u8; 4]| px[0] as u32 + px[1] as u32 + px[2] as u32 > 90;
        let _serial = SERIAL.lock().unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-compose-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid =
            projects_create("C".into(), 1920, 1080, 30.0, 10_000, 0xff, "project".into()).unwrap();
        project_open(pid, 8).unwrap();
        let mut view = edit_add_shape("ellipse".into(), 0).unwrap();
        let shape = centre(2000.0);
        assert!(lit(shape), "{shape:?}");
        let mut top = view.elements.last().unwrap().id.clone();
        for depth in 1..=6 {
            view = edit_group(vec![top]).unwrap();
            top = view.elements.last().unwrap().id.clone();
            assert_eq!(centre(2000.0), shape, "{depth} groups deep");
        }
        edit_set_style(top.clone(), r#"{"retime":{"method":"loop"}}"#.into(), false).unwrap();
        edit_set_property(
            top.clone(),
            "tilt".into(),
            vec![20.0, 25.0],
            0,
            false,
            false,
        )
        .unwrap();
        view = edit_add_camera(0).unwrap();
        let cam = view.elements.last().unwrap().id.clone();
        edit_set_style(
            cam,
            r#"{"camera":{"projection":"perspective","fov":{"value":50},"fog":{"color":{"value":{"r":0,"g":0,"b":0,"a":1}},"near":{"value":0},"far":{"value":3000}},"focus":{"distance":{"value":0},"depth":{"value":200},"strength":{"value":1}}}}"#.into(),
            false,
        )
        .unwrap();
        let text = edit_add_text("Composition".into(), 0).unwrap();
        edit_set_property(
            text.elements.last().unwrap().id.clone(),
            "position".into(),
            vec![960.0, 918.0],
            0,
            false,
            false,
        )
        .unwrap();
        let through_camera = centre(2000.0);
        assert!(lit(through_camera), "{through_camera:?}");
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }
}
