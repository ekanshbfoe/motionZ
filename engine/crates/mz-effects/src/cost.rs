//! How heavy each effect is to render (effects-library plan, E6). `effects/gm/cost.json` holds
//! the milliseconds an effect adds to a 540×960 frame, measured on the host by
//! `mz-render/tests/am_sweep.rs` (`effect_cost`); only the order matters, not the numbers.

use std::collections::HashMap;
use std::sync::OnceLock;

/// Adds this much or more to a host frame: medium.
pub const MEDIUM_MS: f32 = 20.0;
/// Adds this much or more: heavy (about the slowest 6 %).
pub const HEAVY_MS: f32 = 50.0;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Tier {
    Light,
    Medium,
    Heavy,
}

impl Tier {
    pub fn name(self) -> &'static str {
        match self {
            Tier::Light => "light",
            Tier::Medium => "medium",
            Tier::Heavy => "heavy",
        }
    }
}

fn table() -> &'static HashMap<String, f32> {
    static ALL: OnceLock<HashMap<String, f32>> = OnceLock::new();
    ALL.get_or_init(|| {
        serde_json::from_str(include_str!(concat!(
            env!("CARGO_MANIFEST_DIR"),
            "/../../effects/gm/cost.json"
        )))
        .expect("cost.json is written by the effect_cost test")
    })
}

/// The measured cost of an effect, if it was timed.
pub fn cost_ms(effect: &str) -> Option<f32> {
    table().get(effect).copied()
}

/// An effect's tier; effects that were not timed (our own, made for phones) are light.
pub fn tier(effect: &str) -> Tier {
    match cost_ms(effect) {
        Some(ms) if ms >= HEAVY_MS => Tier::Heavy,
        Some(ms) if ms >= MEDIUM_MS => Tier::Medium,
        _ => Tier::Light,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tiers_follow_the_measurements() {
        assert!(table().len() > 1000);
        let heavy = table().keys().filter(|k| tier(k) == Tier::Heavy).count();
        assert!(heavy * 100 <= table().len() * 15, "{heavy} heavy");
        assert_eq!(tier("blur.gaussian"), Tier::Light);
        assert_eq!(
            tier("com.alightcreative.effects.3d_point_cloud"),
            Tier::Heavy
        );
    }
}
