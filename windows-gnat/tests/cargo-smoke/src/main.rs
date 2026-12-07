fn main() {
    let words = util::count_words("the quick brown fox jumps over the lazy dog the end");
    println!("built for {} by cargo + rustc", env!("SMOKE_TARGET"));
    println!("'the' appears {} times", words["the"]);
    assert_eq!(words["the"], 3);
    println!("cargo smoke test: ALL OK");
}
