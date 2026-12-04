// What a character is, and small steps over the characters of a line.

///|
fn is_whitespace(c : UInt16) -> Bool {
  c is (' ' | '\t')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
/// Whether a unit cannot be written directly: a control character, a
/// U+FEFF, or one of the two code points that are not characters. A tab can
/// be written in a line, but not everywhere, so it is asked about apart.
/// A U+FEFF at the very start of a text is dropped before this is asked.
fn is_unwritable(c : UInt16) -> Bool {
  c.to_int() is (0x00..<=0x1F | 0x7F..<=0x9F | 0xFEFF | 0xFFFE | 0xFFFF)
}

///|
/// Whether a code point is a character: up to U+10FFFF, and not half of a
/// surrogate pair.
fn is_scalar_value(code : Int32) -> Bool {
  code <= 0x10FFFF && !code.is_surrogate()
}

///|
/// Upper-case hex, at least `width` digits.
fn hex(value : Int32, width : Int32) -> String {
  value.to_string(radix=16).to_upper().pad_start(width, '0')
}

///|
/// The value of a hex digit, or -1.
fn hex_value(c : UInt16) -> Int32 {
  match c {
    '0'..<='9' => c.to_int() - '0'
    'a'..<='f' => c.to_int() - 'a' + 10
    'A'..<='F' => c.to_int() - 'A' + 10
    _ => -1
  }
}

///|
/// The index of the first unit at or after `from` that is not whitespace, or
/// `end`.
fn skip_whitespace(s : StringView, from : Int32, end : Int32) -> Int32 {
  for i = from {
    if i >= end {
      break i
    }
    match s[i] {
      ' ' | '\t' => continue i + 1
      _ => break i
    }
  }
}

///|
/// Where `s[from:to]` ends without the whitespace at its end: the index
/// after its last unit that is not whitespace, or `from`.
fn trim_end_at(s : StringView, from : Int32, to : Int32) -> Int32 {
  for i = to {
    if i <= from {
      break i
    }
    match s[i - 1] {
      ' ' | '\t' => continue i - 1
      _ => break i
    }
  }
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
/// Whether a string has half of a surrogate pair, which no text can hold.
fn has_half_pair(s : String) -> Bool {
  let n = s.length()
  for i = 0 {
    if i >= n {
      break false
    }
    let c = s.at(i)
    if c.is_leading_surrogate() &&
      i + 1 < n &&
      s.at(i + 1).is_trailing_surrogate() {
      continue i + 2
    }
    if c.is_surrogate() {
      break true
    }
    continue i + 1
  }
}
