// Build lines from pseudo-randomly chosen words; hash each line's bytes when it
// passes 60 bytes. BENCH_SIZE comes from the generated bench_size.rs.
include!(concat!(env!("OUT_DIR"), "/bench_size.rs"));

struct Lcg {
    state: u32,
}

impl Lcg {
    fn next(&mut self) -> i32 {
        self.state = self.state.wrapping_mul(1103515245).wrapping_add(12345);
        ((self.state >> 16) & 32767) as i32
    }
}

fn hash_bytes(mut hash: i32, line: &str) -> i32 {
    for &b in line.as_bytes() {
        hash = hash.wrapping_mul(31).wrapping_add(b as i32);
    }
    hash
}

fn main() {
    const WORDS: [&str; 16] = [
        "alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf", "hotel", "india",
        "juliett", "kilo", "lima", "mike", "november", "oscar", "papa",
    ];
    let mut line = String::new();
    let mut lines = 0;
    let mut hash: i32 = 0;
    let mut rng = Lcg { state: 42 };
    for _ in 0..BENCH_SIZE {
        line.push_str(WORDS[(rng.next() & 15) as usize]);
        if line.len() > 60 {
            hash = hash_bytes(hash, &line);
            lines += 1;
            line.clear();
        }
    }
    hash = hash_bytes(hash, &line);
    println!("{} {}", lines, hash);
}
