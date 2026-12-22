//! The core must not use floating point: its results can differ between platforms.
//! Clippy rejects the arithmetic; this also rejects the types.

#[test]
fn the_core_has_no_floating_point_types() {
    let source = concat!(env!("CARGO_MANIFEST_DIR"), "/src");
    let mut files = 0;
    for entry in std::fs::read_dir(source).unwrap() {
        let path = entry.unwrap().path();
        assert!(path.is_file(), "teach this test about folders: {}", path.display());
        let text = std::fs::read_to_string(&path).unwrap();
        for (number, line) in text.lines().enumerate() {
            let words = line.split(|c: char| !c.is_alphanumeric() && c != '_');
            let found = words.into_iter().any(|word| word.ends_with("f32") || word.ends_with("f64"));
            assert!(!found, "{}:{}: {line}", path.display(), number + 1);
        }
        files += 1;
    }
    assert!(files > 5);
}
