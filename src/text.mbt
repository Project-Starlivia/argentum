// A line is a view of the text, without its line break. Nothing is copied.
// Places in a line are counted in UTF-16 code units, the units of a string.
// Everything the format gives a meaning to is one unit.

///|
/// Splits the text into lines. A line break is LF or CRLF; a CR that is not
/// followed by LF stays in its line. A leading U+FEFF is dropped.
fn split_lines(text : String) -> Array[StringView] {
  let lines : Array[StringView] = []
  let length = text.length()
  // The text begins after a U+FEFF, if there is one.
  let first = if length > 0 && text.at(0) == '\u{FEFF}' { 1 } else { 0 }
  // Where the line that is being looked at begins.
  let mut line_start = first
  for i in first..<length {
    if text.at(i) == '\n' {
      let after_cr = i > line_start && text.at(i - 1) == '\r'
      let line_end = if after_cr { i - 1 } else { i }
      lines.push(part(text, line_start, line_end))
      line_start = i + 1
    }
  }
  // The last line: what is left after the last LF.
  lines.push(part(text, line_start, length))
  lines
}

///|
/// `text[start:end]`, without copying it.
///
/// `unsafe_view` only skips a check: the checked one refuses a part that
/// starts with the second half of a surrogate pair. Such a line has to be
/// read, so that it is reported as an error. `start` and `end` are inside
/// the text.
fn part(text : String, start : Int32, end : Int32) -> StringView {
  text.unsafe_view(start~, end~)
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
