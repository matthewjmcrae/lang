// Sieve of Eratosthenes up to N. BENCH_SIZE comes from the generated bench_size.rs.
include!(concat!(env!("OUT_DIR"), "/bench_size.rs"));

fn main() {
    let n = BENCH_SIZE as usize;
    let mut composite = vec![false; n + 1];

    let mut p = 2;
    while p * p <= n {
        if !composite[p] {
            let mut m = p * p;
            while m <= n {
                composite[m] = true;
                m += p;
            }
        }
        p += 1;
    }

    let mut count = 0;
    let mut last = 0;
    for k in 2..=n {
        if !composite[k] {
            count += 1;
            last = k;
        }
    }
    println!("{} {}", count, last);
}
