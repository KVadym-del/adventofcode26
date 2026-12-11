#[path = "src/lib.rs"]
mod day10;

fn main() {
    println!("cargo::rerun-if-changed=input.txt");
    println!("cargo::rerun-if-changed=src/lib.rs");
    let input = std::fs::read_to_string("input.txt").expect("cannot read input.txt");
    let (part1, part2) = (day10::part1(&input), day10::part2(&input));
    let out = std::path::Path::new(&std::env::var("OUT_DIR").unwrap()).join("answers.rs");
    std::fs::write(
        out,
        format!("const PART1: u64 = {part1};\nconst PART2: u64 = {part2};\n"),
    )
    .unwrap();
}
