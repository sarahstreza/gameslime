fn main() {
    for (name, case) in slime_hashes::CASES {
        println!("{:016x} {name}", case());
    }
}
