//! Expressions from Dart (P14): set or remove them on properties and effect parameters, and
//! check one while it is being typed.

use std::cell::RefCell;

use anyhow::Result;
use mz_script::{Input, Limits, ScriptHost};

use super::project::{edited, id, property, with_session, ProjectView};

fn source(s: String) -> Option<String> {
    (!s.trim().is_empty()).then_some(s)
}

/// Sets a property's expression; an empty `source` removes it.
pub fn edit_set_expression(
    element_id: String,
    property_name: String,
    source_code: String,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let p = property(&property_name)?;
    edited(|s| Ok(s.set_expression(e, p, source(source_code))?))
}

#[flutter_rust_bridge::frb(sync)]
pub fn project_expression(element_id: String, property_name: String) -> Result<Option<String>> {
    let e = id(&element_id)?;
    let p = property(&property_name)?;
    with_session(|s, _| Ok(s.expression(e, p)?))
}

/// Sets an effect parameter's expression; an empty `source` removes it.
pub fn edit_set_effect_expression(
    element_id: String,
    effect_instance: String,
    name: String,
    source_code: String,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let fx = id(&effect_instance)?;
    edited(|s| Ok(s.set_effect_expression(e, fx, &name, source(source_code))?))
}

thread_local! {
    static CHECKER: RefCell<Option<ScriptHost>> = const { RefCell::new(None) };
}

/// Runs `source` once with sample inputs (`value` as given, at 1 s): the result, or the error
/// to show while typing.
#[flutter_rust_bridge::frb(sync)]
pub fn script_check(source_code: String, value: Vec<f64>) -> Result<Vec<f64>, String> {
    CHECKER.with(|c| {
        let mut c = c.borrow_mut();
        if c.is_none() {
            *c = ScriptHost::new(Limits::default()).ok();
        }
        let host = c.as_mut().ok_or("scripting is unavailable")?;
        let at = |_: f64| value.clone();
        host.eval(
            &source_code,
            &Input {
                time: 1.0,
                value: &value,
                index: 0,
                fps: 30.0,
                duration: 5.0,
                seed: 1,
                keys: &[],
                value_at: &at,
            },
        )
        .map_err(|e| e.0)
    })
}

/// The scripting-engine benchmark (ADR-0019) as JSON: QuickJS always, V8 in `v8-bench` builds.
pub fn script_benchmark() -> String {
    #[allow(unused_mut)]
    let mut results = vec![mz_script::bench::quickjs()];
    #[cfg(all(
        feature = "v8-bench",
        any(not(target_os = "android"), target_arch = "aarch64")
    ))]
    results.push(mz_script_v8::v8_bench());
    serde_json::to_string(&results).unwrap_or_default()
}
