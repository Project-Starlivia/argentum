// Whitespace: space and tab.

///|
fn is_whitespace(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
/// The index of the first unit at or after `from` that is not whitespace, or
/// `end`.
fn skip_whitespace(s : StringView, from : Int32, end : Int32) -> Int32 {
  let mut i = from
  while i < end && is_whitespace(s[i]) {
    i += 1
  }
  i
}
