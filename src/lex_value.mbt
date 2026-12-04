// The value of a line: how it is written.

///|
/// How the value of a line is written. All of them go to the end of the
/// line, but the first.
priv enum LineValueForm {
  /// Only `"`: the lines that follow are the value.
  MultilineOpen
  /// Only `[` or only `{`: the lines that follow are in the brackets.
  BracketsOpen
  /// `"…"`
  Quoted
  /// `[…]` or `{…}`
  Inline
  /// Anything else.
  Plain
}

///|
/// Says how the value of a line, `s[start:end]`, is written. It is told by
/// its first and its last character together: a value that only starts
/// like a quoted or a bracketed one is plain. It is not empty.
fn line_value_form(s : StringView, start : Int32, end : Int32) -> LineValueForm {
  match (s.unsafe_get(start), s.unsafe_get(end - 1)) {
    ('"', _) if end - start == 1 => MultilineOpen
    ('[' | '{', _) if end - start == 1 => BracketsOpen
    ('"', '"') => Quoted
    ('[', ']') | ('{', '}') => Inline
    _ => Plain
  }
}
