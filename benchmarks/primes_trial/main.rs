// Count primes up to N by trial division. BENCH_SIZE comes from the generated bench_size.rs.
include!(concat!(env!("OUT_DIR"), "/bench_size.rs"));

fn is_prime(n: i32) -> bool {
    if n < 2 {
        return false;
    }
    if n % 2 == 0 {
        return n == 2;
    }
    let mut d = 3;
    while d * d <= n {
        if n % d == 0 {
            return false;
        }
        d += 2;
    }
    true
}

fn main() {
    let mut count = 0;
    let mut last = 0;
    for n in 2..=BENCH_SIZE {
        if is_prime(n) {
            count += 1;
            last = n;
        }
    }
    println!("{} {}", count, last);
}
