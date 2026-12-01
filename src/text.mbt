// A line is a view of the text, without its line break. Nothing is copied.
// Places in a line are counted in UTF-16 code units, the units of a string.
// Everything the format gives a meaning to is one unit.

///|
/// Splits the text into lines. A line break is LF or CRLF; a CR that is not
/// followed by LF stays in its line. A leading U+FEFF is dropped.
fn split_lines(text : String) -> Array[StringView] {
  // `unsafe_view` only skips a check: it would refuse a line that starts
  // with the second half of a surrogate pair. Such a line has to be read, so
  // that it is reported as an error. `start` and `end` are inside the text.
  let lines : Array[StringView] = []
  let n = text.length()
  let mut start = if n > 0 && text.at(0) == '\u{FEFF}' { 1 } else { 0 }
  for i in start..<n {
    if text.at(i) == '\n' {
      let end = if i > start && text.at(i - 1) == '\r' { i - 1 } else { i }
      lines.push(text.unsafe_view(start~, end~))
      start = i + 1
    }
  }
  lines.push(text.unsafe_view(start~, end=n))
  lines
}

///|
/// `s[start:end]` as a string of its own.
fn substring(s : StringView, start : Int32, end : Int32) -> String {
  let out = StringBuilder()
  for i in start..<end {
    write_unit(out, s[i])
  }
  out.to_string()
}

///|
/// Writes one unit. The two halves of a surrogate pair, written one after the
/// other, are the character again.
fn write_unit(out : StringBuilder, c : UInt16) -> Unit {
  out.write_char(c.to_int().unsafe_to_char())
}
