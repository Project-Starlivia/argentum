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

///|
fn is_whitespace(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn is_digit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
/// The index of the first unit at or after `from` that is not whitespace, or
/// `end`.
fn skip_whitespace(s : StringView, from : Int32, end : Int32) -> Int32 {
  let mut i = from
  while i < end && is_whitespace(s[i]) {
    i += 1
  }
  i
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
/// Whether a unit cannot be written directly: a control character. A tab can
/// be written in a line, but not everywhere, so it is asked about apart.
fn is_control(c : UInt16) -> Bool {
  c < ' ' || c == '\u{7F}'
}

///|
/// Fails on a character that cannot be written directly: a control character,
/// or half of a surrogate pair, which is not a character.
fn check_chars(s : StringView, line : Int32) -> Unit raise ParseError {
  let n = s.length()
  let mut i = 0
  while i < n {
    let c = s[i]
    if is_control(c) && c != '\t' {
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

///|
/// Whether a string has half of a surrogate pair, which no text can hold.
fn has_half_pair(s : String) -> Bool {
  let n = s.length()
  let mut i = 0
  while i < n {
    let c = s.at(i)
    if c.is_leading_surrogate() &&
      i + 1 < n &&
      s.at(i + 1).is_trailing_surrogate() {
      i += 2
      continue
    }
    if c.is_surrogate() {
      return true
    }
    i += 1
  }
  false
}

///|
/// Upper-case hex, at least `width` digits.
fn hex(value : Int32, width : Int32) -> String {
  value.to_string(radix=16).to_upper().pad_start(width, '0')
}

///|
/// The value of a hex digit, or -1.
fn hex_value(c : UInt16) -> Int32 {
  if is_digit(c) {
    c.to_int() - '0'
  } else if c >= 'a' && c <= 'f' {
    c.to_int() - 'a' + 10
  } else if c >= 'A' && c <= 'F' {
    c.to_int() - 'A' + 10
  } else {
    -1
  }
}

///|
/// Whether a code point is a character: up to U+10FFFF, and not half of a
/// surrogate pair.
fn is_scalar_value(code : Int32) -> Bool {
  code <= 0x10FFFF && !code.is_surrogate()
}
