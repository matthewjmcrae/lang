// Binary min-heap: push N pseudo-random integers, then pop them all.
// BENCH_SIZE comes from the generated bench_size.rs.
include!(concat!(env!("OUT_DIR"), "/bench_size.rs"));

use std::cmp::Reverse;
use std::collections::BinaryHeap;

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
    let mut heap = BinaryHeap::new();
    let mut rng = Lcg { state: 42 };
    for _ in 0..BENCH_SIZE {
        heap.push(Reverse(rng.next30()));
    }

    let mut hash: i32 = 0;
    let mut last = 0;
    while let Some(Reverse(value)) = heap.pop() {
        last = value;
        hash = hash.wrapping_mul(31).wrapping_add(value);
    }
    println!("{} {}", last, hash);
}
