// Tests on the units of a line.

///|
fn is_whitespace(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
/// Whether a unit can be in a name without quotes: an ASCII letter, a digit,
/// or anything above ASCII.
fn is_name_unit(c : UInt16) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || is_digit(c) || c >= 0x80
}

///|
fn is_digit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
/// Whether a code point is a character: up to U+10FFFF, and not half of a
/// surrogate pair.
fn is_scalar_value(code : Int32) -> Bool {
  code <= 0x10FFFF && !code.is_surrogate()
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
/// Where the name without quotes that starts at `s[from]` ends. `from` itself
/// if no name starts there.
fn name_end(s : StringView, from : Int32, end : Int32) -> Int32 {
  let mut i = from
  while i < end && is_name_unit(s[i]) {
    i += 1
  }
  i
}

///|
/// The index of the `"` that closes the quotes opened at `s[from]`, if any.
/// A `\` takes the next character with it.
fn closing_quote(s : StringView, from : Int32, end : Int32) -> Int32? {
  let mut i = from + 1
  while i < end {
    match s[i] {
      '"' => return Some(i)
      '\\' => i += 2
      _ => i += 1
    }
  }
  None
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
