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
  if !text.contains("\n") {
    if is_plain(text) {
      out.write_string(text)
    } else {
      write_quoted(out, text)
    }
    return
  }
  // Multi-line: a line of only `"`, the lines two spaces deeper, a line of only `"`.
  out.write_string("\"\n")
  write_value_lines(out, text, () => indent(out, depth + 1))
  indent(out, depth + 1)
  out.write_char('"')
}

///|
/// A number as it is written. Fails on a text that `Number::parse` would not
/// give: it is read back as something else, a string or a `Double`.
fn number_text(number : Number) -> String raise WriteError {
  if number is Text(text) {
    match Number::parse(text) {
      Some(Text(_)) => ()
      Some(Double(_)) =>
        raise WriteError(
          "a number text of a number that a Double holds: \{text}",
        )
      None => raise WriteError("a number text that is not a number: \{text}")
    }
  }
  number.to_string()
}
