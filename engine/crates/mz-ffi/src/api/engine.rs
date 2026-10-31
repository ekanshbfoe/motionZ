//! Engine identity and liveness checks used by the app shell and the device test harness.

/// Echoes `value` back; proves the Dart ↔ Rust bridge works end to end.
#[flutter_rust_bridge::frb(sync)]
pub fn ping(value: u32) -> u32 {
    value
}

/// The engine crate version, shown in the app's About screen and test reports.
#[flutter_rust_bridge::frb(sync)]
pub fn engine_version() -> String {
    env!("CARGO_PKG_VERSION").to_owned()
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
    #[cfg(target_os = "android")]
    crate::android::log_panics();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ping_echoes() {
        assert_eq!(ping(42), 42);
    }

    #[test]
    fn version_is_semver() {
        assert_eq!(engine_version().split('.').count(), 3);
    }
}
