// The inside of quotes, and its escapes: reading them, and writing them.

///|
/// The index of the `"` that closes the quotes opened at `s[from]`, or `end`
/// if nothing closes them.
fn closing_quote(s : StringView, from : Int32, end : Int32) -> Int32 {
  for i = from + 1 {
    if i >= end {
      break end
    }
    match s.unsafe_get(i) {
      '"' => break i
      // Only `\"` and `\\` need the two steps. Any other character can be
      // taken with the `\` too: it changes nothing, and this is shorter.
      '\\' => continue i + 2
      _ => continue i + 1
    }
  }
}

///|
/// The index of the first `\` or `"` in `s[from:end]`, or `end`: up to there,
/// the inside of quotes is read as it is written.
fn escape_or_quote(s : StringView, from : Int32, end : Int32) -> Int32 {
  // The same units, read from the text the view is of. This is the loop
  // that goes over all of a quoted value, so it does as little as it can.
  let text = s.data()
  let base = s.start_offset()
  for i in (base + from)..<(base + end) {
    if text.unsafe_get(i) is ('\\' | '"') {
      return i - base
    }
  }
  end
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
  // Without a `\` or a `"`, it is read as it is written: nearly always.
  if escape_or_quote(s, start, end) == end {
    return substring(s, start, end)
  }
  let out = StringBuilder(capacity=end - start)
  write_unescaped(out, s, start, end, line, closing)
  out.to_string()
}

///|
/// Writes the inside of quotes, with its escapes read. `closing` says a `"`
/// follows `s[end - 1]`.
fn write_unescaped(
  out : StringBuilder,
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
  closing : Bool,
) -> Unit raise ParseError {
  // What is between two escapes is written in one piece, which starts at
  // `from`.
  for from = start {
    let slash = escape_or_quote(s, from, end)
    out.write_view(s.unsafe_view(start=from, end=slash))
    if slash == end {
      break
    }
    if s.unsafe_get(slash) == '"' {
      raise fail(QuoteInsideQuotes, line, slash, slash + 1)
    }
    if slash + 1 == end {
      if closing {
        raise fail(ClosingQuoteEscaped, line, slash, end + 1)
      }
      raise fail(NothingAfterBackslash, line, slash, end)
    }
    let e = s.unsafe_get(slash + 1)
    let after = slash + 2
    match e {
      '\\' => out.write_char('\\')
      '"' => out.write_char('"')
      'n' => out.write_char('\n')
      't' => out.write_char('\t')
      'u' =>
        match read_braced_code(s, after, end) {
          Ok((char, after)) => {
            out.write_char(char)
            continue after
          }
          Err(after) => raise fail(NotUnicodeEscape, line, slash, after)
        }
      _ => {
        // The whole character after the `\`, which may be two units.
        let after = if e.is_leading_surrogate() && after < end {
          after + 1
        } else {
          after
        }
        raise fail(
          UnknownEscape(substring(s, slash, after)),
          line,
          slash,
          after,
        )
      }
    }
    continue after
  }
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
  /// A line of the value.
  Text
  /// The line that closes the value.
  Close
}

///|
/// Says what a line is, after the `"` that opened a multi-line value whose
/// lines are `tabs` tabs deep. A blank line is an empty line of the value.
/// Nothing here is a comment or an object.
fn read_value_line(l : Line, tabs : Int32) -> ValueLine raise ParseError {
  if l.end == 0 {
    return Text
  }
  if l.depth < tabs {
    raise fail(MultilineNotClosedBy(tabs), l.number, l.depth, l.end)
  }
  if l.end == tabs + 1 && l.text[tabs] == '"' {
    Close
  } else {
    Text
  }
}

///|
/// Writes a line of a multi-line value whose lines are `tabs` tabs deep:
/// without its tabs, and with its escapes read.
fn write_value_line(
  out : StringBuilder,
  l : Line,
  tabs : Int32,
) -> Unit raise ParseError {
  if l.end == 0 {
    // A blank line: an empty line of the value.
  } else if l.marks == 0 {
    // Nothing in it is an escape: it is read as it is written.
    out.write_view(l.text.unsafe_view(start=tabs, end=l.end))
  } else {
    write_unescaped(out, l.text, tabs, l.end, l.number, false)
  }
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
