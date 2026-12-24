fn main() -> std::io::Result<()> {
    for (path, reference) in slime_docgen::PAGES {
        let path = format!("{}/../../{path}", env!("CARGO_MANIFEST_DIR"));
        let page = std::fs::read_to_string(&path)?;
        std::fs::write(path, slime_docgen::update(&page, &reference()))?;
    }
    Ok(())
}
