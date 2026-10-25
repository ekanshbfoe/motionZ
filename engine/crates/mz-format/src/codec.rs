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
    // Older builds saved NaN and infinity as `null`. A number that reads as null becomes 0 so
    // the project still opens; validation then repairs what that leaves out of range.
    for _ in 0..MAX_NULL_REPAIRS {
        let e = match deserialize(&value) {
            Ok(doc) => return Ok(doc),
            Err(e) => e,
        };
        if !is_null_number(&e) || !repair_null(&mut value, e.path()) {
            return Err(FormatError::Malformed {
                path: e.path().to_string(),
                message: e.inner().to_string(),
            });
        }
    }
    Err(FormatError::Malformed {
        path: "$".into(),
        message: "too many missing numbers".into(),
    })
}

const MAX_NULL_REPAIRS: usize = 1_000;

type PathError = serde_path_to_error::Error<serde_json::Error>;

fn deserialize(value: &Value) -> Result<Document, PathError> {
    serde_path_to_error::deserialize(value.clone())
}

fn is_null_number(e: &PathError) -> bool {
    e.inner().to_string().starts_with("invalid type: null")
}

/// Turns one null under the error's path into 0, choosing one that 0 fits. Errors inside
/// tagged enums point at the enum, so the null can sit anywhere below it.
fn repair_null(value: &mut Value, path: &serde_path_to_error::Path) -> bool {
    let Some(base) = pointer(value, path) else {
        return false;
    };
    let mut nulls = Vec::new();
    collect_nulls(&base, value.pointer(&base), &mut nulls);
    for at in nulls {
        let mut trial = value.clone();
        if let Some(v) = trial.pointer_mut(&at) {
            *v = Value::from(0);
        }
        let fits = match deserialize(&trial) {
            Ok(_) => true,
            Err(e) => is_null_number(&e),
        };
        if fits {
            *value = trial;
            return true;
        }
    }
    false
}

/// The JSON pointer a deserialisation path names, as far as the value lets it be followed.
fn pointer(value: &Value, path: &serde_path_to_error::Path) -> Option<String> {
    use serde_path_to_error::Segment;
    let mut v = value;
    let mut at = String::new();
    for seg in path.iter() {
        let key = match seg {
            Segment::Seq { index } => index.to_string(),
            Segment::Map { key } => key.clone(),
            // Externally tagged variants nest under their name; internally tagged ones don't.
            Segment::Enum { variant } if v.get(variant.as_str()).is_some() => variant.clone(),
            Segment::Enum { .. } => continue,
            Segment::Unknown => return None,
        };
        v = match v {
            Value::Array(a) => a.get(key.parse::<usize>().ok()?)?,
            Value::Object(o) => o.get(&key)?,
            _ => return None,
        };
        at.push('/');
        at.push_str(&key.replace('~', "~0").replace('/', "~1"));
    }
    Some(at)
}

fn collect_nulls(at: &str, v: Option<&Value>, out: &mut Vec<String>) {
    match v {
        Some(Value::Null) => out.push(at.to_owned()),
        Some(Value::Array(a)) => {
            for (i, x) in a.iter().enumerate() {
                collect_nulls(&format!("{at}/{i}"), Some(x), out);
            }
        }
        Some(Value::Object(o)) => {
            for (k, x) in o {
                let k = k.replace('~', "~0").replace('/', "~1");
                collect_nulls(&format!("{at}/{k}"), Some(x), out);
            }
        }
        _ => {}
    }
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
    fn numbers_saved_as_null_read_as_zero() {
        fn first_fraction(v: &mut Value) -> Option<&mut Value> {
            match v {
                Value::Number(n) if n.as_f64().is_some_and(|f| f.fract() != 0.0) => Some(v),
                Value::Array(a) => a.iter_mut().find_map(first_fraction),
                // Keyframed values are where a NaN could land; clip timing is set from JSON.
                Value::Object(o) => o
                    .iter_mut()
                    .filter(|(k, _)| k.as_str() != "timing")
                    .find_map(|(_, v)| first_fraction(v)),
                _ => None,
            }
        }
        let mut v: Value = serde_json::from_slice(&encode(&sample_document())).unwrap();
        let elements = &mut v["root"]["elements"];
        *first_fraction(elements).expect("a fractional number") = Value::Null;
        let bytes = serde_json::to_vec(&v).unwrap();
        let doc = decode(&bytes).expect("still opens");
        assert_eq!(
            doc.root.elements.len(),
            sample_document().root.elements.len()
        );
        // A null where an object belongs is still malformed.
        let mut v: Value = serde_json::from_slice(&encode(&sample_document())).unwrap();
        v["root"] = Value::Null;
        assert!(decode(&serde_json::to_vec(&v).unwrap()).is_err());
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
