use std::collections::HashMap;

/// Counts each whitespace-separated word.
///
/// ```
/// let m = util::count_words("a b a");
/// assert_eq!(m["a"], 2);
/// assert_eq!(m["b"], 1);
/// ```
pub fn count_words(s: &str) -> HashMap<&str, usize> {
    let mut m = HashMap::new();
    for w in s.split_whitespace() {
        *m.entry(w).or_insert(0) += 1;
    }
    m
}

#[cfg(test)]
mod tests {
    #[test]
    fn counts() {
        assert_eq!(super::count_words("a b a")["a"], 2);
    }
    #[test]
    #[should_panic]
    fn missing_key_panics() {
        let _ = super::count_words("a")["zzz"];
    }
}
