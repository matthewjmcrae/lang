// Naive recursive Fibonacci. BENCH_SIZE comes from the generated bench_size.rs.
include!(concat!(env!("OUT_DIR"), "/bench_size.rs"));

fn fib(n: i32) -> i32 {
    if n < 2 {
        return n;
    }
    fib(n - 1) + fib(n - 2)
}

fn main() {
    println!("{}", fib(BENCH_SIZE));
}
