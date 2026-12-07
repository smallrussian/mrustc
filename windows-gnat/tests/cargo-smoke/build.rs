fn main() {
    // Exercise build scripts: pass a value to the crate.
    let target = std::env::var("TARGET").unwrap();
    println!("cargo:rustc-env=SMOKE_TARGET={target}");
    println!("cargo:rerun-if-changed=build.rs");
}
