use mz_model::Document;
use serde_json::Value;

use crate::error::FormatError;
use crate::migrate;

/// Canonical bytes: pretty JSON with fields in declaration order, maps sorted by key, floats in
/// shortest round-trip form. Locale never affects the output.
pub fn encode(doc: &Document) -> Vec<u8> {
    let mut out = serde_json::to_vec_pretty(doc).expect("documents always serialise");
    out.push(b'\n');
    out
}

/// Parses, migrates to the current version and decodes. Never panics on bad input.
pub fn decode(bytes: &[u8]) -> Result<Document, FormatError> {
    let mut value: Value = serde_json::from_slice(bytes).map_err(|e| FormatError::Malformed {
        path: format!("line {} column {}", e.line(), e.column()),
        message: e.to_string(),
    })?;
    if !value.is_object() {
        return Err(FormatError::Malformed {
            path: "$".into(),
            message: "expected an object".into(),
        });
    }
    migrate::migrate_with(&mut value, migrate::STEPS, migrate::current_version())?;
    serde_path_to_error::deserialize(value).map_err(|e| FormatError::Malformed {
        path: e.path().to_string(),
        message: e.inner().to_string(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::fixtures::sample_document;
    use mz_model::ProjectKind;
    use proptest::prelude::*;

    #[test]
    fn round_trip_is_identity_and_byte_stable() {
        let doc = sample_document();
        let bytes = encode(&doc);
        let back = decode(&bytes).unwrap();
        assert_eq!(back, doc);
        assert_eq!(encode(&back), bytes, "re-encoding must be byte-identical");
    }

    #[test]
    fn errors_point_at_the_problem() {
        let doc = sample_document();
        let mut v: Value = serde_json::from_slice(&encode(&doc)).unwrap();
        v["root"]["elements"][1]["span"]["start"] = Value::from("soon");
        match decode(&serde_json::to_vec(&v).unwrap()) {
            Err(FormatError::Malformed { path, .. }) => {
                assert_eq!(path, "root.elements[1].span.start")
            }
            other => panic!("unexpected {other:?}"),
        }
        assert!(matches!(
            decode(b"[1,2]"),
            Err(FormatError::Malformed { .. })
        ));
        assert!(matches!(
            decode(b"{\"header\":{\"format\":99}}"),
            Err(FormatError::TooNew { .. })
        ));
    }

    #[test]
    fn kind_defaults_to_project_and_other_kinds_round_trip() {
        let doc = sample_document();
        let bytes = encode(&doc);
        let v: Value = serde_json::from_slice(&bytes).unwrap();
        assert!(
            v["header"].get("kind").is_none(),
            "projects keep the old bytes"
        );
        assert_eq!(decode(&bytes).unwrap().header.kind, ProjectKind::Project);

        let mut el = doc;
        el.header.kind = ProjectKind::Element;
        let back = decode(&encode(&el)).unwrap();
        assert_eq!(back.header.kind, ProjectKind::Element);

        el.header.kind = ProjectKind::Template;
        let bytes = encode(&el);
        let v: Value = serde_json::from_slice(&bytes).unwrap();
        assert_eq!(v["header"]["kind"], "template");
        assert_eq!(decode(&bytes).unwrap().header.kind, ProjectKind::Template);
    }

    #[test]
    fn rejects_invalid_frame_rate() {
        let mut v: Value = serde_json::from_slice(&encode(&sample_document())).unwrap();
        v["root"]["frame_rate"]["num"] = Value::from(0);
        assert!(matches!(
            decode(&serde_json::to_vec(&v).unwrap()),
            Err(FormatError::Malformed { .. })
        ));
    }

    proptest! {
        #![proptest_config(ProptestConfig::with_cases(400))]
        #[test]
        fn mutated_bytes_never_panic(edits in prop::collection::vec((any::<prop::sample::Index>(), any::<u8>()), 1..8), cut in any::<prop::sample::Index>()) {
            let mut bytes = encode(&sample_document());
            for (i, b) in edits {
                let at = i.index(bytes.len());
                bytes[at] = b;
            }
            let _ = decode(&bytes);
            let n = cut.index(bytes.len());
            let _ = decode(&bytes[..n]);
        }
    }
}
