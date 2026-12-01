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
    if e == '\\' || e == '"' {
      write_unit(out, e)
    } else if e == 'n' {
      out.write_char('\n')
    } else if e == 't' {
      out.write_char('\t')
    } else if e == 'u' {
      // \u{…} with 1 to 6 hex digits
      let mut code = 0
      let mut digits = 0
      let mut j = i + 1
      while j < end && digits < 7 && hex_value(s[j]) >= 0 {
        code = code * 16 + hex_value(s[j])
        digits += 1
        j += 1
      }
      let opened = i < end && s[i] == '{'
      let braces = opened && j < end && s[j] == '}'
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
      // The whole character after the `\\`, which may be two units.
      let after = if is_high_surrogate(e) && i < end { i + 1 } else { i }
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
  out.to_string()
}
