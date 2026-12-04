// The inside of quotes, and its escapes: reading them, and writing them.

///|
/// The index of the `"` that closes the quotes opened at `s[from]`, if any.
fn closing_quote(s : StringView, from : Int32, end : Int32) -> Int32? {
  for i = from + 1 {
    if i >= end {
      break None
    }
    match s[i] {
      '"' => break Some(i)
      // Only `\"` and `\\` need the two steps. Any other character can be
      // taken with the `\` too: it changes nothing, and this is shorter.
      '\\' => continue i + 2
      _ => continue i + 1
    }
  }
}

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
      raise fail(QuoteInsideQuotes, line, i - 1, i)
    }
    if c != '\\' {
      write_unit(out, c)
      continue
    }
    let slash = i - 1
    if i == end {
      if closing {
        raise fail(ClosingQuoteEscaped, line, slash, end + 1)
      }
      raise fail(NothingAfterBackslash, line, slash, end)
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
          Err(after) => raise fail(NotUnicodeEscape, line, slash, after)
        }
      _ => {
        // The whole character after the `\\`, which may be two units.
        let after = if e.is_leading_surrogate() && i < end { i + 1 } else { i }
        raise fail(
          UnknownEscape(substring(s, slash, after)),
          line,
          slash,
          after,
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
  // One digit more than is allowed, to tell 7 digits from 6.
  let (i, code, digits) = for i = at + 1, code = 0, digits = 0 {
    if i < end && digits < 7 && hex_value(s[i]) >= 0 {
      continue i + 1, code * 16 + hex_value(s[i]), digits + 1
    }
    break (i, code, digits)
  }
  guard i < end && s[i] == '}' else { return Err(i) }
  if digits >= 1 && digits <= 6 && is_scalar_value(code) {
    Ok((code.unsafe_to_char(), i + 1))
  } else {
    Err(i + 1)
  }
}

///|
/// Writes a string as the inside of quotes. On a line of a multi-line value,
/// a final space is escaped too, because trailing whitespace is ignored.
fn write_escaped(
  out : StringBuilder,
  s : StringView,
  value_line~ : Bool,
) -> Unit {
  let end = s.length()
  for i in 0..<end {
    let c = s[i]
    // The last space of a line of a multi-line value would be ignored as
    // trailing whitespace.
    let trailing_space = c == ' ' && value_line && i == end - 1
    match c {
      '\\' => out.write_string("\\\\")
      '"' => out.write_string("\\\"")
      '\n' => out.write_string("\\n")
      '\t' => out.write_string("\\t")
      _ =>
        if is_unwritable(c) || trailing_space {
          out.write_string("\\u{\{hex(c.to_int(), 1)}}")
        } else {
          write_unit(out, c)
        }
    }
  }
}

///|
/// Writes a string in quotes, on one line.
fn write_quoted(out : StringBuilder, s : String) -> Unit {
  out.write_char('"')
  write_escaped(out, s, value_line=false)
  out.write_char('"')
}

///|
/// A line between the `"` that opens a multi-line value and the `"` that
/// closes it.
priv enum ValueLine {
  /// A line of the value, without its tabs and with its escapes read.
  Text(String)
  /// The line that closes the value.
  Close
}

///|
/// Reads a line of a multi-line value whose lines are `tabs` tabs deep.
/// A blank line is an empty line of the value. Nothing here is a comment or
/// an object.
fn read_value_line(l : Line, tabs : Int32) -> ValueLine raise ParseError {
  if l.end == 0 {
    return Text("")
  }
  if l.depth < tabs {
    raise fail(MultilineNotClosedBy(tabs), l.number, l.depth, l.end)
  }
  if l.end == tabs + 1 && l.text[tabs] == '"' {
    return Close
  }
  Text(unescape(l.text, tabs, l.end, l.number, false))
}

///|
/// Writes a string with line breaks as the lines of a multi-line value,
/// each after what `indent` writes, and each with its line break.
fn write_value_lines(
  out : StringBuilder,
  text : String,
  indent : () -> Unit raise WriteError,
) -> Unit raise WriteError {
  for line in text.split("\n") {
    if !line.is_empty() {
      indent()
      write_escaped(out, line, value_line=true)
    }
    out.write_char('\n')
  }
}
