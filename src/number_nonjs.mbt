// Reading a text as a `Double`, with the core library.

///|
/// The `Double` nearest to a text that has the form of a number. An
/// infinity when the number is too large for a `Double`.
fn read_double(text : StringView) -> Double {
  try @string.parse_double(text) catch {
    _ => @double.infinity
  } noraise {
    value => value
  }
}
