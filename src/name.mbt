// The characters of a name.

///|
fn is_lower(c : UInt16) -> Bool {
  c >= 'a' && c <= 'z'
}

///|
fn is_digit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
/// Where the name that starts at `s[from]` ends: a lowercase letter, then
/// lowercase letters, digits, or `-`. `from` itself if no name starts there.
fn name_end(s : StringView, from : Int32, end : Int32) -> Int32 {
  guard from < end && is_lower(s[from]) else { return from }
  let mut i = from + 1
  while i < end && (is_lower(s[i]) || is_digit(s[i]) || s[i] == '-') {
    i += 1
  }
  i
}
