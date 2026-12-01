// Writing a value: plain, quoted, on several lines, or as a value list.

///|
/// Fails on a value that no text can hold: one with half of a surrogate pair.
fn check_value(value : String) -> Unit raise WriteError {
  let n = value.length()
  let mut i = 0
  while i < n {
    let c = value.at(i)
    if is_high_surrogate(c) && i + 1 < n && is_low_surrogate(value.at(i + 1)) {
      i += 2
      continue
    }
    if is_high_surrogate(c) || is_low_surrogate(c) {
      raise WriteError("a value has half of a surrogate pair")
    }
    i += 1
  }
}

///|
/// Writes the value of a line at `depth`, without the final line break.
/// `after_dash` says it comes right after `- `, where a value that looks like
/// a line with a name, or like another `- `, has to be quoted.
fn write_value(
  out : StringBuilder,
  value : String,
  depth : Int32,
  after_dash : Bool,
) -> Unit raise WriteError {
  check_value(value)
  let n = value.length()
  if !value.contains("\n") {
    if is_plain(value) && !(after_dash && is_read_as_line(value)) {
      out.write_string(value)
    } else {
      out.write_char('"')
      write_escaped(out, value, 0, n, false)
      out.write_char('"')
    }
    return
  }
  // Multi-line: a line of only `"`, the lines one tab deeper, a line of only `"`.
  out.write_string("\"\n")
  let mut start = 0
  for end in 0..<=n {
    if end < n && value.at(end) != '\n' {
      continue
    }
    if end > start {
      indent(out, depth + 1)
      write_escaped(out, value, start, end, true)
    }
    out.write_char('\n')
    start = end + 1
  }
  indent(out, depth + 1)
  out.write_char('"')
}

///|
/// Whether a one-line value reads back as itself without quotes.
fn is_plain(s : String) -> Bool {
  let n = s.length()
  if n == 0 || s.at(0) == ' ' || s.at(n - 1) == ' ' {
    return false
  }
  let (first, last) = (s.at(0), s.at(n - 1))
  if (first == '"' && last == '"') || (first == '[' && last == ']') {
    return false
  }
  for i in 0..<n {
    // A tab is allowed in the middle, but quoted it is visible as `\t`.
    if s.at(i) < ' ' || s.at(i) == '\u{7F}' {
      return false
    }
  }
  true
}

///|
/// Whether a one-line value, written after `- `, would be read as something
/// else: `name: value`, `name:`, `name!`, `- a`, or `-`. It is not empty.
fn is_read_as_line(s : String) -> Bool {
  let n = s.length()
  if s.at(0) == '-' {
    return n == 1 || s.at(1) == ' '
  }
  if !is_lower(s.at(0)) {
    return false
  }
  let mut after = 1
  while after < n &&
        (is_lower(s.at(after)) || is_digit(s.at(after)) || s.at(after) == '-') {
    after += 1
  }
  if after == n {
    return false
  }
  if after + 1 == n {
    return s.at(after) == '!' || s.at(after) == ':'
  }
  s.at(after) == ':' && s.at(after + 1) == ' '
}

///|
/// Whether a value in a value list reads back as itself without quotes.
fn is_plain_item(s : String) -> Bool {
  if !is_plain(s) || s.at(0) == '"' {
    return false
  }
  for i in 0..<s.length() {
    let c = s.at(i)
    if c == ',' || c == '[' || c == ']' {
      return false
    }
  }
  true
}

///|
/// Writes `s[start:end]` as the inside of quotes. On a line of a multi-line
/// value, a final space is escaped too, because trailing whitespace is ignored.
fn write_escaped(
  out : StringBuilder,
  s : String,
  start : Int32,
  end : Int32,
  value_line : Bool,
) -> Unit {
  for i in start..<end {
    let c = s.at(i)
    // The last space of a line of a multi-line value would be ignored as
    // trailing whitespace.
    let trailing_space = c == ' ' && value_line && i == end - 1
    match c {
      '\\' => out.write_string("\\\\")
      '"' => out.write_string("\\\"")
      '\n' => out.write_string("\\n")
      '\t' => out.write_string("\\t")
      _ =>
        if c < ' ' || c == '\u{7F}' || trailing_space {
          out.write_string("\\u{\{hex(c.to_int(), 1)}}")
        } else {
          write_unit(out, c)
        }
    }
  }
}

///|
/// Writes a value list, `[a, "b c", [d]]`.
fn write_inline_list(
  out : StringBuilder,
  list : Array[Inline],
) -> Unit raise WriteError {
  out.write_char('[')
  for i, item in list {
    if i > 0 {
      out.write_string(", ")
    }
    match item {
      Value(value) => {
        check_value(value)
        if is_plain_item(value) {
          out.write_string(value)
        } else {
          out.write_char('"')
          write_escaped(out, value, 0, value.length(), false)
          out.write_char('"')
        }
      }
      InlineList(inner) => write_inline_list(out, inner)
    }
  }
  out.write_char(']')
}
