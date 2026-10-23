use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// A stable, globally unique id for projects, scenes, elements, effects and media (ADR-0008).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(transparent)]
pub struct Id(pub Uuid);

impl Id {
    pub fn new() -> Self {
        Id(Uuid::new_v4())
    }

    /// Deterministic ids for tests and fixtures.
    pub const fn from_u128(v: u128) -> Self {
        Id(Uuid::from_u128(v))
    }
}

impl Default for Id {
    fn default() -> Self {
        Id::new()
    }
}

impl std::fmt::Display for Id {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        self.0.fmt(f)
    }
}

impl std::str::FromStr for Id {
    type Err = uuid::Error;
    fn from_str(s: &str) -> Result<Self, Self::Err> {
        Uuid::parse_str(s).map(Id)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn display_parse_and_uniqueness() {
        let id = Id::from_u128(0x1234);
        let s = id.to_string();
        assert_eq!(s, "00000000-0000-0000-0000-000000001234");
        assert_eq!(s.parse::<Id>().unwrap(), id);
        assert!("nope".parse::<Id>().is_err());
        assert_ne!(Id::new(), Id::new());
        assert_eq!(serde_json::to_string(&id).unwrap(), format!("\"{s}\""));
    }
}
