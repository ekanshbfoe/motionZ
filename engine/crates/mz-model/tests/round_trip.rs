use mz_model::fixtures as support;
use mz_model::*;

#[test]
fn json_round_trip_preserves_every_content_kind() {
    let doc = support::sample_document();
    let json = serde_json::to_string_pretty(&doc).unwrap();
    let back: Document = serde_json::from_str(&json).unwrap();
    assert_eq!(back, doc);
    for kind in [
        "shape",
        "text",
        "media",
        "audio",
        "drawing",
        "group",
        "adjustment",
        "camera",
        "null",
    ] {
        assert!(
            json.contains(&format!("\"kind\": \"{kind}\"")),
            "missing {kind}"
        );
    }
}

#[test]
fn deep_find_and_media_references() {
    let doc = support::sample_document();
    let (path, dot) = doc.root.find_deep(Id::from_u128(200)).unwrap();
    assert_eq!(dot.name, "Dot");
    assert_eq!(path, vec![Id::from_u128(103)]);
    let refs = doc.referenced_media();
    assert_eq!(
        refs.into_iter().collect::<Vec<_>>(),
        vec![Id::from_u128(10)]
    );
    let mut count = 0;
    doc.root.walk(&mut |_, _| count += 1);
    assert_eq!(count, 11);
}
