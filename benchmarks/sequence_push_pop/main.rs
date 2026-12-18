// Growable vector as a stack: N pseudo-random pushes/pops, then an indexed pass.
// BENCH_SIZE comes from the generated bench_size.rs.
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

fn main() {
    let mut stack: Vec<i32> = Vec::new();
    let mut popped = 0;
    let mut rng = Lcg { state: 42 };
    for _ in 0..BENCH_SIZE {
        let value = rng.next();
        if value % 4 != 0 || stack.is_empty() {
            stack.push(value);
        } else if let Some(top) = stack.pop() {
            popped ^= top;
        }
    }

    let mut hash: i32 = 0;
    for k in 0..stack.len() {
        hash = hash.wrapping_mul(31).wrapping_add(stack[k]);
    }
    println!("{} {} {}", stack.len(), popped, hash);
}
