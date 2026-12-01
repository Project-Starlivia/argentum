// Tests on the units of a line.

///|
fn is_whitespace(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn is_lower(c : UInt16) -> Bool {
  c >= 'a' && c <= 'z'
}

///|
fn is_digit(c : UInt16) -> Bool {
  c >= '0' && c <= '9'
}

///|
/// The first half of a surrogate pair.
fn is_high_surrogate(c : UInt16) -> Bool {
  c >= 0xD800 && c <= 0xDBFF
}

///|
/// The second half of a surrogate pair.
fn is_low_surrogate(c : UInt16) -> Bool {
  c >= 0xDC00 && c <= 0xDFFF
}

///|
/// Whether a code point is a character: up to U+10FFFF, and not half of a
/// surrogate pair.
fn is_scalar_value(code : Int32) -> Bool {
  code <= 0x10FFFF && !(code >= 0xD800 && code <= 0xDFFF)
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
/// Where the name that starts at `s[from]` ends: a lowercase letter, then
/// lowercase letters, digits, or `-`. `from` itself if no name starts there.
fn name_end(s : StringView, from : Int32, end : Int32) -> Int32 {
  guard from < end && is_lower(s[from]) else { return from }
  let mut i = from + 1
  while i < end && (is_lower(s[i]) || is_digit(s[i]) || s[i] == '-') {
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
    if is_high_surrogate(c) && i + 1 < n && is_low_surrogate(s[i + 1]) {
      i += 2
      continue
    }
    if is_high_surrogate(c) || is_low_surrogate(c) {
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
  let digits = "0123456789ABCDEF"
  let out = StringBuilder()
  let mut shift = 20
  while shift >= 0 {
    let digit = (value >> shift) & 0xF
    if digit != 0 || !out.is_empty() || shift < width * 4 {
      write_unit(out, digits.at(digit))
    }
    shift -= 4
  }
  out.to_string()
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
