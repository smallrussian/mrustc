// Smoke test for the GNAT-built Rust 1.90 std on x86_64-pc-windows-gnu.
use std::collections::HashMap;
use std::panic;
use std::sync::{Arc, Mutex};
use std::thread;

fn main() {
    println!("hello from mrustc + GNAT Pro 26.1");

    // Heap + hashing
    let mut m = HashMap::new();
    for i in 0..1000u32 { m.insert(i, i * i); }
    assert_eq!(m[&31], 961);

    // Threads + sync (win32 threads underneath)
    let total = Arc::new(Mutex::new(0u64));
    let hs: Vec<_> = (0..8).map(|t| { let total = total.clone(); thread::spawn(move || {
        for i in 0..1000u64 { *total.lock().unwrap() += i * t; } }) }).collect();
    for h in hs { h.join().unwrap(); }
    assert_eq!(*total.lock().unwrap(), 499500 * 28);

    // Unwinding (panic_unwind -> libgcc SEH unwinder)
    let r = panic::catch_unwind(|| { panic!("expected test panic"); });
    assert!(r.is_err());
    let r = thread::spawn(|| -> u32 { panic!("panic in thread") }).join();
    assert!(r.is_err());

    // Environment / filesystem
    let tmp = std::env::temp_dir().join("mrustc_gnat_smoke.txt");
    std::fs::write(&tmp, b"ok").unwrap();
    assert_eq!(std::fs::read(&tmp).unwrap(), b"ok");
    std::fs::remove_file(&tmp).unwrap();

    println!("smoke test: ALL OK");
}
