// Hoare-partition quicksort of N pseudo-random integers.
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

fn partition(a: &mut [i32], lo: isize, hi: isize) -> isize {
    let pivot = a[(lo + (hi - lo) / 2) as usize];
    let mut i = lo - 1;
    let mut j = hi + 1;
    loop {
        i += 1;
        while a[i as usize] < pivot {
            i += 1;
        }
        j -= 1;
        while a[j as usize] > pivot {
            j -= 1;
        }
        if i >= j {
            return j;
        }
        a.swap(i as usize, j as usize);
    }
}

fn quicksort(a: &mut [i32], lo: isize, hi: isize) {
    if lo < hi {
        let p = partition(a, lo, hi);
        quicksort(a, lo, p);
        quicksort(a, p + 1, hi);
    }
}

fn main() {
    let n = BENCH_SIZE as usize;
    let mut rng = Lcg { state: 42 };
    let mut a = Vec::with_capacity(n);
    for _ in 0..n {
        let high = rng.next();
        a.push((high << 15) | rng.next());
    }

    let hi = a.len() as isize - 1;
    quicksort(&mut a, 0, hi);

    let mut hash: i32 = 0;
    for &x in &a {
        hash = hash.wrapping_mul(31).wrapping_add(x);
    }
    println!("{} {} {}", a[0], a[n - 1], hash);
}
