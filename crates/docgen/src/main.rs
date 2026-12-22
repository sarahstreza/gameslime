fn main() -> std::io::Result<()> {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../../docs/ISA.md");
    let page = std::fs::read_to_string(path)?;
    std::fs::write(path, slime_docgen::update(&page))
}
