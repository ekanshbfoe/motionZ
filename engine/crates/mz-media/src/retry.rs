//! Not retrying broken media on every frame.

use std::collections::HashMap;
use std::hash::Hash;
use std::time::{Duration, Instant};

/// How long a medium that failed to open or decode is left alone before the next try.
pub const BACKOFF: Duration = Duration::from_secs(2);

/// Remembers media that failed so the render loop does not pay for the same failure (an
/// unsupported codec, a stalled decoder) on every frame.
#[derive(Debug)]
pub struct Backoff<K> {
    failed: HashMap<K, Instant>,
}

impl<K: Eq + Hash> Default for Backoff<K> {
    fn default() -> Self {
        Backoff {
            failed: HashMap::new(),
        }
    }
}

impl<K: Eq + Hash> Backoff<K> {
    /// Whether `id` may be tried at `now`.
    pub fn ready(&self, id: &K, now: Instant) -> bool {
        self.failed
            .get(id)
            .is_none_or(|t| now.duration_since(*t) >= BACKOFF)
    }

    pub fn failed(&mut self, id: K, now: Instant) {
        self.failed.insert(id, now);
    }

    pub fn succeeded(&mut self, id: &K) {
        self.failed.remove(id);
    }

    pub fn forget(&mut self, id: &K) {
        self.failed.remove(id);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_failure_waits_out_the_backoff() {
        let mut b = Backoff::default();
        let t = Instant::now();
        assert!(b.ready(&1, t));
        b.failed(1, t);
        assert!(!b.ready(&1, t + Duration::from_millis(500)));
        assert!(b.ready(&2, t));
        assert!(b.ready(&1, t + BACKOFF));
        b.succeeded(&1);
        assert!(b.ready(&1, t));
    }
}
