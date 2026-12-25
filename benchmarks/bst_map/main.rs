// Ordered map: N upserts, N/2 removals, N lookups of pseudo-random keys.
// BENCH_SIZE comes from the generated bench_size.rs.
include!(concat!(env!("OUT_DIR"), "/bench_size.rs"));

use std::collections::BTreeMap;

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
    let mut tree: BTreeMap<i32, i32> = BTreeMap::new();

    let mut rng = Lcg { state: 42 };
    for i in 0..n {
        tree.insert(rng.next30(), i % 1000);
    }

    // Replay the first half of the keys and remove them.
    let mut rng = Lcg { state: 42 };
    for _ in 0..n / 2 {
        tree.remove(&rng.next30());
    }

    // Replay every key and sum what is still present.
    let mut sum = 0;
    let mut rng = Lcg { state: 42 };
    for _ in 0..n {
        sum += tree.get(&rng.next30()).copied().unwrap_or(0);
    }

    println!("{} {}", tree.len(), sum);
}
