// A value: how it is written, on a line or inside brackets.

///|
/// How a value on one line is written, and where it is.
priv enum ValueForm {
  /// `"…"`: the index of the closing `"`.
  Quoted(Int32)
  /// `[…]` or `{…}`
  Inline
  /// Anything else: where it ends, and the index after it. Inside brackets
  /// the two differ by the whitespace before the `,` or the closing bracket.
  Plain(to~ : Int32, after~ : Int32)
}

///|
/// How the value of a line is written. All of them go to the end of the
/// line, but the first.
priv enum LineValueForm {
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
/// Says how the value of a line, `s[start:end]`, is written. It is told by
/// its first and its last character together: a value that only starts
/// like a quoted or a bracketed one is plain. It is not empty.
fn line_value_form(s : StringView, start : Int32, end : Int32) -> LineValueForm {
  match (s[start], s[end - 1]) {
    ('"', _) if end - start == 1 => MultilineOpen
    ('"', '"') => Quoted
    ('[', ']') | ('{', '}') => Inline
    _ => Plain
  }
}
