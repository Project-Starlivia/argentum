// A plain value: what it is read as, and whether a string can be written as
// one.

///|
/// What a plain value is read as, by its whole text: `true` and `false` are
/// booleans, `null` is null, a text in the form of a number is a number, and
/// anything else is a string.
fn read_plain(text : String) -> RawValue {
  match text {
    "true" => Boolean(true)
    "false" => Boolean(false)
    "null" => Null
    _ =>
      match Number::parse(text) {
        Some(number) => Number(number)
        None => String(text)
      }
  }
}

///|
/// Whether a string, written plain, would be read as something that is not a
/// string.
fn is_typed(s : String) -> Bool {
  !(read_plain(s) is String(_))
}

///|
/// Whether a one-line string reads back as itself without quotes, as the
/// value of a line.
fn is_plain(s : String) -> Bool {
  let n = s.length()
  if n == 0 || s.at(0) == ' ' || s.at(n - 1) == ' ' {
    return false
  }
  let (first, last) = (s.at(0), s.at(n - 1))
  if (first == '"' && last == '"') ||
    (first == '[' && last == ']') ||
    (first == '{' && last == '}') {
    return false
  }
  for i in 0..<n {
    // A tab is allowed in the middle, but quoted it is visible as `\t`.
    if is_control(s.at(i)) {
      return false
    }
  }
  !is_typed(s)
}

///|
/// Whether a string reads back as itself without quotes inside `[…]` or
/// `{…}`.
fn is_plain_inline_value(s : String) -> Bool {
  is_plain(s) && s.at(0) != '"' && !has_bracket_or_comma(s)
}
