//! Only a few files may use floating point. `float.rs` explains why the results are the same on every
//! platform. Clippy rejects the arithmetic elsewhere; this also rejects the types.

const ALLOWED: [&str; 3] = ["float.rs", "geometry.rs", "raster.rs"];

#[test]
fn floating_point_types_stay_in_their_files() {
    let source = concat!(env!("CARGO_MANIFEST_DIR"), "/src");
    let mut files = 0;
    for entry in std::fs::read_dir(source).unwrap() {
        let path = entry.unwrap().path();
        assert!(path.is_file(), "teach this test about folders: {}", path.display());
        if ALLOWED.iter().any(|name| path.ends_with(name)) {
            continue;
        }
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
