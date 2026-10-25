//! Keeping decoders across media-table updates.

use std::collections::HashMap;
use std::hash::Hash;
use std::path::PathBuf;

/// Ids whose file changed or went away between two media tables: their decoders must go. The
/// rest keep their decoders, which are slow to open and seek.
pub fn stale<K: Eq + Hash + Copy>(old: &HashMap<K, PathBuf>, new: &HashMap<K, PathBuf>) -> Vec<K> {
    old.iter()
        .filter(|(id, path)| new.get(*id) != Some(*path))
        .map(|(id, _)| *id)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_changed_or_removed_media_is_stale() {
        let p = |s: &str| PathBuf::from(s);
        let old = HashMap::from([(1, p("a.mp4")), (2, p("b.mp4")), (3, p("c.mp4"))]);
        let new = HashMap::from([(1, p("a.mp4")), (2, p("b2.mp4")), (4, p("d.mp4"))]);
        let mut s = stale(&old, &new);
        s.sort();
        assert_eq!(s, [2, 3]);
        assert!(stale(&new, &new).is_empty());
    }
}
