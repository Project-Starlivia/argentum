// A plain value: what it is read as, and whether a string can be written as
// one.

///|
/// The values that are written as a word. A value is never changed, so
/// each of these is made once, and every `true` that is read is the same one.
let true_value : Value = Raw(Boolean(true))

///|
let false_value : Value = Raw(Boolean(false))

///|
let null_value : Value = Raw(Null)

///|
/// What a plain value is read as, by its whole text: `true` and `false` are
/// booleans, `null` is null, a text in the form of a number is a number, and
/// anything else is a string.
fn read_plain(text : StringView) -> Value {
  match text {
    "true" => true_value
    "false" => false_value
    "null" => null_value
    _ =>
      match Number::parse(text) {
        Some(number) => Raw(Number(number))
        None => Raw(String(text.to_owned()))
      }
  }
}

///|
/// Whether a string, written plain, would be read as something that is not a
/// string.
fn is_typed(s : String) -> Bool {
  !(read_plain(s) is Raw(String(_)))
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
  // Alone, `[` and `{` open brackets over lines.
  if n == 1 && first is ('[' | '{') {
    return false
  }
  for i in 0..<n {
    // A tab is allowed in the middle, but quoted it is visible as `\t`.
    if is_unwritable(s.at(i)) {
      return false
    }
  }
  !is_typed(s)
}
