//! Step-wise migrations on the raw JSON tree. Each step upgrades version `n` to `n + 1`.
//! Format 1 is the first public format, so the chain is empty for now; the machinery and its
//! tests exist so later format changes only add a step.

use serde_json::Value;

use crate::error::FormatError;

pub type Step = fn(&mut Value) -> Result<(), FormatError>;

/// `STEPS[i]` upgrades version `i + 1` to `i + 2`.
pub const STEPS: &[Step] = &[];

pub fn current_version() -> u32 {
    mz_model::FORMAT_VERSION
}

pub fn read_version(v: &Value) -> Result<u32, FormatError> {
    v.pointer("/header/format")
        .and_then(Value::as_u64)
        .filter(|n| *n >= 1 && *n <= u32::MAX as u64)
        .map(|n| n as u32)
        .ok_or(FormatError::NoVersion)
}

/// Upgrades `doc` in place to the current version using `steps`.
pub fn migrate_with(doc: &mut Value, steps: &[Step], target: u32) -> Result<u32, FormatError> {
    let mut version = read_version(doc)?;
    if version > target {
        return Err(FormatError::TooNew {
            found: version,
            supported: target,
        });
    }
    while version < target {
        let step = steps
            .get((version - 1) as usize)
            .ok_or(FormatError::Malformed {
                path: "header.format".into(),
                message: format!("no migration from version {version}"),
            })?;
        step(doc)?;
        version += 1;
        if let Some(h) = doc.pointer_mut("/header/format") {
            *h = Value::from(version);
        }
    }
    Ok(version)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn add_title(v: &mut Value) -> Result<(), FormatError> {
        v["header"]["title"] = json!("migrated");
        Ok(())
    }

    fn rename_field(v: &mut Value) -> Result<(), FormatError> {
        let t = v["header"]["title"].take();
        v["header"]["name"] = t;
        Ok(())
    }

    #[test]
    fn runs_steps_in_order() {
        let mut v = json!({"header": {"format": 1}});
        let steps: &[Step] = &[add_title, rename_field];
        assert_eq!(migrate_with(&mut v, steps, 3).unwrap(), 3);
        assert_eq!(v["header"]["name"], "migrated");
        assert_eq!(v["header"]["format"], 3);
    }

    #[test]
    fn rejects_newer_and_missing_versions() {
        assert!(matches!(
            migrate_with(&mut json!({"header": {"format": 9}}), &[], 1),
            Err(FormatError::TooNew { found: 9, .. })
        ));
        assert!(matches!(
            migrate_with(&mut json!({"header": {}}), &[], 1),
            Err(FormatError::NoVersion)
        ));
        assert!(matches!(
            migrate_with(&mut json!({"header": {"format": 0}}), &[], 1),
            Err(FormatError::NoVersion)
        ));
    }
}
