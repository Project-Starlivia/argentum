// Writing a value that is not objects on a line.

///|
/// Writes a line with a value that is a word: `true`, `null`, a number.
/// `head` is what comes before the value.
fn write_word(out : StringBuilder, head : String, word : String) -> Unit {
  out.write_string(head)
  out.write_string(word)
  out.write_char('\n')
}

///|
/// Writes a string as the value of a line: plain, quoted, or, when it has a
/// line break, as a multi-line value.
fn write_string_value(
  out : StringBuilder,
  text : String,
  depth : Int32,
  is_plain : (String) -> Bool,
) -> Unit raise WriteError {
  check_string(text)
  if !text.contains("\n") {
    if is_plain(text) {
      out.write_string(text)
    } else {
      write_quoted(out, text)
    }
    return
  }
  // Multi-line: a line of only `"`, the lines one tab deeper, a line of only `"`.
  out.write_string("\"\n")
  write_value_lines(out, text, () => indent(out, depth + 1))
  indent(out, depth + 1)
  out.write_char('"')
}

///|
/// Fails on a string that no text can hold: one with half of a surrogate pair.
fn check_string(text : String) -> Unit raise WriteError {
  if has_half_pair(text) {
    raise WriteError("a value has half of a surrogate pair")
  }
}
