// The inside of quotes, and its escapes.

///|
/// Reads the inside of quotes. `closing` says a `"` follows `s[end - 1]`.
fn unescape(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
  closing : Bool,
) -> String raise ParseError {
  let out = StringBuilder()
  let mut i = start
  while i < end {
    let c = s[i]
    i += 1
    if c == '"' {
      raise fail(
        BareQuote,
        line,
        i - 1,
        i,
        "`\"` inside quotes",
        help="write `\\\"`",
      )
    }
    if c != '\\' {
      write_unit(out, c)
      continue
    }
    let slash = i - 1
    if i == end {
      if closing {
        raise fail(
          UnclosedQuote,
          line,
          slash,
          end + 1,
          "the closing `\"` is escaped",
          help="write `\\\\` for a `\\` at the end",
        )
      }
      raise fail(
        BadEscape,
        line,
        slash,
        end,
        "nothing after `\\`",
        help="write `\\\\` for a `\\`",
      )
    }
    let e = s[i]
    i += 1
    match e {
      '\\' => out.write_char('\\')
      '"' => out.write_char('"')
      'n' => out.write_char('\n')
      't' => out.write_char('\t')
      'u' =>
        match read_braced_code(s, i, end) {
          Ok((char, after)) => {
            out.write_char(char)
            i = after
          }
          Err(after) =>
            raise fail(
              BadEscape,
              line,
              slash,
              after,
              "not a `\\u{…}` escape",
              help="write 1 to 6 hex digits of a Unicode scalar value, as in `\\u{1F600}`",
            )
        }
      _ => {
        // The whole character after the `\\`, which may be two units.
        let after = if e.is_leading_surrogate() && i < end { i + 1 } else { i }
        raise fail(
          BadEscape,
          line,
          slash,
          after,
          "unknown escape `\{substring(s, slash, after)}`",
          help="the escapes are `\\\\`, `\\\"`, `\\n`, `\\t`, and `\\u{…}`",
        )
      }
    }
  }
  out.to_string()
}

///|
/// Reads the `{…}` of a `\u{…}` escape, which starts at `s[at]`: 1 to 6 hex
/// digits of a Unicode scalar value. Returns the character and the index
/// after the `}`. If it is not that, returns how far the escape was written,
/// to point at it.
fn read_braced_code(
  s : StringView,
  at : Int32,
  end : Int32,
) -> Result[(Char, Int32), Int32] {
  guard at < end && s[at] == '{' else { return Err(at) }
  let mut code = 0
  let mut digits = 0
  let mut i = at + 1
  // One digit more than is allowed, to tell 7 digits from 6.
  while i < end && digits < 7 && hex_value(s[i]) >= 0 {
    code = code * 16 + hex_value(s[i])
    digits += 1
    i += 1
  }
  guard i < end && s[i] == '}' else { return Err(i) }
  if digits >= 1 && digits <= 6 && code.to_char() is Some(char) {
    Ok((char, i + 1))
  } else {
    Err(i + 1)
  }
}

///|
/// The value of a hex digit, or -1.
fn hex_value(c : UInt16) -> Int32 {
  if c >= '0' && c <= '9' {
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
/// Upper-case hex, at least `width` digits.
fn hex(value : Int32, width : Int32) -> String {
  value.to_string(radix=16).to_upper().pad_start(width, '0')
}
