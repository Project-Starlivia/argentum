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
/// Where the content of a line ends: trailing whitespace is ignored.
fn content_end(s : StringView) -> Int32 {
  let mut end = s.length()
  while end > 0 && is_whitespace(s[end - 1]) {
    end -= 1
  }
  end
}

///|
/// How many tabs `s[:end]` starts with: how deep the line is.
fn leading_tabs(s : StringView, end : Int32) -> Int32 {
  let mut depth = 0
  while depth < end && s[depth] == '\t' {
    depth += 1
  }
  depth
}

///|
/// Fails on a character that cannot be written directly: a control character,
/// or half of a surrogate pair, which is not a character.
fn check_chars(s : StringView, line : Int32) -> Unit raise ParseError {
  let n = s.length()
  let mut i = 0
  while i < n {
    let c = s[i]
    if (c < ' ' && c != '\t') || c == '\u{7F}' {
      raise fail(
        BadChar,
        line,
        i,
        i + 1,
        "control character U+\{hex(c.to_int(), 4)}",
        help="write it as `\\u{\{hex(c.to_int(), 1)}}` inside quotes",
      )
    }
    if c.is_leading_surrogate() && i + 1 < n && s[i + 1].is_trailing_surrogate() {
      i += 2
      continue
    }
    if c.is_surrogate() {
      raise fail(
        BadChar,
        line,
        i,
        i + 1,
        "half of a surrogate pair, U+\{hex(c.to_int(), 4)}",
      )
    }
    i += 1
  }
}
