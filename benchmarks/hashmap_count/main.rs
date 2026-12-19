// Count occurrences of N pseudo-random keys, then look up N more.
// BENCH_SIZE comes from the generated bench_size.rs.
include!(concat!(env!("OUT_DIR"), "/bench_size.rs"));

use std::collections::HashMap;

struct Lcg {
    state: u32,
}

impl Lcg {
    fn next(&mut self) -> i32 {
        self.state = self.state.wrapping_mul(1103515245).wrapping_add(12345);
        ((self.state >> 16) & 32767) as i32
    }

    fn next30(&mut self) -> i32 {
        let high = self.next();
        (high << 15) | self.next()
    }
}

fn main() {
    let n = BENCH_SIZE;
    let key_space = n / 8 + 1;
    let mut counts: HashMap<i32, i32> = HashMap::new();
    let mut rng = Lcg { state: 42 };

    for _ in 0..n {
        *counts.entry(rng.next30() % key_space).or_insert(0) += 1;
    }

    let mut found = 0;
    for _ in 0..n {
        found += counts.get(&(rng.next30() % (key_space * 2))).copied().unwrap_or(0);
    }

    println!("{} {}", counts.len(), found);
}
