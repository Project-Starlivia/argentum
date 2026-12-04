// The value of a line: how it is written.

///|
/// How a value is written, told by its first and its last character.
priv enum ValueForm {
  /// Only `"`: the lines that follow are the value.
  MultilineOpen
  /// `"…"`
  Quoted
  /// `[…]` or `{…}`
  Inline
  /// Anything else.
  Plain
}

///|
/// Says how the value `s[start:end]` is written. It is not empty.
fn value_form(s : StringView, start : Int32, end : Int32) -> ValueForm {
  match (s[start], s[end - 1]) {
    ('"', _) if end - start == 1 => MultilineOpen
    ('"', '"') => Quoted
    ('[', ']') | ('{', '}') => Inline
    _ => Plain
  }
}
