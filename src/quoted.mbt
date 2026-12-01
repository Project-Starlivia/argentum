// The inside of quotes, and its escapes.

///|
/// Reads the inside of quotes. `closing` says a `"` follows `s[end - 1]`.
fn unescape(
  s : Array[Int32],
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
    if c == 0x22 {
      raise fail(
        BareQuote,
        line,
        i - 1,
        i,
        "`\"` inside quotes",
        help="write `\\\"`",
      )
    }
    if c != 0x5C {
      out.write_char(c.unsafe_to_char())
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
    if e == 0x5C || e == 0x22 {
      out.write_char(e.unsafe_to_char())
    } else if e == 0x6E {
      out.write_char('\n')
    } else if e == 0x74 {
      out.write_char('\t')
    } else if e == 0x75 {
      // \u{…} with 1 to 6 hex digits
      let mut code = 0
      let mut digits = 0
      let mut j = i + 1
      while j < end && digits < 7 && hex_value(s[j]) >= 0 {
        code = code * 16 + hex_value(s[j])
        digits += 1
        j += 1
      }
      let opened = i < end && s[i] == 0x7B
      let braces = opened && j < end && s[j] == 0x7D
      if !braces ||
        digits < 1 ||
        digits > 6 ||
        code > 0x10FFFF ||
        (code >= 0xD800 && code <= 0xDFFF) {
        // As much of the escape as was written.
        let upto = if braces { j + 1 } else if opened { j } else { i }
        raise fail(
          BadEscape,
          line,
          slash,
          upto,
          "not a `\\u{…}` escape",
          help="write 1 to 6 hex digits of a Unicode scalar value, as in `\\u{1F600}`",
        )
      }
      out.write_char(code.unsafe_to_char())
      i = j + 1
    } else {
      raise fail(
        BadEscape,
        line,
        slash,
        i,
        "unknown escape `\\\{e.unsafe_to_char()}`",
        help="the escapes are `\\\\`, `\\\"`, `\\n`, `\\t`, and `\\u{…}`",
      )
    }
  }
  out.to_string()
}

///|
fn hex_value(c : Int32) -> Int32 {
  if is_digit(c) {
    c - 0x30
  } else if c >= 0x61 && c <= 0x66 {
    c - 0x61 + 10
  } else if c >= 0x41 && c <= 0x46 {
    c - 0x41 + 10
  } else {
    -1
  }
}
